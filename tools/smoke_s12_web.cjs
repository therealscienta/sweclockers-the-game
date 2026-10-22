// Web smoke test for S12: serves build/web, loads it in Chromium with `?test_hooks&new_game` and types the Konami code with
// the keyboard three times: in the overworld (the first code pays 99 Likes, fills HP and turns invincibility on), in the menu
// of a real battle (the second code turns it off, and the final A chooses nothing) and in a boss stage (the third turns it on,
// the stage freezes while the line shows). `?debug` is not in the URL, so a function key must do nothing.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s12_web.cjs [outdir]   (needs the playwright package)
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
const count = (logs, text) => logs.filter((l) => l.includes(text)).length;

async function waitFor(logs, text, ms = 60000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (count(logs, text) >= times) return true;
		await sleep(100);
	}
	return false;
}

// Mash Z until `text` has been logged `times` times. Z skips typing, picks the menu row under the cursor and closes boxes.
async function mash(page, logs, text, ms = 90000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (count(logs, text) >= times) return true;
		await page.keyboard.press("KeyZ");
		await sleep(300);
	}
	return count(logs, text) >= times;
}

// Up up down down left right left right B A, a press every 90 ms (the buffer forgets after a second without one).
const CODE = ["ArrowUp", "ArrowUp", "ArrowDown", "ArrowDown", "ArrowLeft", "ArrowRight", "ArrowLeft", "ArrowRight", "KeyX", "KeyZ"];
async function typeCode(page) {
	for (const key of CODE) { await page.keyboard.press(key); await sleep(90); }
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

	// No `?debug`: a release build has no function-key shortcuts.
	await page.keyboard.press("F7");
	await sleep(400);
	expect(count(logs, "[S12] debug") === 0, "F7 does nothing without ?debug");

	// 1. The overworld.
	await typeCode(page);
	expect(await waitFor(logs, `[S12] konami first=true invincible=true likes=${lib.likes(99)} hp=30`, 5000), `the first code pays 99 Likes (${lib.likes()} + 99), fills HP and turns invincibility on`);
	await page.keyboard.press("Escape"); // pause at once: the flash lasts a third of a second, a screenshot is slower than that
	await sleep(500);
	await page.screenshot({ path: path.join(outDir, "s12-1-flash.png") });
	await page.keyboard.press("Escape");
	await sleep(700);
	await shot("s12-2-overworld.png");
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(99)}`, 8000), `the autosave has ${lib.likes(99)} Likes`);
	await page.keyboard.press("KeyZ"); // skips the typing
	await sleep(300);
	await page.keyboard.press("KeyZ"); // closes the box
	await sleep(1500);
	expect(count(logs, "[S12] konami") === 1, "one code, one activation (the final A was swallowed, not repeated)");

	// 2. A battle menu: the second code turns invincibility off; the final A must not attack.
	await page.evaluate(() => window.sweclockersTest.battle("troll_bait", 1, false));
	expect(await waitFor(logs, "[S4] mode battle", 8000), "the battle starts");
	expect(await mash(page, logs, "[S5] menu round 1", 25000), "and opens its menu once Z has closed its opening line");
	await sleep(600);
	await typeCode(page);
	expect(await waitFor(logs, "[S12] konami first=false invincible=false", 5000), "the second code in the battle menu is not a first one and turns invincibility off");
	await sleep(500);
	expect(count(logs, "[S5] menu round 2") === 0, "the final A did not pick Argumentera");
	await shot("s12-3-battle.png");
	await page.keyboard.press("KeyZ"); // skips the typing
	await sleep(300);
	await page.keyboard.press("KeyZ"); // closes the box
	await sleep(900);
	expect(count(logs, "[S5] menu round 2") === 0, "closing the line did not pick it either");
	expect(await mash(page, logs, "[S4] done", 120000), "the fight is played on and the control comes back");
	await sleep(1500);

	// 3. A boss stage: the third code turns invincibility on again; the stage stands still while the line shows.
	await page.evaluate(() => window.sweclockersTest.stage("B1"));
	expect(await waitFor(logs, "[S7] begin B1", 20000), "the stage B1 starts");
	await sleep(1500); // past the GO bark
	await typeCode(page);
	expect(await waitFor(logs, "[S12] konami first=false invincible=true", 5000), "the third code in the stage turns invincibility on");
	await sleep(300);
	await page.evaluate(() => window.sweclockersTest.stageState());
	await sleep(300);
	const before = logs.filter((l) => l.startsWith("[S7] state")).pop();
	await sleep(1500);
	await page.evaluate(() => window.sweclockersTest.stageState());
	await sleep(300);
	const after = logs.filter((l) => l.startsWith("[S7] state")).pop();
	expect(before !== undefined && before === after, `the mascot stood still while the line was up (${before} / ${after})`);
	await shot("s12-4-stage.png");
	await page.keyboard.press("KeyZ"); // skips the typing
	await sleep(300);
	await page.keyboard.press("KeyZ"); // closes the box
	await sleep(1200);
	await page.keyboard.down("ArrowRight");
	await sleep(700);
	await page.keyboard.up("ArrowRight");
	await page.evaluate(() => window.sweclockersTest.stageState());
	await sleep(300);
	const moving = logs.filter((l) => l.startsWith("[S7] state")).pop();
	expect(moving !== after, "the stage runs again once the line has closed");

	for (const line of logs.filter((l) => l.startsWith("[S12]"))) console.log("     " + line);
	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
