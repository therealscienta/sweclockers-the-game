// The page-side frame probe of the Firefox play tests (tools/smoke_juice_firefox.py, tools/perf_firefox.py), the counterpart of the
// probe that tools/perf_web.cjs adds with Playwright. It runs before the game's own scripts and wraps requestAnimationFrame, so it sees
// every frame of the game's main loop (the callbacks named `count`, the counter of tools/smoke_probe.js, are not the game's and are
// left alone). On `window`:
//   __perf  frames: [start, time spent in the game's callback] for each frame (`start` is performance.now()); longtasks: the browser's
//           own list of main-thread blocks over 50 ms, [start, duration] (Firefox has no such observer, so it stays empty there).
//           `window(a, b)` returns the frames and long tasks that began between two performance.now() times.
//   __grab  the picture of each frame, taken inside the callback right after the game has drawn, when the canvas still holds it: the
//           game's 320x180 viewport, cut out of the (integer-scaled, letterboxed) canvas and read back with nearest-neighbour sampling,
//           so a pixel is the colour the game drew and not what the browser's scaling made of it. `start(max)` begins a ring of the last
//           `max` frames (the readback costs frames: about 18 fps under software GL where the game does 60), `stop()` stops taking
//           them and keeps the ring, `all()` is [[performance.now(), PNG data URL], ...] for the frames it holds, `scale()` the integer
//           scale the canvas shows the viewport at.
(() => {
	const VW = 320;
	const VH = 180;
	const perf = { frames: [], longtasks: [] };
	perf.window = (a, b) => ({ frames: perf.frames.filter((f) => f[0] >= a && f[0] <= b), longtasks: perf.longtasks.filter((t) => t[0] >= a && t[0] <= b) });
	window.__perf = perf;
	try {
		new PerformanceObserver((list) => { for (const e of list.getEntries()) perf.longtasks.push([e.startTime, e.duration]); }).observe({ entryTypes: ["longtask"] });
	} catch (e) { /* no long task support: the list stays empty */ }

	let ring = [];
	let on = false;
	let max = 0;
	let scratch = null;
	let context = null;
	const scaleOf = (canvas) => Math.max(1, Math.min(Math.floor(canvas.width / VW), Math.floor(canvas.height / VH)));
	const grab = () => {
		const canvas = document.getElementById("canvas");
		if (!canvas || !canvas.width) return;
		if (!scratch) {
			scratch = document.createElement("canvas");
			scratch.width = VW;
			scratch.height = VH;
			context = scratch.getContext("2d", { willReadFrequently: true });
			context.imageSmoothingEnabled = false;
		}
		const k = scaleOf(canvas);
		const x = Math.floor((canvas.width - VW * k) / 2);
		const y = Math.floor((canvas.height - VH * k) / 2);
		context.drawImage(canvas, x, y, VW * k, VH * k, 0, 0, VW, VH);
		ring.push({ t: performance.now(), data: context.getImageData(0, 0, VW, VH) });
		if (ring.length > max) ring.shift();
	};
	window.__grab = {
		start: (n) => { ring = []; max = n; on = true; },
		stop: () => { on = false; },
		scale: () => { const canvas = document.getElementById("canvas"); return canvas ? scaleOf(canvas) : 0; },
		all: () => {
			const out = document.createElement("canvas");
			out.width = VW;
			out.height = VH;
			const context = out.getContext("2d");
			return ring.map((frame) => { context.putImageData(frame.data, 0, 0); return [frame.t, out.toDataURL("image/png")]; });
		},
	};

	const raf = window.requestAnimationFrame;
	window.requestAnimationFrame = function (callback) {
		if (callback.name === "count") return raf.call(window, callback);
		return raf.call(window, (timestamp) => {
			const start = performance.now();
			try {
				return callback(timestamp);
			} finally {
				perf.frames.push([start, performance.now() - start]);
				if (on) grab();
			}
		});
	};
})();
