// Web smoke test for S6: serves build/web, loads it in Chromium, walks from S1 onto the map, adds Likes and Points through the
// `?test_hooks` page hooks (a rank-up) and wins an encounter through the EncounterManager (its reward is applied and saved),
// then RELOADS the page and checks that the browser's own storage (IndexedDB behind user://) brought the counters and the
// player's tile back, and that a second win pays the decayed reward (the repeat counter came back too). A last load with
// `?new_game` starts over, with a full reward again. Screenshots show the HUD.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s6_web.cjs [outdir]   (needs the playwright package)
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");
const lib = require("./smoke_lib.cjs");

const root = path.resolve(__dirname, "..", "build", "web");
const outDir = path.resolve(process.argv[2] || path.join(__dirname, "..", "build", "smoke"));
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

async function waitFor(logs, text, ms = 60000) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (logs.some((l) => l.includes(text))) return true;
		await sleep(100);
	}
	return false;
}

// "[S2] step (x, y)" with `?log_steps` and "[S2] room R (x, y)" on every room change; steer by the last one.
const where = (logs) => {
	for (let i = logs.length - 1; i >= 0; i--) {
		const m = logs[i].match(/^\[S2\] (?:step|room \w+) \((\d+), (\d+)\)/);
		if (m) return { x: +m[1], y: +m[2] };
	}
	return { x: -1, y: -1 };
};
const tileOf = (logs) => { const p = where(logs); return `(${p.x}, ${p.y})`; };
const moves = (logs) => logs.filter((l) => /^\[S2\] (step|room) /.test(l)).length;

async function tap(page, logs, key) {
	const before = moves(logs);
	await page.keyboard.down(key);
	await sleep(160);
	await page.keyboard.up(key);
	for (let i = 0; i < 14 && moves(logs) === before; i++) await sleep(50);
	await sleep(60);
}

async function walk(page, logs, key, done, maxTaps = 40) {
	for (let i = 0; i < maxTaps && !done(where(logs)); i++) await tap(page, logs, key);
	return done(where(logs));
}

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const base = `http://127.0.0.1:${server.address().port}/?log_steps&test_hooks`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	let logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const state = () => (logs.filter((l) => l.startsWith("[S6] state")).pop() || "");
	const shot = (name) => page.screenshot({ path: path.join(outDir, name) });

	// 1. A new game.
	await page.goto(`${base}&new_game`);
	expect(await waitFor(logs, "[S2] ready"), "game booted and printed [S2] ready");
	expect(state() === `[S6] state likes=${lib.likes()} points=0 hp=30 rank=0 room=S1 tile=(3, 9)`, `a new game: ${lib.likes()} Likes, 0 Points, 30 HP in S1 (${state()})`);
	await page.keyboard.press("Shift"); // first key press: unlocks audio, moves nothing
	await sleep(500);
	await shot("s6-1-hud-s1.png");

	// 2. Out through the S1 door onto the map: the room change is autosaved.
	const doorOut = lib.doorTo(lib.loadRoom("S1"), "MAP");
	const doorOnMap = lib.doorTo(lib.loadRoom("MAP"), "S1");
	const front = `(${doorOnMap.x}, ${doorOnMap.y + 1})`;
	await lib.goTo(page, logs, [doorOut.x, doorOut.y]);
	expect(await waitFor(logs, `[S2] room MAP ${front}`, 5000), `walking out of the door lands on the map at ${front}`);
	expect(await waitFor(logs, `[S6] state likes=${lib.likes()} points=0 hp=30 rank=0 room=MAP tile=${front}`, 5000), `the room change was autosaved (${state()})`);
	await sleep(700);
	const tile = tileOf(logs);  // the key is held a little past the door on a slow frame, so the resting tile is read, not assumed
	await shot("s6-2-hud-s2.png");

	// 3. Likes and Points from the page: 100 Points is Medlem, which heals to the new max HP of 35.
	await page.evaluate(() => { window.sweclockersTest.addLikes(15); window.sweclockersTest.addPoints(130); });
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(15)} points=130 hp=35 rank=1 room=MAP tile=${tile}`, 5000), `Likes and Points were saved, with a rank-up to Medlem (${state()})`);
	await sleep(600);
	await shot("s6-3-rank-up.png");

	// 3b. A won encounter: troll_bait in Startsidan pays 8 Likes and 14 Points the first time.
	await page.evaluate(() => window.sweclockersTest.fight());
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(23)} points=144 hp=35 rank=1 room=MAP tile=${tile}`, 20000), `the first win paid 8 Likes and 14 Points and was saved (${state()})`);
	await sleep(1500); // the browser copies user:// to IndexedDB after the write

	// 4. Reload: ?continue starts from the save without the title screen.
	logs = [];
	await page.goto(`${base}&continue`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted again after the reload");
	expect(state() === `[S6] state likes=${lib.likes(23)} points=144 hp=35 rank=1 room=MAP tile=${tile}`, `after a reload: ${lib.likes(23)} Likes, 144 Points, Medlem, back on the map on ${tile} (${state()})`);
	await sleep(500);
	await shot("s6-4-after-reload.png");

	// 4b. The same enemy again: 80% of the reward (6 Likes, 11 Points), which needs the repeat counter from the file.
	await page.evaluate(() => window.sweclockersTest.fight());
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(29)} points=155 hp=35 rank=1 room=MAP tile=${tile}`, 20000), `after the reload the second win pays the decayed 6 Likes and 11 Points (${state()})`);

	// 5. New game over the save.
	logs = [];
	await page.goto(`${base}&new_game`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted with ?new_game");
	expect(state() === `[S6] state likes=${lib.likes()} points=0 hp=30 rank=0 room=S1 tile=(3, 9)`, `?new_game starts over (${state()})`);
	await lib.goTo(page, logs, [doorOut.x, doorOut.y]);
	await sleep(700);
	const tile2 = tileOf(logs);
	await page.evaluate(() => window.sweclockersTest.fight());
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(8)} points=14 hp=30 rank=0 room=MAP tile=${tile2}`, 20000), `a new game also forgot the repeat counter: a full 8 Likes and 14 Points (${state()})`);

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
