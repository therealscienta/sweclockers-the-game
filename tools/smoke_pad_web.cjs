// Web smoke test for the controller and the browser's audio lock: serves build/web, loads it in Chromium with `?test_hooks`
// and a fake gamepad (the page's navigator.getGamepads and a gamepadconnected event, which is all Godot's web input reads), and
// listens to the page's Web Audio graph with a tap like smoke_s10_web.cjs's (tools/smoke_probe.js), so "sound plays" is read off what the browser mixes.
// A fake pad cannot give the page a user activation, which is how a real pad press is counted too: Chromium's autoplay lock
// stays shut for it. It checks that: a pad press leaves the title but does not unlock the audio, the title says how to get the
// sound, the next key press unlocks it and the title theme starts, a game started with the pad runs silent and then gets its sound
// at the first key, a page that has been unlocked by a key takes a pad press as it did before, and Shift, which Chromium does not
// count as a gesture, leaves the title without unlocking. What a pad does in the game (names, the Kontroller list, Start, the
// bag, the flee hold, the jump) is tools/check_pad.gd's, with real pad events. A hidden tab is tools/smoke_audio_firefox.py's:
// Chromium cannot hide a tab without a window manager, and headless Chromium never does.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_pad_web.cjs   (needs the playwright package)
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..", "build", "web");
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream" };

const server = http.createServer((req, res) => {
	const file = path.join(root, decodeURIComponent(req.url.split("?")[0]).replace(/^\/$/, "/index.html"));
	if (!file.startsWith(root) || !fs.existsSync(file)) { res.writeHead(404).end(); return; }
	res.writeHead(200, { "Content-Type": types[path.extname(file)] || "application/octet-stream" });
	fs.createReadStream(file).pipe(res);
});

const failures = [];
const expect = (ok, what) => { console.log(`${ok ? "ok  " : "FAIL"} ${what}`); if (!ok) failures.push(what); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const count = (logs, text) => logs.filter((l) => l.includes(text)).length;
const SHOTS = process.env.SHOTS || "";

async function waitFor(logs, text, ms = 60000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (count(logs, text) >= times) return true;
		await sleep(100);
	}
	return false;
}

const BUTTON = { A: 0, B: 1, SELECT: 8, START: 9, UP: 12, DOWN: 13, LEFT: 14, RIGHT: 15 };  // the browser's standard mapping

async function open(browser, name, query = "?test_hooks") {
	const context = await browser.newContext({ viewport: { width: 1280, height: 720 } });
	const page = await context.newPage();
	const logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	await context.addInitScript({ path: path.join(__dirname, "smoke_probe.js") });
	await page.goto(`http://127.0.0.1:${server.address().port}/${query}`);
	// Playwright's own page.evaluate runs with a user gesture, which would give the page the activation that a pad press never
	// does. Everything that touches the page after the load goes through the protocol with `userGesture: false`; only the keyboard
	// (real input events, as a user's) is meant to activate it.
	const cdp = await context.newCDPSession(page);
	const ev = async (expression) => (await cdp.send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true, userGesture: false })).result.value;
	const api = {
		context, page, logs, errors, name, ev,
		hook: (n, ...args) => ev(`window.sweclockersTest.${n}(...${JSON.stringify(args)})`),
		tap: async (ms) => { await ev("window.__tap.reset()"); await sleep(ms); return ev("window.__tap.stats()"); },
		ctx: () => ev("window.__tap.state()"),
		// A press of a pad button, held long enough for a slow frame to see it.
		press: async (button, ms = 250) => {
			await ev(`window.__pad.set(${BUTTON[button]}, true)`);
			await sleep(ms);
			await ev(`window.__pad.set(${BUTTON[button]}, false)`);
			await sleep(150);
		},
		// The game's own view: one log line per call.
		pad: async () => {
			const before = count(logs, "[PAD] state");
			await ev("window.sweclockersTest.padState()");
			await waitFor(logs, "[PAD] state", 3000, before + 1);
			const out = {};
			for (const part of logs.filter((l) => l.startsWith("[PAD] state")).pop().slice("[PAD] state ".length).split(" ")) { const [k, v] = part.split("="); out[k] = isNaN(Number(v)) ? v : Number(v); }
			return out;
		},
		audio: async () => {
			const before = count(logs, "[S10] audio");
			await ev("window.sweclockersTest.audioState()");
			await waitFor(logs, "[S10] audio", 3000, before + 1);
			const out = {};
			for (const part of logs.filter((l) => l.startsWith("[S10] audio")).pop().slice("[S10] audio ".length).split(" ")) { const [k, v] = part.split("="); out[k] = isNaN(Number(v)) ? v : Number(v); }
			return out;
		},
		// A screenshot through the protocol: page.screenshot would give the page an activation too.
		shot: async (label) => {
			if (!SHOTS) return;
			const shot = await cdp.send("Page.captureScreenshot", { format: "png" });
			fs.writeFileSync(path.join(SHOTS, `${name}-${label}.png`), Buffer.from(shot.data, "base64"));
		},
	};
	expect(await waitFor(logs, "[S2] ready"), `${name}: the game booted and printed [S2] ready`);
	return api;
}

const fmt = (s) => `peak ${s.peak.toFixed(3)}, mean ${s.mean.toFixed(4)}`;

