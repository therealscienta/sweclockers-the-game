// Web smoke test for S14: serves build/web, loads it in Chromium and plays the quest log and the ending. A new game opens with the
// toast of the first quest; the pause menu has Uppdrag and the log (the list, Logg, a quest in detail) answers the keys; a step
// into Marknad starts a quest and says so; boss 4 down and the page reloaded with ?continue plays the ending from the load
// (the reveal of twist A read through with A, which answers the tone question with its first row; title card, seven boxes,
// credits, the hacked notice, Fortsättning följer...) goes on into the hack act of 1.4.0 (the wake in S1, then the overworld is free), a
// second visit repeats neither, the act's finale (on demand: the restore, title card, epilogue, credits whole, statistics, the question)
// ends with Utforska Sajten igen freeing the overworld, and a second finale's other answer, Till titelskärmen, goes back to the title.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s14_web.cjs [outdir]   (needs the playwright package)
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
let logs = [];
const count = (text) => logs.filter((l) => l.includes(text)).length;
const last = (prefix) => logs.filter((l) => l.startsWith(prefix)).pop() || "";

async function waitFor(text, ms = 60000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (count(text) >= times) return true;
		await sleep(100);
	}
	return false;
}

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const base = `http://127.0.0.1:${server.address().port}/`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const press = async (key, wait = 250) => { await page.keyboard.press(key); await sleep(wait); };
	const shot = (name) => page.screenshot({ path: path.join(outDir, `s14-${name}.png`) });
	const hook = (name, ...args) => page.evaluate(([n, a]) => window.sweclockersTest[n](...a), [name, args]);

	// 1. A new game: the first quest is news.
	await page.goto(`${base}?log_steps&test_hooks&new_game`);
	expect(await waitFor("[S2] ready"), "the page booted and printed [S2] ready");
	expect(await waitFor("[S14] toast new Nytt uppdrag:|Kom igång", 8000), "a new game says Nytt uppdrag: Kom igång");
	await sleep(500);
	await shot("1-toast");
	await sleep(3500);

	// 2. The pause menu has Uppdrag; the log answers the keys.
	await press("Escape", 500);
	await press("ArrowDown");
	await shot("2-pause-menu");
	await press("KeyZ", 500);
	await shot("3-log-list");
	await press("ArrowRight", 400);
	await shot("4-log-done");
	await press("ArrowRight", 400);
	await shot("4-log-logg");
	await press("ArrowLeft", 300);
	await press("ArrowLeft", 300);
	await press("KeyZ", 400);
	await shot("5-log-detail");
	await press("ArrowRight", 300);
	await shot("6-log-detail-next");
	await press("KeyX", 300);
	await press("KeyX", 300);
	expect(count("[S14] ending started") === 0, "the log does not start anything else");
	await press("Escape", 500);
	await hook("questState");
	await sleep(300);
	expect(last("[S14] quests").startsWith("[S14] quests s:open:0/4,d:locked:0/1,g:locked:0/1,k:locked:0/2,o:locked:0/1"), `the log lists Kom igång open and the four areas locked (${last("[S14] quests")})`);

	// 3. A step into Marknad starts a quest.
	await hook("teleport", "M1", 10, 9, 0, -1);
	expect(await waitFor("[S14] quest started m", 8000), "a step into Marknad starts its quest");
	await sleep(500);
	await shot("7-toast-marknad");
	await sleep(3000);

	// 4. Boss 4 down and a visit that continues: the ending starts from the load.
	await hook("clearBoss", 4);
	await sleep(2500); // the browser copies user:// to IndexedDB after the write
	logs = [];
	await page.goto(`${base}?log_steps&test_hooks&continue`);
	expect(await waitFor("[S2] ready"), "the page booted again");
	expect(await waitFor("[S14] ending started", 15000), "the loaded game with boss 4 and no flag starts the ending");
	expect(await waitFor("[S14] ending phase reveal", 5000), "it opens on the reveal of twist A");
	await sleep(2000);
	await shot("8-reveal");
	for (let i = 0; i < 80 && !logs.some((l) => l.includes("[S14] ending phase title")); i++) await press("KeyZ", 350);
	expect(await waitFor("[S14] ending phase title", 5000), "the reveal is read through and the title card follows");
	await sleep(600);
	await shot("8-ending-title");
	await sleep(1500);
	await press("KeyZ", 400);
	// The seven boxes: box 2 is pressed while it types (A shows the rest at once, the next press moves on); the others are read.
	for (let n = 1; n <= 7; n++) {
		expect(await waitFor(`[S14] ending box ${n}`, 8000), `epilogue box ${n} comes`);
		const early = n === 2;
		await sleep(early ? 300 : 2300);
		if (early) await press("KeyZ", 300);
		if ([1, 3, 7].includes(n)) await shot(`9-ending-box-${n}`);
		await press("KeyZ", 500);
	}
	expect(await waitFor("[S14] ending phase credits", 8000), "the credits roll");
	await sleep(3000);
	await shot("12-credits-a");
	await sleep(5000);
	await shot("13-credits-b");
	await press("KeyX", 300);
	await sleep(1300);
	await shot("13-credits-broken");
	expect(await waitFor("[S14] ending phase hack", 8000), "B skips the credits, they break up and the hacked notice cuts in");
	await sleep(1300);
	await shot("13-hacked");
	await press("KeyZ", 300);
	expect(await waitFor("[S14] ending phase cliff", 5000), "A leaves the notice for Fortsättning följer...");
	await sleep(1800);
	await shot("13-to-be-continued");
	await press("KeyZ", 300);
	// 1.4.0: the story goes on. The player wakes in Startsidan's pinned thread for the hack act, and the statistics wait for its finale.
	expect(await waitFor("[H] act began", 8000), "A leaves Fortsättning följer... for the hack act");
	expect(await waitFor("[S2] room S1", 5000), "the player wakes in Startsidan's pinned thread");
	expect(count("[S14] ending phase stats") === 0, "and the statistics wait for the finale");
	// The wake's two boxes, each read out before A (the Moderator stands to the right, so no A after the second box).
	await sleep(3000);
	await shot("14-wake");
	await press("KeyZ", 2500);
	await press("KeyZ", 1500);
	logs = logs.filter((l) => !l.startsWith("[S2] step"));
	for (const key of ["ArrowDown", "ArrowLeft", "ArrowUp", "ArrowRight"]) await press(key, 600);
	expect(count("[S2] step") > 0, "after the wake the overworld is free: the arrow keys step");
	await shot("16-act");

	// 5. A second visit repeats neither the ending nor the wake.
	await sleep(2500);
	logs = [];
	await page.goto(`${base}?log_steps&test_hooks&continue`);
	expect(await waitFor("[S2] ready"), "the page booted a third time");
	await sleep(4000);
	expect(count("[S14] ending started") === 0, "the ending does not play twice");
	expect(count("[H] act began") === 0, "nor does the wake");
	await hook("questState");
	await sleep(300);
	expect(last("[S14] quests").includes("o:"), `the log came back with the save (${last("[S14] quests")})`);

	// 6. The finale (boss 5's first clear, on demand here): the restore, the title card, the epilogue, the credits whole (B skips them),
	// the statistics and the last question; Utforska Sajten igen frees the overworld.
	const finale = async (what) => {
		await hook("finalePlay");
		expect(await waitFor("[S14] ending phase restore", 5000), `${what}: the finale starts on the restore`);
		for (let i = 0; i < 160 && count("[S14] ending phase stats") === 0; i++) {
			await page.keyboard.press(count("[S14] ending phase credits") > 0 ? "KeyX" : "KeyZ");
			await sleep(450);
		}
		expect(count("[S14] ending phase title") > 0 && count("[S14] ending phase epilogue") > 0 && count("[S14] ending phase credits") > 0,
			`${what}: the title card, the epilogue and the credits come`);
		expect(count("[S14] ending phase hack") === 0, `${what}: the credits do not break this time`);
		expect(count("[S14] ending phase stats") > 0, `${what}: the statistics follow`);
	};
	logs = [];
	await finale("first");
	await sleep(1200);
	await shot("17-stats");
	await press("KeyZ", 600);
	expect(await waitFor("[S14] ending phase end", 8000), "A leaves the statistics for the last question");
	await shot("18-the-end");
	await press("KeyZ", 300);
	expect(await waitFor("[S14] ending chose roam", 8000), "Utforska Sajten igen is the first answer");
	await sleep(1200);
	await shot("19-roam");
	logs = logs.filter((l) => !l.startsWith("[S2] step"));
	for (const key of ["ArrowDown", "ArrowLeft", "ArrowUp", "ArrowRight"]) await press(key, 600);
	expect(count("[S2] step") > 0, "the overworld is free again: the arrow keys step");

	// 7. The other answer: Till titelskärmen.
	await sleep(1000);
	logs = [];
	await finale("again");
	for (let i = 0; i < 20 && count("[S14] ending phase end") === 0; i++) await press("KeyZ", 450);
	expect(count("[S14] ending phase end") > 0, "the last question comes");
	await press("ArrowDown", 300);
	await shot("20-the-end-title-row");
	await press("KeyZ", 300);
	expect(await waitFor("[S14] ending chose title", 5000), "the second answer is Till titelskärmen");
	expect(await waitFor("[S11] title", 8000), "and the game goes back to the title");

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `S14 SMOKE FAIL (${failures.length})` : "S14 SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
