// Web smoke test: serves build/web, loads it in Chromium, walks S1 -> the map (MAP) with the keyboard, waits for a wild encounter on the cable tangles of the field north of Startsidan, plays the real battle (S5) with the keyboard and walks back.
// The walks are planned from the room files the game reads (tools/smoke_lib.cjs), so a change of the world's layout does not break them.
// Run: NODE_PATH=$(npm root -g) node tools/smoke_web.cjs [outdir]   (needs the playwright package)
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

async function waitFor(logs, text, ms = 60000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (logs.filter((l) => l.includes(text)).length >= times) return true;
		await sleep(100);
	}
	return false;
}

const { where, tap } = lib;

// Plays a battle with the keyboard: Z picks Argumentera, a Defend (down, Z) when HP is under 45%, Z closes the result screen.
async function playBattle(page, logs, ms = 150000) {
	const end = Date.now() + ms;
	let seen = 0;
	let closed = false;
	while (Date.now() < end) {
		if (logs.some((l) => l.startsWith("[S4] done"))) return true;
		const menus = logs.filter((l) => l.startsWith("[S5] menu round"));
		if (menus.length > seen) {
			seen = menus.length;
			const m = menus[menus.length - 1].match(/hp (\d+)\/(\d+)/);
			await sleep(250);
			if (m && +m[1] / +m[2] < 0.45) await page.keyboard.press("ArrowDown");
			await page.keyboard.press("KeyZ");
		} else if (!closed && logs.some((l) => l.startsWith("[S5] result screen"))) {
			closed = true;
			await sleep(600);
			await page.keyboard.press("KeyZ");
		} else if (!closed) {
			await page.keyboard.press("KeyZ"); // every page of a round's lines waits for Z
			await sleep(250);
		}
		await sleep(200);
	}
	return false;
}

