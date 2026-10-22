// Web smoke test for S11: serves build/web, loads it in Chromium the way a player gets it (no flags but `?log_steps&test_hooks`,
// so the title screen comes first) and plays the menus with the keyboard: the prompt and the first key, the settings (the
// volume steps are logged and come back after a reload of the page), the About screen, Nytt spel, the pause menu (the game
// stands still behind it), Till titelskärmen, Fortsätt (the player is back on the same tile with the same Likes), and Nytt spel
// over a save (Nej keeps it, Ja replaces it).
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s11_web.cjs [outdir]   (needs the playwright package)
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
	const url = `http://127.0.0.1:${server.address().port}/?log_steps&test_hooks`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const press = async (key, wait = 250) => { await page.keyboard.press(key, { delay: 100 }); await sleep(wait); };  // held for a few frames: the overworld polls its keys
	const shot = (name) => page.screenshot({ path: path.join(outDir, `s11-${name}.png`) });
	const state = () => last("[S6] state");

	// 1. A first visit: the prompt, then the menu on the first key. No save, so Nytt spel is the first row.
	await page.goto(url);
	expect(await waitFor("[S2] ready"), "the page booted and printed [S2] ready");
	expect(count("[S11] game") === 0, "the title comes first: no game has started");
	expect(last("[S11] settings") === "[S11] settings music=10 sfx=10 fullscreen=false", `the default settings (${last("[S11] settings")})`);
	await sleep(800);
	await shot("1-prompt");
	await press("Shift");
	await sleep(300);
	await shot("2-menu");

	// 2. The settings: both sliders start at the top (the audio manager's 100%); music two steps down, sound effects three.
	await press("ArrowDown");
	await press("KeyZ");
	await press("ArrowLeft");
	await press("ArrowLeft");
	expect(await waitFor("[S11] volume Music 8", 5000), "the music slider moved to step 8");
	await press("ArrowDown");
	await press("ArrowLeft");
	await press("ArrowLeft");
	await press("ArrowLeft");
	expect(await waitFor("[S11] volume SFX 7", 5000), "the sound-effect slider moved to step 7");
	await sleep(300);
	await shot("3-settings");
	await press("ArrowDown");
	await press("ArrowDown");
	await press("KeyZ");
	await sleep(300);
	await shot("4-controls");
	await press("KeyX");
	await press("KeyX");

	// 3. The About screen.
	await press("ArrowDown");
	await press("KeyZ");
	await sleep(300);
	await shot("5-about");
	await press("KeyX");

	// 4. Nytt spel, and a step to show the game runs.
	await press("ArrowUp");
	await press("ArrowUp");
	await press("KeyZ");
	expect(await waitFor("[S11] game new", 8000), "Nytt spel started a game");
	await sleep(600);
	await press("ArrowUp", 600);
	expect(await waitFor("[S2] step", 8000), "the mascot steps with the arrow keys");
	await page.evaluate(() => window.sweclockersTest.addLikes(5));
	expect(await waitFor(`[S6] state likes=${lib.likes(5)} `, 5000), `5 Likes were added and autosaved (${state()})`);

	// 5. The pause menu: the game stands still behind it, Esc closes it.
	const steps = count("[S2] step");
	await press("Escape", 500);
	await shot("6-pause");
	await press("ArrowDown");
	await press("ArrowUp");
	await sleep(300);
	expect(count("[S2] step") === steps, "no step while the pause menu is up (the arrows move its cursor)");
	await press("Escape", 500);
	await press("ArrowDown", 600);
	expect(count("[S2] step") === steps + 1, "Esc resumes and the game answers the arrows again");

	// 6. Till titelskärmen: Ja, then Fortsätt puts the mascot back where it was.
	const tile = (last("[S2] step").match(/\(\d+, \d+\)$/) || [])[0];  // where the last step ended
	await sleep(1500); // the browser copies user:// to IndexedDB after the write
	await press("Escape", 500);
	await press("ArrowDown");
	await press("ArrowDown");
	await press("ArrowDown");
	await press("ArrowDown");  // Fortsätt, Uppdrag (S14), Karta (V7), Inställningar, Till titelskärmen
	await press("KeyZ", 500);
	await shot("7-leave-confirm");
	await press("ArrowUp");
	await press("KeyZ");
	expect(await waitFor("[S11] title", 8000), "Ja went back to the title screen");
	expect(await waitFor("[S2] ready", 30000, 2), "the game started over (a second [S2] ready)");
	await sleep(1500);
	await shot("8-title-with-save");
	logs = logs.filter((l) => !l.startsWith("[S6] state"));
	await press("KeyZ");
	expect(await waitFor("[S11] game continue", 8000), "Fortsätt loaded the save");
	expect(await waitFor(`[S6] state likes=${lib.likes(5)} `, 5000), `with the Likes the player had (${state()})`);
	expect(!!tile && state().endsWith(`tile=${tile}`), `on the tile they left (${tile}: ${state()})`);
	await sleep(1500);

	// 7. A new visit of the page: the settings and the save come back from the browser's storage.
	logs = [];
	await page.goto(url);
	expect(await waitFor("[S2] ready"), "the page booted again");
	expect(last("[S11] settings") === "[S11] settings music=8 sfx=7 fullscreen=false", `the volume steps survived the reload (${last("[S11] settings")})`);
	await sleep(500);
	await press("Shift");
	await sleep(300);
	await press("ArrowDown");
	await press("KeyZ", 500);
	await shot("9-new-game-confirm");
	await press("KeyX");
	await sleep(500);
	expect(count("[S11] game") === 0, "Nej: nothing started and the save is still there");
	await press("KeyZ", 500);
	await press("ArrowUp");
	await press("KeyZ");
	expect(await waitFor("[S11] game new", 8000), "Ja: a new game replaced the save");
	expect(await waitFor(`[S6] state likes=${lib.likes()} `, 5000), `with the starting Likes (${state()})`);

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `S11 SMOKE FAIL (${failures.length})` : "S11 SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
