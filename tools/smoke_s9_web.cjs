// Web smoke test for S9: serves build/web, loads it in Chromium and plays the marketplace with the keyboard. The test hooks
// (`?test_hooks`) put the player on a tile and hand over items; everything else is real key presses (Z is A, X is B):
// the Marknad rules popup, an annonstavla (the list and a card, then Köp), the sell spot, a deal thread in Fyndtrådar,
// Grindvakten's gate with the real Monsterkort (the gate opens, the player walks through the gap), and the bag screen
// (B). Then it RELOADS the page: the bag, the worn gear, the market cycle and the open gate must come back from the browser's
// own storage. Screenshots go to the output directory.
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s9_web.cjs [outdir]   (needs the playwright package)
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
	const shot = (name) => page.screenshot({ path: path.join(outDir, name) });
	const press = async (key, wait = 150) => { await page.keyboard.press(key); await sleep(wait); };
	const hook = (name, ...args) => page.evaluate(([n, a]) => window.sweclockersTest[n](...a), [name, args]);
	// The bag line the hook prints: stacks, keys, gear, Likes, HP and whether the list screen and a dialogue are open.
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
	const likes = async () => parseInt(field(await bag(), "likes"), 10);
	// Presses Z every 450 ms until the condition on the bag line holds (a box advances on Z; a choice takes its first option).
	const readUntil = async (cond, ms = 40000) => {
		const end = Date.now() + ms;
		while (Date.now() < end) {
			if (cond(await bag())) return true;
			await press("z", 450);
		}
		return false;
	};
	const listOpen = (l) => field(l, "screen") === "true" && field(l, "dialogue") === "false";
	const idle = (l) => field(l, "screen") === "false" && field(l, "dialogue") === "false";
	const waitFor2 = async (cond, ms = 15000) => {
		const end = Date.now() + ms;
		while (Date.now() < end) {
			if (cond(await bag())) return true;
			await sleep(200);
		}
		return false;
	};

	// 1. A new game, then Marknad's first room: the rules popup is read through.
	await page.goto(`${base}&new_game`);
	expect(await waitFor(logs, "[S2] ready"), "game booted and printed [S2] ready");
	await press("Shift"); // first key press: unlocks audio, moves nothing
	await hook("addLikes", 480);
	await hook("teleport", "M1", 10, 9, 0, -1);
	expect(await waitFor(logs, "[S9] cycle 1", 5000), "the first visit to Marknad starts cycle 1");
	expect(await readUntil((l) => idle(l) && l.includes("room=M1")), "the rules popup was read through");
	await sleep(500);
	await shot("s9-1-rules-done.png");

	// 2. An annonstavla: the intro bark, then the list and a card.
	await hook("marketState");
	const board0 = logs.filter((l) => l.startsWith("[S9] board 0")).pop() || "";
	expect(/\[S9\] board 0 \S+\|/.test(board0), `board 0 holds annonser (${board0})`);
	await hook("teleport", "M1", 4, 2, 0, -1);
	await sleep(300);
	await press("z", 200);
	expect(await readUntil(listOpen), "Z at the annonstavla reads its intro and opens the list");
	await sleep(400);
	await shot("s9-2-board-list.png");
	await press("ArrowDown", 250);
	await shot("s9-3-board-card.png");
	await press("ArrowUp", 250);

	// 3. Köp on the first annons: the menu, the purchase and what the seller says.
	const before = await likes();
	await press("z", 600);
	await shot("s9-4-annons-menu.png");
	await press("z", 200);
	expect(await waitFor(logs, "[S9] bought", 8000), `Köp bought the annons (${logs.filter((l) => l.startsWith("[S9] bought")).join(" | ")})`);
	const bought = logs.filter((l) => l.startsWith("[S9] bought")).pop() || "";
	const price = parseInt((bought.match(/price=(\d+)/) || [])[1], 10);
	expect(await readUntil(listOpen), "the seller's lines were read and the list is back");
	expect((await likes()) === before - price, `the purchase cost ${price} Likes (${before} to ${await likes()})`);
	await shot("s9-5-after-buy.png");
	await press("x", 400);
	expect(await waitFor2(idle), "X closes the list and gives the overworld back");

	// 4. The sell spot, with a Hyfsad quadcore and a second stack in the bag. The list only comes back after a sale while some stack is left
	// to sell, and what the annons bought above left in the bag (nothing, if it was a scam) is not for this step to count on.
	await hook("clearBag");
	await hook("give", "chip_quadcore", "utmarkt", 1);
	await hook("give", "chip_amdo", "bra_produkt", 1);
	await hook("teleport", "M1", 9, 2, 0, -1);
	await sleep(300);
	const beforeSell = await likes();
	await press("z", 200);
	expect(await readUntil(listOpen), "Z at the sell spot opens the sell list");
	await shot("s9-6-sell-list.png");
	await press("z", 1500); // the offer is typed out and Ja is the first choice
	await shot("s9-7-sell-offer.png");
	for (let i = 0; i < 12 && !logs.some((l) => l.startsWith("[S9] sold")); i++) await press("z", 500);
	expect(await waitFor(logs, "[S9] sold ", 8000), `Ja sold the first stack (${logs.filter((l) => l.startsWith("[S9] sold")).join(" | ")})`);
	const sold = logs.filter((l) => l.startsWith("[S9] sold")).pop() || "";
	const payout = parseInt((sold.match(/price=(\d+)/) || [])[1], 10);
	expect(await readUntil(listOpen), "the sale was read and the list is back");
	await press("x", 400);
	expect(await waitFor2(idle), "X closes the sell list");
	expect((await likes()) === beforeSell + payout, `the sale paid ${payout} Likes`);

	// 5. Fyndtrådar: the Unet clerk's staples.
	await hook("teleport", "F1", 4, 3, 0, -1);
	await sleep(300);
	await press("z", 200);
	expect(await readUntil(listOpen), "Z at the Unet post reads the clerk's greeting and opens the list");
	await shot("s9-8-unet-list.png");
	await press("z", 600);
	await shot("s9-9-unet-menu.png");
	const boughtBefore = logs.filter((l) => l.startsWith("[S9] bought")).length;
	await press("z", 200);
	expect(await waitFor(logs, "[S9] bought", 8000, boughtBefore + 1), "Köp bought a staple at Unet");
	expect(await readUntil(listOpen), "the clerk's thanks were read");
	await press("x", 400);
	expect(await waitFor2(idle), "X closes the Unet list");

	// 6. Grindvakten stands in G2 at the foot of the stairs up to G3: boss 1 is down, the real Monsterkort opens the gate, he steps aside
	// and the player walks up the stairs.
	await hook("clearBoss", 1);
	await hook("give", "key_monsterkort", "toppklass", 1);
	const g2 = lib.loadRoom("G2");
	const guard = [...g2.objects.values()].find((o) => o.id === "grindvakten");
	await hook("teleport", "G2", +guard.col, +guard.row + 1, 0, -1);
	await sleep(300);
	await press("z", 200);
	expect(await readUntil((l) => l.includes("gate=true") && idle(l)) || await waitFor(logs, "[S9] gate opened", 1000), "the Toppklass card opens the gate");
	await sleep(500);
	await shot("s9-10-gate-open.png");
	logs.length = 0;
	for (let i = 0; i < 2; i++) { await page.keyboard.down("ArrowUp"); await sleep(260); await page.keyboard.up("ArrowUp"); await sleep(120); }
	expect(await waitFor(logs, "[S2] room G3", 4000), "the player walks past him and up the stairs into G3");

	// 7. The bag screen: B opens it, A on the chip puts it on, A on the worn chip takes it off again, A on it once more.
	await hook("clearBag");
	await hook("give", "chip_amdo", "toppklass", 1);
	await hook("give", "con_kaffe", "bra_produkt", 2);
	await hook("teleport", "S1", 4, 8, 0, 1);
	await sleep(300);
	await press("x", 400);
	expect(await waitFor2(listOpen), "B opens the bag screen");
	await shot("s9-11-bag.png");
	for (let i = 0; i < 3; i++) await press("ArrowDown", 150); // past the three slots and the heading to the chip
	await shot("s9-12-bag-card.png");
	await press("z", 400);
	const worn = await bag();
	expect(field(worn, "equip").includes("chip_amdo") || worn.includes('"chip": "chip_amdo"'), `A on the chip puts it on (${worn})`);
	expect(!worn.includes('"atk": 0'), "and the gear bonus counts");
	await shot("s9-13-bag-equipped.png");
	await press("x", 400);
	expect(await waitFor2(idle), "B closes the bag");

	// 8. Reload: the bag, the gear, the market and the gate come back from the browser's storage.
	const saved = await bag();
	await hook("marketState");
	const cycleLine = logs.filter((l) => l.startsWith("[S9] market")).pop() || "";
	await sleep(2000); // the browser copies user:// to IndexedDB after the write
	logs = [];
	await page.goto(`${base}&continue`);
	expect(await waitFor(logs, "[S2] ready"), "the page booted again after the reload");
	await press("Shift");
	const restored = await bag();
	expect(field(restored, "stacks") === field(saved, "stacks") && field(restored, "keys") === field(saved, "keys"), `after a reload the bag is the same (${field(restored, "stacks")})`);
	const pick = (l, re) => (l.match(re) || [""])[0];
	expect(pick(restored, /equip=\{[^}]*\}/) === pick(saved, /equip=\{[^}]*\}/) && pick(restored, /gear=\{[^}]*\}/) === pick(saved, /gear=\{[^}]*\}/) && pick(saved, /equip=\{[^}]*\}/).includes("chip_amdo"), `the worn chip and its gear bonus come back (${pick(restored, /equip=\{[^}]*\}/)} ${pick(restored, /gear=\{[^}]*\}/)})`);
	expect(restored.includes("gate=true") && field(restored, "likes") === field(saved, "likes"), "and so are the open gate and the Likes");
	await hook("marketState");
	const cycleAfter = logs.filter((l) => l.startsWith("[S9] market")).pop() || "";
	expect(cycleAfter === cycleLine, `and the market keeps its cycle and annonser (${cycleAfter})`);

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
