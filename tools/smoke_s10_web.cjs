// Web smoke test for S10: serves build/web, loads it in Chromium with `?test_hooks` (so the title comes first) and listens to the page's Web Audio
// graph with a tap (an AnalyserNode that every connection to the destination is copied to), so that "music plays" and "a sound
// plays" are read off the audio the browser really mixes, not off what the game says it does. It checks that: nothing sounds
// before the first key (the browser's autoplay lock), the title theme starts on the first key, the title's menu has its sounds,
// Nytt spel crossfades to the hub tune, a tune moves on in real time, a
// door to another area crossfades to the next tune without a gap, two hardware tunes swap at the same position, a sound is
// heard on its own when the music is muted, the volume of each bus silences its sound, a pause makes the music quieter, a battle
// and a boss stage bring their own tunes and sounds, the victory jingle plays to the end of its music and then the area tune
// comes in without a gap, and no tune hitches on its start (every track is registered as a sample at boot, a start is timed).
// Run: GODOT=/path/to/godot tools/build.sh web, then NODE_PATH=$(npm root -g) node tools/smoke_s10_web.cjs   (needs the playwright package)
const http = require("http");
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const root = path.resolve(__dirname, "..", "build", "web");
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
const count = (logs, text) => logs.filter((l) => l.includes(text)).length;

async function waitFor(logs, text, ms = 60000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (count(logs, text) >= times) return true;
		await sleep(100);
	}
	return false;
}

// Mash Z until `text` has been logged `times` times. Z skips typing, picks the menu row under the cursor and closes boxes.
async function mash(page, logs, text, ms = 90000, times = 1) {
	const end = Date.now() + ms;
	while (Date.now() < end) {
		if (count(logs, text) >= times) return true;
		await page.keyboard.press("KeyZ");
		await sleep(300);
	}
	return count(logs, text) >= times;
}

// Runs before the game's own scripts: every node that connects to the destination also feeds an analyser, and a timer keeps
// the loudest peak and the series of levels (RMS of the last 2048 samples, every 25 ms) since the last reset.
const tapScript = () => {
	const taps = new Map();
	const connect = AudioNode.prototype.connect;
	const series = [];
	let peak = 0;
	AudioNode.prototype.connect = function (destination, ...rest) {
		const result = connect.call(this, destination, ...rest);
		try {
			if (destination instanceof AudioDestinationNode) {
				let analyser = taps.get(this.context);
				if (!analyser) {
					analyser = this.context.createAnalyser();
					analyser.fftSize = 2048;
					// Mix the way the destination does (a 6-channel bus down to stereo), not the analyser's own 5.1-to-mono (+3 dB).
					analyser.channelCount = 2;
					analyser.channelCountMode = "explicit";
					analyser.channelInterpretation = "speakers";
					taps.set(this.context, analyser);
				}
				connect.call(this, analyser);
			}
		} catch (e) { /* a tap that fails must not break the game's audio */ }
		return result;
	};
	const buffer = new Float32Array(2048);
	setInterval(() => {
		let rms = 0;
		let top = 0;
		for (const analyser of taps.values()) {
			analyser.getFloatTimeDomainData(buffer);
			let sum = 0;
			for (let i = 0; i < buffer.length; i++) { sum += buffer[i] * buffer[i]; top = Math.max(top, Math.abs(buffer[i])); }
			rms += Math.sqrt(sum / buffer.length);
		}
		series.push(rms);
		peak = Math.max(peak, top);
	}, 25);
	window.__tap = {
		reset: () => { series.length = 0; peak = 0; },
		stats: () => ({ peak, min: series.length ? Math.min(...series) : 0, max: series.length ? Math.max(...series) : 0, n: series.length, contexts: taps.size,
			mean: series.length ? series.reduce((a, b) => a + b, 0) / series.length : 0 }),
		state: () => [...taps.keys()].map((c) => c.state).join(","),
	};
};

