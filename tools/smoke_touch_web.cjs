// Web smoke test for play on a phone: the page around the game (tools/site/game.html) with its touch pad, the game in its frame
// (build/web, served at /spela/ as the site serves it), in Chromium with a phone's screen and finger (Playwright's device
// emulation: a 3x pixel ratio, touch events, a coarse pointer). It checks
//   - the layout: the pad shows beside the picture in landscape and under it in portrait, the picture is the largest whole
//     multiple of 320x180 device pixels that the room allows, and the desktop page is as it was (no pad, the key legend);
//   - the pad: a finger on the cross and on A, B, Karta and Paus plays the game as the keys do (the title, a new game, the walk
//     in four directions with a slide of the finger and two fingers at once, the pause and the map), and nothing stays pressed
//     when the finger is lifted;
//   - what a page can only tell the game: a tap on the pad counts as the touch that unlocks the browser's audio (the page's
//     activation reaches the frame), the game knows it is on a phone, and the text and the settings say so.
// A real phone is not here: Safari on an iPhone, the silent switch, memory and frame pacing are for a person with the phone.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_touch_web.cjs   (needs the playwright package)
// SHOTS=<folder> saves a screenshot of each step.
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..", "build", "web");
const site = path.join(__dirname, "site");
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream" };

// The page around the game, filled in as tools/site/sync.py fills it in.
const gamePage = () => fs.readFileSync(path.join(site, "game.html"), "utf8")
	.replace("__ROBOTS__", "noindex")
	.replace("__TITLE_LOGO__", "data:image/png;base64," + fs.readFileSync(path.join(site, "title_logo.png")).toString("base64"))
	.replace("__DOWNLOAD_URL__", "#");

const server = http.createServer((req, res) => {
	const url = decodeURIComponent(req.url.split("?")[0]);
	if (url === "/") { res.writeHead(200, { "Content-Type": "text/html" }).end(gamePage()); return; }
	if (!url.startsWith("/spela/")) { res.writeHead(404).end(); return; }
	const file = path.join(root, url.slice("/spela".length).replace(/\/$/, "/index.html"));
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

const PHONE = { deviceScaleFactor: 3, isMobile: true, hasTouch: true };
const LANDSCAPE = { ...PHONE, viewport: { width: 844, height: 390 } };
const PORTRAIT = { ...PHONE, viewport: { width: 390, height: 844 } };
const DESKTOP = { viewport: { width: 1280, height: 720 } };

async function open(browser, name, options, query = "?test_hooks") {
	const context = await browser.newContext(options);
	const page = await context.newPage();
	const logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	await context.addInitScript({ path: path.join(__dirname, "smoke_probe.js") });
	await page.goto(`http://127.0.0.1:${server.address().port}/${query}`);
	// Playwright's own page.evaluate runs with a user gesture, which would give the page the activation that the test is
	// there to find out about. Everything that touches the page goes through the protocol with `userGesture: false`; only the
	// touches (real input events, as a finger's) are meant to activate it.
	const cdp = await context.newCDPSession(page);
	const ev = async (expression) => (await cdp.send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true, userGesture: false })).result.value;
	const inGame = (expression) => ev(`(function () { var w = document.getElementById("game").contentWindow; return (${expression}); })()`);
	const parse = (line, prefix) => {
		const out = {};
		for (const part of line.slice(prefix.length).split(" ")) { const [k, v] = part.split("="); out[k] = isNaN(Number(v)) ? v : Number(v); }
		return out;
	};
	const api = {
		context, page, logs, errors, name, ev, inGame, cdp,
		rect: async (selector) => JSON.parse(await ev(`JSON.stringify(document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect())`)),
		centre: async (selector) => { const r = await api.rect(selector); return { x: r.x + r.width / 2, y: r.y + r.height / 2 }; },
		// The game's own view, one log line per call.
		pad: async () => {
			const before = count(logs, "[PAD] state");
			await inGame("w.sweclockersTest.padState()");
			await waitFor(logs, "[PAD] state", 3000, before + 1);
			return parse(logs.filter((l) => l.startsWith("[PAD] state")).pop(), "[PAD] state ");
		},
		state: async () => {
			const before = count(logs, "[S6] state");
			await inGame("w.sweclockersTest.state()");
			await waitFor(logs, "[S6] state", 3000, before + 1);
			const line = logs.filter((l) => l.startsWith("[S6] state")).pop();
			const s = parse(line.replace(/tile=\((-?\d+), (-?\d+)\)/, "tile=$1,$2"), "[S6] state ");
			[s.x, s.y] = String(s.tile).split(",").map(Number);
			return s;
		},
		// Fingers: points are {id, x, y}; `hold` keeps them down for `ms`, `move` slides them, `lift` ends them.
		down: (points) => cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: points }),
		move: (points) => cdp.send("Input.dispatchTouchEvent", { type: "touchMove", touchPoints: points }),
		lift: () => cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] }),
		press: async (selector, ms = 140) => {
			const c = await api.centre(selector);
			await api.down([{ id: 1, x: c.x, y: c.y }]);
			await sleep(ms);
			await api.lift();
			await sleep(200);
		},
		audio: async () => ({ ...(JSON.parse(await inGame("JSON.stringify(w.__tap.stats())"))), state: await inGame("w.__tap.state()") }),
		shot: async (label) => {
			if (!SHOTS) return;
			const shot = await cdp.send("Page.captureScreenshot", { format: "png" });
			fs.mkdirSync(SHOTS, { recursive: true });
			fs.writeFileSync(path.join(SHOTS, `${name}-${label}.png`), Buffer.from(shot.data, "base64"));
		},
		close: () => context.close(),
	};
	expect(await waitFor(logs, "[S2] ready"), `${name}: the game booted and printed [S2] ready`);
	return api;
}