(async () => {
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });

	// 1. A pad first: the title leaves its prompt, the audio stays locked, the hint is up, and the next key unlocks it.
	{
		const t = await open(browser, "pad-first");
		expect((await t.ctx()) !== "running", `the page's audio context is not running before any press (${await t.ctx()})`);
		await t.ev("window.__pad.connect()");
		await sleep(500);
		let s = await t.pad();
		expect(s.pads === 1 && s.family === "xbox", `the game sees the pad, an Xbox one (${JSON.stringify(s)})`);
		expect(s.title === 0, "the title still shows its prompt");
		await t.shot("1-prompt");
		await t.press("A");
		await sleep(400);
		s = await t.pad();
		expect(s.title === 1, `a pad press leaves the prompt for the menu (${JSON.stringify(s)})`);
		expect(s.lock_hint === 1 && s.unlocked === 0 && s.audio === 0, `but it does not unlock the audio, and the game remembers it was a pad (${JSON.stringify(s)})`);
		expect((await t.ctx()) !== "running", `the browser's audio context is still not running (${await t.ctx()})`);
		const quiet = await t.tap(1200);
		expect(quiet.peak < 0.002, `and nothing sounds (${fmt(quiet)})`);
		await t.shot("2-menu-with-hint");
		await t.press("DOWN");
		await t.press("UP");
		s = await t.pad();
		expect(s.title === 1 && s.unlocked === 0, `the pad moves in the menu and still does not unlock it (${JSON.stringify(s)})`);
		await t.ev("window.__tap.reset()");
		await t.page.keyboard.press("KeyQ");
		await sleep(900);
		const beep = await t.ev("window.__tap.stats()");
		s = await t.pad();
		expect(s.unlocked === 1 && s.audio === 1 && s.lock_hint === 0, `a key press unlocks it and clears the pad-only flag (${JSON.stringify(s)})`);
		expect(beep.peak > 0.06, `the title theme starts and its opening beep is heard (${fmt(beep)}, context ${await t.ctx()})`);
		expect((await t.ctx()) === "running", `the browser's audio context runs (${await t.ctx()})`);
		await t.shot("3-after-key");
		expect(t.errors.length === 0, `no page errors (${t.errors.slice(0, 3).join(" | ")})`);
		await t.context.close();
	}

	// 2. A key first: as before, the pad is nothing special.
	{
		const t = await open(browser, "key-first");
		await t.page.keyboard.press("KeyQ");
		await sleep(900);
		const s = await t.pad();
		expect(s.unlocked === 1 && s.audio === 1 && s.lock_hint === 0 && s.title === 1, `a key press unlocks the audio and opens the menu (${JSON.stringify(s)})`);
		await t.ev("window.__pad.connect()");
		await t.press("A");
		expect((await t.pad()).lock_hint === 0, "a pad press afterwards changes nothing");
		await t.context.close();
	}

	// 2b. Shift is not a key that Chromium counts as a gesture (nor Ctrl, Alt or Esc): it leaves the prompt and the audio stays locked too.
	{
		const t = await open(browser, "shift-first");
		await t.page.keyboard.press("Shift");
		await sleep(900);
		let s = await t.pad();
		expect(s.title === 1 && s.unlocked === 0 && s.lock_hint === 1, `Shift leaves the prompt, does not unlock the audio and starts the hint (${JSON.stringify(s)})`);
		expect((await t.ctx()) !== "running", `and the browser's audio context is not running (${await t.ctx()})`);
		// Space is the game's A: on the menu it picks Nytt spel, and the menu takes the press as its own. The audio unlocks all the same.
		await t.page.keyboard.press("Space");
		expect(await waitFor(t.logs, "[S11] game new", 30000), "Space picks Nytt spel");
		await sleep(1500);
		s = await t.pad();
		expect(s.unlocked === 1 && s.lock_hint === 0 && (await t.ctx()) === "running", `and unlocks the audio, though the menu handled it: context ${await t.ctx()} (${JSON.stringify(s)})`);
		await sleep(1500);
		s = await t.audio();
		expect(s.music === "hub", `and the hub tune plays (${JSON.stringify(s)})`);
		await t.context.close();
	}

	// 3. A whole game started with the pad runs silent, and the first key gives it its sound.
	{
		const t = await open(browser, "pad-game");
		await t.ev("window.__pad.connect()");
		await sleep(400);
		await t.press("A");
		await t.press("A");  // Nytt spel
		expect(await waitFor(t.logs, "[S11] game new", 30000), "Nytt spel starts a game with the pad");
		await sleep(2500);
		let s = await t.pad();
		expect(s.unlocked === 0 && s.lock_hint === 1 && s.title === -1, `the game runs and the audio is still locked (${JSON.stringify(s)})`);
		const silent = await t.tap(1500);
		expect(silent.peak < 0.002, `the game is silent (${fmt(silent)})`);
		expect(!t.logs.some((l) => l.startsWith("[S10] sfx new_game")), "and Nytt spel's sound was dropped, not queued");
		await t.shot("4-game-silent");
		await t.ev("window.__tap.reset()");
		await t.page.keyboard.press("Space");
		await sleep(1500);
		const heard = await t.ev("window.__tap.stats()");
		s = await t.audio();
		expect(s.unlocked === 1 && s.music === "hub", `a key in the game unlocks it and the area's tune starts (${JSON.stringify(s)})`);
		expect(heard.peak > 0.03, `and it is heard (${fmt(heard)})`);
		await t.context.close();
	}

	await browser.close();
	server.close();
	if (failures.length) { console.log(`\nPAD WEB SMOKE FAIL: ${failures.length}`); process.exit(1); }
	console.log("\nPAD WEB SMOKE PASS");
})();
