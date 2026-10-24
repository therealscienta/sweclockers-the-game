// Web smoke test for S8: serves build/web, loads it in Chromium, walks in Startsidan from the start tile to the news board,
// reads the article, picks the tone Snäll (the best one there) with the keyboard and checks that 16 Likes and 60 Points were
// paid and autosaved. A second A at the board only says the comment is posted. Then it RELOADS the page: the browser's own
// storage (IndexedDB behind user://) must bring the counters and the "already commented" flag back, so the board does not
// open its article again. `?new_game` starts over and the board is unread again. Screenshots show the article, the tone
// prompt and the community's reaction.
// Then the other two community actions in a new game: the Dagens fynd board in Fyndtrådar (B leaves, the list, the card of the
// bargain, the confirmation, +20 Likes and +60 Points autosaved, a second visit says the try is used and so does a reload),
// and the help posts (Startsidan right at once, Stationära datorer wrong and then right at half pay, a reload keeps both
// solved). The bargain is found from the board's own log line, so the smoke needs no luck.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s8_web.cjs [outdir]   (needs the playwright package)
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

// "[S2] step (x, y)" with `?log_steps` and "[S2] room R (x, y)" on every room change; steer by the last one.
const where = (logs) => {
	for (let i = logs.length - 1; i >= 0; i--) {
		const m = logs[i].match(/^\[S2\] (?:step|room \w+) \((\d+), (\d+)\)/);
		if (m) return { x: +m[1], y: +m[2] };
	}
	return { x: -1, y: -1 };
};
const moves = (logs) => logs.filter((l) => /^\[S2\] (step|room) /.test(l)).length;

async function tap(page, logs, key) {
	const before = moves(logs);
	await page.keyboard.down(key);
	await sleep(160);
	await page.keyboard.up(key);
	for (let i = 0; i < 14 && moves(logs) === before; i++) await sleep(50);
	await sleep(60);
}

