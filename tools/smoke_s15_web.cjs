// Web smoke test for S15, the world map: serves build/web, loads it in Chromium and walks the map with the keyboard. The test hooks
// (`?test_hooks`) put the player on a tile; every step after that is a real key press. It checks that the camera follows (the
// `[S15] camera` lines), that a town's name is said when the player walks into it (`[S15] region`), that a building's door leads to
// the thread and the way out leaves the player in front of the building, that a shut barrier holds the player, that the
// cable tangles fight, and that a reload puts the player back on the map. Screenshots go to the output directory.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s15_web.cjs [outdir]   (needs the playwright package)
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

async function waitFor(logs, text, ms = 60000, count = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (logs.filter((l) => l.includes(text)).length >= count) return true;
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
	const shot = (name) => page.screenshot({ path: path.join(outDir, name) });
	const hook = (name, ...args) => page.evaluate(([n, a]) => window.sweclockersTest[n](...a), [name, args]);
	const press = async (key, wait = 150) => { await page.keyboard.press(key); await sleep(wait); };
	// Holds a direction for `ms`, then lets the started step finish.
	const walk = async (key, ms) => { await page.keyboard.down(key); await sleep(ms); await page.keyboard.up(key); await sleep(400); };
	const lastStep = () => {
		const line = logs.filter((l) => /^\[S2\] step \(/.test(l)).pop() || "";
		const m = line.match(/\((\d+), (\d+)\)/);
		return m ? [parseInt(m[1], 10), parseInt(m[2], 10)] : null;
	};
	const lastCamera = () => {
		const line = logs.filter((l) => l.startsWith("[S15] camera")).pop() || "";
		const m = line.match(/\((-?\d+), (-?\d+)\)/);
		return m ? [parseInt(m[1], 10), parseInt(m[2], 10)] : null;
	};
	const lastRoom = () => {
		const line = logs.filter((l) => l.startsWith("[S2] room")).pop() || "";
		const m = line.match(/^\[S2\] room (\S+) \((\d+), (\d+)\)/);
		return m ? { id: m[1], x: parseInt(m[2], 10), y: parseInt(m[3], 10) } : null;
	};

	// Places of the 90 x 64 map, read from the files the game reads (tools/smoke_lib.cjs): the street in front of Startsidan's door, the
	// street of Fyndtrådar's pinned thread, the Medlem barrier of the road north, and the cable tangles of the field A.
	const map = lib.loadRoom("MAP");
	const s1door = lib.doorTo(map, "S1");
	const f1door = lib.doorTo(map, "F1");
	const barrier = [...map.doors.entries()].map(([k, d]) => ({ x: +k.split(",")[0], y: +k.split(",")[1], ...d })).find((d) => d.kind === "barrier" && d.gate.includes("GATE_RANK_STATIONARA"));
	const street = [s1door.x, s1door.y + 2];  // the street one tile south of the front of Startsidan
	const tangles = lib.readCsv("map_regions.csv").find((r) => r.zone_id === "FIELD_A");

	// 1. A new game, then the map: the player in front of Startsidan, the camera on them.
	await page.goto(`${base}&new_game`);
	expect(await waitFor(logs, "[S2] ready"), "game booted and printed [S2] ready");
	await press("Shift"); // first key press: unlocks audio, moves nothing
	await hook("teleport", "MAP", s1door.x, s1door.y + 1, 0, 1);
	expect(await waitFor(logs, "[S15] region S", 5000), "entering the map in Startsidan says the town");
	await sleep(1200);
	await shot("s15-1-map-start.png");

	// 2. Walk onto the street and east: the camera follows, and the tile steps are the room's.
	await walk("ArrowDown", 100);
	expect(JSON.stringify(lastStep()) === JSON.stringify([s1door.x, s1door.y + 2]), `one step down is the street in front of the front (${JSON.stringify(lastStep())})`);
	logs.length = 0;
	await walk("ArrowRight", 1100);
	let at = lastStep();
	await hook("cameraNow");
	await sleep(200);
	let cam = lastCamera();
	expect(at !== null && at[0] >= s1door.x + 3, `holding right walks east along the street (${JSON.stringify(at)})`);
	// The bottom of the map holds the camera back, so only the column is exact.
	expect(cam !== null && at !== null && cam[0] === at[0] * 16 - 144 && cam[1] >= 0 && cam[1] <= at[1] * 16 - 80, `the camera follows the player: column 9 of the screen, never past row 5 (${JSON.stringify(cam)})`);
	await shot("s15-2-road-east.png");

	// 3. Fyndtrådar: the town's name when the player walks in from the street.
	logs.length = 0;
	const f = lib.readCsv("map_regions.csv").find((r) => r.room === "MAP" && r.area === "F" && r.zone === "");
	await hook("teleport", "MAP", +f.col - 3, s1door.y + 2, 1, 0);
	await sleep(300);
	logs.length = 0;
	await walk("ArrowRight", 1000);
	expect(await waitFor(logs, "[S15] region F", 3000), "walking east into Fyndtrådar says the town");
	await sleep(500);
	await shot("s15-3-town-name.png");

	// 4. A building's door: the front door of Fyndtrådar's pinned thread leads into the thread, one tile in from its door, and the way out
	// puts the player on the street in front of the building, facing away from it.
	logs.length = 0;
	await hook("teleport", "MAP", f1door.x, f1door.y + 1, 0, -1);
	await sleep(300);
	logs.length = 0;
	await walk("ArrowUp", 300);
	await sleep(1200);
	const f1 = lib.loadRoom("F1");
	const f1exit = lib.doorTo(f1, "MAP");
	const inside = lastRoom();
	expect(inside !== null && inside.id === "F1" && inside.x === f1exit.x && inside.y === f1exit.y - 1, `the front door leads into the thread, one tile in from its door (${JSON.stringify(inside)})`);
	await shot("s15-4-door-inside.png");
	logs.length = 0;
	await walk("ArrowDown", 300);
	await sleep(1200);
	const outside = lastRoom();
	expect(outside !== null && outside.id === "MAP" && outside.x === f1door.x && outside.y === f1door.y + 1, `the way out puts the player on the street in front of the door (${JSON.stringify(outside)})`);
	expect(await waitFor(logs, "[S15] region F", 2000), "and the player is in Fyndtrådar");
	await shot("s15-4-door-partner.png");

	// 5. A shut barrier (Medlem, on the road north of the town): the player stays.
	await hook("teleport", "MAP", barrier.x, barrier.y + 1, 0, -1);
	await sleep(400);
	logs.length = 0;
	await walk("ArrowUp", 350);
	await sleep(800);
	expect(lastStep() === null, `a shut barrier holds the player on the road (${JSON.stringify(lastStep())})`);
	await shot("s15-5-barrier-shut.png");
	await press("z", 400);
	await press("z", 400);
	await press("z", 400);

	// 6. The cable tangles of the field north of Startsidan: visible, and they fight.
	const road = [+tangles.col + 8, +tangles.row + +tangles.h + 1];  // the road R3 where it enters the field from the south
	await hook("teleport", "MAP", road[0], road[1], 0, -1);
	await sleep(400);
	logs.length = 0;
	await walk("ArrowUp", 900);
	await shot("s15-6-tangles.png");
	for (let i = 0; i < 70 && !logs.some((l) => l.startsWith("[S2] encounter")); i++) {
		await walk(i % 2 === 0 ? "ArrowDown" : "ArrowUp", 260);
	}
	expect(logs.some((l) => l.startsWith("[S2] encounter") && l.includes("FIELD_A")), "a wild fight comes on the tangles, in zone FIELD_A");

	// 7. Reload: the player comes back on the map with the camera on them.
	await sleep(3000);
	logs = [];
	await page.goto(`${base}&new_game`);
	await waitFor(logs, "[S2] ready");
	await press("Shift");
	await hook("teleport", "MAP", s1door.x, s1door.y + 2, 0, -1);
	await sleep(2500); // the browser copies user:// to IndexedDB after the write
	logs = [];
	await page.goto(`${base}&continue`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted again after the reload");
	await press("Shift");
	await sleep(800);
	const back = lastRoom();
	expect(back !== null && back.id === "MAP", `a reload puts the player back on the map (${JSON.stringify(back)})`);
	await shot("s15-7-after-reload.png");

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