(async () => {
	await new Promise((r) => server.listen(0, "127.0.0.1", r));
	const url = `http://127.0.0.1:${server.address().port}/?test_hooks`;
	const browser = await chromium.launch({ args: ["--use-angle=swiftshader", "--enable-unsafe-swiftshader", "--ignore-gpu-blocklist"] });
	const page = await browser.newPage({ viewport: { width: 1280, height: 720 } });
	const logs = [];
	const stamps = [];
	const errors = [];
	page.on("console", (m) => { logs.push(m.text()); stamps.push(Date.now()); if (m.type() === "error") errors.push(m.text()); });
	page.on("pageerror", (e) => errors.push(String(e)));
	await page.addInitScript(tapScript);
	await page.goto(url);

	const hook = (name, ...args) => page.evaluate(([n, a]) => window.sweclockersTest[n](...a), [name, args]);
	const tap = async (ms) => { await page.evaluate(() => window.__tap.reset()); await sleep(ms); return page.evaluate(() => window.__tap.stats()); };
	// The game's own view of the audio: one log line per call.
	const state = async () => {
		const before = count(logs, "[S10] audio");
		await hook("audioState");
		await waitFor(logs, "[S10] audio", 3000, before + 1);
		const line = logs.filter((l) => l.startsWith("[S10] audio")).pop();
		const out = {};
		for (const part of line.slice("[S10] audio ".length).split(" ")) { const [k, v] = part.split("="); out[k] = isNaN(Number(v)) ? v : Number(v); }
		return out;
	};
	// Presses Z (skip the typing, then the next box) until the bag state says no dialogue is open.
	const closeDialogue = async () => {
		for (let i = 0; i < 30; i++) {
			const before = count(logs, "[S9] bag");
			await hook("bagState");
			await waitFor(logs, "[S9] bag", 3000, before + 1);
			if (!logs.filter((l) => l.startsWith("[S9] bag")).pop().includes("dialogue=true")) return true;
			await page.keyboard.press("KeyZ");
			await sleep(350);
		}
		return false;
	};
	// When the n-th log line that starts with `text` arrived (ms since the epoch), or 0.
	const when = (text, n = 1) => { let seen = 0; for (let i = 0; i < logs.length; i++) if (logs[i].startsWith(text) && ++seen === n) return stamps[i]; return 0; };
	const musicLog = () => logs.filter((l) => l.startsWith("[S10] music ")).map((l) => l.slice("[S10] music ".length));
	const sfxLog = () => logs.filter((l) => l.startsWith("[S10] sfx ")).map((l) => l.slice("[S10] sfx ".length).split(" ")[0]);
	const fmt = (s) => `peak ${s.peak.toFixed(3)}, mean ${s.mean.toFixed(4)}, min ${s.min.toFixed(4)}, max ${s.max.toFixed(4)}`;

	expect(await waitFor(logs, "[S2] ready"), "game booted and printed [S2] ready");
	expect(await page.evaluate(() => typeof window.sweclockersTest.audioState === "function"), "the page has the audio test hooks");

	// 1. The browser's lock: nothing sounds before the first key, and the theme that was asked for waits.
	let quiet = await tap(1500);
	expect(quiet.peak < 0.002, `silent before the first key (${fmt(quiet)})`);
	let s = await state();
	expect(s.unlocked === 0 && s.voices === 0, `Audio is locked and plays nothing (${JSON.stringify(s)})`);

	// 2. The first key unlocks it: the title theme starts (with its BIOS beep, which the quick fade leaves), the menu has its
	// sounds, and Nytt spel moves on to the hub tune.
	await page.evaluate(() => window.__tap.reset());
	await page.keyboard.press("Shift");
	await sleep(800);
	const beep = await page.evaluate(() => window.__tap.stats());
	expect(beep.peak > 0.06, `the first key starts the theme and its opening beep is heard (${fmt(beep)})`);
	await sleep(3200);
	const theme = await tap(1500);
	s = await state();
	expect(s.unlocked === 1 && s.music === "title" && s.voices === 1, `the title theme plays (${JSON.stringify(s)})`);
	expect(theme.peak > 0.03 && theme.mean > 0.03, `and the browser mixes its tune (${fmt(theme)}, context ${await page.evaluate(() => window.__tap.state())})`);
	// The streams were handed to the browser as samples at boot, so no tune decodes on its first start.
	expect(await waitFor(logs, "[S10] warmed", 20000), "every track is warmed at boot");
	const warmed = logs.filter((l) => l.startsWith("[S10] warmed")).pop();
	console.log(`     ${warmed}`);
	expect(/warmed 12 tracks \(12 registered as samples\)/.test(warmed), `and the browser has all 12 as samples (${warmed})`);
	const sfxStart = sfxLog().length;
	await page.keyboard.press("ArrowDown");
	await sleep(300);
	await page.keyboard.press("ArrowUp");
	await sleep(300);
	expect(sfxLog().slice(sfxStart).filter((x) => x === "menu_move").length >= 1, `the title's menu makes menu_move (${sfxLog().slice(sfxStart).join(",")})`);
	await page.keyboard.press("KeyZ"); // Nytt spel
	expect(await waitFor(logs, "[S11] game new", 20000), "Nytt spel starts a game");
	expect(sfxLog().slice(sfxStart).includes("menu_select"), "and the pick makes menu_select");
	await sleep(2500);
	const hub = await tap(1500);
	s = await state();
	expect(s.music === "hub" && s.voices === 1, `the hub tune takes over from the title theme (${JSON.stringify(s)})`);
	expect(musicLog().slice(0, 2).join(",") === "title,hub", `the tunes went title, hub (${musicLog().join(",")})`);
	expect(hub.peak > 0.03 && hub.mean > 0.005, `and it is mixed (${fmt(hub)})`);
	// The position the game reports is where the sound is. Chromium's own report for a sample ran a second behind it, which put a swap
	// between two hardware tunes a second back and the jingle's handoff a second late.
	const sinceHub = (Date.now() - when("[S10] music hub")) / 1000;
	expect(Math.abs(s.pos - sinceHub) < 0.6, `and the position it reports is where the sound is (${s.pos.toFixed(2)} s, ${sinceHub.toFixed(2)} s since it started)`);
	const pos1 = s.pos;
	await sleep(1000);
	const pos2 = (await state()).pos;
	console.log(`     hub position ${pos1.toFixed(2)} s, then ${pos2.toFixed(2)} s`);
	expect(pos2 - pos1 > 0.6 && pos2 - pos1 < 2.2, `the tune moves on in real time (${pos1.toFixed(2)} s, ${pos2.toFixed(2)} s)`);

	// 3. A door to another area: crossfade to the next tune, with sound the whole way.
	await page.evaluate(() => window.__tap.reset());
	await hook("teleport", "M1", 10, 9, 0, -1);
	await sleep(2200);
	const fade = await page.evaluate(() => window.__tap.stats());
	s = await state();
	expect(s.music === "marknad" && s.voices === 1, `Marknad plays after the move (${JSON.stringify(s)})`);
	expect(fade.min > 0.0015, `no gap in the sound through the crossfade (${fmt(fade)})`);
	await closeDialogue(); // the greeting of Marknad

	// 4. Two hardware tunes swap at the same position.
	await hook("teleport", "D1", 10, 9, 0, -1);
	await sleep(4500);
	const before = await state();
	await hook("teleport", "G1", 10, 9, 0, -1);
	const after = await state();
	console.log(`     D1 -> G1: ${before.music} at ${before.pos.toFixed(2)} s, then ${after.music} at ${after.pos.toFixed(2)} s`);
	expect(before.music === "hardware_stationara" && after.music === "hardware_grafikkort", `the hardware tunes follow the rooms (${before.music}, ${after.music})`);
	expect(before.pos > 3 && after.pos > before.pos - 0.1 && after.pos - before.pos < 1.0, `and the swap keeps the position (${before.pos.toFixed(2)} s, ${after.pos.toFixed(2)} s)`);
	await sleep(1500);
	s = await state();
	expect(s.voices === 1 && s.music === "hardware_grafikkort", `one voice is left once the swap ended (${JSON.stringify(s)})`);

	// 4b. A tune loops: the position comes back to the start and the sound goes on without a gap.
	await page.evaluate(() => window.__tap.reset());
	let last = s.pos;
	let wrapped = false;
	for (let i = 0; i < 30 && !wrapped; i++) {
		await sleep(1500);
		const now = await state();
		wrapped = now.pos < last - 5;
		last = now.pos;
	}
	const looped = await page.evaluate(() => window.__tap.stats());
	console.log(`     the loop wrapped to ${last.toFixed(2)} s; ${fmt(looped)}`);
	expect(wrapped && last < 5, `the tune loops (back at ${last.toFixed(2)} s)`);
	expect(looped.min > 0.0015, `and the sound has no gap through the loop (${fmt(looped)})`);
	expect(count(logs, "[S10] music hardware_grafikkort") === 1, "and it was not started again");

	// 5. The sliders: mute the music and a sound is heard alone; mute the sounds and it is not.
	await hook("volume", "Music", 0);
	await sleep(700);
	const muted = await tap(800);
	expect(muted.peak < 0.004, `Music at step 0 is silent (${fmt(muted)})`);
	await page.evaluate(() => window.__tap.reset());
	await hook("sfx", "error");
	await sleep(600);
	const sound = await page.evaluate(() => window.__tap.stats());
	expect(sound.peak > 0.02, `a sound is heard on its own (${fmt(sound)})`);
	await sleep(700);
	await page.evaluate(() => window.__tap.reset());
	await hook("sfx", "mod_escape");
	await sleep(900);
	const chime = await page.evaluate(() => window.__tap.stats());
	expect(chime.peak > 0.02, `the Moderator escape chime is heard (${fmt(chime)})`);
	await hook("volume", "SFX", 0);
	await sleep(300);
	await page.evaluate(() => window.__tap.reset());
	await hook("sfx", "error");
	await sleep(600);
	const hushed = await page.evaluate(() => window.__tap.stats());
	expect(hushed.peak < 0.004, `SFX at step 0 silences it (${fmt(hushed)})`);
	await hook("volume", "SFX", 8);
	await hook("volume", "Music", 8);
	await sleep(500);
	const back = await tap(800);
	expect(back.peak > 0.03, `and the music is back at the stored step (${fmt(back)})`);

	// 6. The pause makes the music quieter and does not stop it.
	const loud = (await state());
	await page.keyboard.press("Escape");
	await sleep(700);
	const paused = await state();
	const duck = await tap(800);
	expect(paused.duck < -5 && Math.abs(loud.duck) < 0.1 && paused.pos > loud.pos, `paused: the Music bus is ${paused.duck.toFixed(1)} dB lower and the tune goes on (${loud.pos.toFixed(2)} s, ${paused.pos.toFixed(2)} s)`);
	expect(duck.mean < back.mean * 0.8 && duck.peak > 0.005, `and it is quieter in the browser (${duck.mean.toFixed(4)} against ${back.mean.toFixed(4)})`);
	await page.keyboard.press("Escape");
	await sleep(500);
	s = await state();
	expect(Math.abs(s.duck) < 0.1, `unpaused: the duck is gone (${s.duck.toFixed(1)} dB)`);

	// 7. A battle: its tune, the sounds of its events, the jingle at the end, and the tune of the room again.
	await hook("teleport", "S1", 3, 9, 0, -1);
	await sleep(1500);
	const mark = musicLog().length;
	const sfxMark = sfxLog().length;
	await hook("battle", "troll_bait", 1, false);
	expect(await waitFor(logs, "[S4] mode battle", 8000), "a battle starts");
	expect(await mash(page, logs, "[S5] menu round 1", 25000), "and opens its menu once Z has closed its opening line");
	s = await state();
	expect(s.music === "battle", `the battle tune plays (${s.music})`);
	expect(sfxLog().slice(sfxMark).includes("error"), `the wild flash made its sound (${sfxLog().slice(sfxMark).join(",")})`);
	await page.keyboard.press("ArrowDown");
	await sleep(200);
	expect(sfxLog().slice(sfxMark).includes("menu_move"), "and the menu cursor makes menu_move");
	await page.keyboard.press("ArrowUp");
	await sleep(200);
	expect(await mash(page, logs, "[S4] done", 120000), "the fight is played to its end");
	// The result screen was skipped with Z at once, and the jingle is not cut: it plays on over the map, and the hub tune comes in when
	// the music of the jingle has ended (HANDOFF, 13.5 s of its 15.7), with sound the whole way.
	await page.evaluate(() => window.__tap.reset());
	await sleep(2500);
	s = await state();
	expect(s.music === "victory" && s.voices === 1, `after the fight the jingle still plays alone (${JSON.stringify(s)})`);
	expect(musicLog().slice(mark).join(",") === "battle,victory", `and the area tune has not been asked for yet (${musicLog().slice(mark).join(",")})`);
	let handed = false;
	for (let i = 0; i < 60 && !handed; i++) { await sleep(500); handed = musicLog().slice(mark).includes("hub"); }
	await sleep(1500);
	const joined = await page.evaluate(() => window.__tap.stats());
	const playedFor = (when("[S10] music hub", count(logs, "[S10] music hub")) - when("[S10] music victory", count(logs, "[S10] music victory"))) / 1000;
	console.log(`     the jingle played ${playedFor.toFixed(1)} s before the hub tune came in; ${fmt(joined)}`);
	expect(handed && playedFor > 12.5 && playedFor < 14.5, `the hub tune comes in at the jingle's handoff, 13.5 s (${playedFor.toFixed(1)} s)`);
	expect(joined.min > 0.0015, `and the sound has no gap from the fight to the tune (${fmt(joined)})`);
	const tunes = musicLog().slice(mark);
	console.log(`     tunes: ${tunes.join(" > ")}; sounds: ${sfxLog().slice(sfxMark).join(",")}`);
	expect(tunes[0] === "battle" && tunes.includes("victory") && tunes[tunes.length - 1] === "hub", "the tunes went battle, victory, hub");
	expect(sfxLog().slice(sfxMark).some((x) => ["hit", "enemy_defeated", "award_miss", "hurt"].includes(x)), "the events of the fight made sounds");
	s = await state();
	expect(s.music === "hub" && s.voices === 1, `back in the hub: one voice (${JSON.stringify(s)})`);

	// 8. A boss stage: its tune and a jump.
	const mark2 = musicLog().length;
	const sfxMark2 = sfxLog().length;
	await hook("stage", "B1");
	expect(await waitFor(logs, "[S7] begin B1", 20000), "the stage B1 starts");
	await sleep(2500);
	s = await state();
	expect(s.music === "boss_stage", `the stage tune plays (${s.music})`);
	await page.keyboard.press("KeyZ");
	await sleep(300);
	await page.keyboard.press("KeyZ");
	await sleep(1500);
	await page.keyboard.down("ArrowRight");
	await page.keyboard.press("KeyZ");
	await sleep(300);
	await page.keyboard.up("ArrowRight");
	await sleep(300);
	console.log(`     stage tunes: ${musicLog().slice(mark2).join(" > ")}; sounds: ${sfxLog().slice(sfxMark2).join(",")}`);
	expect(sfxLog().slice(sfxMark2).includes("jump"), "a jump makes the jump sound");

	// 9. No tune hitches on its start: every track was registered at boot, so a start only plays it. The call into the game returns when
	// the start has happened, so its time is the hitch. Without the warm-up the first start of a tune took 50 to 230 ms here (up to 390 on
	// a busy machine), median 107, and a repeat start still about 100 ms (Chromium, software rendering); with it 11 to 33 ms, median 21.
	await sleep(500);
	const starts = [];
	for (const id of ["marknad", "ovriga", "boss_stage", "final_boss", "chase", "battle", "victory", "hub"]) {
		const took = await page.evaluate((id) => { const t0 = performance.now(); window.sweclockersTest.music(id); return performance.now() - t0; }, id);
		starts.push([id, took]);
		await sleep(400);
	}
	console.log(`     tune starts (ms): ${starts.map(([id, ms]) => `${id} ${ms.toFixed(0)}`).join(", ")}`);
	const slowest = starts.reduce((a, b) => (b[1] > a[1] ? b : a));
	expect(slowest[1] < 250, `no tune takes long to start (slowest ${slowest[0]}, ${slowest[1].toFixed(0)} ms)`);

	const bad = errors.filter((e) => !/GPU stall|WebGL: INVALID_OPERATION|swiftshader/i.test(e));
	expect(bad.length === 0, `no console errors${bad.length ? ": " + bad.join(" | ") : ""}`);
	await browser.close();
	server.close();
	console.log(failures.length ? `SMOKE FAIL (${failures.length})` : "SMOKE PASS");
	process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
