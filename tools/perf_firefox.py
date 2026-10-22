#!/usr/bin/env python3
"""Performance check of the web build in Firefox: the Firefox counterpart of tools/perf_web.cjs, which needs Playwright's Chromium
(Playwright's patched Firefox is served by a download host that a container may not reach, so Firefox is driven with geckodriver here;
tools/firefox_lib.py says what it needs). It MEASURES and asserts nothing: it plays the game through the same test hooks (`?test_hooks`)
and prints, for each phase (boot, the title, a thread, the world map, a battle, two boss stages, the Moderator chase, scene churn), the
frame pacing the browser saw and the memory the page holds, then how long the first start of each tune takes.
  Frame pacing: tools/frames_probe.js wraps requestAnimationFrame and times the game's own main-loop callback, so `interval` is the time
  between two frames (16.7 ms is 60 fps) and `work` is the time the game spent inside one (script, scene tree and the draw calls; the
  GPU's own time is not in it). Firefox has no long task observer, so that column stays empty.
  Memory: `wasm` is the size of the engine's heap (it only grows); Firefox has no JavaScript heap figure for a page. On Linux `renderer`
  and `gpu` are the proportional memory (PSS) of Firefox's content (tab) and GPU processes read from /proc, which is where the decoded tunes of
  the audio warm-up sit, and `parent` the main process (which has the compositor and, with software GL, the rasteriser). Firefox also keeps a few
  small preallocated processes (in the "blank page" line too).
A cloud machine renders with software GL (llvmpipe), so every frame is far slower than on a GPU: read the numbers as a worst case and for
comparing builds and browsers on one machine, and run it on the PC you care about.
Run, after GODOT=/path/to/godot tools/build.sh web:
    FIREFOX=... GECKODRIVER=... xvfb-run -a -s "-screen 0 1920x1080x24" python3 tools/perf_firefox.py [--seconds 12] [--viewport 1280x720] [--out build/perf] [--label firefox] [--boot-only]
Writes <out>/perf-<label>.json (the same fields as perf_web.cjs) and prints a table.
"""
import argparse
import json
import os
import time
from pathlib import Path

from firefox_lib import DOWN, LEFT, RIGHT, ROOT, TOOLS, UP, count_log, front_of, hold, hook, js, logs, start, wait_log
from selenium.webdriver.common.action_chains import ActionChains
from selenium.webdriver.common.keys import Keys

parser = argparse.ArgumentParser()
parser.add_argument("--seconds", type=float, default=12)
parser.add_argument("--viewport", default="1280x720", help="the page area; Firefox's windows are at least 500 px wide, so 320x180 is run as 500x180")
parser.add_argument("--out", default=str(TOOLS.parent / "build" / "perf"))
parser.add_argument("--label", default="firefox")
parser.add_argument("--fights", type=int, default=20, help="how many fights the churn phase plays")
parser.add_argument("--boot-only", action="store_true")
args = parser.parse_args()
SECONDS = args.seconds
VIEW_W, VIEW_H = (int(n) for n in args.viewport.split("x"))
VIEW_W = max(VIEW_W, 500)


def pct(sorted_values, p):
    return sorted_values[min(len(sorted_values) - 1, int(len(sorted_values) * p))] if sorted_values else None


def rnd(x, d=1):
    return None if x is None else round(x, d)


def frame_stats(frames, longtasks):
    intervals = [frames[i][0] - frames[i - 1][0] for i in range(1, len(frames))]
    work = [f[1] for f in frames]
    si, sw = sorted(intervals), sorted(work)
    span = (frames[-1][0] - frames[0][0]) / 1000 if len(frames) > 1 else 0
    return {
        "frames": len(frames), "seconds": rnd(span), "fps": rnd((len(frames) - 1) / span) if span > 0 else None,
        "intervalMean": rnd(sum(intervals) / max(1, len(intervals))), "intervalP50": rnd(pct(si, 0.5)), "intervalP95": rnd(pct(si, 0.95)),
        "intervalP99": rnd(pct(si, 0.99)), "intervalMax": rnd(si[-1] if si else None), "over20ms": sum(x > 20 for x in si), "over34ms": sum(x > 34 for x in si),
        "workMean": rnd(sum(work) / max(1, len(work)), 2), "workP95": rnd(pct(sw, 0.95), 2), "workMax": rnd(sw[-1] if sw else None),
        "longtasks": len(longtasks), "longtaskMs": rnd(sum(t[1] for t in longtasks)), "longtaskMax": rnd(max([0] + [t[1] for t in longtasks])),
    }


