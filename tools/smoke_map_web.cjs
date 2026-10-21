// Web smoke test for V7, the map screen (docs/GDD-tech.md section 29): serves build/web, loads it in Chromium (`?new_game&test_hooks`, so
// the game starts in the house S1) and plays the map with the keyboard. M opens it over a paused game on the house the player is in
// (the arrows then move its cursor and not the player), B and M close it and the game answers the arrows again, Esc and the pause
// menu's Karta row reach it, and a player on the street gets the cursor on the nearest house. The game says what it did in `[V7]` lines,
// so the test waits on those and not on a clock. Screenshots go to the output directory.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_map_web.cjs [outdir]   (needs the playwright package)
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
	const url = `http://127.0.0.1:${server.address().port}/?log_steps&test_hooks&new_game`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const press = async (key, wait = 250) => { await page.keyboard.press(key, { delay: 100 }); await sleep(wait); };  // held for a few frames: the overworld polls its keys
	const shot = (name) => page.screenshot({ path: path.join(outDir, `map-${name}.png`) });
	const hook = (name, ...args) => page.evaluate(([n, a]) => window.sweclockersTest[n](...a), [name, args]);
	const opens = () => count("[V7] map open");
	const closes = () => count("[V7] map closed");

	// 1. A new game starts in the house S1: M opens the map on it, the arrows move the cursor and not the player.
	await page.goto(url);
	expect(await waitFor("[S2] ready"), "the page booted and printed [S2] ready");
	await press("Shift"); // the first key press: unlocks audio, moves nothing
	await sleep(800);
	const steps = count("[S2] step");
	await press("KeyM", 400);
	expect(await waitFor("[V7] map open S1 in=S1", 5000), `M opens the map on S1, the house the player is in (${last("[V7] map open")})`);
	expect(last("[V7] map open").endsWith(" quest=S1"), `a new game's quest marker is on S1, where the guide is (${last("[V7] map open")})`);
	await sleep(500);
	await shot("1-in-house");
	await press("ArrowRight", 400);
	expect(count("[V7] map cursor") >= 1, `Right moves the cursor to another house (${last("[V7] map cursor")})`);
	await press("ArrowDown", 400);
	await press("ArrowLeft", 400);
	await sleep(600);
	await shot("2-cursor-moved");
	expect(count("[S2] step") === steps, "the arrows moved the cursor and the player did not step");

	// 2. B closes it and the game answers the arrows again.
	await press("KeyX", 500);
	expect(await waitFor("[V7] map closed", 5000), "B closes the map");
	await press("ArrowUp", 600);
	expect(count("[S2] step") === steps + 1, "the game answers the arrows again (a step)");
	await press("KeyM", 400);
	await press("KeyM", 500);
	expect(opens() === 2 && closes() === 2, `M opens it and M closes it (${opens()} opened, ${closes()} closed)`);

	// 3. The pause menu has a Karta row: Fortsätt, Uppdrag, Karta.
	await press("Escape", 500);
	await press("ArrowDown");
	await press("ArrowDown");
	await press("KeyZ", 500);
	expect(opens() === 3, "the pause menu's Karta opens the map");
	await sleep(400);
	await shot("3-from-pause");
	await press("KeyX", 500);
	expect(closes() === 3, "B closes the map and hands back to the pause menu");
	await shot("4-pause-back");
	await press("Escape", 500);
	const resumed = count("[S2] step");
	await press("ArrowUp", 600);
	expect(count("[S2] step") === resumed + 1, "Esc resumes the game");

	// 4. On the street the cursor is on the nearest house, and the player is in none.
	await hook("teleport", "MAP", 44, 59, 0, -1);
	await sleep(500);
	await press("KeyM", 400);
	expect(await waitFor("[V7] map open", 5000, 4), "M opens the map on the street too");
	expect(/in= quest=S1$/.test(last("[V7] map open")), `a player outside a house is in none, and the marker is still on S1 (${last("[V7] map open")})`);
	await sleep(500);
	await shot("5-street");
	await press("KeyX", 500);
	expect(closes() === 4, "and B closes it");

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `MAP SMOKE FAIL (${failures.length})` : "MAP SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
