// Web smoke test for S7: serves build/web, loads it in Chromium and starts the boss stages through the `?test_hooks` page
// hooks (the real EncounterManager). Stage 1 is played from the door with the keyboard (run, jump); every stage is then
// started on its arena checkpoint, the boss's opening line is clicked through and the fight is left running, with a
// screenshot at each step. Playing a whole stage through is the job of tools/check_s7.gd (headless, with a bot).
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s7_web.cjs [outdir]   (needs the playwright package)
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

async function waitFor(logs, text, ms = 60000) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (logs.some((l) => l.includes(text))) return true;
		await sleep(100);
	}
	return false;
}

// "[S7] state phase=1 x=40 y=144 hp=30 lives=3 coins=0 hits=0 boss=-1/-1" from the stageState hook.
const parse = (line) => {
	const m = /phase=(-?\d+) x=(-?\d+) y=(-?\d+) hp=(\d+) lives=(\d+) coins=(\d+) hits=(\d+) boss=(-?\d+)\/(-?\d+)/.exec(line || "");
	return m ? { phase: +m[1], x: +m[2], y: +m[3], hp: +m[4], lives: +m[5], coins: +m[6], hits: +m[7], bossHits: +m[8], bossTotal: +m[9] } : null;
};

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const base = `http://127.0.0.1:${server.address().port}/?test_hooks&new_game`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	let logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const shot = (name) => page.screenshot({ path: path.join(outDir, name) });
	const state = async () => {
		const before = logs.filter((l) => l.startsWith("[S7] state")).length;
		await page.evaluate(() => window.sweclockersTest.stageState());
		for (let i = 0; i < 40 && logs.filter((l) => l.startsWith("[S7] state")).length === before; i++) await sleep(50);
		return parse(logs.filter((l) => l.startsWith("[S7] state")).pop());
	};
	// Samples the stage every `step` ms until `done(sample)` holds or `ms` have passed. A slow run (software GL, other work on the
	// machine) stretches every wait, so nothing here asserts on the stage at a fixed moment after a key: it polls for the change.
	const until = async (done, ms, step = 100) => {
		const end = Date.now() + ms;
		let s = null;
		do {
			s = await state();
			if (s !== null && done(s)) return { ok: true, s };
			await sleep(step);
		} while (Date.now() < end);
		return { ok: false, s };
	};
	const boot = async () => {
		logs = [];
		await page.goto(base);
		await waitFor(logs, "[S2] ready");
		await page.keyboard.press("Shift"); // first key press: unlocks audio, moves nothing
		await sleep(400);
	};

	// 1. Stage 1 from the door, with the keyboard.
	await boot();
	await page.evaluate(() => window.sweclockersTest.stage("B1"));
	expect(await waitFor(logs, "[S7] begin B1", 20000), "stage B1 started through the encounter flow");
	const go = await until((st) => st.phase === 1, 20000); // phase 0 is the start call (ST_GO_SEC) and the transition
	await sleep(400);
	await shot("s7-1-b1-start.png");
	const s0 = go.s;
	expect(s0 !== null && s0.phase === 1 && s0.lives === 3 && s0.hp === 30, `the stage is running with 3 lives and full HP (${JSON.stringify(s0)})`);
	await page.keyboard.down("ArrowRight");
	const ran = await until((st) => st.x > s0.x + 40, 10000);
	await sleep(600);
	await shot("s7-2-b1-run.png");
	const s1 = await state();
	await page.keyboard.up("ArrowRight");
	expect(ran.ok, `holding right runs the mascot (x ${s0 && s0.x} -> ${ran.s && ran.s.x})`);
	// The jump lasts 0.71 s of game time (ST_JUMP_VEL): hold Space and watch for the mascot to leave the ground, however
	// late the browser gets to the key.
	const ground = Math.max(s0.y, ran.s ? ran.s.y : 0, s1 ? s1.y : 0);
	await page.keyboard.down("Space");
	const jumped = await until((st) => st.y < ground - 10, 4000, 50);
	await page.keyboard.up("Space");
	expect(jumped.ok, `Space jumps (y ${jumped.s && jumped.s.y}, the ground is at ${ground})`);
	await sleep(1200);

	// 2. Every boss on its arena checkpoint.
	for (const id of ["B1", "B2", "B3", "B4"]) {
		await boot();
		await page.evaluate((stage) => window.sweclockersTest.stage(stage, "arena"), id);
		expect(await waitFor(logs, `[S7] begin ${id}`, 20000), `${id}: started on the arena checkpoint`);
		await sleep(2000);
		await shot(`s7-3-${id.toLowerCase()}-arena-door.png`);
		await page.keyboard.down("ArrowRight");
		const entered = await waitFor(logs, `[S7] arena ${id}`, 20000);
		await page.keyboard.up("ArrowRight");
		expect(entered, `${id}: walking right enters the arena`);
		await sleep(1500);
		await shot(`s7-4-${id.toLowerCase()}-boss-intro.png`);
		for (let i = 0; i < 6; i++) { await page.keyboard.press("KeyZ"); await sleep(450); }
		await sleep(2500);
		await shot(`s7-5-${id.toLowerCase()}-fight.png`);
		await sleep(5000);
		await shot(`s7-6-${id.toLowerCase()}-fight-later.png`);
		const { s } = await until((st) => st.bossTotal > 0, 10000);
		expect(s !== null && s.bossTotal > 0, `${id}: the boss is in the arena with ${s && s.bossTotal} hits to land (${JSON.stringify(s)})`);
	}

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
