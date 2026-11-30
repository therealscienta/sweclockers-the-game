// Web smoke test for the password mini-game (docs/GDD-tech.md section 38) on a phone: the page around the game with its touch pad
// (tools/site/game.html, served at /spela/), the web build, in Chromium with a phone's screen and finger. The game is started through
// the test hook `sweclockersTest.miniPw()` (the debug key F1 does the same on a desktop) and played with the pad only: the cards, the five
// messages, the passphrase, the cracker (A held), Behåll, step 2's cursor and placing, the start, the pause box and Logga ut, which is a flee.
// It checks that every step answers the pad as the keys do, that nothing waits for a key the pad has not got, that the screens fit the phone
// and that the game prints its `[PW]` lines (begin, finished) and no error. Not played here: the 90 seconds of the attack to its report
// (`tools/check_minigame_pw.gd` plays them at speed), a real phone's frame pacing and sound.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_pw_web.cjs   (needs the playwright package)
// SHOTS=<folder> saves a screenshot of each step.
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..", "build", "web");
const site = path.join(__dirname, "site");
const types = { ".html": "text/html", ".js": "text/javascript", ".wasm": "application/wasm", ".png": "image/png", ".pck": "application/octet-stream" };

const gamePage = () => fs.readFileSync(path.join(site, "game.html"), "utf8")
	.replace("__ROBOTS__", "noindex")
	.replace("__TITLE_LOGO__", "data:image/png;base64," + fs.readFileSync(path.join(site, "title_logo.png")).toString("base64"))
	.replace("__DOWNLOAD_URL__", "#");

const server = http.createServer((req, res) => {
	const url = decodeURIComponent(req.url.split("?")[0]);
	if (url === "/") { res.writeHead(200, { "Content-Type": "text/html" }).end(gamePage()); return; }
	if (!url.startsWith("/spela/")) { res.writeHead(404).end(); return; }
	const file = path.join(root, url.slice("/spela".length).replace(/\/$/, "/index.html"));
	if (!file.startsWith(root) || !fs.existsSync(file)) { res.writeHead(404).end(); return; }
	res.writeHead(200, { "Content-Type": types[path.extname(file)] || "application/octet-stream" });
	fs.createReadStream(file).pipe(res);
});

const failures = [];
const expect = (ok, what) => { console.log(`${ok ? "ok  " : "FAIL"} ${what}`); if (!ok) failures.push(what); };
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const count = (logs, text) => logs.filter((l) => l.includes(text)).length;
const SHOTS = process.env.SHOTS || "";

async function waitFor(logs, text, ms = 60000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (count(logs, text) >= times) return true;
		await sleep(100);
	}
	return false;
}