async function walk(page, logs, key, done, maxTaps = 40) {
	for (let i = 0; i < maxTaps && !done(where(logs)); i++) await tap(page, logs, key);
	return done(where(logs));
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
	const state = () => (logs.filter((l) => l.startsWith("[S6] state")).pop() || "");
	const shot = (name) => page.screenshot({ path: path.join(outDir, name) });
	const press = async (key, wait = 120) => { await page.keyboard.press(key); await sleep(wait); };
	// A dialogue box advances on btn_a, which either finishes the typing or moves on, so pressing Z every 400 ms always makes
	// progress, until `stopAt` appears in the log.
	const readUntil = async (stopAt, count = 1, ms = 40000) => {
		const end = Date.now() + ms;
		while (Date.now() < end && logs.filter((l) => l.includes(stopAt)).length < count) await press("z", 400);
		return logs.filter((l) => l.includes(stopAt)).length >= count;
	};

	// 1. A new game, then the walk to the news board (planned from the room file): to (15, 2), and face the board.
	await page.goto(`${base}&new_game`);
	expect(await waitFor(logs, "[S2] ready"), "game booted and printed [S2] ready");
	expect(state() === `[S6] state likes=${lib.likes()} points=0 hp=30 rank=0 room=S1 tile=(3, 9)`, `a new game: ${lib.likes()} Likes, 0 Points in S1 (${state()})`);
	await press("Shift"); // first key press: unlocks audio, moves nothing
	await lib.goTo(page, logs, [15, 2]);
	expect(where(logs).x === 15 && where(logs).y === 2, `standing below the news board at (15, 2) (${JSON.stringify(where(logs))})`);
	await tap(page, logs, "ArrowUp"); // the board blocks the step, the player only turns to face it

	// 2. Read the article, stop at the tone prompt, take Snäll (two steps down the list).
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact news_s1 news", 3000), "Z at the board opens it");
	await sleep(700);
	await shot("s8-1-article.png");
	expect(await readUntil("[S8] article news_s1"), "the headline and the two article boxes were read");
	await sleep(900); // "Välj ton" types out, then the three tones open
	await shot("s8-2-tone.png");
	await press("ArrowDown", 150);
	await press("ArrowDown", 150);
	await press("z", 100);
	expect(await waitFor(logs, "[S8] news news_s1 snall likes 16 points 60", 5000), `Snäll paid 16 Likes and 60 Points (${logs.filter((l) => l.startsWith("[S8]")).join(" | ")})`);
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(16)} points=60 hp=30 rank=0 room=S1 tile=(15, 2)`, 5000), `the payout was autosaved (${state()})`);
	await sleep(1800);
	await shot("s8-3-reaction.png");
	expect(await readUntil("[S8] closed news_s1"), "the comment, the reaction and the payout were read and the dialogue closed");
	await sleep(600);
	await shot("s8-4-after.png");

	// 3. The board pays once: A again opens a single box and nothing is paid.
	const articles = () => logs.filter((l) => l.includes("[S8] article")).length;
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact news_s1 news", 3000, 2), "Z at the board again reaches it");
	await sleep(1500);
	await press("z", 300);
	await press("z", 600);
	expect(articles() === 1 && state().startsWith(`[S6] state likes=${lib.likes(16)} points=60`), `the second visit paid nothing and did not show the article again (${state()})`);
	await sleep(1500); // the browser copies user:// to IndexedDB after the write

	// 4. Reload: ?continue starts from the save without the title screen, with the flag.
	logs = [];
	await page.goto(`${base}&continue`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted again after the reload");
	expect(state() === `[S6] state likes=${lib.likes(16)} points=60 hp=30 rank=0 room=S1 tile=(15, 2)`, `after a reload: ${lib.likes(16)} Likes, 60 Points, back at the board (${state()})`);
	await press("Shift");
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact news_s1 news", 3000), "Z at the board after the reload reaches it");
	await sleep(1500);
	await press("z", 300);
	await press("z", 600);
	expect(articles() === 0 && state() === `[S6] state likes=${lib.likes(16)} points=60 hp=30 rank=0 room=S1 tile=(15, 2)`, `the board is still commented after the reload: no article, no pay (${state()})`);

	// 5. New game over the save: 20 Likes and the board is unread again.
	logs = [];
	await page.goto(`${base}&new_game`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted with ?new_game");
	expect(state() === `[S6] state likes=${lib.likes()} points=0 hp=30 rank=0 room=S1 tile=(3, 9)`, `?new_game starts over (${state()})`);
	await press("Shift");
	await lib.goTo(page, logs, [15, 2]);
	await tap(page, logs, "ArrowUp");
	await press("z", 100);
	expect(await readUntil("[S8] article news_s1"), "a new game shows the article of the board again");

	// 6. Dagens fynd in a new game: the board in F1 (1, 3), the player below it. B leaves without spending the cycle's try.
	logs = [];
	await page.goto(`${base}&new_game`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted again for the Dagens fynd board");
	await press("Shift");
	const teleport = (room, col, row, fx, fy) => page.evaluate(([r, c, w, x, y]) => window.sweclockersTest.teleport(r, c, w, x, y), [room, col, row, fx, fy]);
	await teleport("F1", 1, 4, 0, -1);
	await sleep(500);
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact fynd_f1 fynd", 3000), "Z at the Dagens fynd board reaches it");
	expect(await readUntil("[S8] fynd cycle"), "the intro was read and the list opened");
	await sleep(700);
	const listed = () => logs.filter((l) => l.startsWith("[S8] fynd cycle")).length;
	const posts = ((logs.find((l) => l.startsWith("[S8] fynd cycle")) || "").split(" posts ")[1] || "").split(",");
	const bargain = posts.findIndex((p) => p.endsWith(":bargain"));
	expect(posts.length === 4 && bargain >= 0 && posts.filter((p) => p.endsWith(":hype")).length === 1, `the board lists 4 posts with one bargain and one fake sale (${posts.join(" ")})`);
	await shot("s8-5-fynd-list.png");
	await press("x", 300); // btn_b
	await sleep(600);
	expect(!logs.some((l) => / (bargain|legit|hype) likes /.test(l)) && !state().includes(`likes=${lib.likes(20)}`), "B leaves the list and pays nothing");
	await press("z", 100);
	expect(await waitFor(logs, "[S8] fynd cycle", 6000, 2) && listed() === 2, "Z again opens the list at once (the try was not spent)");
	await sleep(700);
	for (let i = 0; i < bargain; i++) await press("ArrowDown", 150);
	await shot("s8-6-fynd-card.png");
	await press("z", 100); // pick the bargain
	await sleep(1800);
	await shot("s8-7-fynd-confirm.png");
	await press("z", 100); // Ja
	expect(await waitFor(logs, " bargain likes 20 points 60", 5000), `Gilla on the bargain paid 20 Likes and 60 Points (${logs.filter((l) => l.startsWith("[S8]")).slice(-2).join(" | ")})`);
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(20)} points=60 hp=30 rank=0 room=F1 tile=(1, 4)`, 5000), `the payout was autosaved (${state()})`);
	await sleep(1500);
	await shot("s8-8-fynd-paid.png");
	expect(await readUntil("[S8] closed fynd"), "the result and the payout were read");
	await sleep(600);
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact fynd_f1 fynd", 3000, 3), "Z at the board again reaches it");
	await sleep(2200); // the one box is typed by now: a single Z closes it
	await press("z", 600);
	expect(listed() === 2 && state().startsWith(`[S6] state likes=${lib.likes(20)} points=60`), `the second visit in the cycle shows no list and pays nothing (${state()})`);
	await sleep(1500);

	// 7. Reload: the cycle's try is still spent (payouts and market are in the browser's storage).
	logs = [];
	await page.goto(`${base}&continue`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted after the Dagens fynd reload");
	expect(state() === `[S6] state likes=${lib.likes(20)} points=60 hp=30 rank=0 room=F1 tile=(1, 4)`, `after a reload: ${lib.likes(20)} Likes, 60 Points, back at the board (${state()})`);
	await press("Shift");
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact fynd_f1 fynd", 3000), "Z at the board after the reload reaches it");
	await sleep(2200);
	await press("z", 600);
	expect(listed() === 0 && state() === `[S6] state likes=${lib.likes(20)} points=60 hp=30 rank=0 room=F1 tile=(1, 4)`, `the try is still spent after the reload: no list, no pay (${state()})`);

	// 8. Help posts. The help post in front of Startsidan, MAP (41, 59): the player below it. Snäll is right, and it is the asker's tone: x1.2.
	const answers = (id) => logs.filter((l) => l.startsWith(`[S8] answers ${id}`)).length;
	await teleport("MAP", 41, 60, 0, -1);
	await sleep(900);
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact help_s2 help", 3000), "Z at the help post in Startsidan reaches it");
	expect(await readUntil("[S8] question help_s2"), "the two question boxes were read");
	expect(await waitFor(logs, "[S8] answers help_s2 3", 3000), "the list offers three answers");
	await sleep(700);
	await shot("s8-9-help-list.png");
	await press("ArrowDown", 150);
	await press("ArrowDown", 150);
	await shot("s8-10-help-card.png");
	await press("z", 100);
	expect(await waitFor(logs, "[S8] help help_s2 snall right likes 22 points 84", 5000), `Snäll was right and paid 22 Likes and 84 Points (${logs.filter((l) => l.startsWith("[S8]")).slice(-2).join(" | ")})`);
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(42)} points=144`, 5000), `the payout was autosaved (${state()})`);
	expect(await readUntil("[S8] closed help_s2"), "the thanks and the payout were read");
	await sleep(600);

	// Stationära datorer (10, 5): Snäll is wrong, one more try at half pay with Saklig.
	await teleport("D2", 10, 6, 0, -1);
	await sleep(500);
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact help_d2 help", 3000), "Z at the help post in Stationära datorer reaches it");
	expect(await readUntil("[S8] question help_d2"), "the question was read");
	expect(await waitFor(logs, "[S8] answers help_d2 3", 3000), "three answers the first time");
	await sleep(500);
	await press("ArrowDown", 150);
	await press("ArrowDown", 150);
	await press("z", 100);
	expect(await waitFor(logs, "[S8] help help_d2 snall wrong likes 0 points 0", 5000), "Snäll was wrong and paid nothing");
	expect(await readUntil("[S8] answers help_d2", 2), "the asker's 'nej' was read and the list opened again");
	expect(answers("help_d2") === 2 && logs.some((l) => l === "[S8] answers help_d2 2"), "the second list has two answers");
	await sleep(700);
	await shot("s8-11-help-second-try.png");
	await press("z", 100); // Saklig is the first of what is left
	expect(await waitFor(logs, "[S8] help help_d2 saklig right likes 11 points 42", 5000), "Saklig at the second try paid 11 Likes and 42 Points");
	expect(await waitFor(logs, `[S6] state likes=${lib.likes(53)} points=186`, 5000), `the second payout was autosaved (${state()})`);
	expect(await readUntil("[S8] closed help_d2"), "the second try was read to the end");
	await sleep(1800);

	// 9. Reload again: both help posts stay solved.
	logs = [];
	await page.goto(`${base}&continue`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted after the help reload");
	expect(state().startsWith(`[S6] state likes=${lib.likes(53)} points=186`), `after the reload: ${lib.likes(53)} Likes, 186 Points (${state()})`);
	await press("Shift");
	await teleport("MAP", 41, 60, 0, -1);
	await sleep(500);
	await press("z", 100);
	expect(await waitFor(logs, "[S2] interact help_s2 help", 3000), "Z at the solved help post reaches it");
	await sleep(2200);
	await press("z", 600);
	expect(!logs.some((l) => l.startsWith("[S8] question")) && state().startsWith(`[S6] state likes=${lib.likes(53)} points=186`), `a solved help post stays solved after a reload: no question, no pay (${state()})`);

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
