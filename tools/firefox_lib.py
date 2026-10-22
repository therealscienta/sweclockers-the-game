"""What the Firefox play tests share (tools/smoke_audio_firefox.py, tools/smoke_juice_firefox.py, tools/smoke_help_firefox.py,
tools/perf_firefox.py): a static server for build/web that puts tools/smoke_probe.js and the test's own probe scripts in front of the
page's own, a Firefox driven with geckodriver, and the helpers that press keys, call the page's `sweclockersTest` hooks and wait for
the game's log lines.

Needs: Firefox, geckodriver, selenium, a display and, for anything that listens, a sound device. Without root they come from
conda-forge (the packages firefox, geckodriver and, for the sound device, pulseaudio-daemon in a micromamba environment) and
`pip install selenium`. Headless Firefox has no WebGL2, which Godot needs, so Firefox runs with a window: under
`xvfb-run -a -s "-screen 0 1280x800x24"` on a machine without a display. Without a sound device (a container) Firefox's audio
context never starts: run a PulseAudio daemon with a null sink (`pulseaudio -n --load="module-native-protocol-unix
auth-anonymous=1 socket=/tmp/pulse-rt/native" --load="module-null-sink sink_name=null"`, as a user that is not root, with
XDG_RUNTIME_DIR owned by it) and give Firefox PULSE_SERVER=unix:/tmp/pulse-rt/native.
    FIREFOX=/path/to/firefox GECKODRIVER=/path/to/geckodriver xvfb-run -a -s "-screen 0 1280x800x24" python3 tools/<script>.py
"""
import http.server
import json
import os
import sys
import threading
import time
from pathlib import Path

from selenium import webdriver
from selenium.webdriver.common.action_chains import ActionChains
from selenium.webdriver.common.keys import Keys
from selenium.webdriver.firefox.options import Options
from selenium.webdriver.firefox.service import Service

TOOLS = Path(__file__).resolve().parent
ROOT = Path(os.environ.get("BUILD_WEB", TOOLS.parent / "build" / "web")).resolve()
FRAMES = (TOOLS / "frames_probe.js").read_text()
PROBE = (TOOLS / "smoke_probe.js").read_text()
TYPES = {".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream"}
failures = []


def front_of(target, room="MAP"):
    """The tile below the door of `room` that leads to `target` (data/doors.csv): where the player stands in front of a house's front door."""
    import csv
    with (TOOLS.parent / "data" / "doors.csv").open(newline="") as f:
        for row in csv.DictReader(f):
            if row["room"] == room and row["to"] == target:
                return int(row["col"]), int(row["row"]) + 1
    raise KeyError(f"no door from {room} to {target}")


# Godot's input actions as keys: btn_a is Z or Space, btn_b X, btn_pause Escape or P, the D-pad the arrows or WASD.
A, B = "z", "x"
UP, DOWN, LEFT, RIGHT = Keys.ARROW_UP, Keys.ARROW_DOWN, Keys.ARROW_LEFT, Keys.ARROW_RIGHT
ESCAPE = Keys.ESCAPE


def expect(ok, what):
    print(f"{'ok  ' if ok else 'FAIL'} {what}", flush=True)
    if not ok:
        failures.append(what)


def finish(name):
    """Prints the verdict line and exits with it."""
    if failures:
        print(f"\n{name} FAIL: {len(failures)}")
        sys.exit(1)
    print(f"\n{name} PASS")


def make_handler(extra_scripts):
    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self):
            name = self.path.split("?")[0].lstrip("/") or "index.html"
            file = (ROOT / name).resolve()
            if ROOT not in file.parents and file != ROOT or not file.is_file():
                self.send_response(404)
                self.end_headers()
                return
            body = file.read_bytes()
            if file.name == "index.html":  # the probes go first, before the page's own scripts
                scripts = "".join(f"<script>{s}</script>" for s in [FRAMES, PROBE, *extra_scripts])
                body = body.replace(b"<head>", b"<head>" + scripts.encode(), 1)
            self.send_response(200)
            self.send_header("Content-Type", TYPES.get(file.suffix, "application/octet-stream"))
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def log_message(self, *args):
            pass

    return Handler


