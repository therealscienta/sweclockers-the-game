// Hosting smoke test: plays the web build from a URL, the container (http://127.0.0.1:8080/) or the live site behind
// Cloudflare (https://game.example.com/), and checks what the host adds to it: the files come with the right type and
// compression, nothing is cached unchecked, and the game boots to the title, starts a new game and takes a key press.
// Run: NODE_PATH=$(npm root -g) node tools/smoke_docker_web.cjs <url> [expected commit] [outdir]   (needs the playwright package)
// The expected commit is the one the image was built from (BUILD_COMMIT); it is compared with the stamp the game prints.
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const base = new URL(process.argv[2] || "http://127.0.0.1:8080/");
const wantCommit = process.argv[3] && process.argv[3] !== "-" ? process.argv[3] : "";
const outDir = path.resolve(process.argv[4] || path.join(__dirname, "..", "build", "smoke"));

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
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 960, height: 540 } });
	const logs = [];
	const errors = [];
	const files = {};
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	page.on("response", (r) => { const u = new URL(r.url()); if (u.origin === base.origin) files[u.pathname] = r; });

	// The game logs "[S2] ready" and its steps with these flags in the query.
	await page.goto(new URL("?log_steps&test_hooks", base).href);
	expect(await waitFor(logs, "[S2] ready"), "the game booted and printed [S2] ready");

	const stamp = logs.find((l) => l.startsWith("[Game] ")) || "";
	console.log(`info ${stamp}`);
	expect(/^\[Game\] v\d+\.\d+\.\d+ \(/.test(stamp), "the game printed its version stamp");
	if (wantCommit) expect(stamp.includes(`(${wantCommit}`), `the stamp names commit ${wantCommit}`);
	else expect(!stamp.includes("(unknown"), "the stamp names a commit (build with BUILD_COMMIT set, see docs/HOSTING.md)");

	const wasm = files["/index.wasm"], pck = files["/index.pck"], html = files[base.pathname] || files["/"];
	const h = (r, k) => (r && r.headers()[k]) || "";
	expect(h(wasm, "content-type").startsWith("application/wasm"), `index.wasm is served as application/wasm (${h(wasm, "content-type")})`);
	expect(/gzip|br|zstd/.test(h(wasm, "content-encoding")), `index.wasm is compressed on the way (${h(wasm, "content-encoding") || "not"})`);
	expect(/gzip|br|zstd/.test(h(pck, "content-encoding")) || Number(h(pck, "content-length")) > 0, `index.pck came through (${h(pck, "content-encoding") || "plain"}, ${h(pck, "content-length")} bytes)`);
	for (const [name, r] of [["index.html", html], ["index.pck", pck]]) {
		const cc = h(r, "cache-control");
		expect(/no-cache|no-store|max-age=0|must-revalidate/.test(cc), `${name} is revalidated before reuse (cache-control: ${cc || "none"})`);
	}
	expect(h(html, "cross-origin-embedder-policy") === "", "no cross-origin isolation headers are set (the build is single-threaded)");
	for (const [name, r] of [["index.wasm", wasm], ["index.pck", pck], ["index.html", html]]) if (h(r, "cf-cache-status")) console.log(`info ${name}: cf-cache-status ${h(r, "cf-cache-status")}`);

	await sleep(1500);
	const canvas = await page.locator("canvas").boundingBox();
	expect(!!canvas && canvas.width > 300, "the canvas is on the page");
	await page.locator("canvas").click();  // the first gesture: the prompt gives way to the menu
	await sleep(300);
	await page.keyboard.press("z");  // Nytt spel (a fresh browser profile has no save)
	expect(await waitFor(logs, "[S11] game new", 8000), "the title took the click and Z and started a new game");
	await sleep(800);
	await page.keyboard.press("ArrowUp", { delay: 100 });
	expect(await waitFor(logs, "[S2] step", 8000), "a key press reaches the game (the mascot stepped)");
	await page.screenshot({ path: path.join(outDir, "docker-web.png") });

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	console.log(failures.length ? `HOSTING SMOKE FAIL (${failures.length})` : "HOSTING SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
