// Shared by the web smokes: reads the same room, object and door files the game reads (data/rooms/*.txt, data/objects.csv, data/doors.csv)
// and plans a walk of tiles between two tiles of a room, so a smoke steers by the data and not by tile numbers it copied from one map.
// The rules are the overworld's: a tile is free unless it is `#` or holds an object, and a door tile is entered only as the end of a walk.
const fs = require("fs");
const path = require("path");

const data = path.resolve(__dirname, "..", "data");

// A csv with a header row and no quoted commas outside the last column (the files this reads are of that kind).
function readCsv(file) {
	const lines = fs.readFileSync(path.join(data, file), "utf8").split(/\r?\n/).filter((l) => l.length > 0);
	const head = lines[0].split(",");
	return lines.slice(1).map((line) => {
		const cells = [];
		let cell = "";
		let quoted = false;
		for (const ch of line) {
			if (ch === '"') quoted = !quoted;
			else if (ch === "," && !quoted) { cells.push(cell); cell = ""; }
			else cell += ch;
		}
		cells.push(cell);
		const row = {};
		head.forEach((h, i) => { row[h] = cells[i] === undefined ? "" : cells[i]; });
		return row;
	});
}

// A number of data/constants.csv, the file the game reads it from.
let constantRows = null;
function constant(name) {
	constantRows = constantRows || readCsv("constants.csv");
	const row = constantRows.find((r) => r.name === name);
	if (!row) throw new Error(`no constant ${name} in data/constants.csv`);
	return +row.value;
}

// The Likes a new game shows after `delta` more: the `likes=` of the state line, whatever START_LIKES is.
const likes = (delta = 0) => constant("START_LIKES") + delta;

let objectRows = null;
let doorRows = null;

// {id, grid (array of strings), objects: Map "x,y" -> row, doors: Map "x,y" -> row}
function loadRoom(id) {
	objectRows = objectRows || readCsv("objects.csv");
	doorRows = doorRows || readCsv("doors.csv");
	const grid = fs.readFileSync(path.join(data, "rooms", `${id}.txt`), "utf8").split(/\r?\n/).filter((l) => l.length > 0);
	const objects = new Map();
	for (const o of objectRows) if (o.room === id) objects.set(`${o.col},${o.row}`, o);
	const doors = new Map();
	for (const d of doorRows) if (d.room === id) doors.set(`${d.col},${d.row}`, d);
	return { id, grid, objects, doors };
}

const DIRS = [[0, -1], [0, 1], [-1, 0], [1, 0]];

function glyph(room, x, y) {
	const row = room.grid[y];
	return row === undefined || x < 0 || x >= row.length ? "#" : row[x];
}

// The tiles of a shortest walk from `from` to `to` ([x, y] each, `from` first), or null. A door is entered only when it is `to`; so is an
// object tile (to talk to it, plan to the tile in front of it). `openBarriers` treats the barrier doors as floor, as they are once their gate
// is open. Ties go up, down, left, right, as the Moderator's do, so a plan is repeatable.
function planPath(room, from, to, openBarriers = false) {
	const key = (t) => `${t[0]},${t[1]}`;
	const free = (t) => {
		if (key(t) === key(to)) return glyph(room, t[0], t[1]) !== "#" || room.doors.has(key(t));
		const door = room.doors.get(key(t));
		if (door) return openBarriers && door.kind === "barrier";
		return glyph(room, t[0], t[1]) !== "#" && !room.objects.has(key(t));
	};
	const prev = new Map([[key(from), null]]);
	const queue = [from];
	for (let head = 0; head < queue.length; head++) {
		const at = queue[head];
		if (key(at) === key(to)) {
			const tiles = [];
			for (let t = at; t !== null; t = prev.get(key(t))) tiles.unshift(t);
			return tiles;
		}
		for (const [dx, dy] of DIRS) {
			const near = [at[0] + dx, at[1] + dy];
			if (!prev.has(key(near)) && free(near)) { prev.set(key(near), at); queue.push(near); }
		}
	}
	return null;
}

// The key names (ArrowUp ...) for the steps of a walk of tiles.
function keysOf(tiles) {
	const names = { "0,-1": "ArrowUp", "0,1": "ArrowDown", "-1,0": "ArrowLeft", "1,0": "ArrowRight" };
	const keys = [];
	for (let i = 0; i + 1 < tiles.length; i++) keys.push(names[`${tiles[i + 1][0] - tiles[i][0]},${tiles[i + 1][1] - tiles[i][1]}`]);
	return keys;
}

// The door of `room` whose `to` is `target` (a room id), as {x, y, ...row}; the first when there are several.
function doorTo(room, target) {
	for (const [k, d] of room.doors) if (d.to === target) { const [x, y] = k.split(",").map(Number); return { x, y, ...d }; }
	return null;
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

// The game logs "[S2] room R (x, y)" on every room change and, with `?log_steps`, "[S2] step (x, y)" on every step.
function where(logs) {
	let room = "";
	for (let i = logs.length - 1; i >= 0; i--) {
		const m = logs[i].match(/^\[S2\] (?:step|room (\w+)) \((\d+), (\d+)\)/);
		if (m) return { room: m[1] || roomOf(logs, i), x: +m[2], y: +m[3] };
	}
	return { room, x: -1, y: -1 };
}

// The room the player was in at log line `at` (the last room-change line before it).
function roomOf(logs, at) {
	for (let i = at; i >= 0; i--) {
		const m = logs[i].match(/^\[S2\] room (\w+) /);
		if (m) return m[1];
	}
	return "";
}

const moves = (logs) => logs.filter((l) => /^\[S2\] (step|room) /.test(l)).length;

// One tile: tap the key shorter than a step, wait for the step to be logged.
async function tap(page, logs, key) {
	const before = moves(logs);
	await page.keyboard.down(key);
	await sleep(160);
	await page.keyboard.up(key);
	for (let i = 0; i < 14 && moves(logs) === before; i++) await sleep(50);
	await sleep(60);
}

// Walks the planned `tiles` (the tile the player stands on first) one tapped step at a time. It stops, answering false, when a step
// does not land where the plan said (a blocked tile, a text box, a fight); the caller looks at the logs and the screenshot.
async function walkTiles(page, logs, tiles) {
	const keys = keysOf(tiles);
	for (let i = 0; i < keys.length; i++) {
		await tap(page, logs, keys[i]);
		const at = where(logs);
		if (at.x !== tiles[i + 1][0] || at.y !== tiles[i + 1][1]) return false;
	}
	return true;
}

// Plans a walk from where the player stands (the logs say) to `to` in the same room, with the barriers open or shut, and walks it.
async function goTo(page, logs, to, openBarriers = false) {
	const at = where(logs);
	const tiles = planPath(loadRoom(at.room), [at.x, at.y], to, openBarriers);
	if (tiles === null) return false;
	return walkTiles(page, logs, tiles);
}

module.exports = { readCsv, constant, likes, loadRoom, planPath, keysOf, doorTo, glyph, sleep, where, moves, tap, walkTiles, goTo };
