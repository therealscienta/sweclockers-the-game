#!/usr/bin/env python3
"""Web smoke test of the game's audio in Firefox, with a real tab that gets hidden. Not part of tools/check_all.sh or release.sh:
Playwright's Firefox is a patched build that its download host serves, and Firefox itself is driven here with geckodriver.

It serves build/web with tools/smoke_probe.js put in front of the page's own scripts (the probe reads the Web Audio graph off what
the browser mixes, as tools/smoke_pad_web.cjs does), plays the game with real key presses and checks that: nothing sounds and the
page's audio context is suspended before the first key; a key starts the title theme and Nytt spel the hub tune, both heard;
the music keeps going in a tab that is hidden for a few seconds (the game's loop stands still, no animation frames, the browser
goes on mixing) and the page sounds and answers when the tab is shown again, a door crossfades to the next tune and a sound is
heard; no page errors. Prints one line per check and PAD FIREFOX SMOKE PASS (exit 0), or FAIL (exit 1).

Needs: Firefox, geckodriver, selenium, a display and a sound device. Without root they come from conda-forge (the packages
firefox, geckodriver and, for the sound device, pulseaudio-daemon in a micromamba environment) and `pip install selenium`.
Headless Firefox has no WebGL2, which Godot needs, so Firefox runs with a window: under `xvfb-run -a -s "-screen 0 1280x800x24"`
on a machine without a display. Without a sound device (a container) Firefox's audio context never starts: run a PulseAudio
daemon with a null sink (`pulseaudio -n --load="module-native-protocol-unix auth-anonymous=1 socket=/tmp/pulse-rt/native"
--load="module-null-sink sink_name=null"`, as a user that is not root) and give Firefox PULSE_SERVER=unix:/tmp/pulse-rt/native.
Run, after GODOT=/path/to/godot tools/build.sh web:
    FIREFOX=/path/to/firefox GECKODRIVER=/path/to/geckodriver python3 tools/smoke_audio_firefox.py
HOLD_SEC is how long the tab stays hidden (default 6).
"""
import http.server
import os
import sys
import threading
import time
from pathlib import Path

from selenium import webdriver
from selenium.webdriver.common.action_chains import ActionChains
from selenium.webdriver.firefox.options import Options
from selenium.webdriver.firefox.service import Service

ROOT = Path(__file__).resolve().parent.parent / "build" / "web"
PROBE = (Path(__file__).resolve().parent / "smoke_probe.js").read_text()
TYPES = {".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream"}
HOLD_SEC = float(os.environ.get("HOLD_SEC", "6"))
failures = []


def expect(ok, what):
    print(f"{'ok  ' if ok else 'FAIL'} {what}")
    if not ok:
        failures.append(what)


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        name = self.path.split("?")[0].lstrip("/") or "index.html"
        file = (ROOT / name).resolve()
        if ROOT not in file.parents and file != ROOT or not file.is_file():
            self.send_response(404)
            self.end_headers()
            return
        body = file.read_bytes()
        if file.name == "index.html":  # the probe goes first, before the page's own scripts
            body = body.replace(b"<head>", b"<head><script>" + PROBE.encode() + b"</script>", 1)
        self.send_response(200)
        self.send_header("Content-Type", TYPES.get(file.suffix, "application/octet-stream"))
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *args):
        pass


def main():
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    options = Options()
    options.binary_location = os.environ["FIREFOX"]
    # What a user's Firefox does by default is what is tested: no autoplay preference is touched. It runs with a window (under
    # xvfb-run without a display): headless Firefox has no WebGL2, which Godot needs. Software GL, as there is no GPU.
    options.set_preference("webgl.force-enabled", True)
    driver = webdriver.Firefox(options=options, service=Service(executable_path=os.environ["GECKODRIVER"]))
    driver.set_window_size(1280, 720)
    try:
        run(driver, f"http://127.0.0.1:{server.server_address[1]}/?test_hooks")
    finally:
        driver.quit()
        server.shutdown()
    if failures:
        print(f"\nPAD FIREFOX SMOKE FAIL: {len(failures)}")
        sys.exit(1)
    print("\nPAD FIREFOX SMOKE PASS")


def js(driver, code):
    return driver.execute_script(code)


def logs(driver):
    return js(driver, "return window.__logs")


def wait_log(driver, text, sec=60.0, times=1):
    end = time.time() + sec
    while time.time() < end:
        if sum(text in line for line in logs(driver)) >= times:
            return True
        time.sleep(0.2)
    return False


def audio_state(driver):
    """The game's own view of the audio: one log line per call, parsed."""
    before = sum("[S10] audio" in line for line in logs(driver))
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


def press(driver, key, wait=0.3):
    ActionChains(driver).send_keys(key).perform()
    time.sleep(wait)


def fmt(stats):
    return f"peak {stats['peak']:.3f}, mean {stats['mean']:.4f}"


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
    page = driver.current_window_handle
    before = audio_state(driver)
    frames_before = js(driver, "return window.__frames")
    js(driver, "window.__tap.reset()")
    wall = time.time()
    driver.switch_to.new_window("tab")
    time.sleep(HOLD_SEC)
    driver.switch_to.window(page)
    held = time.time() - wall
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
    errors = js(driver, "return window.__errors")
    expect(not errors, f"no page errors ({errors[:3]})")


if __name__ == "__main__":
    main()
