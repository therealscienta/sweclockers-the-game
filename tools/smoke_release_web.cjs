// Release smoke test: plays the UNPACKED web zip the way itch.io shows it. The game is served from one origin and embedded in
// a 960x540 iframe of a page on another origin (itch.io's play page), with no COOP/COEP headers. It checks that the stamp the
// game prints is the one in data/build_info.cfg and project.godot, that the canvas fills the frame, that a key press reaches
// the game through the frame, and that the save (IndexedDB behind user://) survives a reload of the host page. Both visits go
// through the real title screen (S11): a click and Z on Nytt spel the first time, a click and Z on Fortsätt the second.
// Run: NODE_PATH=$(npm root -g) node tools/smoke_release_web.cjs <unpacked web zip dir> [outdir]   (tools/release.sh does it)
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");
const lib = require("./smoke_lib.cjs");

const root = path.resolve(process.argv[2] || path.join(__dirname, "..", "build", "web"));
const outDir = path.resolve(process.argv[3] || path.join(__dirname, "..", "build", "smoke"));
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream" };
const FRAME = { width: 960, height: 540 };

const read = (p) => fs.readFileSync(path.join(__dirname, "..", p), "utf8");
const version = (read("project.godot").match(/^config\/version="([^"]+)"/m) || [])[1];
const commit = (read("data/build_info.cfg").match(/^commit="([^"]+)"/m) || [])[1];
const dirty = /^dirty=true/m.test(read("data/build_info.cfg"));

let served = 0;
const game = http.createServer((req, res) => {
	const file = path.join(root, decodeURIComponent(req.url.split("?")[0]).replace(/^\/$/, "/index.html"));
	if (!file.startsWith(root) || !fs.existsSync(file)) { res.writeHead(404).end(); return; }
	served += fs.statSync(file).size;
	res.writeHead(200, { "Content-Type": types[path.extname(file)] || "application/octet-stream" });
	fs.createReadStream(file).pipe(res);
});
const host = http.createServer((req, res) => {
	const src = `http://127.0.0.1:${game.address().port}/index.html?log_steps&test_hooks`;
	res.writeHead(200, { "Content-Type": "text/html" });
	res.end(`<!doctype html><title>host</title><body style="margin:0;background:#222"><iframe src="${src}" width="${FRAME.width}" height="${FRAME.height}" frameborder="0" allowfullscreen allow="autoplay; fullscreen *; gamepad; cross-origin-isolated"></iframe>`);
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

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => game.listen(0, "127.0.0.1", r));
	await new Promise((r) => host.listen(0, "127.0.0.1", r));
	const hostUrl = `http://127.0.0.1:${host.address().port}/`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: FRAME });
	let logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const frame = () => page.frames().find((f) => f.url().startsWith(`http://127.0.0.1:${game.address().port}/`));
	const state = () => (logs.filter((l) => l.startsWith("[S6] state")).pop() || "");

	// 1. A first visit (no save): the title, then Nytt spel; the stamp, the canvas and a key through the frame.
	await page.goto(hostUrl);
	expect(await waitFor(logs, "[S2] ready"), "the game booted inside the cross-origin iframe and printed [S2] ready");
	const stamp = logs.find((l) => l.startsWith("[Game] "));
	expect(!!version && !!commit && stamp === `[Game] v${version} (${commit}${dirty ? "+dirty" : ""}) Godot 4.7.2.stable`, `the version stamp is the build's own: "${stamp}"`);
	expect(!version || version !== "0.0.1", "the version is past the S1 skeleton's 0.0.1");
	await sleep(1500);
	const box = await page.locator("iframe").boundingBox();
	const canvas = await frame().locator("canvas").boundingBox();
	expect(canvas && Math.round(canvas.width) === FRAME.width && Math.round(canvas.height) === FRAME.height, `the canvas fills the ${FRAME.width}x${FRAME.height} frame (${canvas && Math.round(canvas.width)}x${canvas && Math.round(canvas.height)} in a ${box.width}x${box.height} iframe)`);
	await frame().locator("canvas").click();  // the first gesture: the prompt gives way to the menu
	await sleep(300);
	await page.keyboard.press("z");  // Nytt spel, the first row when there is no save
	expect(await waitFor(logs, "[S11] game new", 8000), "the title menu took the click and Z through the frame and started a new game");
	await sleep(800);  // the overworld is free once the fade-in is over
	await page.keyboard.press("ArrowUp", { delay: 100 });  // held for a few frames: the overworld polls its keys
	expect(await waitFor(logs, "[S2] step", 8000), "a key press reaches the game through the iframe (the mascot stepped)");
	await page.screenshot({ path: path.join(outDir, "release-1-iframe.png") });

	// 2. The save: Likes added from the page are written to IndexedDB behind user:// and come back after a reload of the host.
	await frame().evaluate(() => window.sweclockersTest.addLikes(5));
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(5)} `, 5000), `5 Likes were added and autosaved (${state()})`);
	await sleep(1500); // the browser copies user:// to IndexedDB after the write
	logs = [];
	await page.goto(hostUrl);
	expect(await waitFor(logs, "[S2] ready"), "the host page reloaded and the game booted again");
	await frame().locator("canvas").click();
	await sleep(300);
	await page.keyboard.press("z");  // Fortsätt, the first row now that a save exists
	expect(await waitFor(logs, "[S11] game continue", 8000), "the title offered Fortsätt and loaded the save");
	await waitFor(logs, `[S6] state likes=${lib.likes(5)} `, 5000);
	expect(state().includes(`likes=${lib.likes(5)} `), `after the reload the ${lib.likes(5)} Likes came back from the browser's storage (${state()})`);
	await sleep(500);
	await page.screenshot({ path: path.join(outDir, "release-2-after-reload.png") });

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	console.log(`info ${(served / 2 ** 20).toFixed(1)} MB of game files were served over the two loads`);
	await browser.close();
	game.close();
	host.close();
	console.log(failures.length ? `RELEASE SMOKE FAIL (${failures.length})` : "RELEASE SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
