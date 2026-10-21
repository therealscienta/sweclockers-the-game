// The page-side probe of the web smoke tests that watch the audio (tools/smoke_pad_web.cjs, tools/smoke_audio_firefox.py). It runs
// before the game's own scripts (Playwright's addInitScript, or a <script> that the test's server puts in front of the page's own),
// and sets up, on `window`:
//   __tap  the page's Web Audio graph, read off what the browser really mixes: every node that connects to the destination also feeds
//          an analyser, and a timer keeps the loudest peak and the mean level since the last `reset()`. `state()` is the state of
//          every AudioContext the page made ("suspended", "running", ...), `resumes()` every call of AudioContext.resume with what the
//          browser said about the page's user activation at the time.
//   __pad  a gamepad that is not there until `connect()`: Godot reads navigator.getGamepads() every frame and listens for
//          gamepadconnected. `set(button, down)` presses a button of the standard layout, `axis(i, value)` moves a stick.
//   __logs, __errors  every line the game prints (console.log) and every error, for a browser that cannot hand the console to the test;
//          __logTimes holds performance.now() of each line of __logs.
//   __frames  the animation frames the page has had.
// A fake pad cannot give the page a user activation, which is how a real pad press is counted too.
(() => {
	const taps = new Map();
	const contexts = [];
	const resumes = [];
	const Original = window.AudioContext;
	window.AudioContext = class extends Original { constructor(...a) { super(...a); contexts.push(this); } };
	const resume = Original.prototype.resume;
	Original.prototype.resume = function () {
		const entry = { t: Math.round(performance.now()), state: this.state, active: navigator.userActivation ? navigator.userActivation.isActive : null };
		resumes.push(entry);
		const promise = resume.call(this);
		promise.then(() => { entry.result = "resolved:" + this.state; }, (e) => { entry.result = "rejected:" + e; });
		return promise;
	};
	const connect = AudioNode.prototype.connect;
	let peak = 0;
	let total = 0;
	let n = 0;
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
		let top = 0;
		let rms = 0;
		for (const analyser of taps.values()) {
			analyser.getFloatTimeDomainData(buffer);
			let sum = 0;
			for (let i = 0; i < buffer.length; i++) { sum += buffer[i] * buffer[i]; top = Math.max(top, Math.abs(buffer[i])); }
			rms += Math.sqrt(sum / buffer.length);
		}
		peak = Math.max(peak, top);
		total += rms;
		n += 1;
	}, 25);
	window.__tap = {
		reset: () => { peak = 0; total = 0; n = 0; },
		stats: () => ({ peak, mean: n ? total / n : 0, n }),
		state: () => contexts.map((c) => c.state).join(",") || "none",
		resumes: () => resumes.slice(),
	};

	const buttons = Array.from({ length: 17 }, () => ({ pressed: false, touched: false, value: 0 }));
	const axes = [0, 0, 0, 0];
	const pad = { id: "Xbox 360 Controller (STANDARD GAMEPAD Vendor: 045e Product: 028e)", index: 0, connected: true, mapping: "standard", timestamp: 0, buttons, axes };
	let present = false;
	navigator.getGamepads = () => (present ? [pad, null, null, null] : [null, null, null, null]);
	window.__pad = {
		connect: () => { present = true; const e = new Event("gamepadconnected"); e.gamepad = pad; window.dispatchEvent(e); },
		set: (i, down) => { buttons[i] = { pressed: down, touched: down, value: down ? 1 : 0 }; pad.timestamp = performance.now(); },
		axis: (i, v) => { axes[i] = v; },
	};

	window.__logs = [];
	window.__logTimes = [];
	window.__errors = [];
	const log = console.log;
	console.log = function (...a) { window.__logs.push(a.join(" ")); window.__logTimes.push(performance.now()); return log.apply(this, a); };
	const error = console.error;
	console.error = function (...a) { window.__errors.push(a.join(" ")); return error.apply(this, a); };
	window.addEventListener("error", (e) => window.__errors.push(String(e.message)));
	// Animation frames, counted: a hidden tab gets none, so the game's loop stands still while it is hidden.
	window.__frames = 0;
	const count = () => { window.__frames += 1; requestAnimationFrame(count); };
	requestAnimationFrame(count);
})();
