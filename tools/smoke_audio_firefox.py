#!/usr/bin/env python3
"""Web smoke test of the game's audio in Firefox, with a real tab that gets hidden. Not part of tools/check_all.sh or release.sh:
Playwright's Firefox is a patched build that its download host serves, and Firefox itself is driven here with geckodriver
(tools/firefox_lib.py says what it needs and how to run it).

It serves build/web with tools/smoke_probe.js put in front of the page's own scripts (the probe reads the Web Audio graph off what
the browser mixes, as tools/smoke_pad_web.cjs does), plays the game with real key presses and checks that: nothing sounds and the
page's audio context is suspended before the first key; a key starts the title theme and Nytt spel the hub tune, both heard;
the music keeps going in a tab that is hidden for a few seconds (the game's loop stands still, no animation frames, the browser
goes on mixing) and the page sounds and answers when the tab is shown again, a door crossfades to the next tune and a sound is
heard; the victory jingle's handoff to the area tune, with the tab hidden for a part of the jingle and with the tab hidden through
the whole handoff (the game's loop is what hands over, so that tune waits for the tab); no page errors. Prints one line per check
and PAD FIREFOX SMOKE PASS (exit 0), or FAIL (exit 1).
Run, after GODOT=/path/to/godot tools/build.sh web:
    FIREFOX=/path/to/firefox GECKODRIVER=/path/to/geckodriver python3 tools/smoke_audio_firefox.py
HOLD_SEC is how long the tab stays hidden in part 4 (default 6).
"""
import os
import sys
import time

from firefox_lib import A, count_log, expect, finish, hook, js, log_times, logs, mash, press, start, wait_log

HOLD_SEC = float(os.environ.get("HOLD_SEC", "6"))
HANDOFF_SEC = 13.5  # `handoff` of the victory row in data/audio_music.csv


def main():
    driver, server, url = start()
    try:
        run(driver, f"{url}?test_hooks")
    finally:
        driver.quit()
        server.shutdown()
    finish("PAD FIREFOX SMOKE")


def audio_state(driver):
    """The game's own view of the audio: one log line per call, parsed."""
    before = count_log(driver, "[S10] audio")
    js(driver, "window.sweclockersTest.audioState()")
    wait_log(driver, "[S10] audio", 5, before + 1)
    line = [l for l in logs(driver) if l.startswith("[S10] audio")][-1]
    out = {}
    for part in line[len("[S10] audio "):].split(" "):
        key, _, value = part.partition("=")
        try:
            out[key] = float(value)
        except ValueError:
            out[key] = value
    return out


def tap(driver, sec):
    js(driver, "window.__tap.reset()")
    time.sleep(sec)
    return js(driver, "return window.__tap.stats()")


def fmt(stats):
    return f"peak {stats['peak']:.3f}, mean {stats['mean']:.4f}"


def hidden(driver, sec):
    """Another tab takes the front for `sec` seconds, then this one is shown again. Returns the seconds it was away."""
    page = driver.current_window_handle
    wall = time.time()
    driver.switch_to.new_window("tab")
    time.sleep(sec)
    driver.close()  # the other tab
    driver.switch_to.window(page)
    return time.time() - wall