def descendants(pid):
    """The pids under `pid` (Linux /proc), itself included."""
    children = {}
    for entry in os.listdir("/proc"):
        if entry.isdigit():
            try:
                stat = Path(f"/proc/{entry}/stat").read_text()
                children.setdefault(int(stat.rsplit(")", 1)[1].split()[1]), []).append(int(entry))
            except (OSError, IndexError, ValueError):
                pass
    out, todo = [], [pid]
    while todo:
        p = todo.pop()
        out.append(p)
        todo.extend(children.get(p, []))
    return out


def process_memory(pid):
    """PSS in MB of Firefox's processes by kind (Linux /proc): renderer is the content ("tab") processes, gpu the GPU process, parent the
    main process, which also holds the compositor and the software GL when there is no GPU process. None off Linux."""
    if not Path("/proc/self/smaps_rollup").exists():
        return None
    by = {"renderer": 0.0, "gpu": 0.0, "parent": 0.0, "other": 0.0}
    for p in descendants(pid):
        try:
            pss = int(next(l for l in Path(f"/proc/{p}/smaps_rollup").read_text().splitlines() if l.startswith("Pss:")).split()[1]) / 1024
            kind = Path(f"/proc/{p}/cmdline").read_bytes().replace(b"\0", b" ").decode(errors="replace").split()[-1]  # a child's last argument is its kind
        except (OSError, StopIteration, IndexError):
            continue
        by["parent" if p == pid else "renderer" if kind == "tab" else "gpu" if kind == "gpu" else "other"] += pss
    return {"total": rnd(sum(by.values())), **{k: rnd(v) for k, v in by.items()}}


def main():
    out_dir = Path(args.out)
    out_dir.mkdir(parents=True, exist_ok=True)
    driver, server, url = start(width=VIEW_W, height=VIEW_H)
    try:
        run(driver, url, out_dir)
    finally:
        driver.quit()
        server.shutdown()


