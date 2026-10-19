// Web smoke test for S5: serves build/web, loads it in Chromium with `?test_hooks&new_game`, starts a battle through the
// page hook `sweclockersTest.battle(enemy, level, withItems)` and plays it with the keyboard: the menu opens, btn_down moves
// the cursor, A on Prylar opens the item list, B backs out, A on Argumentera attacks, and the fight is played to its
// result screen with Z. A second battle checks the flee hold (hold X). Screenshots go to the output folder.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s5_web.cjs [outdir]   (needs the playwright package)
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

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
const count = (logs, text) => logs.filter((l) => l.includes(text)).length;

async function waitFor(logs, text, ms = 60000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (count(logs, text) >= times) return true;
		await sleep(100);
	}
	return false;
}

// Mash Z until `text` has been logged `times` times. Z shows the rest of a page, closes it (every page waits for Z), picks the
// menu row under the cursor and closes the result.
async function mash(page, logs, text, ms = 90000, times = 1) {
	return mashUntil(page, () => count(logs, text) >= times, ms);
}

async function mashUntil(page, done, ms = 90000) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (done()) return true;
		await page.keyboard.press("KeyZ");
		await sleep(300);
	}
	return done();
}

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const url = `http://127.0.0.1:${server.address().port}/?test_hooks&new_game`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	await page.goto(url);

	expect(await waitFor(logs, "[S2] ready"), "game booted and printed [S2] ready");
	await page.keyboard.press("Shift"); // first key press: unlocks audio in the browser, moves nothing
	await sleep(500);
	// Screenshots are slow in software GL, so freeze the game with the pause key (Escape) while one is taken.
	const shot = async (name) => {
		await page.keyboard.press("Escape");
		await sleep(400);
		await page.screenshot({ path: path.join(outDir, name) });
		await page.keyboard.press("Escape");
		await sleep(200);
	};
	const menus = () => count(logs, "[S5] menu round");

	// Battle 1: Spambotten level 2 with two coffees and a spam filter in the bag.
	await page.evaluate(() => window.sweclockersTest.battle("bot_spam", 2, true));
	expect(await waitFor(logs, "[S4] start", 3000), "the EncounterManager starts the battle");
	expect(await waitFor(logs, "[S4] mode battle", 6000), "the data-chosen mode is battle");
	await sleep(600);
	await shot("s5-web-intro.png");
	await sleep(3000);
	expect(count(logs, "[S5] menu round 1") === 0, "the opening line waits for Z: no menu after 3 s without a press");
	await shot("s5-web-intro-waiting.png");
	expect(await mash(page, logs, "[S5] menu round 1", 20000), "Z closes the opening line and the menu opens in round 1");
	await sleep(400);
	await shot("s5-web-menu.png");

	// The keys: down x3 to Prylar, A opens the list, down moves in it, B backs out, A on Argumentera attacks.
	for (let i = 0; i < 3; i++) { await page.keyboard.press("ArrowDown"); await sleep(120); }
	await page.keyboard.press("KeyZ");
	await sleep(400);
	await shot("s5-web-items.png");
	await page.keyboard.press("ArrowDown");
	await sleep(200);
	await page.keyboard.press("KeyX");
	await sleep(300);
	for (let i = 0; i < 3; i++) { await page.keyboard.press("ArrowUp"); await sleep(120); } // Prylar -> Argumentera
	await sleep(200);
	await page.keyboard.press("KeyZ");
	expect(await mash(page, logs, "[S5] menu round 2", 20000), "A on the first row plays the round, Z reads its lines and the next menu opens");
	await shot("s5-web-round2.png");

	// Play it out with Z (Attack each round), and look at the result screen.
	expect(await mash(page, logs, "[S5] result screen"), "the fight reaches its result screen");
	await sleep(500);
	await shot("s5-web-result.png");
	expect(await mash(page, logs, "[S4] done", 20000), "Z closes the result screen and the EncounterManager hands control back");
	expect(logs.some((l) => l.startsWith("[S4] rewards") && l.includes('"outcome": "win"')), "the win is rewarded");
	expect(logs.some((l) => l.startsWith("[S4] result") && /"items_lost": \[(\{.*\})?\]/.test(l)), "the result reports items_lost");
	await sleep(500);

	// Battle 2: hold X on the menu to flee (60%: a failed hold costs the turn, so hold again).
	const done = count(logs, "[S4] done");
	await page.evaluate(() => window.sweclockersTest.battle("troll_bait", 1, false));
	expect(await waitFor(logs, "[S4] mode battle", 8000, 2), "the second battle starts");
	expect(await mash(page, logs, "[S5] menu round 1", 25000, 2), "the second battle opens its menu");
	let fled = false;
	for (let i = 0; i < 8 && !fled; i++) {
		await sleep(300);
		await page.keyboard.down("KeyX");
		await sleep(1400);
		await page.keyboard.up("KeyX");
		// The line of the hold (the flee, or the failed try that costs the turn) waits for Z, then the result screen or the next menu opens.
		await mashUntil(page, () => count(logs, "[S5] result screen flee") > 0 || count(logs, "[S5] menu round " + (i + 2)) > 0, 15000);
		fled = count(logs, "[S5] result screen flee") > 0;
	}
	expect(fled, "holding X for a second leaves the thread");
	if (fled) {
		await sleep(300);
		await shot("s5-web-flee.png");
		expect(await mash(page, logs, "[S4] done", 20000, done + 1), "the flee result closes and control comes back");
		expect(logs.some((l) => l.startsWith("[S4] rewards") && l.includes('"outcome": "flee"') && l.includes('"likes": 0')), "a flee pays nothing");
	}

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
