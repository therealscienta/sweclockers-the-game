// Web smoke test: serves build/web, loads it in Chromium, checks the S1 log lines and the input map.
// Run: NODE_PATH=$(npm root -g) node tools/smoke_web.cjs [outdir]   (needs the playwright package)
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

async function waitFor(logs, text, ms = 60000) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (logs.some((l) => l.includes(text))) return true;
		await new Promise((r) => setTimeout(r, 100));
	}
	return false;
}

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const url = `http://127.0.0.1:${server.address().port}/`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	await page.goto(url);

	expect(await waitFor(logs, "[S1] ready"), "game booted and printed [S1] ready");
	const ready = logs.find((l) => l.startsWith("[S1] ready")) || "";
	expect(ready.includes('"locale": "sv"'), "locale is sv");
	expect(ready.includes("vår WC-zonmö IQ-hjälp"), "Swedish test string resolved through tr()");
	expect(ready.includes('"glyphs": "17/17"'), "font has all 17 extra glyphs (å ä ö Å Ä Ö é É arrows … » « – ×)");
	expect(ready.includes('"actions_missing": 0'), "all 7 input actions exist");
	expect(Number((ready.match(/"constants": (\d+)/) || [])[1]) >= 320, "data/constants.csv loaded from the PCK (at least 320 rows)");
	expect(ready.includes('"ow_speed": 64'), "constants.csv value OW_SPEED == 64");
	expect(ready.includes('"engine": "4.7.2.stable"'), "engine is the pinned 4.7.2.stable");

	await page.screenshot({ path: path.join(outDir, "s1-web-1280x720.png") });
	await page.keyboard.press("z");
	expect(await waitFor(logs, "[S1] first_input", 5000), "first key press unlocks input (audio gate)");
	expect(await waitFor(logs, "[S1] pressed btn_a", 5000), "Z maps to btn_a");
	await page.keyboard.press("ArrowRight");
	expect(await waitFor(logs, "[S1] pressed btn_right", 5000), "Arrow right maps to btn_right");
	await page.keyboard.press("x");
	expect(await waitFor(logs, "[S1] pressed btn_b", 5000), "X maps to btn_b");
	await page.keyboard.press("Enter");
	expect(await waitFor(logs, "[S1] paused true", 5000), "Enter pauses");
	await page.screenshot({ path: path.join(outDir, "s1-web-paused.png") });
	await page.keyboard.press("p");
	expect(await waitFor(logs, "[S1] paused false", 5000), "P unpauses");

	await page.setViewportSize({ width: 1366, height: 768 });
	await new Promise((r) => setTimeout(r, 1000));
	await page.screenshot({ path: path.join(outDir, "s1-web-1366x768.png") });

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