def run(driver, url, out_dir):
    pid = driver.capabilities.get("moz:processID")
    base = f"{url}?test_hooks"
    results = []

    def now():
        return js(driver, "return performance.now()")

    def memory():
        # the page's `const engine` is in its global scope, which window.eval reaches and a script of the driver does not
        wasm = js(driver, "return window.eval(\"typeof engine !== 'undefined' && engine.rtenv && engine.rtenv.HEAPU8 ? engine.rtenv.HEAPU8.length / 1048576 : null\")")
        return {"wasmMB": rnd(wasm), "jsHeapMB": None, "procMB": process_memory(pid)}

    def memory_text(m):
        return f"wasm {m['wasmMB']} MB" + (f", renderer {m['procMB']['renderer']} MB, parent {m['procMB']['parent']} MB, gpu {m['procMB']['gpu']} MB" if m["procMB"] else "")

    def phase(name, work):
        t0 = now()
        try:
            note = work() or ""
        except Exception as e:  # a phase that stops is reported and the next one goes on
            note = f"stopped: {str(e).splitlines()[0] if str(e) else type(e).__name__}"
        t1 = now()
        win = js(driver, f"return window.__perf.window({t0}, {t1})")
        entry = {"phase": name, "note": note, **frame_stats(win["frames"], win["longtasks"]), "memory": memory()}
        results.append(entry)
        print(f"{name:<22} {str(entry['fps']):>5} fps  interval p50 {str(entry['intervalP50']):>5} p95 {str(entry['intervalP95']):>5} max {str(entry['intervalMax']):>6} ms  "
              f"work mean {str(entry['workMean']):>5} p95 {str(entry['workP95']):>5} ms  | {memory_text(entry['memory'])} {note}", flush=True)
        return entry

    def key(k, wait=0.15):
        ActionChains(driver).send_keys(k).perform()
        time.sleep(wait)

    print(f"perf_firefox: {ROOT} at {VIEW_W}x{VIEW_H}, {SECONDS:g} s a phase, Firefox {driver.capabilities.get('browserVersion')}", flush=True)
    driver.get("about:blank")
    time.sleep(1.0)
    blank = memory()
    print(f"blank page (the browser alone): {memory_text(blank)}", flush=True)
    navigated = time.time()
    driver.get(base)

    # 1. Boot: from the navigation to [S2] ready, then the audio warm-up and the title, with nothing pressed.
    boot = {"blank": blank}
    ready_ms = warmed_ms = warm_line = None

    def boot_work():
        nonlocal ready_ms, warmed_ms, warm_line
        wait_log(driver, "[S2] ready", 90)
        ready_ms = round((time.time() - navigated) * 1000)
        boot["ready"] = memory()
        wait_log(driver, "[S10] warmed", 20)
        warm_line = next((l for l in logs(driver) if l.startswith("[S10] warmed")), None)
        warmed_ms = round((time.time() - navigated) * 1000) if warm_line else None
        time.sleep(2)
        return f"ready after {ready_ms} ms" + (f", {warm_line}" if warm_line else ", no warm-up line")

    phase("boot to title", boot_work)
    boot["settled"] = memory()
    phase("title, idle", lambda: time.sleep(SECONDS * 0.5))
    report = {"label": args.label, "browser": f"Firefox {driver.capabilities.get('browserVersion')}", "build": str(ROOT), "viewport": [VIEW_W, VIEW_H], "readyMs": ready_ms, "warmedMs": warmed_ms, "warmLine": warm_line, "bootMemory": boot}
    if args.boot_only:
        (out_dir / f"perf-{args.label}.json").write_text(json.dumps({**report, "results": results}, indent=1))
        return

    # 2. A new game: the first key unlocks audio, A takes "Nytt spel".
    key(Keys.SHIFT, 0.6)
    phase("title, music playing", lambda: time.sleep(SECONDS * 0.5))
    key("z", 0.4)
    wait_log(driver, "[S11] game", 8)
    time.sleep(1.5)

    def walk_thread():
        for _ in range(4):
            hold(driver, RIGHT, SECONDS * 0.125)
            hold(driver, LEFT, SECONDS * 0.125)

    phase("thread (Startsidan)", walk_thread)

    # 3. The world map: Startsidan's square, then walking its roads with the camera scrolling.
    hook(driver, "teleport", "MAP", *front_of("S1"), 0, 1)
    time.sleep(1.5)

    def walk_map():
        legs = [UP, RIGHT, DOWN, LEFT]
        end = time.time() + SECONDS
        i = 0
        while time.time() < end:
            hold(driver, legs[i % 4], 0.7)
            i += 1

    phase("world map, walking", walk_map)

    # 4. A battle (the 64x64 sprites, the plates), played with A: attack, wait, attack.
    hook(driver, "battle", "bot_spam", 2, True)
    wait_log(driver, "[S4] mode battle", 15)
    time.sleep(2.5)

    def fight():
        end = time.time() + SECONDS
        while time.time() < end:
            key("z", 0.6)

    phase("battle", fight)
    hook(driver, "teleport", "MAP", *front_of("S1"), 0, 1)
    time.sleep(2.5)

    # 5. Boss stages: B1 from its door running right and jumping, B4 in its arena.
    for stage_id, origin in (("B1", ""), ("B4", "arena")):
        before = count_log(driver, f"[S7] begin {stage_id}")
        hook(driver, "stage", stage_id, origin)
        wait_log(driver, f"[S7] begin {stage_id}", 20, before + 1)
        time.sleep(3.5)

        def run_stage():
            ActionChains(driver).key_down(RIGHT).perform()
            end = time.time() + SECONDS
            while time.time() < end:
                ActionChains(driver).key_down(" ").perform()
                time.sleep(0.45)
                ActionChains(driver).key_up(" ").perform()
                time.sleep(0.3)
                key("z", 0.1)
            ActionChains(driver).key_up(RIGHT).perform()

        phase(f"stage {stage_id}{' (arena)' if origin else ''}", run_stage)
        hook(driver, "teleport", "MAP", *front_of("S1"), 0, 1)
        time.sleep(2.5)

    # 6. Scene churn: a mode loaded and freed twenty times, to see whether memory keeps growing.
    time.sleep(3)
    before = memory()
    done = count_log(driver, "[S4] done")

    trend = []

    def churn():
        for i in range(1, args.fights + 1):
            hook(driver, "fight")
            wait_log(driver, "[S4] done", 15, done + i)
            time.sleep(0.8)
            if i % 10 == 0:
                m = memory()
                trend.append((i, m["wasmMB"], m["procMB"]["renderer"] if m["procMB"] else None))

    phase(f"churn ({args.fights} fights)", churn)
    entry = results[-1]
    entry["note"] = f"wasm {before['wasmMB']} -> {entry['memory']['wasmMB']} MB" + (
        f", renderer {before['procMB']['renderer']} -> {entry['memory']['procMB']['renderer']} MB" if before["procMB"] and entry["memory"]["procMB"] else "")
    print(f"  churn: {entry['note']}", flush=True)
    print(f"  renderer MB after every 10 fights: {[t[2] for t in trend]}", flush=True)

    # 7. The first start of each tune: the time of the call and the longest gap between two frames in the half second after it.
    hook(driver, "teleport", "S1", 3, 8, 0, -1)
    time.sleep(1.5)
    ids = [line.split(",")[0] for line in (TOOLS.parent / "data" / "audio_music.csv").read_text().strip().splitlines()[1:]]
    tunes = []
    for tune in ids:
        t0 = now()
        took = js(driver, f"const a = performance.now(); window.sweclockersTest.music({json.dumps(tune)}); return performance.now() - a;")
        time.sleep(0.5)
        t1 = now()
        frames = js(driver, f"return window.__perf.window({t0}, {t1}).frames")
        gaps = [frames[i][0] - frames[i - 1][0] for i in range(1, len(frames))]
        tunes.append({"id": tune, "callMs": rnd(took), "worstFrameGapMs": rnd(max([0] + gaps))})
        time.sleep(0.15)
    calls = sorted(t["callMs"] for t in tunes)
    print(f"first start of {len(tunes)} tunes: call {calls[0]} to {calls[-1]} ms (median {calls[len(calls) // 2]}); worst frame gap {max(t['worstFrameGapMs'] for t in tunes)} ms")
    print("\n".join(f"  {t['id']:<14} call {str(t['callMs']):>6} ms, worst gap {str(t['worstFrameGapMs']):>6} ms" for t in tunes), flush=True)

    # 8. The Moderator chase, on a page of its own (a new game, as tools/smoke_s16_web.cjs starts it): the second entry to the derail house O1,
    # then standing still until he catches the player (3 s) and the ban notice.
    def close_box():
        key("z", 0.35)
        key("z", 0.35)

    driver.get(f"{base}&new_game")
    wait_log(driver, "[S2] ready", 90)
    key(Keys.SHIFT, 0.6)
    hook(driver, "addLikes", 180)
    o1_front = front_of("O1")
    hook(driver, "teleport", "MAP", *o1_front, 0, -1)
    time.sleep(0.5)
    hold(driver, UP, 0.3)
    time.sleep(0.4)
    wait_log(driver, "[S2] room O1", 6)
    time.sleep(1.5)
    close_box()
    hook(driver, "teleport", "MAP", *o1_front, 0, -1)  # back in front of the door: the second entry derails
    time.sleep(0.5)
    hold(driver, UP, 0.3)
    time.sleep(1.5)

    def chase():
        close_box()
        if not wait_log(driver, "[S16] chase started", 8):
            return "the chase did not start"
        wait_log(driver, "[S4] mode ban", 12)
        time.sleep(2.5)
        key("z", 0.5)
        wait_log(driver, "[S4] done", 8)

    phase("Moderator chase", chase)
    # The page was loaded a second time in the same tab for the chase: what the browser still holds of the first one goes in time.
    time.sleep(20)
    settled = memory()
    print(f"20 s after the chase: {memory_text(settled)}", flush=True)

    errors = js(driver, "return window.__errors")
    report.update({"results": results, "tunes": tunes, "churnTrend": trend, "afterChase20s": settled, "consoleErrors": errors})
    (out_dir / f"perf-{args.label}.json").write_text(json.dumps(report, indent=1))
    print(f"console errors: {len(errors)}{f' ({errors[0]})' if errors else ''}\nwrote {out_dir / f'perf-{args.label}.json'}")


if __name__ == "__main__":
    main()