(async () => {
	fs.mkdirSync(outDir, { recursive: true });
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const url = `http://127.0.0.1:${server.address().port}/?log_steps&new_game`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const logs = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	await page.goto(url);

	expect(await waitFor(logs, "[S2] ready"), "game booted and printed [S2] ready");
	expect(logs.includes("[S2] room S1 (3, 9)"), "a new game starts in S1 at the P tile (3, 9)");
	await page.keyboard.press("Shift"); // first key press: unlocks audio in the browser, moves nothing
	await sleep(500);
	await page.screenshot({ path: path.join(outDir, "s2-web-s1.png") });

	// Stammisen stands at (9, 4) in S1: walk to the tile below him, face him, talk, and mash Z through his five boxes (two presses each:
	// finish typing, next box). The press that closes the last box must not start the talk again; one more Z afterwards does (a bark),
	// so he is free again.
	const s1 = lib.loadRoom("S1");
	const stammisen = [...s1.objects.values()].find((o) => o.id === "stammisen_s1");
	expect(await lib.goTo(page, logs, [+stammisen.col, +stammisen.row + 1]), "the walk to the tile below Stammisen goes as planned");
	await tap(page, logs, "ArrowUp"); // blocked by Stammisen: turns to face him
	const talks = () => logs.filter((l) => l.startsWith("[S2] interact stammisen_s1 npc")).length;
	await page.keyboard.press("KeyZ");
	expect(await waitFor(logs, "[S2] interact stammisen_s1 npc", 3000), "Z next to Stammisen starts his talk");
	await page.screenshot({ path: path.join(outDir, "s2-web-talk.png") });
	for (let i = 0; i < 10; i++) { await sleep(200); await page.keyboard.press("KeyZ"); }
	await sleep(1200);
	expect(talks() === 1, `the press that closed the last box did not start the talk again (${talks()} talks)`);
	await page.keyboard.press("KeyZ");
	expect(await waitFor(logs, "[S2] interact stammisen_s1 npc", 3000, 2), "after the talk Z reaches Stammisen again (a bark)");
	for (let i = 0; i < 2; i++) { await sleep(300); await page.keyboard.press("KeyZ"); }
	await sleep(600);
	expect(talks() === 2, `the bark closed without a third talk (${talks()} talks)`);

	// Out through the one door of Startsidan, in the middle of its bottom wall, onto the map in front of the building.
	const frontDoor = lib.doorTo(s1, "MAP");
	const out = lib.planPath(s1, [where(logs).x, where(logs).y], [frontDoor.x, frontDoor.y]);
	await lib.walkTiles(page, logs, out);
	const map = lib.loadRoom("MAP");
	const house = lib.doorTo(map, "S1");
	expect(await waitFor(logs, "[S2] room MAP", 5000), "walking out of the door lands on the map");
	const landed = where(logs);
	expect(landed.room === "MAP" && landed.x === house.x && landed.y === house.y + 1, `and in front of Startsidan's door (${JSON.stringify(landed)})`);
	await sleep(500);
	await page.screenshot({ path: path.join(outDir, "s2-web-map.png") });

	// North to the cable tangles of the field A (data/map_regions.csv, zone FIELD_A), then pace up and down until the zone rolls an
	// encounter (the pity step forces one by 40).
	const field = lib.readCsv("map_regions.csv").find((r) => r.zone_id === "FIELD_A");
	// the tangle tile of the field nearest to the door by a planned walk: every tile of the field rolls, so a long walk through it may meet the
	// fight on the way, which is what the next step wants too
	let inField = null;
	let shortest = Infinity;
	for (let y = +field.row; y < +field.row + +field.h; y++) {
		for (let x = +field.col; x < +field.col + +field.w; x++) {
			if (!".R".includes(lib.glyph(map, x, y)) || map.objects.has(`${x},${y}`)) continue;
			const plan = lib.planPath(map, [landed.x, landed.y], [x, y]);
			if (plan !== null && plan.length < shortest) { shortest = plan.length; inField = [x, y]; }
		}
	}
	const reached = inField !== null && await lib.goTo(page, logs, inField);
	expect(reached || (inField !== null && logs.some((l) => l.startsWith("[S2] encounter"))), `the nearest tangle tile of the field is reachable on foot, or a fight met the player on the way (${JSON.stringify(inField)})`);
	const end = Date.now() + 70000;
	let key = "ArrowUp";
	while (Date.now() < end && !logs.some((l) => l.includes("[S2] encounter"))) {
		await page.keyboard.down(key);
		await sleep(900);
		await page.keyboard.up(key);
		await sleep(300);
		key = key === "ArrowUp" ? "ArrowDown" : "ArrowUp";
	}
	const encounter = logs.find((l) => l.includes("[S2] encounter")) || "";
	expect(encounter.includes('"wild"') && encounter.includes('"FIELD_A"'), `a wild encounter fires in zone FIELD_A (${encounter})`);
	await page.screenshot({ path: path.join(outDir, "s2-web-encounter.png") });

	// S4: the EncounterManager plays the transition (1.2 s), runs the battle mode and hands control back.
	expect(await waitFor(logs, "[S4] start", 3000), "the EncounterManager starts the encounter");
	// Screenshots are slow in software GL, so freeze the game with the pause key (Escape) while one is taken.
	const shot = async (name) => {
		await page.keyboard.press("Escape");
		await sleep(400);
		await page.screenshot({ path: path.join(outDir, name) });
		await page.keyboard.press("Escape");
	};
	expect(await waitFor(logs, "[S4] line", 3000), "the transition line shows on the ink");
	await shot("s4-web-line.png");
	expect(await waitFor(logs, "[S4] mode battle", 4000), "the data-chosen mode scene starts");
	// The opening lines stay up until Z closes them (the first press shows the rest of a page, the second moves on).
	for (let end = Date.now() + 20000; Date.now() < end && !logs.some((l) => l.startsWith("[S5] menu round 1")); ) {
		await page.keyboard.press("KeyZ");
		await sleep(300);
	}
	expect(logs.some((l) => l.startsWith("[S5] menu round 1")), "the battle opens its menu once Z has closed the opening line");
	await shot("s4-web-battle.png");
	expect(await playBattle(page, logs), "the battle is played to its result screen and the EncounterManager hands control back");
	// The fight is played by a masher (Attack, Defend under 45 % HP), so it is not always won: it can also be lost, or hit the turn
	// limit and end in a timeout (on 22 Oct two runs in twelve were not won, one of them a timeout). Whatever the result, the EncounterManager has to pay it out as a
	// battle outcome. The win's own rewards are checked by smoke_s5_web.cjs, whose fights are seeded.
	const rewards = logs.find((l) => l.startsWith("[S4] rewards")) || "no [S4] rewards line";
	const outcome = (rewards.match(/"outcome": "(\w+)"/) || [])[1];
	expect(["win", "lose", "flee", "timeout"].includes(outcome), `the result of the fight is paid out as a battle outcome (${rewards})`);
	await sleep(300);

	// Back down the field to the front of Startsidan and up through its door to S1.
	expect(await lib.goTo(page, logs, [landed.x, landed.y]), "control comes back after the encounter and the walk back to Startsidan's door goes as planned");
	await tap(page, logs, "ArrowUp");
	expect(await waitFor(logs, "[S2] room S1", 5000, 2), "the door of Startsidan leads back to S1");
	await sleep(500);
	await page.screenshot({ path: path.join(outDir, "s2-web-back.png") });

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