// What the page around the game made of the screen: the frame in CSS pixels and the canvas the game made in it, in device pixels.
async function layout(t) {
	return JSON.parse(await t.ev(`JSON.stringify((function () {
		var r = function (s) { var b = document.querySelector(s).getBoundingClientRect(); return { x: b.x, y: b.y, w: b.width, h: b.height, r: b.right, b: b.bottom }; };
		var cv = document.getElementById("game").contentDocument.getElementById("canvas");
		return { dpr: devicePixelRatio, cls: document.documentElement.className, stage: r(".stage"), dpad: r("#dpad"), a: r(".round.a"), b: r(".round.b"),
			map: r(".padL .pill"), pause: r(".padR .pill"), full: r("#fullPage"), ab: r(".ab"), pillsR: r(".padR .pills"), rail: RAIL, under: getComputedStyle(document.querySelector(".under")).display,
			header: getComputedStyle(document.querySelector("header")).display, turn: getComputedStyle(document.querySelector(".turn")).display,
			canvas: cv ? { w: cv.width, h: cv.height } : null, scrollY: scrollY, scrollH: document.documentElement.scrollHeight, innerH: innerHeight };
	})())`));
}

(async () => {
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist", "--autoplay-policy=document-user-activation-required"] });

	// 1. Landscape, the way a phone is held to play.
	{
		const t = await open(browser, "landscape", LANDSCAPE);
		await sleep(1500);
		const l = await layout(t);
		expect(l.cls.includes("touch") && l.cls.includes("land"), `the page takes the touch layout, landscape (${l.cls})`);
		expect(l.under === "none" && l.header === "none", "the key legend and the bar are gone, the picture gets the room");
		expect(l.dpad.w > 100 && l.a.w > 50 && l.b.w > 50 && l.map.w > 60 && l.pause.w > 60, "the cross, A, B, Karta and Paus are on screen and thumb-sized");
		expect(l.dpad.r <= l.stage.x && l.stage.r <= l.a.x && l.stage.r <= l.b.x, "the cross is left of the picture, A and B right of it: nothing covers the game");
		const k = Math.floor(l.canvas.w / 320);
		const best = Math.floor(Math.min((844 - 2 * l.rail) * l.dpr / 320, 390 * l.dpr / 180));
		expect(k === best && l.canvas.w < 320 * (k + 1) && l.canvas.h >= 180 * k && l.canvas.h < 180 * (k + 1), `the picture is ${k}x in device pixels, the most that fits (${JSON.stringify(l.canvas)})`);
		expect(l.scrollH <= l.innerH, "the page does not scroll");
		expect(l.dpad.x >= 0 && l.ab.r <= 844 && l.pillsR.r <= 844 && l.full.r <= 844 && l.a.r <= 844 && l.b.x >= l.stage.r, `the buttons are all on screen (A to ${l.a.r}, Helskärm to ${l.full.r} of 844)`);
		let s = await t.pad();
		expect(s.touch === 1 && s.title === 0, `the game knows it is on a phone and shows its title prompt (${JSON.stringify(s)})`);
		for (const part of ["a", "b", "c"]) { await t.shot(`1-title-${part}`); await sleep(450); }   // the prompt blinks

		// A tap on the pad leaves the title and lets the page play sound: the touch is the page's, and the frame's activation follows.
		expect((await t.audio()).state !== "running", "the audio is locked before the first touch");
		await t.press(".round.a");
		await sleep(600);
		s = await t.pad();
		expect(s.title === 1, `A on the pad leaves the prompt (${JSON.stringify(s)})`);
		expect(s.unlocked === 1 && s.audio === 1 && s.lock_hint === 0, `and it counts as the touch that unlocks the audio (${JSON.stringify(s)})`);
		const a = await t.audio();
		expect(a.state === "running" && a.peak > 0.06, `the title theme sounds (peak ${a.peak}, context ${a.state})`);
		await t.shot("2-menu");

		// A new game: Nytt spel is the first row.
		await t.press(".round.a");
		expect(await waitFor(t.logs, "[S11] game new", 15000), "A on Nytt spel starts a game");
		await sleep(2500);
		// The first thing in a new game may be text to read: A reads on until the player can move.
		for (let i = 0; i < 12; i++) {
			const before = await t.state();
			await t.press(".round.a", 120);
			await sleep(500);
			if ((await t.pad()).paused === 0) {
				const after = await t.state();
				if (after.room) break;
			}
		}
		await t.shot("3-game");

		// The walk: hold right, then left. The cross is one control, so a slide of the finger from one side to another turns the player.
		const c = await t.centre("#dpad");
		const r = await t.rect("#dpad");
		const side = r.width / 2 - 14;
		let start = await t.state();
		await t.down([{ id: 1, x: c.x + side, y: c.y }]);
		await sleep(1200);
		await t.lift();
		await sleep(300);
		let end = await t.state();
		expect(end.x !== start.x && end.y === start.y, `holding the right side of the cross walks right (${start.tile} to ${end.tile})`);
		const stopped = end;
		await sleep(600);
		end = await t.state();
		expect(end.tile === stopped.tile, `and the player stops when the finger is lifted (${end.tile})`);
		start = end;
		await t.down([{ id: 1, x: c.x - side, y: c.y }]);
		await sleep(1200);
		await t.lift();
		await sleep(300);
		end = await t.state();
		expect(end.x < start.x && end.y === start.y, `the left side walks left (${start.tile} to ${end.tile})`);
		start = end;
		await t.down([{ id: 1, x: c.x, y: c.y - side }]);
		await sleep(900);
		await t.move([{ id: 1, x: c.x + side, y: c.y }]);   // slides across to the right without lifting
		await sleep(900);
		await t.lift();
		await sleep(300);
		end = await t.state();
		expect(end.x > start.x && end.y !== start.y, `a finger that slides from up to right turns the player (${start.tile} to ${end.tile})`);

		// Two fingers: the cross and a button at once (the cross keeps walking while A is pressed).
		const ac = await t.centre(".round.a");
		await t.down([{ id: 1, x: c.x - side, y: c.y }]);
		await sleep(500);
		const mid = await t.state();
		await t.down([{ id: 1, x: c.x - side, y: c.y }, { id: 2, x: ac.x, y: ac.y }]);
		await sleep(1000);
		const lit = await t.ev(`document.querySelectorAll(".on").length`);
		await t.lift();
		await sleep(300);
		end = await t.state();
		expect(end.x < mid.x && lit === 2, `a second finger on A does not stop the walk, and both buttons light (${mid.tile} to ${end.tile}, ${lit} lit)`);

		// Paus and Karta. Both stop the tree; B or the same button gives it back.
		await t.press(".padR .pill", 150);
		await sleep(400);
		expect((await t.pad()).paused === 1, "Paus pauses the game");
		await t.press(".padR .pill", 150);
		await sleep(400);
		expect((await t.pad()).paused === 0, "and Paus again gives it back");
		await t.press(".padL .pill", 150);
		await sleep(600);
		expect((await t.pad()).paused === 1, "Karta opens the map");
		await t.shot("4-map");
		await t.press(".round.b", 150);
		await sleep(600);
		expect((await t.pad()).paused === 0, "and B closes it");

		// A button stays down only as long as a finger is on it.
		await t.down([{ id: 1, x: ac.x, y: ac.y }]);
		await sleep(150);
		const held = await t.ev(`document.querySelectorAll(".on").length`);
		await t.lift();
		await sleep(150);
		const left = await t.ev(`document.querySelectorAll(".on").length`);
		expect(held === 1 && left === 0, `a pressed button lights while the finger is on it and not after (${held}, ${left})`);
		expect(t.errors.length === 0, `no page errors (${t.errors.slice(0, 3).join(" | ")})`);
		await t.close();
	}

	// 1b. A tap on the picture itself, the other way to start: it is a touch of the game's own frame.
	{
		const t = await open(browser, "picture", LANDSCAPE);
		await sleep(1500);
		const c = await t.centre(".stage");
		await t.page.touchscreen.tap(c.x, c.y);
		await sleep(700);
		const s = await t.pad();
		expect(s.title === 1 && s.unlocked === 1 && s.audio === 1 && s.lock_hint === 0, `a tap on the picture leaves the title and unlocks the audio (${JSON.stringify(s)})`);
		expect(t.errors.length === 0, `no page errors (${t.errors.slice(0, 3).join(" | ")})`);
		await t.close();
	}

	// 2. Portrait: the picture on top, the pad under it.
	{
		const t = await open(browser, "portrait", PORTRAIT);
		await sleep(1500);
		const l = await layout(t);
		expect(l.cls.includes("touch") && l.cls.includes("port"), `the page takes the touch layout, portrait (${l.cls})`);
		expect(l.stage.b <= l.dpad.y && l.stage.b <= l.a.y, "the pad is under the picture");
		expect(l.dpad.r <= 195 && l.a.x >= 195 && l.map.w > 60 && l.pause.w > 60, "the cross is on the left and A and B on the right, with Karta and Paus above them");
		expect(l.header === "flex" && l.turn !== "none", "the bar stays, with a line that says the picture is larger turned sideways");
		const k = Math.floor(l.canvas.w / 320);
		expect(k >= 3 && l.canvas.w < 320 * (k + 1), `the picture is ${k}x in device pixels (${JSON.stringify(l.canvas)})`);
		expect(l.dpad.b <= l.innerH && l.a.b <= l.innerH && l.scrollH <= l.innerH, "everything is on one screen");
		expect(l.full.r <= 390 && l.ab.r <= 390 && l.dpad.x >= 0, `and inside its width (Helskärm to ${l.full.r} of 390)`);
		await t.shot("1-title");
		await t.press(".round.a");
		await sleep(600);
		expect((await t.pad()).title === 1, "A leaves the title here too");
		await t.shot("2-menu");
		await t.close();
	}

	// 3. The text of a phone: the title's words, the settings.
	{
		const t = await open(browser, "settings", LANDSCAPE, "?test_hooks&new_game");
		await sleep(2500);
		const down = async (n) => { for (let i = 0; i < n; i++) { await t.press("#dpad .arm.down", 130); } };
		await t.press(".padR .pill");   // Paus
		await sleep(600);
		await down(3);                  // Fortsätt, Uppdrag, Karta, Inställningar
		await t.shot("1-pause");
		await t.press(".round.a");
		await sleep(600);
		await t.shot("2-settings");
		await down(3);                  // Ljudeffekter, Skärmskakning (a touch device has no fullscreen row), Kontroller
		await t.press(".round.a");
		await sleep(600);
		await t.shot("3-controls");
		await t.press(".round.b");
		await sleep(400);
		await t.press(".round.b");
		await sleep(400);
		expect((await t.pad()).paused === 1, "B steps back through the settings and the pause menu stays");
		expect(t.errors.length === 0, `no page errors (${t.errors.slice(0, 3).join(" | ")})`);
		await t.close();
	}

	// 4. The desktop page is as it was: no pad, the legend, the frame in whole CSS pixels.
	{
		const t = await open(browser, "desktop", DESKTOP);
		await sleep(1500);
		const l = await layout(t);
		expect(!l.cls.includes("touch") && l.under !== "none" && l.header !== "none", `a desktop gets the old page (${l.cls || "no class"})`);
		expect(l.dpad.w === 0 && l.a.w === 0, "and no pad");
		expect((l.stage.w - 2) % 320 === 0 && (l.stage.h - 2) % 180 === 0, `the frame is a whole multiple of 320x180 plus its border (${l.stage.w}x${l.stage.h})`);
		await t.shot("1-title");
		await t.close();
	}

	// 5. ?touch tries the phone page on a desktop and tells the game.
	{
		const t = await open(browser, "forced", DESKTOP, "?test_hooks&touch");
		await sleep(1500);
		const l = await layout(t);
		expect(l.cls.includes("touch") && l.dpad.w > 100, `?touch gives the pad (${l.cls})`);
		expect((await t.pad()).touch === 1, "and the game hears of it");
		await t.close();
	}

	await browser.close();
	server.close();
	if (failures.length) {
		console.log(`\n${failures.length} FAILED`);
		process.exit(1);
	}
	console.log("\nTOUCH SMOKE PASS");
})().catch((e) => { console.error(e); process.exit(1); });
