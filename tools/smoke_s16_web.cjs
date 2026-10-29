// Web smoke test for S16, the Moderator: serves build/web, loads it in Chromium and plays the chase with the keyboard. The test hooks
// (`?test_hooks`) put the player on a tile and hand over Likes; every step after that is a real key press. It checks the first entry
// to the derail house O1 (it works, and the Moderator warns), the second (the post is moved, the player stands at the house's landing
// tile on the map, he appears), a catch (the ban notice, 40 percent of the Likes gone, a wake-up at the Kaffemaskin, the warning
// cleared), the warning again, an escape through the other derail house (the first escape pays 30 Points), and Stortrollet's door
// (1.3.0: the first time there he stops the player and chases them from O3's landing; after the escape the door takes them in). The walks are planned
// from the room files and `data/derail_landings.csv` (tools/smoke_lib.cjs). The ban notice is a new screen, so it takes a
// screenshot in its first frame, and another a moment later. Screenshots go to the output directory.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s16_web.cjs [outdir]   (needs the playwright package)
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
		await sleep(50);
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
	const lastRoom = () => {
		const line = logs.filter((l) => l.startsWith("[S2] room")).pop() || "";
		const m = line.match(/^\[S2\] room (\S+) \((\d+), (\d+)\)/);
		return m ? { id: m[1], x: parseInt(m[2], 10), y: parseInt(m[3], 10) } : null;
	};
	const lastState = () => {
		const line = logs.filter((l) => l.startsWith("[S6] state")).pop() || "";
		const m = line.match(/likes=(\d+) points=(\d+) hp=(\d+) rank=(\d+) room=(\S+)/);
		return m ? { likes: +m[1], points: +m[2], hp: +m[3], rank: +m[4], room: m[5] } : null;
	};
	// A box: the first press of A types it out at once, the next one closes it.
	const closeBox = async () => { await press("z", 350); await press("z", 350); };
	// Walks `tiles` (the tile the player stands on first) with held keys, as a player does: the key of the step after next goes down
	// part-way through the step the player is on, because a key still held when a step ends takes one more step the same way. A tile is
	// reached when its `[S2] step` line is logged.
	const runPath = async (tiles) => {
		const keys = { "0,-1": "ArrowUp", "0,1": "ArrowDown", "-1,0": "ArrowLeft", "1,0": "ArrowRight" };
		const keyOf = (i) => keys[`${tiles[i + 1][0] - tiles[i][0]},${tiles[i + 1][1] - tiles[i][1]}`];
		const arrived = (i) => waitFor(logs, `[S2] step (${tiles[i][0]}, ${tiles[i][1]})`, 2000);
		let held = keyOf(0);
		await page.keyboard.down(held);
		for (let i = 1; i < tiles.length - 1; i++) {
			if (i > 1 && !(await arrived(i - 1))) break;
			await sleep(40); // the held key is read at the end of the step to tiles[i], so any moment before it will do
			const next = keyOf(i);
			if (next !== held) { await page.keyboard.up(held); await page.keyboard.down(next); held = next; }
		}
		await arrived(tiles.length - 1);
		await page.keyboard.up(held);
	};

	const map = lib.loadRoom("MAP");
	const landings = Object.fromEntries(lib.readCsv("derail_landings.csv").map((r) => [r.house, { x: +r.col, y: +r.row }]));
	const o1 = lib.doorTo(map, "O1");
	const o2 = lib.doorTo(map, "O2");
	const o3 = lib.doorTo(map, "O3");
	// The key press that walks into the front door of O1 from the tile below it (a derail door is a front door on the map).
	const enterO1 = async () => {
		await hook("teleport", "MAP", o1.x, o1.y + 1, 0, -1);
		await sleep(500);
		logs.length = 0;
		await walk("ArrowUp", 300);
	};
	// From inside O1 back out through its one door to the map, in front of the house.
	const leaveO1 = async () => {
		const at = lastRoom();
		const o1room = lib.loadRoom("O1");
		const exit = lib.doorTo(o1room, "MAP");
		const tiles = lib.planPath(o1room, [at.x, at.y], [exit.x, exit.y]);
		await runPath(tiles);
		await sleep(1200);
	};

	// 1. A new game, 200 Likes, and the first entry to O1: it works as a front door, and the Moderator warns.
	await page.goto(`${base}&new_game`);
	expect(await waitFor(logs, "[S2] ready"), "game booted and printed [S2] ready");
	await press("Shift"); // first key press: unlocks audio, moves nothing
	await hook("addLikes", 200 - lib.likes()); // 200 Likes whatever START_LIKES is: the ban takes 40 percent of them
	await enterO1();
	expect(await waitFor(logs, "[S2] room O1", 5000), "the first entry to O1 takes the player in");
	await sleep(1500);
	await shot("s16-1-warning.png");
	await closeBox();

	// 2. The second one: the post is moved, and the player stands at the house's landing tile on the map, with him on the screen.
	await leaveO1();
	logs.length = 0;
	await walk("ArrowUp", 300);
	await sleep(1500);
	await shot("s16-2-moved.png");
	expect(!logs.some((l) => l.startsWith("[S2] room")), "the second entry does not take the player through");
	await closeBox();
	expect(await waitFor(logs, "[S16] chase started", 6000), "the post is moved and the chase starts");
	const front = lastRoom();
	expect(front !== null && front.id === "MAP" && front.x === landings.O1.x && front.y === landings.O1.y, `the player stands on the map at O1's landing tile (${JSON.stringify(front)})`);
	await sleep(300);
	await shot("s16-3-chase.png");

	// 3. Standing still: caught, the hammer, the ban notice (a new screen: its first frame), A, and the wake-up.
	logs.length = 0;
	expect(await waitFor(logs, "[S4] mode ban", 12000), "a player who stands still is banned");
	await shot("s16-4-ban-first-frame.png");
	await sleep(900);
	await shot("s16-4-ban.png");
	await press("z", 300);
	expect(await waitFor(logs, "[S4] done", 8000), "the notice answers A and the encounter is over");
	await sleep(1500); // the autosave logs the state
	const woke = lastState();
	expect(woke !== null && woke.likes === 120 && woke.room === "S1", `a ban costs 40 percent of 200 Likes and wakes the player at the Kaffemaskin (${JSON.stringify(woke)})`);
	await shot("s16-5-woke.png");

	// 4. The warning again, then an escape through the other derail house: the first escape pays 30 Points.
	await enterO1();
	expect(await waitFor(logs, "[S2] room O1", 5000), "after a ban the next entry works again");
	await sleep(1200);
	await closeBox();
	await leaveO1();
	await walk("ArrowUp", 300);
	await sleep(1200);
	logs.length = 0;
	await closeBox();
	expect(await waitFor(logs, "[S16] chase started", 6000), "and the next one starts a chase");
	logs.length = 0;
	// from the landing to the front door of O2: the plan is a shortest walk, which `check_s16` holds to win by the escape margin
	const run = lib.planPath(map, [landings.O1.x, landings.O1.y], [o2.x, o2.y]);
	expect(run !== null, `there is a way from O1's landing to O2's front door (${run && run.length} tiles)`);
	await runPath(run);
	expect(await waitFor(logs, "[S16] chase ended building", 6000), "walking into the other derail house ends the chase");
	await sleep(1800);
	await shot("s16-6-escape.png");
	const inside = lastRoom();
	expect(inside !== null && inside.id === "O2", `the player is in O2 (${JSON.stringify(inside)})`);
	await closeBox();
	await sleep(1500);
	await hook("state");
	await sleep(300);
	const after = lastState();
	expect(after !== null && after.points >= 30, `the first escape pays 30 Points (${JSON.stringify(after)})`);

	// 5. Stortrollet's door, the first time: he stops the player there (his line is new text on the map, so a screenshot), throws them
	// out to O3's landing with the door locked, and after the escape the door takes them in. The reward's box is still up first.
	await closeBox();
	await hook("teleport", "MAP", o3.x, o3.y + 1, 0, -1);
	await sleep(500);
	logs.length = 0;
	await walk("ArrowUp", 300);
	await sleep(1500);
	await shot("s16-7-guard.png");
	expect(!logs.some((l) => l.startsWith("[S2] room O3")), "the first time at Stortrollet's door the player does not get in");
	await closeBox();
	expect(await waitFor(logs, "[S16] chase started", 6000), "and the Moderator chases them");
	const guarded = lastRoom();
	expect(guarded !== null && guarded.id === "MAP" && guarded.x === landings.O3.x && guarded.y === landings.O3.y, `the player stands at O3's landing tile (${JSON.stringify(guarded)})`);
	await sleep(300);
	await shot("s16-8-guard-chase.png");
	logs.length = 0;
	const away = lib.planPath(map, [landings.O3.x, landings.O3.y], [o2.x, o2.y]);
	expect(away !== null, `there is a way from O3's landing to O2's front door (${away && away.length} tiles)`);
	await runPath(away);
	expect(await waitFor(logs, "[S16] chase ended building", 6000), "walking into O2 ends the chase");
	await sleep(1500);
	await closeBox();
	await hook("teleport", "MAP", o3.x, o3.y + 1, 0, -1);
	await sleep(500);
	logs.length = 0;
	await walk("ArrowUp", 300);
	expect(await waitFor(logs, "[S2] room O3", 5000), "after one chase Stortrollet's door takes the player in");
	await sleep(1200);
	await shot("s16-9-o3.png");

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
