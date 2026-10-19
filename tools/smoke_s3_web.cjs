// Web smoke test for S3: exports a copy of the project with the dialogue demo as its main scene, loads it in
// Chromium, talks to Stammisen with the keyboard, runs the tone choice and checks the console.
// (The official web templates refuse a scene path on the command line, so the copy swaps run/main_scene instead.)
// Run: GODOT=/path/to/godot NODE_PATH=$(npm root -g) node tools/smoke_s3_web.cjs [outdir]
// Needs Godot 4.7.2 with its web export template, python3 and the playwright package. Screenshots go to outdir.
const http = require("http");
const fs = require("fs");
const os = require("os");
const path = require("path");
const { spawnSync } = require("child_process");
const { chromium } = require("playwright");

const repo = path.resolve(__dirname, "..");
const outDir = path.resolve(process.argv[2] || path.join(repo, "build", "smoke"));
const godot = process.env.GODOT || "godot";
const python = process.env.PYTHON || "python3";
const work = fs.mkdtempSync(path.join(os.tmpdir(), "s3-smoke-"));
const root = path.join(work, "build", "web");
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream" };

function run(cmd, args, cwd) {
	const r = spawnSync(cmd, args, { cwd, encoding: "utf8" });
	if (r.status !== 0) { console.error(`${cmd} ${args.join(" ")} failed\n${r.stdout}\n${r.stderr}`); process.exit(2); }
}

function exportDemo() {
	fs.cpSync(repo, work, { recursive: true, filter: (src) => !/[\\/](\.git|\.godot|build)$/.test(src) });
	const settings = path.join(work, "project.godot");
	fs.writeFileSync(settings, fs.readFileSync(settings, "utf8").replace(/run\/main_scene=.*/, 'run/main_scene="res://scenes/dev/dialogue_demo.tscn"'));
	fs.mkdirSync(root, { recursive: true });
	run(python, ["tools/check_strings.py", "--assemble"], work);
	spawnSync(godot, ["--headless", "--path", work, "--import"], { encoding: "utf8" });  // first import logs harmless errors
	run(godot, ["--headless", "--path", work, "--import"], work);
	run(godot, ["--headless", "--path", work, "--export-release", "Web", path.join(root, "index.html")], work);
}

const server = http.createServer((req, res) => {
	const file = path.join(root, decodeURIComponent(req.url.split("?")[0]).replace(/^\/$/, "/index.html"));
	if (!file.startsWith(root) || !fs.existsSync(file)) { res.writeHead(404).end(); return; }
	res.writeHead(200, { "Content-Type": types[path.extname(file)] || "application/octet-stream" });
	fs.createReadStream(file).pipe(res);
});

const failures = [];
const expect = (ok, what) => { console.log(`${ok ? "ok  " : "FAIL"} ${what}`); if (!ok) failures.push(what); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function waitFor(logs, text, ms = 60000, from = 0) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (logs.slice(from).some((l) => l.includes(text))) return true;
		await sleep(100);
	}
	return false;
}

(async () => {
	exportDemo();
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	const shot = (name) => page.screenshot({ path: path.join(outDir, `s3-${name}.png`) });
	const press = async (key, wait = 120) => { await page.keyboard.press(key); await sleep(wait); };
	await page.goto(`http://127.0.0.1:${server.address().port}/?new_game`);

	expect(await waitFor(logs, "[S3] ready"), "demo scene booted");
	const ready = logs.find((l) => l.startsWith("[S3] ready")) || "";
	expect(ready.includes('"locale": "sv"') && ready.includes('"has_text": true'), "locale sv and strings.csv text present in the PCK");
	await sleep(500);
	await shot("0-idle");

	// Waits for the longest box to type itself out (108 characters at 40 per second), then advances.
	const read = async () => { await sleep(2900); await press("z", 100); };

	// First talk: 5 boxes. Screenshot the typewriter midway, skip the rest of box 1 with Z, then read the others.
	let mark = logs.length;
	await press("z", 10);
	expect(await waitFor(logs, "[S3] dialogue started", 5000, mark), "btn_a (Z) opens Stammisen's dialogue");
	await sleep(250);
	await shot("1-typing");
	await press("z", 200);
	await shot("2-first-box");
	await press("z", 100);
	for (let i = 0; i < 4; i++) await read();
	expect(await waitFor(logs, "[S3] dialogue finished", 5000, mark), "five boxes read and the dialogue closes");

	// Second talk is one bark.
	mark = logs.length;
	await press("z", 100);
	await read();
	expect(await waitFor(logs, "[S3] dialogue finished", 5000, mark), "second talk is a single bark");

	// News comment flow: two body boxes, tone choice, reply, reaction.
	mark = logs.length;
	await press("x", 100);
	await read();
	await read();
	await sleep(1000); // the prompt types itself out and the choices open
	await shot("3-tone-choice");
	await press("ArrowDown", 150);
	await shot("4-tone-choice-moved");
	await press("z", 200);
	expect(await waitFor(logs, "[S3] tone syrlig", 5000, mark), "ArrowDown then Z picks the second tone (Syrlig)");
	await read();
	await read();
	expect(await waitFor(logs, "[S3] dialogue finished", 5000, mark), "reply and reaction read and the dialogue closes");

	// Top-positioned box with another speaker.
	mark = logs.length;
	await press("ArrowDown", 1500);
	await shot("5-top-box");
	await read();
	await read();
	expect(await waitFor(logs, "[S3] dialogue finished", 5000, mark), "Grindvakten's dialogue closes");

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	fs.rmSync(work, { recursive: true, force: true });
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
