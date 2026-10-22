#!/usr/bin/env python3
"""Play test of the juice layer (M6, GDD-tech section 24: screen shake, hit flash, specks, the +N Likes popup, the rank-up burst, the
Skärmskakning setting) in Firefox. Not part of tools/check_all.sh or release.sh (tools/firefox_lib.py says what it needs).

The page's frame probe (tools/frames_probe.js) takes the game's 320x180 picture after every frame it draws, with nearest-neighbour
sampling, so what is checked is what the game drew, pixel for pixel. It checks that:
  - every pixel of every frame is one of the 16 palette colours, apart from the game's own fades and a battle sprite's blink (no
    texture filtering, no alpha blending in the specks, the popup or the flash);
  - a +Likes gain throws gold specks and a popup at the mascot and takes them down again; a rank-up changes the banner and the picture;
  - in a real battle each hit flashes the sprite that was hit (solid paper for a frame or so) and kicks the scene by whole pixels
    (at most FX_B_HEAVY_PX) in a zig-zag that dies away, while the plates and the text box stand still, and each flash comes with its kick;
  - a boss stage, entered at its arena and hit, runs with its effects without page errors;
  - Skärmskakning off, chosen on the title screen and kept over a reload (the browser's storage), leaves the flash and takes the shake away.
It writes contact sheets of the frames to $OUT (default build/juice-firefox) for a person to look at, and prints one line per check and
JUICE FIREFOX SMOKE PASS (exit 0) or FAIL (exit 1).
The readback costs frames (about 18 fps under software GL, where the game itself runs at 60 in a stage), so the times the checks read
are the page's own clock, and the effects are measured in frames and seconds, never in a frame count of the game.
Run, after GODOT=/path/to/godot tools/build.sh web:
    FIREFOX=/path/to/firefox GECKODRIVER=/path/to/geckodriver python3 tools/smoke_juice_firefox.py
"""
import csv
import os
import re
import time
from pathlib import Path

import numpy as np
from firefox_lib import A, DOWN, ROOT, TOOLS, count_log, expect, finish, front_of, hook, js, log_times, mash, press, ring_end, ring_start, shot, start, start_game, wait_log

OUT = Path(os.environ.get("OUT", ROOT.parent / "juice-firefox"))
WIDTH, HEIGHT = 320, 180
PALETTE = [int(h, 16) for h in re.findall(r'Color\("#([0-9a-f]{6})"\)', (TOOLS.parent / "scripts" / "palette.gd").read_text())]
PAPER, GOLD = 0xF1EFE6, 0xF6C93B
CONSTANTS = {row["name"]: row["value"] for row in csv.DictReader((TOOLS.parent / "data" / "constants.csv").open(encoding="utf-8"))}

# Where things are in a battle's 320x180 picture (the 64x64 layout of PR #123: the enemy on the right, the mascot on the left, their plates).
ENEMY_BOX = (215, 285, 8, 75)  # x0, x1, y0, y1
MASCOT_BOX = (30, 100, 50, 115)
BACKDROP = (150, 222, 24, 64)  # backdrop only: between the enemy's plate and the enemy, with no text or number on it
STILL = {"the mascot's plate": (172, 298, 66, 72), "the text box": (8, 150, 116, 122), "the enemy's plate": (8, 140, 4, 10)}


def codes(frame):
    a = np.asarray(frame).astype(np.int64)
    return (a[..., 0] << 16) | (a[..., 1] << 8) | a[..., 2]


def stray(frames, boxes=()):
    """How many pixels of the frames are not one of the 16 colours, apart from the game's own blends: the Fade (ink at a stepped alpha
    over the whole picture, so most of a frame) and a sprite's blink or fade-out (alpha in `boxes`, where a battle sprite stands)."""
    pal = np.array(PALETTE)
    total = 0
    for f in frames:
        off = ~np.isin(codes(f), pal)
        if off.sum() > WIDTH * HEIGHT // 5:
            continue
        for x0, x1, y0, y1 in boxes:
            off[max(0, y0 - 8):y1 + 8, max(0, x0 - 8):x1 + 8] = False
        total += int(off.sum())
    return total


