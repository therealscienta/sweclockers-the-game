// Web smoke test for V8, the Turbostolen (docs/GDD-tech.md section 31): serves build/web, loads it in Chromium (`?new_game&test_hooks&log_steps`)
// and rides. Boss 2 is cleared by the page's hook (the silent path: no encounter, so no PM), which hands the chair over switched on. On the
// longest straight road of the map, found in data/rooms/MAP.txt and not named here, it holds ArrowRight for the same time on the chair, with the
// chair switched off in the bag (B, the arrows to its key row, A) and on again, and counts the steps the game logs: the chair has to cover about
// twice the tiles. Then it walks into the first cut, which is shut before boss 2 and open after it, and into the bag of a game with no chair.
// The game logs `[S2] step` and `[S9] bag` lines, so the test waits on those and not on a clock. Screenshots go to the output directory.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_ride_web.cjs [outdir]   (needs the playwright package)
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
const sleep = lib.sleep;
const HOLD_MS = 1400;

// The longest straight run of road on the map ([x, y] of its first tile and its length), from the data the game reads.
function longestRoad(map) {
	let best = { x: 0, y: 0, length: 0 };
	map.grid.forEach((row, y) => {
		let run = 0;
		for (let x = 0; x <= row.length; x++) {
			if (row[x] === "R" && !map.objects.has(`${x},${y}`) && !map.doors.has(`${x},${y}`)) {
				run++;
				if (run > best.length) best = { x: x - run + 1, y, length: run };
			} else run = 0;
		}
	});
	return best;
}

