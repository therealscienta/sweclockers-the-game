// Performance check of the web build in Chromium (the polish list of docs/PLAN.md: "performance and audio-latency check in the browser").
// It MEASURES and asserts nothing: it plays the game through the same test hooks as the smoke tests (`?test_hooks`) and prints, for each
// phase (boot, the title, a thread, the world map (on foot and on the Turbostolen), a battle, a boss battle, fridge Doom, two boss stages,
// the Moderator chase, scene churn), the frame pacing the browser saw and the memory the page holds, then how long the first start of each
// tune takes (the audio warm-up of S10 keeps that low and costs memory).
//   Frame pacing: a `requestAnimationFrame` wrapper times the game's own main-loop callback, so `interval` is the time between two
//   frames (16.7 ms is 60 fps) and `work` is the time the game spent inside one (script, scene tree and the draw calls; the GPU's own
//   time is not in it). `longtask` is the browser's own list of main-thread blocks over 50 ms.
//   Memory: `wasm` is the size of the engine's heap (it only grows), `jsHeap` the JavaScript heap, and on Linux `renderer` and `gpu` are the
//   proportional memory (PSS) of those Chromium processes read from /proc, which is where the decoded tunes of the audio warm-up sit
//   (a Web Audio buffer is not in the wasm heap). Off Linux the PSS columns are left out and only the two heaps remain (headless
//   Chromium does not offer `performance.measureUserAgentSpecificMemory()`, even on a cross-origin isolated page, so it is not used).
// A cloud machine renders with software GL (SwiftShader), so every frame is far slower than on a GPU: read the numbers there as a worst
// case and for comparing builds, and run it on the PC you care about (add `--headed` to see the page; the PSS columns need Linux).
// Run: GODOT=/path/to/godot tools/build.sh web, then
//   NODE_PATH=$(npm root -g) node tools/perf_web.cjs [--build build/web] [--out build/perf] [--label name] [--seconds 12] [--viewport 1280x720] [--headed] [--boot-only]
// `--boot-only` stops after the title (about 20 s): enough to compare the memory a build holds at rest. Writes <out>/perf-<label>.json and prints a
// table. Needs the playwright package.
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");
const lib = require("./smoke_lib.cjs");

const arg = (name, fallback) => { const i = process.argv.indexOf(`--${name}`); return i > 0 && i + 1 < process.argv.length ? process.argv[i + 1] : fallback; };
const flag = (name) => process.argv.includes(`--${name}`);
const root = path.resolve(arg("build", path.join(__dirname, "..", "build", "web")));
const outDir = path.resolve(arg("out", path.join(__dirname, "..", "build", "perf")));
const label = arg("label", "web");
const seconds = parseFloat(arg("seconds", "12"));
const [vw, vh] = arg("viewport", "1280x720").split("x").map(Number);
const bootOnly = flag("boot-only");
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream" };

const server = http.createServer((req, res) => {
	const file = path.join(root, decodeURIComponent(req.url.split("?")[0]).replace(/^\/$/, "/index.html"));
	if (!file.startsWith(root) || !fs.existsSync(file)) { res.writeHead(404).end(); return; }
	const headers = { "Content-Type": types[path.extname(file)] || "application/octet-stream" };
	res.writeHead(200, headers);
	fs.createReadStream(file).pipe(res);
});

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

// Runs before the game's own scripts. Every frame of the game's main loop is kept as [start, time spent in the callback]; a PerformanceObserver
// keeps the long tasks. Both are read by time window from the page, so a phase is whatever was recorded between two marks.
const probeScript = () => {
	const probe = { frames: [], longtasks: [] };
	window.__perf = probe;
	const raf = window.requestAnimationFrame;
	window.requestAnimationFrame = function (callback) {
		return raf.call(window, (timestamp) => {
			const start = performance.now();
			try { return callback(timestamp); } finally { probe.frames.push([start, performance.now() - start]); }
		});
	};
	try {
		new PerformanceObserver((list) => { for (const e of list.getEntries()) probe.longtasks.push([e.startTime, e.duration]); }).observe({ entryTypes: ["longtask"] });
	} catch (e) { /* no long task support: the column stays empty */ }
};