def count_of(frame, colour, box=(0, WIDTH, 0, HEIGHT)):
    x0, x1, y0, y1 = box
    return int((codes(frame)[y0:y1, x0:x1] == colour).sum())


def changed(frame, ref, box):
    x0, x1, y0, y1 = box
    return int((codes(frame)[y0:y1, x0:x1] != codes(ref)[y0:y1, x0:x1]).sum())


def sheet(frames, path, cols=6, max_frames=24):
    """A contact sheet of up to max_frames of the frames, spread over the list."""
    from PIL import Image

    pick = frames[:: max(1, -(-len(frames) // max_frames))][:max_frames]
    rows = -(-len(pick) // cols)
    out = Image.new("RGB", (WIDTH * cols, HEIGHT * rows))
    for k, f in enumerate(pick):
        out.paste(f, ((k % cols) * WIDTH, (k // cols) * HEIGHT))
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    out.save(path)


def kick_of(frame, ref, k=4):
    """The whole-pixel offset (dx, dy) at which the backdrop patch of `frame` matches `ref` best, with its mismatch and the mismatch at rest."""
    x0, x1, y0, y1 = BACKDROP
    a, b = codes(frame), codes(ref)
    patch = a[y0:y1, x0:x1]
    costs = {(dx, dy): int((patch != b[y0 - dy:y1 - dy, x0 - dx:x1 - dx]).sum()) for dy in range(-k, k + 1) for dx in range(-k, k + 1)}
    best = min(costs, key=costs.get)
    return best, costs[best], costs[(0, 0)]


def bursts(offsets):
    """Runs of frames with a kick (gaps of one frame joined): [(first index, last index, largest offset)]."""
    runs = []
    for i, o in enumerate(offsets):
        if o is None:
            continue
        if runs and i - runs[-1][1] <= 2:
            runs[-1] = (runs[-1][0], i, max(runs[-1][2], abs(o[0]), abs(o[1])))
        else:
            runs.append((i, i, max(abs(o[0]), abs(o[1]))))
    return runs


def flashes(frames, box):
    """Indices of frames in which the sprite in `box` is a solid paper shape: a jump in the paper pixels over what the box usually holds."""
    counts = [count_of(f, PAPER, box) for f in frames]
    usual = float(np.median(counts))
    return [i for i, c in enumerate(counts) if c >= usual + 500]


def fight(driver):
    """The fight with Spambotten level 2 (seed 5, with the bag's coffee and spam filter), played with A through to the result screen.
    Returns its frames from the first menu on, with the page's own times of the menu and the result."""
    ring_start(driver, 800)
    done = count_log(driver, "[S4] done")
    menus = count_log(driver, "[S5] menu round 1")
    hook(driver, "battle", "bot_spam", 2, True)
    expect(wait_log(driver, "[S4] mode battle", 20), "a battle starts")
    expect(mash(driver, "[S5] menu round 1", 60, menus + 1, every=0.25), "the first menu opens")
    expect(mash(driver, "[S5] result screen", 120, 1, every=0.25), "the fight is played to its result screen")
    time.sleep(0.4)
    frames = ring_end(driver)
    menu_t = log_times(driver, "[S5] menu round 1")[-1]
    result_t = log_times(driver, "[S5] result screen")[-1]
    mash(driver, "[S4] done", 60, done + 1)
    return [(t, f) for t, f in frames if menu_t <= t <= result_t + 200], menu_t


def analyse_fight(frames, menu_t, shake_on, label, out):
    times = [t for t, _ in frames]
    pics = [f for _, f in frames]
    ref = next(f for t, f in frames if t >= menu_t + 250)  # the menu at rest
    offsets = []
    for f in pics:
        best, cost, rest = kick_of(f, ref)
        # a kick is a better match at an offset than at rest, and a good one: the rest of the patch is a few pixels of noise at most
        offsets.append(best if best != (0, 0) and rest >= 300 and cost <= rest * 0.1 else None)
    runs = bursts(offsets)
    enemy = flashes(pics, ENEMY_BOX)
    mascot = flashes(pics, MASCOT_BOX)
    expect(stray(pics, (ENEMY_BOX, MASCOT_BOX)) == 0, f"{label}: the {len(pics)} frames of the fight hold palette colours only, flashes and specks included ({stray(pics, (ENEMY_BOX, MASCOT_BOX))} stray pixels)")
    expect(len(enemy) >= 1 and len(mascot) >= 1, f"{label}: both sprites flash when hit (enemy at frames {enemy}, mascot at {mascot})")
    if shake_on:
        biggest = max((r[2] for r in runs), default=0)
        print(f"     {label}: {len(runs)} kicks, largest {biggest} px, at {[round((times[r[0]] - menu_t) / 1000, 1) for r in runs]} s after the menu; "
              f"flashes at {[round((times[i] - menu_t) / 1000, 1) for i in sorted(enemy + mascot)]} s")
        expect(len(runs) >= 3, f"{label}: the scene is kicked by each hit ({len(runs)} kicks)")
        expect(1 <= biggest <= int(CONSTANTS["FX_B_HEAVY_PX"]), f"{label}: by whole pixels, none over FX_B_HEAVY_PX = {CONSTANTS['FX_B_HEAVY_PX']} (largest {biggest})")
        lengths = [(times[r[1]] - times[r[0]]) / 1000 for r in runs]
        expect(all(length < float(CONSTANTS["FX_B_HEAVY_SEC"]) + 0.25 for length in lengths), f"{label}: and each dies away within FX_B_HEAVY_SEC ({max(lengths):.2f} s the longest)")
        unmatched = [i for i in sorted(enemy + mascot) if not any(r[0] - 3 <= i <= r[1] + 1 for r in runs)]
        expect(not unmatched, f"{label}: each flash comes with a kick (without one: {unmatched})")
        still = {name: max(changed(f, ref, box) for k, f in enumerate(pics) if offsets[k] is not None) for name, box in STILL.items()}
        expect(all(v == 0 for v in still.values()), f"{label}: while the scene is kicked, {', '.join(STILL)} stand still ({still})")
    else:
        expect(not runs, f"{label}: with Skärmskakning off nothing is kicked ({len(runs)} kicks)")
    marked = sorted(set(enemy + mascot) | {r[0] for r in runs})
    sheet([pics[i] for i in marked][:24], out, cols=6)
    return runs


def main():
    driver, server, url = start()
    try:
        run(driver, url)
    finally:
        driver.quit()
        server.shutdown()
    finish("JUICE FIREFOX SMOKE")


def run(driver, url):
    OUT.mkdir(parents=True, exist_ok=True)
    expect(start_game(driver, url), f"Firefox {driver.capabilities.get('browserVersion')}: a new game starts")
    expect(js(driver, "return window.__grab.scale()") == 4, "the canvas shows the 320x180 picture at 4x")
    time.sleep(2.0)

    # 1. The +Likes popup: gold specks and the popup at the mascot, then gone.
    ring_start(driver, 300)
    time.sleep(1.0)
    gained = js(driver, "return performance.now()")
    hook(driver, "addLikes", 5)
    time.sleep(3.0)
    frames = ring_end(driver)
    gold = [count_of(f, GOLD, (0, WIDTH, 16, HEIGHT)) for _, f in frames]
    before = [g for (t, _), g in zip(frames, gold) if t < gained]
    usual = float(np.median(before))
    shown = [t for (t, _), g in zip(frames, gold) if t >= gained and g >= usual + 15]
    print(f"     {len(frames)} frames; gold pixels at rest {usual:.0f}, most in the popup {max(gold)}; "
          f"the popup shows {(shown[0] - gained) / 1000:.2f} to {(shown[-1] - gained) / 1000:.2f} s after the gain")
    expect(bool(shown) and shown[0] - gained < 400, "a gain of 5 Likes pops up at once")
    expect(shown[-1] - gained < 2000, "and the popup is down within two seconds")
    expect(stray([f for _, f in frames]) == 0, "its specks and its text are palette colours only")
    sheet([f for t, f in frames if gained - 100 <= t <= gained + 1500], OUT / "likes-popup.png")

    # 2. A rank-up: the banner and the burst round the mascot.
    ring_start(driver, 300)
    time.sleep(1.0)
    points = int(CONSTANTS["RANK_POINTS_MEDLEM"])
    rank_at = js(driver, "return performance.now()")
    hook(driver, "addPoints", points)
    time.sleep(3.5)
    frames = ring_end(driver)
    rest = next(f for t, f in frames if t >= rank_at - 300)
    peak = max(changed(f, rest, (0, WIDTH, 0, HEIGHT)) for t, f in frames if t >= rank_at)
    hook(driver, "state")
    wait_log(driver, "rank=1", 5)
    expect(count_log(driver, "rank=1") >= 1, f"{points} Points make a Medlem (rank 1)")
    expect(peak >= 300, f"the rank-up changes the picture: banner and burst ({peak} pixels differ from the picture before at most)")
    expect(stray([f for _, f in frames]) == 0, "and the banner and the burst are palette colours only")
    sheet([f for t, f in frames if rank_at - 100 <= t <= rank_at + 2500], OUT / "rank-up.png")
    time.sleep(1.5)

    # 3. A real battle with the shake on (the default).
    frames, menu_t = fight(driver)
    analyse_fight(frames, menu_t, True, "shake on", OUT / "battle-shake-on.png")

    # 4. A boss stage at its arena: the mascot stands still and is hit.
    ring_start(driver, 400)
    hits = count_log(driver, "[S7] hit")
    hook(driver, "stage", "B4", "arena")
    expect(wait_log(driver, "[S7] begin B4", 20), "the boss stage B4 starts")
    expect(wait_log(driver, "[S7] hit", 25, hits + 1), "and a hit reaches the mascot standing still")
    time.sleep(1.5)
    frames = ring_end(driver)
    pics = [f for _, f in frames]
    expect(stray(pics) == 0, f"the stage's frames hold palette colours only, apart from its fades ({stray(pics)} stray pixels)")
    sheet(pics, OUT / "stage-hit.png")
    hook(driver, "teleport", "MAP", *front_of("S1"), 0, 1)
    time.sleep(1.5)

    # 5. Skärmskakning off, on the title screen, kept over a reload.
    driver.get(f"{url}?test_hooks")
    expect(wait_log(driver, "[S2] ready", 60), "the title screen starts")
    press(driver, "q", 1.0)
    press(driver, DOWN, 0.3)  # the first game left a save: Fortsätt, Nytt spel, Inställningar, Om spelet
    press(driver, DOWN, 0.3)
    press(driver, A, 0.5)  # Inställningar
    for _ in range(3):
        press(driver, DOWN, 0.3)  # Musik, Ljud, Helskärm, Skärmskakning
    shot(driver, OUT / "settings-before.png")
    press(driver, A, 0.5)
    shot(driver, OUT / "settings-shake-off.png")
    time.sleep(2.0)  # the browser copies user:// to IndexedDB after the write
    driver.get(f"{url}?test_hooks&new_game")
    expect(wait_log(driver, "[S2] ready", 60), "the page boots again after the setting")
    press(driver, "q", 0.6)
    time.sleep(2.0)
    frames, menu_t = fight(driver)
    analyse_fight(frames, menu_t, False, "shake off", OUT / "battle-shake-off.png")

    errors = js(driver, "return window.__errors")
    expect(not errors, f"no page errors ({errors[:3]})")
    print(f"     contact sheets are in {OUT}")


if __name__ == "__main__":
    main()