def run(driver, url):
    driver.get(url)
    expect(wait_log(driver, "[S2] ready"), "Firefox: the game booted and printed [S2] ready")
    version = driver.capabilities.get("browserVersion")
    print(f"     Firefox {version}")

    # 1. The browser's lock: nothing sounds before the first key.
    quiet = tap(driver, 1.5)
    state = js(driver, "return window.__tap.state()")
    expect(state != "running" and quiet["peak"] < 0.002, f"before a key the audio context is not running ({state}) and nothing sounds ({fmt(quiet)})")
    expect(audio_state(driver).get("unlocked") == 0, "and the game's audio is locked")

    # 2. The first key (a letter nothing uses) unlocks it and the title theme is heard.
    js(driver, "window.__tap.reset()")
    press(driver, "q", 0.0)
    # Firefox opens its sound stream on the first resume, which can take a second or two on a slow machine; the context's clock
    # stands still until then, so the tune's opening beep is still played, late.
    started = time.time()
    while time.time() - started < 10 and js(driver, "return window.__tap.state()") != "running":
        time.sleep(0.1)
    delay = time.time() - started
    time.sleep(0.8)
    beep = js(driver, "return window.__tap.stats()")
    state = js(driver, "return window.__tap.state()")
    expect(state == "running", f"a key makes the audio context run, after {delay:.1f} s ({state}; resume calls: {js(driver, 'return JSON.stringify(window.__tap.resumes())')})")
    expect(beep["peak"] > 0.06, f"the title theme starts and its opening beep is heard ({fmt(beep)})")
    s = audio_state(driver)
    expect(s.get("unlocked") == 1 and s.get("music") == "title", f"the game says the title theme plays ({s})")
    theme = tap(driver, 4.0)  # the tune opens quietly: about the first 2.5 s after the beep are its soft intro
    expect(theme["peak"] > 0.03 and theme["mean"] > 0.01, f"and the browser mixes it ({fmt(theme)})")

    # 3. Nytt spel (Space is the game's A): the hub tune.
    press(driver, " ")
    expect(wait_log(driver, "[S11] game new", 30), "Space picks Nytt spel and a game starts")
    time.sleep(3.0)
    s = audio_state(driver)
    hub = tap(driver, 1.5)
    expect(s.get("music") == "hub" and hub["peak"] > 0.03, f"the hub tune plays and is mixed ({s.get('music')}, {fmt(hub)})")

    # 4. A hidden tab: another tab takes the front, this one is hidden for HOLD_SEC seconds.
    before = audio_state(driver)
    frames_before = js(driver, "return window.__frames")
    js(driver, "window.__tap.reset()")
    held = hidden(driver, HOLD_SEC)
    # The probe's timer ran in the hidden tab too (Firefox lets a background tab's timers fire about once a second): what the
    # browser mixed while the tab was hidden. The game's loop is stopped then; the music is not.
    hidden_mix = js(driver, "return window.__tap.stats()")
    time.sleep(1.0)
    visible = js(driver, "return document.visibilityState")
    after = audio_state(driver)
    frames_during = js(driver, "return window.__frames") - frames_before
    expect(visible == "visible", f"the tab is visible again ({visible})")
    print(f"     hidden for {held:.1f} s: {frames_during} animation frames since (a frame at about 60 a second would be {int(held * 60)}), "
          f"hub position {before['pos']:.2f} s before, {after['pos']:.2f} s after")
    expect(after.get("music") == "hub" and after.get("voices") == 1, f"the same tune is playing ({after})")
    moved = (after["pos"] - before["pos"]) % 34.91
    expect(abs(moved - held - 1.0) < 1.5, f"the music went on while the tab was hidden: its position moved {moved:.1f} s in {held + 1.0:.1f} s of wall time")
    expect(hidden_mix["peak"] > 0.03 and hidden_mix["mean"] > 0.03,
           f"and the browser went on mixing it while the tab was hidden ({fmt(hidden_mix)} in {hidden_mix['n']} samples of the probe's timer)")
    state = js(driver, "return window.__tap.state()")
    again = tap(driver, 1.5)
    expect(state == "running" and again["peak"] > 0.03, f"the audio context runs and the page sounds again ({state}, {fmt(again)})")

    # 5. The game answers after it: a door crossfades to the next tune, a sound is heard.
    js(driver, "window.__tap.reset(); window.sweclockersTest.teleport('M1', 10, 9, 0, -1)")
    time.sleep(2.5)
    s = audio_state(driver)
    fade = js(driver, "return window.__tap.stats()")
    expect(s.get("music") == "marknad" and s.get("voices") == 1, f"a door to Marknad crossfades to its tune ({s.get('music')}, voices {s.get('voices')})")
    expect(fade["peak"] > 0.03, f"and it is heard ({fmt(fade)})")
    js(driver, "window.__tap.reset(); window.sweclockersTest.sfx('mod_escape')")
    time.sleep(1.0)
    chime = js(driver, "return window.__tap.stats()")
    expect(chime["peak"] > 0.02, f"a sound is heard on top of the music ({fmt(chime)})")

    # 6. The victory jingle plays to the end of its music over the map and the area's tune comes in at its `handoff` (13.5 s): the
    # game's own loop does that (Audio._process), and a hidden tab has none. First the tab is hidden for the first part of the
    # jingle only (back before the handoff), then through the whole handoff.
    for away, label in ((5.0, "hidden for the first part of the jingle"), (HANDOFF_SEC + 4.0, "hidden through the handoff")):
        jingle(driver, away, label)

    errors = js(driver, "return window.__errors")
    expect(not errors, f"no page errors ({errors[:3]})")


def jingle(driver, away, label):
    """A fight in the hub, its result screen skipped with A at once, and the tab hidden for `away` seconds from the moment the jingle starts."""
    hook(driver, "teleport", "S1", 3, 9, 0, -1)
    time.sleep(2.0)
    victories = count_log(driver, "[S10] music victory")
    hubs = count_log(driver, "[S10] music hub")
    done = count_log(driver, "[S4] done")
    hook(driver, "battle", "troll_bait", 1, False)
    expect(wait_log(driver, "[S4] mode battle", 15), f"{label}: a battle starts")
    expect(mash(driver, "[S4] done", 120, done + 1), f"{label}: the fight is played to its end")
    expect(wait_log(driver, "[S10] music victory", 5, victories + 1), f"{label}: the jingle starts")
    start_ms = log_times(driver, "[S10] music victory")[-1]
    js(driver, "window.__tap.reset()")
    held = hidden(driver, away)
    during = js(driver, "return window.__tap.stats()")
    back_ms = js(driver, "return performance.now()")
    # The hub tune is asked for when the game's loop next runs after the handoff; a visible tab does it within a frame of it.
    came = wait_log(driver, "[S10] music hub", 8, hubs + 1)
    hub_ms = log_times(driver, "[S10] music hub")[-1] if came else None
    time.sleep(2.0)
    s = audio_state(driver)
    now = tap(driver, 1.5)
    if hub_ms is not None:
        print(f"     {label}: away {held:.1f} s, the jingle ran {(hub_ms - start_ms) / 1000:.1f} s before the hub tune, "
              f"{(hub_ms - back_ms) / 1000:+.1f} s from the tab's return; while away {fmt(during)}")
    expect(came, f"{label}: the hub tune comes in")
    expect(s.get("music") == "hub" and s.get("voices") == 1, f"{label}: back in the hub with one voice ({s.get('music')}, voices {s.get('voices')})")
    expect(now["peak"] > 0.03, f"{label}: and it is heard ({fmt(now)})")
    expect(count_log(driver, "[S10] music victory") == victories + 1, f"{label}: the jingle played once")
    if hub_ms is not None and back_ms - start_ms < HANDOFF_SEC * 1000:
        expect(abs((hub_ms - start_ms) / 1000 - HANDOFF_SEC) < 1.5, f"{label}: the tab was back before the handoff, so the hub tune comes at {HANDOFF_SEC} s")
    elif hub_ms is not None:
        expect(hub_ms - back_ms < 1500, f"{label}: the handoff passed while the tab was hidden, so the hub tune comes within 1.5 s of its return")


if __name__ == "__main__":
    main()