const pct = (sorted, p) => sorted.length ? sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * p))] : null;
const round = (x, d = 1) => x === null || x === undefined ? null : Math.round(x * 10 ** d) / 10 ** d;
function frameStats(frames, longtasks) {
	const intervals = [];
	for (let i = 1; i < frames.length; i++) intervals.push(frames[i][0] - frames[i - 1][0]);
	const work = frames.map((f) => f[1]);
	const si = [...intervals].sort((a, b) => a - b);
	const sw = [...work].sort((a, b) => a - b);
	const span = frames.length > 1 ? (frames[frames.length - 1][0] - frames[0][0]) / 1000 : 0;
	return {
		frames: frames.length, seconds: round(span, 1), fps: span > 0 ? round((frames.length - 1) / span) : null,
		intervalMean: round(intervals.reduce((a, b) => a + b, 0) / Math.max(1, intervals.length)), intervalP50: round(pct(si, 0.5)), intervalP95: round(pct(si, 0.95)),
		intervalP99: round(pct(si, 0.99)), intervalMax: round(si[si.length - 1] ?? null), over20ms: si.filter((x) => x > 20).length, over34ms: si.filter((x) => x > 34).length,
		workMean: round(work.reduce((a, b) => a + b, 0) / Math.max(1, work.length), 2), workP95: round(pct(sw, 0.95), 2), workMax: round(sw[sw.length - 1] ?? null),
		longtasks: longtasks.length, longtaskMs: round(longtasks.reduce((a, b) => a + b[1], 0)), longtaskMax: round(Math.max(0, ...longtasks.map((t) => t[1]))),
	};
}