// The first cut of the map: a barrier door whose gate asks for the chair. Its lane runs down from the road tile above its first cell.
function firstCut(map) {
	const cells = [...map.doors.values()].filter((d) => d.kind === "barrier" && d.gate.includes("item:")).map((d) => [+d.col, +d.row]);
	cells.sort((a, b) => a[1] - b[1] || a[0] - b[0]);
	const [x, y] = cells[0];
	return { x, y, above: [x, y - 1], cells };
}

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const url = `http://127.0.0.1:${server.address().port}/?log_steps&test_hooks&new_game`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const press = async (key, wait = 200) => { await page.keyboard.press(key, { delay: 100 }); await sleep(wait); };
	const shot = (name) => page.screenshot({ path: path.join(outDir, `ride-${name}.png`) });
	const hook = (name, ...args) => page.evaluate(([n, a]) => window.sweclockersTest[n](...a), [name, args]);
	const waitFor = async (text, ms = 60000) => {
		const end = Date.now() + ms;
		while (Date.now() < end) {
			if (logs.some((l) => l.includes(text))) return true;
			await sleep(100);
		}
		return false;
	};
	const bag = async () => {
		const before = logs.length;
		await hook("bagState");
		for (let i = 0; i < 30; i++) {
			const line = logs.slice(before).find((l) => l.startsWith("[S9] bag"));
			if (line) return line;
			await sleep(50);
		}
		return "";
	};
	const field = (line, name) => { const m = line.match(new RegExp(` ${name}=(\\S*)`)); return m ? m[1] : ""; };
	const screenOpen = async () => field(await bag(), "screen") === "true";
	const waitScreen = async (open) => {
		for (let i = 0; i < 40; i++) {
			if ((await screenOpen()) === open) return true;
			await sleep(150);
		}
		return false;
	};
	// Presses Z until no box is open (a push on a shut barrier says what it lacks, in a box).
	const closeBoxes = async () => {
		for (let i = 0; i < 20 && field(await bag(), "dialogue") === "true"; i++) await press("z", 350);
		return field(await bag(), "dialogue") === "false";
	};
	// Holds `key` for `ms` and returns the steps the game logged meanwhile. A shot takes a good fraction of a second, so the timed holds take none:
	// `holdShot` is a hold of its own, for the picture of the roll strip mid-step.
	const hold = async (key, ms) => {
		const before = lib.moves(logs);
		await page.keyboard.down(key);
		await sleep(ms);
		await page.keyboard.up(key);
		await sleep(400);
		return lib.moves(logs) - before;
	};
	const holdShot = async (key, name) => {
		await page.keyboard.down(key);
		await sleep(350);
		await shot(name);
		await page.keyboard.up(key);
		await sleep(400);
	};
	// The bag: B, down to the chair's key row, A, B. The three gear slots come first, so the chair is the third press down in a bag of no stacks.
	const flipChair = async (name) => {
		await press("x", 400);
		if (!(await waitScreen(true))) return false;
		for (let i = 0; i < 3; i++) await press("ArrowDown", 150);
		if (name) await shot(name);
		await press("z", 400);
		if (name) await shot(name + "-after");
		await press("x", 400);
		return waitScreen(false);
	};

	const map = lib.loadRoom("MAP");
	const road = longestRoad(map);
	expect(road.length >= 14, `the map has a straight road of 14 tiles or more to time a ride on (${road.length})`);
	const cut = firstCut(map);
	expect(map.grid[cut.above[1]][cut.above[0]] === "R", "the first cut has a road tile above it to start from");

	await page.goto(url);
	expect(await waitFor("[S2] ready"), "the page booted and printed [S2] ready");
	await press("Shift"); // the first key press: unlocks audio, moves nothing
	await sleep(800);
	expect(!(await bag()).includes("key_turbostol"), "a new game has no chair");

	// 1. Before boss 2 the cut is shut: the walk down the lane stops at the barrier.
	await hook("teleport", "MAP", cut.above[0], cut.above[1], 0, 1);
	await sleep(500);
	await hold("ArrowDown", 900);
	let at = lib.where(logs);
	expect(at.room === "MAP" && at.x === cut.above[0] && at.y === cut.above[1], `the cut is shut before boss 2: the player is still at ${cut.above} (${at.x}, ${at.y})`);
	expect(logs.some((l) => l.includes("Krävs")) || (await bag()).includes("dialogue=true"), "and the push says what it lacks, in a box");
	await shot("shut");
	expect(await closeBoxes(), "A closes the box");

	// 2. Boss 2 is cleared by the page's hook: the chair arrives in the bag, switched on, with no box.
	await hook("clearBoss", 2);
	await sleep(500);
	const line = await bag();
	expect(field(line, "keys").includes("key_turbostol:") && field(line, "dialogue") === "false", `boss 2's clear puts the Turbostolen in the key list and shows no box (${line})`);
	await shot("0-bag-state");

	// 3. On the chair a second of holding covers about twice the tiles of a walk. The chair is on from the gift: ride first, then switch it off.
	await hook("teleport", "MAP", road.x, road.y, 1, 0);
	await sleep(500);
	const rolled = await hold("ArrowRight", HOLD_MS);
	await hook("teleport", "MAP", road.x, road.y, 1, 0);
	await sleep(500);
	await holdShot("ArrowRight", "rolling");
	expect(await flipChair("bag"), "B opens the bag, A on the chair's key row, B closes it");
	await hook("teleport", "MAP", road.x, road.y, 1, 0);
	await sleep(500);
	const walked = await hold("ArrowRight", HOLD_MS);
	await hook("teleport", "MAP", road.x, road.y, 1, 0);
	await sleep(500);
	await holdShot("ArrowRight", "walking");
	expect(rolled >= 8 && walked >= 4 && rolled >= 1.6 * walked && rolled <= 2.4 * walked, `${HOLD_MS} ms of holding right is ${rolled} steps on the chair and ${walked} on foot`);
	// and on again
	expect(await flipChair(), "the bag opens and closes again");
	await hook("teleport", "MAP", road.x, road.y, 1, 0);
	await sleep(500);
	const again = await hold("ArrowRight", HOLD_MS);
	expect(again >= 1.6 * walked && again <= 2.4 * walked, `A on the chair again switches it on: ${again} steps against ${walked}`);

	// 4. A house is on foot even with the chair on: the first house door of the map (the town of Startsidan's) and the time of its first steps.
	await hook("teleport", "S1", 4, 8, 0, 1);
	await sleep(500);
	const inside = await hold("ArrowRight", 800);
	expect(inside >= 2 && inside <= 4, `in a house the chair does not roll: ${inside} steps in 800 ms (a walk is 3 to 4)`);

	// 5. With boss 2 down and the chair held, the cut is open: the walk down the lane goes through.
	await hook("teleport", "MAP", cut.above[0], cut.above[1], 0, 1);
	await sleep(500);
	await hold("ArrowDown", 900);
	at = lib.where(logs);
	const through = Math.max(...cut.cells.map((c) => c[1])) + 1;
	expect(at.room === "MAP" && at.y >= through, `the cut is open with the chair: the player went through to row ${through} (${at.x}, ${at.y})`);
	await shot("cut");

	expect(errors.length === 0, `no console errors (${errors.slice(0, 3).join(" | ")})`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
