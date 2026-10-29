// Web smoke test for the boss battles (V12 and V11, and Grindvakten, boss 5 of the 1.4.0 act): serves build/web, loads it in Chromium and, for each boss, puts the player
// in front of the boss link of its thread (the rows of kind `boss` in data/doors.csv, read through tools/smoke_lib.cjs), steps onto the
// link with the keyboard, answers Ja to "Öppna tråden?", and checks that the battle mode starts with the boss's name on the transition
// line, opens its menu, and plays up to three more rounds, Argumentera and Försvara in turn (Grindvakten's Behörighet locks the row
// used last; a boss may win first, which counts). A boss battle is long;
// playing one to its end is the job of tools/check_boss.gd and tools/check_playthrough.gd (headless, with a bot). Screenshots go to the output directory.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_boss_web.cjs [outdir]   (needs the playwright package)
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
const { sleep } = lib;

async function waitFor(logs, text, ms = 60000) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (logs.some((l) => l.includes(text))) return true;
		await sleep(100);
	}
	return false;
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
	const hook = (name, ...args) => page.evaluate(([n, a]) => window.sweclockersTest[n](...a), [name, args]);
	// Screenshots are slow in software GL, so freeze the game with the pause key (Escape) while one is taken.
	const shot = async (name) => {
		await page.keyboard.press("Escape");
		await sleep(400);
		await page.screenshot({ path: path.join(outDir, name) });
		await page.keyboard.press("Escape");
	};

	const links = lib.readCsv("doors.csv").filter((d) => d.kind === "boss");
	expect(links.length === 5, `the data has five boss links (${links.map((d) => d.room + ">" + d.to).join(", ")})`);
	for (const link of links) {
		const id = link.to;
		logs = [];
		await page.goto(`${base}&new_game`);
		await waitFor(logs, "[S2] ready");
		await page.keyboard.press("Shift"); // first key press: unlocks audio, moves nothing
		await sleep(400);
		await hook("teleport", link.room, +link.col, +link.row + 1, 0, -1);
		await sleep(500);
		logs.length = 0;
		await page.keyboard.down("ArrowUp");
		await sleep(300);
		await page.keyboard.up("ArrowUp");
		// "Öppna tråden?": the preview types out, then Ja is the first choice
		for (let end = Date.now() + 25000; Date.now() < end && !logs.some((l) => l.startsWith("[S4] start")); ) {
			await page.keyboard.press("KeyZ");
			await sleep(400);
		}
		const start = logs.find((l) => l.startsWith("[S4] start")) || "";
		expect(start.includes('"boss"') && start.includes(`"${id}"`) && start.includes('"battle"'), `${id}: the link of ${link.room} starts a boss encounter that runs the battle mode (${start.slice(0, 120)})`);
		expect(await waitFor(logs, "[S4] line", 4000), `${id}: the transition line names the boss`);
		await shot(`boss-${id.toLowerCase()}-1-line.png`);
		expect(await waitFor(logs, "[S4] mode battle", 6000), `${id}: the battle mode starts`);
		for (let end = Date.now() + 25000; Date.now() < end && !logs.some((l) => l.startsWith("[S5] menu round 1")); ) {
			await page.keyboard.press("KeyZ");
			await sleep(300);
		}
		expect(logs.some((l) => l.startsWith("[S5] menu round 1")), `${id}: the battle opens its menu once Z has closed the opening line`);
		await shot(`boss-${id.toLowerCase()}-2-menu.png`);
		// up to three more rounds: Z picks the row, and the lines of the round wait for Z. A boss can win first (the player only argues, at
		// level 1 and 30 HP), and that is a fine end here: it must come as the result of a defeat, which costs nothing, and the overworld must be back.
		const ended = () => logs.some((l) => l.startsWith("[S4] done"));
		let beaten = false;
		for (let round = 2; round <= 4 && !beaten; round++) {
			const opened = () => logs.some((l) => l.startsWith(`[S5] menu round ${round}`));
			// the menu opens on Argumentera each round: Försvara is one row down, for the even rounds
			if (round % 2 === 1) {
				await sleep(300);
				await page.keyboard.press("ArrowDown");
				await sleep(200);
			}
			for (let end = Date.now() + 30000; Date.now() < end && !opened() && !ended(); ) {
				await page.keyboard.press("KeyZ");
				await sleep(350);
			}
			beaten = ended();
			if (!beaten) expect(opened(), `${id}: round ${round} opens its menu`);
		}
		if (beaten) {
			const result = logs.find((l) => l.startsWith("[S4] result")) || "";
			expect(result.includes('"outcome": "fail"') && result.includes('"likes_delta": 0'), `${id}: the boss won, and a defeat in a boss battle costs nothing (${result.slice(0, 90)})`);
			await sleep(800);
		}
		await shot(`boss-${id.toLowerCase()}-3-round4.png`);
	}

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