// Linux: the proportional set size of each Chromium process (their ids come from the browser's own process list), in MB, by type. Elsewhere
// (no /proc) null.
async function processMemory(browserSession) {
	if (!fs.existsSync("/proc/self/smaps_rollup")) return null;
	try {
		const by = {};
		for (const info of (await browserSession.send("SystemInfo.getProcessInfo")).processInfo) {
			try {
				const pss = Number((fs.readFileSync(`/proc/${info.id}/smaps_rollup`, "utf8").match(/^Pss:\s+(\d+) kB/m) || [0, 0])[1]) / 1024;
				by[info.type] = (by[info.type] || 0) + pss;
			} catch (e) { /* the process ended or cannot be read */ }
		}
		const total = Object.values(by).reduce((a, b) => a + b, 0);
		const renderer = by.renderer || 0;
		const gpu = by.GPU || by["gpu-process"] || 0;
		return { total: round(total), renderer: round(renderer), gpu: round(gpu), other: round(total - renderer - gpu) };
	} catch (e) {
		return null;
	}
}

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const base = `http://127.0.0.1:${server.address().port}/?test_hooks`;
	const browser = await chromium.launch({ headless: !flag("headed"), args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: vw, height: vh } });
	const cdp = await page.context().newCDPSession(page);
	await cdp.send("Performance.enable");
	const browserSession = await browser.newBrowserCDPSession();
	await page.addInitScript(probeScript);
	let logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const hook = (name, ...args) => page.evaluate(([n, a]) => window.sweclockersTest[n](...a), [name, args]);
	const press = async (key, wait = 150) => { await page.keyboard.press(key); await sleep(wait); };
	const now = () => page.evaluate(() => performance.now());

	const memory = async () => {
		const [pageSide, metrics] = await Promise.all([
			page.evaluate(() => ({
				wasmMB: typeof engine !== "undefined" && engine.rtenv && engine.rtenv.HEAPU8 ? engine.rtenv.HEAPU8.length / 1048576 : null,
				jsHeapMB: performance.memory ? performance.memory.usedJSHeapSize / 1048576 : null,
			})),
			cdp.send("Performance.getMetrics"),
		]);
		const m = Object.fromEntries(metrics.metrics.map((x) => [x.name, x.value]));
		const out = { wasmMB: round(pageSide.wasmMB), jsHeapMB: round(m.JSHeapUsedSize / 1048576), procMB: await processMemory(browserSession) };
		return out;
	};

	const memoryText = (m) => `wasm ${m.wasmMB} MB, js ${m.jsHeapMB} MB${m.procMB ? `, renderer ${m.procMB.renderer} MB, gpu ${m.procMB.gpu} MB` : ""}`;
	const results = [];
	// Runs `work`, then keeps the frames and long tasks that fell inside it, and the memory after it.
	const phase = async (name, work) => {
		const t0 = await now();
		const errors0 = errors.length;
		let note = "";
		try { note = (await work()) || ""; } catch (e) { note = `stopped: ${String(e).split("\n")[0]}`; }
		const t1 = await now();
		const win = await page.evaluate(([a, b]) => ({ frames: window.__perf.frames.filter((f) => f[0] >= a && f[0] <= b), longtasks: window.__perf.longtasks.filter((t) => t[0] >= a && t[0] <= b) }), [t0, t1]);
		const entry = { phase: name, note, consoleErrors: errors.length - errors0, ...frameStats(win.frames, win.longtasks), memory: await memory() };
		results.push(entry);
		console.log(`${name.padEnd(22)} ${String(entry.fps).padStart(5)} fps  interval p50 ${String(entry.intervalP50).padStart(5)} p95 ${String(entry.intervalP95).padStart(5)} max ${String(entry.intervalMax).padStart(6)} ms  work mean ${String(entry.workMean).padStart(5)} p95 ${String(entry.workP95).padStart(5)} ms  long tasks ${entry.longtasks}  | ${memoryText(entry.memory)} ${note}${entry.consoleErrors ? ` [${entry.consoleErrors} console errors in this phase]` : ""}`);
		return entry;
	};

	console.log(`perf_web: ${root} at ${vw}x${vh}, ${seconds} s a phase`);
	await page.goto("about:blank");
	await sleep(1000);
	const blank = await memory();
	console.log(`blank page (the browser alone): ${memoryText(blank)}`);
	const navigated = Date.now();
	await page.goto(base);

	// 1. Boot: from the navigation to [S2] ready, then the audio warm-up and the title, with nothing pressed.
	let readyMs = null;
	let warmedMs = null;
	let warmLine = null;
	const bootMemory = { blank };
	await phase("boot to title", async () => {
		await waitFor(logs, "[S2] ready", 90000);
		readyMs = Date.now() - navigated;
		bootMemory.ready = await memory();
		await waitFor(logs, "[S10] warmed", 20000);
		warmLine = logs.find((l) => l.startsWith("[S10] warmed")) || null;
		warmedMs = warmLine ? Date.now() - navigated : null;
		await sleep(2000);
		return `ready after ${readyMs} ms${warmLine ? `, ${warmLine}` : ", no warm-up line"}`;
	});
	bootMemory.settled = await memory();
	await phase("title, idle", () => sleep(seconds * 500));
	if (bootOnly) {
		const report = { label, build: root, viewport: [vw, vh], readyMs, warmedMs, warmLine, bootMemory, results };
		fs.writeFileSync(path.join(outDir, `perf-${label}.json`), JSON.stringify(report, null, 1));
		await browser.close();
		server.close();
		return;
	}

	// 2. A new game: the first key unlocks audio, A takes "Nytt spel".
	await press("Shift", 600);
	await phase("title, music playing", () => sleep(seconds * 500));
	await press("z", 400);
	await waitFor(logs, "[S11] game", 8000);
	await sleep(1500);
	await phase("thread (Startsidan)", async () => {
		for (let i = 0; i < 4; i++) { await page.keyboard.down("ArrowRight"); await sleep(seconds * 125); await page.keyboard.up("ArrowRight"); await page.keyboard.down("ArrowLeft"); await sleep(seconds * 125); await page.keyboard.up("ArrowLeft"); }
	});

	// 3. The world map: the street in front of Startsidan, then walking its roads with the camera scrolling.
	const map = lib.loadRoom("MAP");
	const s1door = lib.doorTo(map, "S1");
	const front = [s1door.x, s1door.y + 1];
	await hook("teleport", "MAP", front[0], front[1], 0, 1);
	await sleep(1500);
	await phase("world map, walking", async () => {
		const legs = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"];
		const end = Date.now() + seconds * 1000;
		for (let i = 0; Date.now() < end; i++) { const key = legs[i % 4]; await page.keyboard.down(key); await sleep(700); await page.keyboard.up(key); }
	});

	// V8: the same laps on the Turbostolen (boss 2's first clear hands it over, switched on): twice the tiles a second, so the camera scrolls twice as fast.
	await hook("clearBoss", 2);
	await hook("teleport", "MAP", front[0], front[1], 0, 1);
	await sleep(1500);
	await phase("world map, riding the Turbostolen", async () => {
		const legs = ["ArrowUp", "ArrowRight", "ArrowDown", "ArrowLeft"];
		const end = Date.now() + seconds * 1000;
		for (let i = 0; Date.now() < end; i++) { const key = legs[i % 4]; await page.keyboard.down(key); await sleep(700); await page.keyboard.up(key); }
	});

	// A fight that a phase left running (a teleport does not end an encounter, and a request made while one runs is ignored): play it out with A.
	const finishFight = async () => {
		for (let end = Date.now() + 120000; Date.now() < end && !logs.some((l) => l.startsWith("[S4] done")); ) await press("z", 400);
		await sleep(1500);
	};

	// 4. A battle (the 64x64 sprites, the plates), played with A: attack, wait, attack.
	logs.length = 0;
	await hook("battle", "bot_spam", 2, true);
	await waitFor(logs, "[S4] mode battle", 15000);
	await sleep(2500);
	await phase("battle", async () => {
		const end = Date.now() + seconds * 1000;
		while (Date.now() < end) { await press("z", 600); }
	});
	await finishFight();
	await hook("teleport", "MAP", front[0], front[1], 0, 1);
	await sleep(2500);

	// 4b. A boss battle (Beigetornet, the first of the four), played with A: attack, wait, attack.
	logs.length = 0;
	await hook("battle", "boss_beige", 1, true);
	if (!(await waitFor(logs, "[S4] mode battle", 15000))) console.log("note: the boss battle did not start");
	await sleep(2500);
	await phase("boss battle (B1)", async () => {
		const end = Date.now() + seconds * 1000;
		while (Date.now() < end) { await press("z", 600); }
	});
	await finishFight();
	await hook("teleport", "MAP", front[0], front[1], 0, 1);
	await sleep(2500);

	// 4c. Fridge Doom (docs/GDD-tech.md section 36): the raycaster on Kylskåpet's door, walking, turning and firing on page 1, then switched off
	// from its own pause box (Esc, then down and A once its short line has typed out; an A before that would take Fortsätt).
	logs.length = 0;
	await hook("miniDoom", "p1");
	if (!(await waitFor(logs, "[S4] mode mini_doom", 15000))) console.log("note: fridge Doom did not start");
	await sleep(2500);
	await phase("fridge Doom (p1)", async () => {
		await page.keyboard.down("z");
		const end = Date.now() + seconds * 1000;
		for (let i = 0; Date.now() < end; i++) {
			await page.keyboard.down("ArrowUp"); await sleep(700); await page.keyboard.up("ArrowUp");
			const turn = i % 3 === 2 ? "ArrowLeft" : "ArrowRight";
			await page.keyboard.down(turn); await sleep(350); await page.keyboard.up(turn);
		}
		await page.keyboard.up("z");
		logs.length = 0;
		await hook("doomState");
		await sleep(300);
		return (logs.find((l) => l.startsWith("[MD] state")) || "").replace("[MD] state ", "");
	});
	for (let end = Date.now() + 30000; Date.now() < end && !logs.some((l) => l.startsWith("[S4] done")); ) {
		await press("Escape", 1500); await press("ArrowDown", 200); await press("z", 2000);
	}
	await hook("teleport", "MAP", front[0], front[1], 0, 1);
	await sleep(2500);

	// 5. The dormant boss stages: B1 from its door running right and jumping, B4 in its arena.
	for (const [id, from] of [["B1", ""], ["B4", "arena"]]) {
		logs.length = 0;
		await hook("stage", id, from);
		if (!(await waitFor(logs, `[S7] begin ${id}`, 20000))) console.log(`note: stage ${id} did not begin`);
		await sleep(3500);
		await phase(`stage ${id}${from ? " (arena)" : ""}`, async () => {
			await page.keyboard.down("ArrowRight");
			const end = Date.now() + seconds * 1000;
			while (Date.now() < end) { await page.keyboard.down("Space"); await sleep(450); await page.keyboard.up("Space"); await sleep(300); await press("z", 100); }
			// a stage that is still running ignores the next request: go on until it is cleared or lost (the mascot only runs and jumps)
			for (let more = Date.now() + 90000; Date.now() < more && !logs.some((l) => l.startsWith("[S4] done")); ) { await page.keyboard.down("Space"); await sleep(450); await page.keyboard.up("Space"); await sleep(300); await press("z", 100); }
			await page.keyboard.up("ArrowRight");
		});
		await hook("teleport", "MAP", front[0], front[1], 0, 1);
		await sleep(2500);
	}

	// 6. Scene churn: a mode loaded and freed twenty times, to see whether memory keeps growing. A stage that is still running cannot be ended
	// from outside (the mascot only runs and jumps), and it would make every fight request here be ignored, so the churn starts on a fresh page.
	logs.length = 0;
	await page.goto(`${base}&new_game`);
	await waitFor(logs, "[S2] ready", 90000);
	await press("Shift", 600);
	await sleep(3000);
	const before = await memory();
	const done = count(logs, "[S4] done");
	await phase("churn (20 fights)", async () => {
		for (let i = 1; i <= 20; i++) {
			await hook("fight");
			await waitFor(logs, "[S4] done", 15000, done + i);
			await sleep(800);
		}
	});
	const churn = results[results.length - 1];
	churn.note = `wasm ${before.wasmMB} -> ${churn.memory.wasmMB} MB, js ${before.jsHeapMB} -> ${churn.memory.jsHeapMB} MB${before.procMB && churn.memory.procMB ? `, renderer ${before.procMB.renderer} -> ${churn.memory.procMB.renderer} MB` : ""}`;
	console.log(`  churn: ${churn.note}`);

	// 7. The first start of each tune: the time of the call and the longest gap between two frames in the half second after it.
	await hook("teleport", "S1", 3, 8, 0, -1);
	await sleep(1500);
	const ids = fs.readFileSync(path.join(__dirname, "..", "data", "audio_music.csv"), "utf8").trim().split("\n").slice(1).map((l) => l.split(",")[0]);
	const tunes = [];
	for (const id of ids) {
		const t0 = await now();
		const took = await page.evaluate((tune) => { const a = performance.now(); window.sweclockersTest.music(tune); return performance.now() - a; }, id);
		await sleep(500);
		const t1 = await now();
		const frames = await page.evaluate(([a, b]) => window.__perf.frames.filter((f) => f[0] >= a && f[0] <= b), [t0, t1]);
		const gaps = frames.slice(1).map((f, i) => f[0] - frames[i][0]);
		tunes.push({ id, callMs: round(took), worstFrameGapMs: round(Math.max(0, ...gaps)) });
		await sleep(150);
	}
	const calls = tunes.map((t) => t.callMs).sort((a, b) => a - b);
	console.log(`first start of ${tunes.length} tunes: call ${calls[0]} to ${calls[calls.length - 1]} ms (median ${calls[Math.floor(calls.length / 2)]}); worst frame gap ${Math.max(...tunes.map((t) => t.worstFrameGapMs))} ms`);
	console.log(tunes.map((t) => `  ${t.id.padEnd(14)} call ${String(t.callMs).padStart(6)} ms, worst gap ${String(t.worstFrameGapMs).padStart(6)} ms`).join("\n"));

	// 8. The Moderator chase, on a page of its own (a new game, as tools/smoke_s16_web.cjs starts it): the second entry to the derail house O1,
	// then standing still until he catches the player (3 s) and the ban notice. The way out of O1 is planned from its room file.
	const closeBox = async () => { await press("z", 350); await press("z", 350); };
	const o1 = lib.doorTo(map, "O1");
	logs.length = 0;
	await page.goto(`${base}&log_steps&new_game`);
	await waitFor(logs, "[S2] ready", 90000);
	await press("Shift", 600);
	await hook("addLikes", 180);
	await hook("teleport", "MAP", o1.x, o1.y + 1, 0, -1);
	await sleep(500);
	logs.length = 0;
	await page.keyboard.down("ArrowUp"); await sleep(300); await page.keyboard.up("ArrowUp"); await sleep(400);
	await waitFor(logs, "[S2] room O1", 6000);
	await sleep(1500);
	await closeBox();
	const o1room = lib.loadRoom("O1");
	const o1exit = lib.doorTo(o1room, "MAP");
	await lib.goTo(page, logs, [o1exit.x, o1exit.y]);
	await sleep(1500);
	await page.keyboard.down("ArrowUp"); await sleep(300); await page.keyboard.up("ArrowUp");
	await sleep(1500);
	await phase("Moderator chase", async () => {
		await closeBox();
		if (!(await waitFor(logs, "[S16] chase started", 8000))) return "the chase did not start";
		await waitFor(logs, "[S4] mode ban", 12000);
		await sleep(2500);
		await press("z", 500);
		await waitFor(logs, "[S4] done", 8000);
	});

	const report = { label, build: root, viewport: [vw, vh], readyMs, warmedMs, warmLine, bootMemory, results, tunes, consoleErrors: errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e)) };
	fs.writeFileSync(path.join(outDir, `perf-${label}.json`), JSON.stringify(report, null, 1));
	console.log(`console errors: ${report.consoleErrors.length}${report.consoleErrors.length ? ` (${report.consoleErrors[0]})` : ""}\nwrote ${path.join(outDir, `perf-${label}.json`)}`);
	await browser.close();
	server.close();
})().catch((e) => { console.error(e); process.exit(1); });