def start(extra_scripts=(), width=1280, height=720):
    """Serves the build and opens Firefox with a page area of width x height (the window is made that much bigger than that).
    Returns (driver, server, base url); `driver.quit()` and `server.shutdown()` end them."""
    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), make_handler(list(extra_scripts)))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    options = Options()
    options.binary_location = os.environ["FIREFOX"]
    # What a user's Firefox does by default is what is tested: no autoplay preference is touched. Software GL, as there is no GPU.
    options.set_preference("webgl.force-enabled", True)
    driver = webdriver.Firefox(options=options, service=Service(executable_path=os.environ["GECKODRIVER"]))
    driver.set_window_size(width, height)
    chrome_w, chrome_h = driver.execute_script("return [window.outerWidth - window.innerWidth, window.outerHeight - window.innerHeight]")
    driver.set_window_size(width + chrome_w, height + chrome_h)
    return driver, server, f"http://127.0.0.1:{server.server_address[1]}/"


def js(driver, code):
    return driver.execute_script(code)


def logs(driver):
    return js(driver, "return window.__logs")


def count_log(driver, text):
    return sum(text in line for line in logs(driver))


def log_times(driver, text):
    """performance.now() (ms) of every line that has `text` in it."""
    return js(driver, f"return window.__logs.map((l, i) => l.includes({json.dumps(text)}) ? window.__logTimes[i] : null).filter((t) => t !== null)")


def wait_log(driver, text, sec=60.0, times=1):
    end = time.time() + sec
    while time.time() < end:
        if count_log(driver, text) >= times:
            return True
        time.sleep(0.2)
    return False


def press(driver, key, wait=0.3):
    ActionChains(driver).send_keys(key).perform()
    time.sleep(wait)


def hold(driver, key, sec):
    ActionChains(driver).key_down(key).perform()
    time.sleep(sec)
    ActionChains(driver).key_up(key).perform()


def hook(driver, name, *args):
    """A call of the page's `sweclockersTest` (scripts/main.gd, `?test_hooks`)."""
    arguments = ", ".join("null" if a is None else repr(a) if not isinstance(a, bool) else str(a).lower() for a in args)
    return js(driver, f"return window.sweclockersTest.{name}({arguments})")


def mash(driver, text, sec=120.0, times=1, key=A, every=0.35):
    """Presses `key` (A) until the game has printed `text` `times` times: dialogue boxes and battle menus both take A."""
    end = time.time() + sec
    while time.time() < end:
        if count_log(driver, text) >= times:
            return True
        ActionChains(driver).send_keys(key).perform()
        time.sleep(every)
    return False


def start_game(driver, url, extra=""):
    """A new game without the title (`?new_game`), the audio lock lifted with a key nothing uses."""
    driver.get(f"{url}?test_hooks&new_game{extra}")
    ok = wait_log(driver, "[S2] ready", 90)
    press(driver, "q", 0.6)
    return ok


def shot(driver, path):
    """The game's canvas as a PNG, in the pixels the player sees."""
    Path(path).parent.mkdir(parents=True, exist_ok=True)
    driver.find_element("css selector", "canvas").screenshot(str(path))


def ring_start(driver, n):
    """Starts the page's frame ring (tools/frames_probe.js): the last n pictures of the game's 320x180 viewport."""
    js(driver, f"window.__grab.start({n})")


def ring_end(driver):
    """Stops the ring and returns its frames as [(performance.now() ms, PIL image)]."""
    import base64
    import io

    from PIL import Image

    js(driver, "window.__grab.stop()")
    return [(t, Image.open(io.BytesIO(base64.b64decode(url.split(",", 1)[1]))).convert("RGB")) for t, url in js(driver, "return window.__grab.all()")]