(async () => {
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const context = await browser.newContext({ deviceScaleFactor: 3, isMobile: true, hasTouch: true, viewport: { width: 844, height: 390 } });
	const page = await context.newPage();
	const logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	await context.addInitScript({ path: path.join(__dirname, "smoke_probe.js") });
	await page.goto(`http://127.0.0.1:${server.address().port}/?test_hooks`);
	const cdp = await context.newCDPSession(page);
	const ev = async (expression) => (await cdp.send("Runtime.evaluate", { expression, returnByValue: true, awaitPromise: true, userGesture: false })).result.value;
	const inGame = (expression) => ev(`(function () { var w = document.getElementById("game").contentWindow; return (${expression}); })()`);
	const centre = async (selector) => {
		const r = JSON.parse(await ev(`JSON.stringify(document.querySelector(${JSON.stringify(selector)}).getBoundingClientRect())`));
		return { x: r.x + r.width / 2, y: r.y + r.height / 2 };
	};
	const press = async (selector, ms = 140, after = 200) => {
		const c = await centre(selector);
		await cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ id: 1, x: c.x, y: c.y }] });
		await sleep(ms);
		await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
		await sleep(after);
	};
	const dir = (way, ms = 110) => press(`#dpad .arm.${way}`, ms, 150);
	const parse = (line, prefix) => {
		const out = {};
		for (const part of line.slice(prefix.length).split(" ")) { const [k, v] = part.split("="); out[k] = isNaN(Number(v)) ? v : Number(v); }
		return out;
	};
	// The mini-game's own view (the test hook pwState), one `[PW] state` line per call.
	const st = async () => {
		const before = count(logs, "[PW] state");
		await inGame("w.sweclockersTest.pwState()");
		await waitFor(logs, "[PW] state", 3000, before + 1);
		const line = logs.filter((l) => l.startsWith("[PW] state")).pop();
		return line ? parse(line.replace(/cursor=(-?\d+),(-?\d+)/, "cursor=$1;$2"), "[PW] state ") : {};
	};
	// A finger on A until the mini-game has reached `want` (a predicate on the state), at most `tries` presses.
	const aUntil = async (want, tries = 8, after = 450) => {
		let s = await st();
		for (let i = 0; i < tries && !want(s); i++) {
			await press(A, 130, after);
			s = await st();
		}
		return s;
	};
	// A question in a box: A until its choices show (box state 3), `rows` presses of down, A.
	const answer = async (rows) => {
		let s = await st();
		for (let i = 0; i < 20 && s.box !== 3; i++) { await press(A, 130, 350); s = await st(); }
		for (let i = 0; i < rows; i++) await dir("down");
		await press(A, 130, 500);
	};
	const shot = async (label) => {
		if (!SHOTS) return;
		const s = await cdp.send("Page.captureScreenshot", { format: "png" });
		fs.mkdirSync(SHOTS, { recursive: true });
		fs.writeFileSync(path.join(SHOTS, `pw-${label}.png`), Buffer.from(s.data, "base64"));
	};
	const A = ".round.a";
	const PAUSE = ".padR .pill";
	const PHASE = { CARD1: 0, MAIL: 1, FEEDBACK: 2, MAIL_END: 3, PASS: 4, CRACK: 5, CARD2: 6, PREP: 7, PLAY: 8, REPORT: 9 };

	expect(await waitFor(logs, "[S2] ready", 90000), "the game booted and printed [S2] ready");
	await sleep(1500);
	// The title, a new game, and the first text of it, all with the pad.
	await press(A);
	await sleep(600);
	await press(A);
	expect(await waitFor(logs, "[S11] game new", 15000), "A on Nytt spel starts a game");
	await sleep(2500);
	for (let i = 0; i < 12; i++) { await press(A, 120, 400); }

	// The mini-game through the hook, as the debug key F1 starts it on a desktop.
	await inGame("w.sweclockersTest.miniPw()");
	expect(await waitFor(logs, "[PW] begin", 20000), "the mini-game begins (the boot line, then the console)");
	await sleep(1500);
	let s = await st();
	expect(s.phase === PHASE.CARD1, `it opens on the first card (phase ${s.phase})`);
	await shot("1-card");
	s = await aUntil((x) => x.phase === PHASE.MAIL);
	expect(s.phase === PHASE.MAIL && s.mail === 0, `A on the pad takes the card away: the first message (${JSON.stringify(s)})`);
	await shot("2-message");

	// Step 1: five messages. The cross moves the answer, A answers, A reads the verdict.
	for (let i = 0; i < 5; i++) {
		s = await st();
		if (s.phase !== PHASE.MAIL || s.mail !== i) break;
		if (i % 2 === 1) await dir("right");
		await press(A, 130, 500);
		s = await st();
		if (i === 0) { expect(s.phase === PHASE.FEEDBACK, `A answers: the verdict box (phase ${s.phase})`); await shot("3-verdict"); }
		await aUntil((x) => x.phase === PHASE.MAIL ? x.mail === i + 1 : x.phase === PHASE.MAIL_END, 6, 600);
	}
	s = await st();
	expect(s.phase === PHASE.MAIL_END, `five answers lead to the sorted list (phase ${s.phase})`);
	await shot("4-sorted");
	s = await aUntil((x) => x.phase === PHASE.PASS);
	expect(s.phase === PHASE.PASS, `A goes on to the passphrase (phase ${s.phase})`);
	await shot("5-passphrase");

	// The passphrase: four words from the bottom of the list (the strong ones), picked with the cross and A.
	for (let i = 0; i < 8; i++) await dir("down", 90);
	await press(A);
	for (let i = 0; i < 3; i++) { await dir("down", 90); await press(A); }
	s = await st();
	expect(s.picks === 4, `four words picked with the pad (${s.picks})`);
	await shot("6-picked");
	await press(A, 130, 600);   // Testa
	s = await st();
	expect(s.phase === PHASE.CRACK, `A on Testa starts the cracker (phase ${s.phase})`);
	// Holding A speeds the cracker up; the pad's A is held by a finger that stays down.
	const c = await centre(A);
	await cdp.send("Input.dispatchTouchEvent", { type: "touchStart", touchPoints: [{ id: 3, x: c.x, y: c.y }] });
	await sleep(2500);
	await shot("7-cracker");
	for (let i = 0; i < 60; i++) { s = await st(); if (s.asking === 1) break; await sleep(500); }
	await cdp.send("Input.dispatchTouchEvent", { type: "touchEnd", touchPoints: [] });
	expect(s.asking === 1, `the cracker ends with the question Behåll or Byt ord (${JSON.stringify(s)})`);
	await sleep(500);
	await shot("8-result");
	await answer(0);   // Behåll
	s = await aUntil((x) => x.phase >= PHASE.CARD2, 4);
	expect(s.phase === PHASE.CARD2, `Behåll leads to the second card (phase ${s.phase})`);
	await shot("9-card2");
	s = await aUntil((x) => x.phase >= PHASE.PREP);
	expect(s.phase === PHASE.PREP, `A goes on to the field (phase ${s.phase})`);
	await shot("10-field");

	// Step 2: place two defences, then A on the database starts the attack.
	const credits0 = s.credits;
	const free0 = s.free;   // step 1 gave free Saltkar, so the first defence may cost no credits
	await dir("right");
	await press(A, 130, 500);
	s = await st();
	expect(s.credits < credits0 || s.free < free0, `A places a defence and takes its price or a free Saltkar (credits ${credits0} -> ${s.credits}, free ${free0} -> ${s.free})`);
	await dir("down");
	await press(".round.b", 130, 300);   // B changes the defence
	await press(A, 130, 500);
	for (let i = 0; i < 6; i++) await dir("right", 90);
	s = await st();
	expect(String(s.cursor).startsWith("8;"), `the cursor reaches the database (${s.cursor})`);
	await shot("11-placed");
	await press(A, 130, 1500);
	s = await st();
	expect(s.phase === PHASE.PLAY, `A on the database starts the attack (phase ${s.phase})`);
	await sleep(7000);
	s = await st();
	expect(s.phase === PHASE.PLAY && s.wave >= 1, `the first wave is under way (wave ${s.wave}, leak ${s.leak})`);
	await shot("12-attack");

	// Paus: Fortsätt goes on, Logga ut asks and ends it as a flee.
	await press(PAUSE, 140, 900);
	s = await st();
	expect(s.dialogue === 1, "Paus on the pad opens the pause box");
	await shot("13-pause");
	await answer(0);   // Fortsätt
	await sleep(700);
	s = await st();
	expect(s.dialogue === 0 && s.phase === PHASE.PLAY, `Fortsätt closes it and the attack goes on (${JSON.stringify(s)})`);
	await press(PAUSE, 140, 900);
	await answer(1);   // Logga ut
	await sleep(500);
	s = await st();
	expect(s.dialogue === 1, "Logga ut asks first");
	await answer(0);   // Ja
	expect(await waitFor(logs, "[PW] finished", 15000), "Ja ends the mini-game with its result");
	const done = logs.filter((l) => l.includes("[PW] finished")).pop() || "";
	expect(/outcome": "flee"|outcome: flee/.test(done) || done.includes("flee"), `as a flee (${done.slice(0, 90)})`);
	await sleep(2500);
	await shot("14-back");
	expect(errors.filter((e) => !e.includes("favicon")).length === 0, `no error in the console (${errors.slice(0, 2).join(" | ")})`);
	await browser.close();
	server.close();
	if (failures.length) { console.log(`\n${failures.length} FAILED`); process.exit(1); }
	console.log("\nSMOKE PASS");
})().catch((e) => { console.error(e); process.exit(1); });
