#!/usr/bin/env python3
"""P-07 chiptune renderer for "SweClockers the Game".

4-channel synth (2 pulse with selectable duty, 1 triangle, 1 noise) plus a pattern sequencer.
Every melody is original text in this file. No samples, no external audio. Needs numpy only.
  python tools/chip.py                   writes assets/audio/music/*.wav, assets/audio/sfx/*.wav, assets/audio/manifest.csv
  python tools/chip.py --ogg             writes music as OGG instead of WAV (needs ffmpeg with libvorbis; the WAV masters go to a temp dir)
  python tools/chip.py --only title hit  render only the named tracks or SFX
Music: 44.1 kHz, 16-bit, mono. Loops carry a WAV smpl chunk and end exactly on the bar line, with
release tails folded back onto the start, so the seam is click-free (manifest: seam_ratio).

Pattern text (melodic channels): `NOTE[:steps]` with 16 steps per bar, `.` rest, `@name` instrument
switch, `|` bar line (checked). Bass and arps may use a template instead: one char per step against
the section's chords (1 root, 3 third, 5 fifth, 7 seventh, 8/a/b/c the same an octave up, `-` hold,
`.` rest). Chords: C Am G7 Bdim Dsus, `,` splits a bar. Noise strings: k kick, s snare, h hat,
o open hat, t/T toms, c crash, x register hit, m modem hash, `.` rest.
"""
import argparse, csv, re, struct, subprocess, tempfile, wave
from pathlib import Path
import numpy as np

SR = 44100
RMS_DB, PEAK_DB = -19.0, -3.0                         # music loudness target, capped by this peak level
CHV = {"p1": .26, "p2": .22, "tr": .26, "nz": .30}    # channel gains before normalising
PC = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
ACC = {"#": 1, "b": -1, "": 0}
QUAL = {"": (0, 4, 7, 11), "m": (0, 3, 7, 10), "7": (0, 4, 7, 10), "dim": (0, 3, 6, 9), "sus": (0, 5, 7, 10)}


def midi(name):
    m = re.fullmatch(r"([A-G])([#b]?)(-?\d)", name)
    return 12 * (int(m[3]) + 1) + PC[m[1]] + ACC[m[2]]


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def lfsr(tap, n):
    r, out = 1, np.empty(n)
    for i in range(n):
        out[i] = 1.0 if r & 1 else -1.0
        r = (r >> 1) | (((r ^ (r >> tap)) & 1) << 14)
    return out


LONG, SHORT = lfsr(1, 32767), lfsr(6, 93)             # 15-bit shift register, long and metallic short mode


def noise(rate, short=0):
    """Noise at a clock rate (Hz, scalar or per-sample array)."""
    tab = SHORT if short else LONG
    return tab[(np.cumsum(rate) / SR).astype(int) % len(tab)]


def sweep(f0, f1, n):
    return f0 * (f1 / f0) ** (np.arange(n) / max(n - 1, 1))


def blep(t, dt):
    out, m = np.zeros_like(t), t < dt
    x = t[m] / dt[m]
    out[m] = 2 * x - x * x - 1
    m = t > 1 - dt
    x = (t[m] - 1) / dt[m]
    out[m] = x * x + 2 * x + 1
    return out


def pulse(ph, dt, duty):
    """Band-limited (PolyBLEP) pulse wave without DC offset."""
    t = ph % 1.0
    return np.where(t < duty, 1.0, -1.0) + blep(t, dt) - blep((t - duty) % 1.0, dt) - (2 * duty - 1)


def tri(ph):
    """Triangle with the 16-level steps of a 4-bit DAC."""
    return np.round((4 * np.abs(ph % 1.0 - .5)) * 7.5) / 7.5 - 1


def add(buf, pos, y):
    """Mix y into buf at pos, wrapping around the end (circular, for seamless loops)."""
    pos %= len(buf)
    while len(y):
        k = min(len(y), len(buf) - pos)
        buf[pos:pos + k] += y[:k]
        y, pos = y[k:], 0


def lowpass(y, fc, loop=False):
    a, src, z = 1 - np.exp(-2 * np.pi * fc / SR), (np.tile(y, 2) if loop else y), 0.0
    o = np.empty_like(src)
    for i, s in enumerate(src):
        z += a * (s - z)
        o[i] = z
    return o[len(y):] if loop else o


# --- instruments: w pulse/triangle, d duty, a/dc/r seconds, s sustain level, g gate (share of the note held),
#     v volume, vib (Hz, semitones, delay s)
INST = {
    "lead":   dict(w="p", d=.5,   a=.003, dc=.15, s=.70, r=.05, g=.90, v=1.0, vib=(5.5, .15, .25)),
    "lead25": dict(w="p", d=.25,  a=.003, dc=.12, s=.65, r=.05, g=.90, v=1.0, vib=(6, .2, .2)),
    "thin":   dict(w="p", d=.125, a=.002, dc=.10, s=.60, r=.04, g=.85, v=1.2, vib=(6, .12, .3)),
    "stac":   dict(w="p", d=.125, a=.001, dc=.05, s=.15, r=.03, g=.60, v=1.8),
    "arp":    dict(w="p", d=.25,  a=.001, dc=.06, s=.25, r=.03, g=.80, v=.8),
    "pluck":  dict(w="p", d=.125, a=.001, dc=.05, s=.20, r=.03, g=.60, v=.9),
    "pad":    dict(w="p", d=.5,   a=.02,  dc=.20, s=.70, r=.12, g=1.0, v=.4),
    "echo":   dict(w="p", d=.25,  a=.002, dc=.08, s=.40, r=.05, g=.80, v=.5),
    "bell":   dict(w="p", d=.5,   a=.001, dc=.18, s=0.0, r=.35, g=1.0, v=.7),
    "beep":   dict(w="p", d=.5,   a=.001, dc=1.0, s=1.0, r=.004, g=1.0, v=.9),
    "bass":   dict(w="t", a=.002, dc=.01, s=1.0, r=.02, g=.92, v=1.0),
    "bassst": dict(w="t", a=.002, dc=.01, s=1.0, r=.02, g=.55, v=1.0),
}
# --- drums on the noise channel: clock rate sweep r0->r1 (Hz), duration, volume, short = metallic mode
DRUM = {
    "k": dict(r0=6000, r1=250, dur=.12, v=1.0), "s": dict(r0=22000, r1=9000, dur=.14, v=.8),
    "h": dict(r0=44100, r1=44100, dur=.04, v=.45), "o": dict(r0=44100, r1=30000, dur=.20, v=.4),
    "t": dict(r0=22000, r1=9000, dur=.14, v=.7, sh=1), "T": dict(r0=12000, r1=4000, dur=.18, v=.8, sh=1),
    "c": dict(r0=44100, r1=20000, dur=.60, v=.55), "x": dict(r0=40000, r1=15000, dur=.10, v=.7, sh=1),
}
MODEM = [20000, 6000, 33000, 11000, 44100, 3000]      # rates the 'm' hash cycles through


def note(i, m, hold):
    I = INST[i]
    nh = int(hold * SR * I["g"])
    n = nh + int(I["r"] * SR)
    t = np.arange(n) / SR
    fr = hz(m) * (2 ** (I["vib"][1] / 12 * np.sin(2 * np.pi * I["vib"][0] * t) * np.clip((t - I["vib"][2]) / .15, 0, 1))
                  if "vib" in I else np.ones(n))
    ph = np.cumsum(fr) / SR
    y = pulse(ph, fr / SR, I["d"]) if I["w"] == "p" else tri(ph + .25)
    e = np.minimum(t / I["a"], 1) * (I["s"] + (1 - I["s"]) * np.exp(-np.maximum(t - I["a"], 0) / I["dc"]))
    e[nh:] *= np.linspace(1, 0, n - nh)
    return y * e * I["v"]


def drum(c, k):
    D = dict(DRUM[c]) if c != "m" else dict(r0=MODEM[k % 6], r1=MODEM[k % 6], dur=.07, v=.4, sh=k % 2)
    n = int(D["dur"] * SR)
    y = noise(sweep(D["r0"], D["r1"], n), D.get("sh", 0)) * np.exp(-np.arange(n) / SR / (D["dur"] * .3))
    y[-60:] *= np.linspace(1, 0, 60)
    return y * D["v"]


# --- sequencer ---------------------------------------------------------------------------------
def parse(text):
    ev, step, inst = [], 0, None
    for tok in text.split():
        if tok == "|":
            assert step % 16 == 0, f"bar line at step {step}"
        elif tok[0] == "@":
            inst = tok[1:]
        else:
            name, _, ln = tok.partition(":")
            if name != ".":
                ev.append((step, int(ln or 1), midi(name), inst))
            step += int(ln or 1)
    return ev, step


def chord_tones(sym, octv):
    m = re.fullmatch(r"([A-G][#b]?)(m|7|dim|sus)?", sym)
    q, root = QUAL[m[2] or ""], 12 * (octv + 1) + PC[m[1][0]] + ACC[m[1][1:]]
    return {"1": root + q[0], "3": root + q[1], "5": root + q[2], "7": root + q[3],
            "8": root + 12, "a": root + 12 + q[1], "b": root + 12 + q[2], "c": root + 12 + q[3]}


def chan(val, chords, octv, inst):
    """Events (step, length, midi, instrument) of one channel for one section."""
    if not re.fullmatch(r"[0-9a-c.\-]+", val):
        ev, n = parse(val)
        assert n == 16 * len(chords), f"{n} steps for {len(chords)} bars: {val[:50]}"
        return [(s, l, m, i or inst) for s, l, m, i in ev]
    ev = []
    for b, cs in enumerate(chords):
        for s in range(16):
            c = val[(b * 16 + s) % len(val)]
            if c in ".-":
                continue
            n = 1
            while s + n < 16 and val[(b * 16 + s + n) % len(val)] == "-":
                n += 1
            ev.append((b * 16 + s, n, chord_tones(cs[s * len(cs) // 16], octv)[c], inst))
    return ev


def S(ch, p1, p2, tr, dr, **kw):
    return dict(ch=[c.split(",") for c in ch.split()], p1=p1, p2=p2, tr=tr, dr=dr, **kw)


def build(spec, vname):
    ev, base = {"p1": [], "p2": [], "tr": [], "nz": []}, 0
    for name in spec["order"].split():
        sec = spec["sec"][name]
        ch, nb = sec["ch"], len(sec["ch"])
        sec = dict(sec, p2=sec.get("p2v", {}).get(vname, sec["p2"]))
        part = {k: chan(sec[k], ch, spec["oct"][k], spec["inst"][k]) for k in ("p1", "p2", "tr")}
        for b, ov in sec.get("over", {}).items():
            for k in part:
                if k in ov:
                    new = chan(ov[k], [ch[b]], spec["oct"][k], spec["inst"][k])
                    part[k] = [e for e in part[k] if not b * 16 <= e[0] < b * 16 + 16] + [(e[0] + b * 16,) + e[1:] for e in new]
        for k in part:
            ev[k] += [(base + s, l, m, i) for s, l, m, i in part[k]]
        if "echo" in sec:
            ev["p2"] += [(base + s + sec["echo"], l, m, "echo") for s, l, m, i in part["p1"]]
        drs = sec["dr"] if isinstance(sec["dr"], list) else [sec["dr"]]
        for b in range(nb):
            pat = sec.get("over", {}).get(b, {}).get("dr", drs[b % len(drs)]).translate(str.maketrans(spec["var"][vname].get("_dr", {}) if vname else {}))
            assert len(pat) == 16, pat
            ev["nz"] += [(base + b * 16 + s, c) for s, c in enumerate(pat) if c != "."]
        base += 16 * nb
    return ev, base


def render_track(spec, vname=None):
    var = spec["var"][vname] if vname else {}
    ev, total = build(spec, vname)
    step_s, loop = 60 / spec["bpm"] / 4, spec.get("loop", True)
    n = round(total * step_s * SR)
    buf = np.zeros(n + (0 if loop else 2 * SR))
    at = lambda s: round((s + (spec.get("swing", 0) if s % 2 else 0)) * step_s * SR)
    for k in ("p1", "p2", "tr"):
        for s, l, m, i in ev[k]:
            add(buf, at(s), CHV[k] * note(var.get(i, i), m, l * step_s))
    mk = 0
    for s, c in ev["nz"]:
        add(buf, at(s), CHV["nz"] * drum(c, mk))
        mk += c == "m"
    y = buf - buf.mean()
    y *= min(10 ** (RMS_DB / 20) / np.sqrt((y ** 2).mean()), 10 ** (PEAK_DB / 20) / np.abs(y).max())
    if not loop:
        y[-int(.4 * SR):] *= np.linspace(1, 0, int(.4 * SR))
    return y, total // 16


# --- sound effects ------------------------------------------------------------------------------
def V(w="p", f=440, f2=None, dur=.1, at=0, d=.5, v=1, dec=None, a=.002, nm=0, vib=None, am=None, lp=None, sh=0):
    return dict(locals())


def X(voices, **opts):
    return dict(v=voices, **opts)


def arp(notes, step, last=None, **kw):
    return [V(f=hz(midi(m)), at=i * step, dur=(last or step * 1.3) if i == len(notes) - 1 else step * 1.3, **kw)
            for i, m in enumerate(notes)]


def dialup():
    rng = np.random.default_rng(7)
    v = [V(f=f, dur=.06, at=.09 * i, a=.001) for i, f in enumerate([1209, 1336, 1477, 1209, 1633, 1336, 1477])]
    v += [V(f=float(rng.choice([980, 1180, 1650, 1850, 2100, 2250])), dur=.045, at=.75 + .05 * i, d=.25, v=.6) for i in range(22)]
    return v + [V("n", f=44100, f2=12000, dur=.7, at=1.9, a=.05, am=(35, .6), v=.7), V(f=2400, f2=1200, dur=.7, at=1.9, vib=(9, .8), v=.3)]


SFX = {
    "like_earned": X(arp(["E5", "B5", "E6"], .055, last=.22, d=.25, dec=.10)),
    "points_tick": X([V(f=1568, dur=.035, d=.125, dec=.02)], lvl=.5),
    "hit": X([V("n", f=24000, f2=3000, dur=.12, dec=.04), V(f=420, f2=90, dur=.1, dec=.05, v=.8)]),
    "hurt": X([V(f=640, f2=140, dur=.28, dec=.25, vib=(28, 1.2)), V("n", f=12000, f2=2500, dur=.1, dec=.04, v=.6)]),
    "enemy_defeated": X([V("n", f=30000, f2=2500, dur=.38, dec=.13), V(f=880, f2=110, dur=.34, d=.125, dec=.18, v=.8),
                         V("t", f=220, f2=55, dur=.3, at=.06, dec=.2, v=.9)]),
    "door": X([V("t", f=140, f2=70, dur=.14, dec=.07), V("n", f=7000, f2=2000, dur=.08, dec=.03, v=.5),
               V("t", f=200, f2=330, dur=.16, at=.1, dec=.12, v=.6)]),
    "menu_move": X([V(f=880, dur=.04, dec=.03)], lvl=.45),
    "menu_select": X(arp(["E5", "B5"], .05, last=.1, d=.25, dec=.06), lvl=.6),
    "buy": X(arp(["G6", "D6", "G5"], .055, last=.16, dec=.07) + [V("n", f=40000, f2=20000, dur=.02, v=.5)]),
    "sell": X(arp(["D6", "G6", "B6", "D7"], .05, last=.25, dec=.12) + [V("n", f=40000, f2=20000, dur=.025, v=.5)]),
    "error": X([V(f=196, dur=.09, d=.125), V(f=147, dur=.16, at=.12, d=.125)], lvl=.7),
    "rank_up": X(arp(["C5", "E5", "G5", "C6", "G5", "C6", "E6", "G6"], .075, last=.5, d=.25, dec=.3, vib=(6, .25))
                 + [V("t", f=131, dur=.9, v=.8), V("t", f=262, dur=.5, at=.45)]),
    "dialogue_blip": X([V(f=740, dur=.045, d=.25, a=.001, dec=.03)], lvl=.4),
    "fan_whirr": X([V("n", f=3200, dur=1.0, lp=900, am=(12, .35)), V("n", f=800, dur=1.0, lp=300, am=(6, .5), v=.8)], loop=True, lvl=.5),
    "dialup_burst": X(dialup(), lvl=.6),
    "overheat_hiss": X([V("n", f=44100, f2=26000, dur=1.0, a=.15, dec=.55, am=(22, .3)),
                        V("n", f=9000, f2=3000, dur=1.0, a=.2, dec=.6, v=.5)], lvl=.6),
    "jump": X([V(f=250, f2=640, dur=.16, d=.25, dec=.14)]),
    "stomp": X([V("t", f=260, f2=60, dur=.12, dec=.08), V("n", f=14000, f2=3000, dur=.06, dec=.03, v=.6),
                V(f=900, f2=300, dur=.05, dec=.03, v=.4)]),
    "award_miss": X(arp(["A4", "F4"], .14, dec=.2) + [V(f=294, f2=215, dur=.5, at=.28, vib=(6, .4), dec=.4)]),
    "award_avoid": X([V(f=110, dur=.5, d=.125, nm=.15, dec=.6, am=(30, .5)), V(f=116, dur=.5, d=.125, dec=.6, v=.8)]),
    "cheat_on": X(arp(["E5", "G5", "B5", "D6", "F#6", "B5", "E6", "G6", "B6"], .045, last=.35, d=.25, dec=.12)
                  + [V("t", f=82.4, dur=.5, v=.7)]),
    "ban_hammer": X([V("n", f=26000, f2=4000, dur=.09, dec=.03, v=.5), V("n", f=9000, f2=2500, dur=.07, sh=1, v=.35, dec=.03),
                     V("t", f=220, f2=110, dur=.3, dec=.12, v=1.3), V(f=440, f2=165, dur=.14, d=.125, dec=.06, v=.7),
                     V("n", f=18000, f2=3000, dur=.07, at=.19, dec=.03, v=.4), V("t", f=165, f2=82, dur=.22, at=.19, dec=.1, v=.55),
                     V("t", f=55, dur=.4, at=.05, a=.03, dec=.25, v=.35)]),
    "mod_alert": X([V(f=hz(midi("A5")), f2=hz(midi("A6")), dur=.09, d=.125, dec=.09),
                    V(f=hz(midi("E6")), dur=.4, at=.09, d=.25, dec=.28, vib=(9, .3)),
                    V(f=hz(midi("Bb6")), dur=.4, at=.09, d=.25, dec=.28, v=.8, vib=(9, .3)),
                    V("t", f=hz(midi("A2")), dur=.4, at=.09, dec=.3, v=.5),
                    V("n", f=36000, f2=12000, dur=.05, at=.09, dec=.02, v=.3)]),
    # Nytt spel: the PC's POST beep, then a rising D major run over a low D (the boot chime), in a key and a rhythm no other sound has.
    "new_game": X([V(f=1000, dur=.11, d=.5, a=.001)]
                  + [dict(x, at=x["at"] + .22) for x in arp(["D5", "F#5", "A5", "D6"], .07, last=.42, d=.25, dec=.18)]
                  + [V("t", f=hz(midi("D3")), dur=.64, at=.22, v=.8, dec=.4), V("t", f=hz(midi("A3")), dur=.5, at=.29, v=.45, dec=.3)]),
    # The way out of mod_alert: a rising A major run, then E and A (a fifth) where the alert held E and B flat (a tritone).
    "mod_escape": X(arp(["A4", "C#5", "E5", "A5", "C#6"], .05, last=.25, d=.25, dec=.1)
                    + [V(f=hz(midi("E6")), dur=.5, at=.25, d=.5, dec=.3, vib=(7, .25)),
                       V(f=hz(midi("A6")), dur=.5, at=.25, d=.25, dec=.3, v=.7, vib=(7, .25)),
                       V("t", f=hz(midi("A2")), dur=.5, at=.25, dec=.35, v=.5)]),
    # The Turbostolen switched on (V8): the servo winding up, a pulse sweep an octave and a half with a fifth under it, and a short rattle of
    # the wheels. Off plays menu_select, so only the "on" has a voice.
    "ride_on": X([V(f=hz(midi("C5")), f2=hz(midi("C6")), dur=.17, d=.25, dec=.13),
                  V(f=hz(midi("G4")), f2=hz(midi("G5")), dur=.17, at=.03, d=.125, dec=.12, v=.6),
                  V("n", f=30000, f2=9000, dur=.06, at=.02, dec=.025, v=.35),
                  V(f=hz(midi("E6")), dur=.1, at=.17, d=.25, dec=.07, v=.7)], lvl=.75),
    # Fridge Doom (section 36): Isbitskanonen's shot, a pulse dropping from high to low with a crisp burst of noise and the tink of
    # an ice cube; and the fridge booting, the relay's clunk, the compressor's low hum and a beep on its door screen.
    "ice_shot": X([V(f=1800, f2=520, dur=.07, d=.125, dec=.04), V("n", f=40000, f2=18000, dur=.05, dec=.02, v=.6),
                   V(f=hz(midi("E7")), dur=.08, at=.03, d=.5, dec=.03, v=.45)], lvl=.7),
    "fridge_boot": X([V("n", f=9000, f2=2000, dur=.05, dec=.02, v=.7),
                      V("t", f=hz(midi("A1")), dur=.7, at=.04, a=.08, dec=.5, am=(9, .4), v=.9),
                      V("t", f=hz(midi("E2")), dur=.6, at=.06, a=.08, dec=.45, am=(9, .4), v=.5),
                      V(f=1200, dur=.1, at=.52, d=.5, a=.001, v=.7)], lvl=.8),
}


def voice(x, loop):
    n = int(x["dur"] * SR)
    t = np.arange(n) / SR
    fr = sweep(x["f"], x["f2"] or x["f"], n)
    if x["vib"]:
        fr = fr * 2 ** (x["vib"][1] / 12 * np.sin(2 * np.pi * x["vib"][0] * t))
    if x["w"] == "n":
        y = noise(fr, x["sh"])
    else:
        ph = np.cumsum(fr) / SR
        y = pulse(ph, fr / SR, x["d"]) if x["w"] == "p" else tri(ph + .25)
        if x["nm"]:
            y = (1 - x["nm"]) * y + x["nm"] * noise(44100.0 + 0 * t)
    if x["lp"]:
        y = lowpass(y, x["lp"], loop)
    if x["am"]:
        y = y * (1 - x["am"][1] * (.5 + .5 * np.cos(2 * np.pi * x["am"][0] * t)))
    if loop:
        return y * x["v"]
    e = np.minimum(t / x["a"], 1) * (np.exp(-t / x["dec"]) if x["dec"] else 1)
    e[-int(.004 * SR):] *= np.linspace(1, 0, int(.004 * SR))
    return y * e * x["v"]


def render_sfx(spec):
    loop = spec.get("loop", False)
    buf = np.zeros(int(max(x["at"] + x["dur"] for x in spec["v"]) * SR) + (0 if loop else 1))
    for x in spec["v"]:
        add(buf, int(x["at"] * SR), voice(x, loop))
    return buf * min(10 ** (-14 / 20) / np.sqrt((buf ** 2).mean()), 10 ** (-2 / 20) / np.abs(buf).max()) * spec.get("lvl", 1)


# --- music: ASSUMED key, form and instrument choices are marked in docs/ASSETS.md -------------------
O = dict(p1=5, p2=4, tr=2)
BASE = dict(oct=O, inst=dict(p1="lead", p2="arp", tr="bass"))
CHASE_A = S("Am Bb Am Bb Dm Bb E7 E7",
            "A5:2 .:1 A5:1 C6:2 A5:2 E5:2 .:2 E5:2 A5:2 | Bb5:2 .:1 Bb5:1 D6:2 Bb5:2 F5:2 .:2 F5:2 Bb5:2 |"
            " A5:2 .:1 A5:1 C6:2 E6:2 C6:2 A5:2 G#5:2 A5:2 | Bb5:2 .:1 Bb5:1 D6:2 F6:2 D6:2 Bb5:2 A5:2 Bb5:2 |"
            " D6:2 .:1 D6:1 F6:2 D6:2 A5:2 .:2 A5:2 D6:2 | Bb5:2 .:1 Bb5:1 D6:2 Bb5:2 F5:2 .:2 D5:2 F5:2 |"
            " E5:1 G#5:1 B5:1 D6:1 E6:4 D6:2 B5:2 G#5:2 E5:2 | E6:2 D6:2 B5:2 G#5:2 E5:2 G#5:2 B5:2 D6:2",
            ".5.5.5.5.5.5.5.5", "1.1.1.1.1.1.1.8.", "k.h.s.hhk.h.s.hh", over={7: dict(dr="k.s.k.s.ssssTTtt")})
TRACKS = {
    "title": dict(BASE, bpm=120, key="C major", motif="PC BIOS POST beep, then a heroic pulse lead", order="I A B", sec=dict(
        I=S("C C C G",
            "@beep B5:2 @lead .:14 | .:16 | G4:2 C5:2 E5:2 G5:4 E5:2 C5:2 .:2 | D5:2 G5:2 B5:2 D6:4 B5:2 G5:2 .:2",
            "." * 32 + "1-3-5-8-5-3-1-3-" * 2, "." * 32 + "1.1.5.1.1.1.5.8." * 2,
            ["................", "h.h.h.h.h.h.h.h.", "k...s...k...s...", "k...s...k.s.s.s."]),
        A=S("C G Am F C G F G",
            "E5:4 G5:2 E5:2 C5:4 E5:2 G5:2 | D5:4 G5:2 B5:2 A5:4 G5:2 D5:2 | C5:3 E5:1 A5:2 G5:2 E5:4 C5:4 | A4:4 C5:2 F5:2 E5:4 D5:2 C5:2 |"
            " E5:2 G5:2 C6:4 B5:2 G5:2 E5:4 | D5:2 G5:2 B5:4 A5:2 G5:2 D5:4 | A5:4 G5:2 F5:2 E5:4 D5:2 C5:2 | D5:4 G5:4 B5:4 D6:2 B5:2",
            "1-3-5-3-1-3-5-3-", "1.1.5.1.1.1.5.1.", "k...s...k.k.s...", over={7: dict(dr="k.s.k.s.ssssssss")}),
        B=S("Am F G G",
            "A5:3 C6:1 B5:2 A5:2 G5:4 E5:4 | F5:3 A5:1 G5:2 F5:2 E5:4 C5:4 | G5:2 B5:2 D6:4 C6:2 B5:2 A5:4 | B5:4 G5:4 D5:4 .:4",
            "1358135813581358", "1.1.1.1.5.5.5.5.", "k.h.s.h.k.h.s.h.", over={3: dict(dr="k.s.k.s.k.k.....")}))),
    "hub": dict(BASE, bpm=110, swing=.10, key="G major", order="A B",
                motif="Cheerful forum-index loop, dial-up modem hash hidden in the noise channel at the loop point", sec=dict(
        A=S("G Em C D G Bm C D",
            "B4:2 D5:2 G5:4 F#5:2 D5:2 B4:4 | E5:2 G5:2 B5:4 A5:2 G5:2 E5:4 | C5:2 E5:2 G5:4 E5:2 C5:2 D5:4 | D5:4 F#5:2 A5:2 F#5:4 D5:4 |"
            " G5:3 F#5:1 G5:2 B5:2 A5:4 G5:4 | F#5:3 E5:1 F#5:2 B5:2 A5:4 F#5:4 | E5:2 G5:2 C6:4 B5:2 A5:2 G5:4 | A5:2 F#5:2 D5:4 F#5:2 A5:2 D6:4",
            "1.3.5.3.1.3.5.3.", "1.5.1.5.1.5.8.5.", "k.h.s.h.k.h.s.h."),
        B=S("Em C G D Em C D D",
            "B4:2 E5:2 G5:2 B5:2 G5:2 E5:2 B4:4 | C5:2 E5:2 G5:2 C6:2 G5:2 E5:2 C5:4 | D5:2 G5:2 B5:2 D6:2 B5:2 G5:2 D5:4 | F#5:2 A5:2 D6:4 C6:2 A5:2 F#5:4 |"
            " E5:2 G5:2 B5:4 E6:4 D6:2 B5:2 | C6:2 B5:2 A5:2 G5:2 E5:4 G5:4 | A5:2 F#5:2 D5:2 F#5:2 A5:4 C6:4 | A5:4 F#5:4 D5:4 .:4",
            "1-3-5-8-5-3-1-3-", "1.1.1.1.5.5.8.5.", "k.h.s.h.k.h.s.h.",
            over={0: dict(dr="c...s.h.k.h.s.h."), 7: dict(dr="m.mmmmmmmmmm....")}))),
    "marknad": dict(BASE, bpm=110, swing=.22, key="F major", order="A B", motif="Bouncy bazaar bass with a cash-register hit",
                    inst=dict(p1="stac", p2="arp", tr="bass"), sec=dict(
        A=S("F F Bb C F Dm Bb C7",
            "A4:1 .:1 C5:2 A4:1 .:1 F5:2 .:1 E5:1 C5:2 A4:2 .:2 | C5:1 .:1 A5:2 G5:1 .:1 F5:2 .:2 E5:2 C5:4 |"
            " D5:1 .:1 F5:2 D5:1 .:1 Bb5:2 .:1 A5:1 F5:2 D5:2 .:2 | E5:1 .:1 G5:2 E5:1 .:1 C6:2 .:2 Bb5:2 G5:4 |"
            " A4:1 .:1 C5:2 A4:1 .:1 F5:2 .:1 G5:1 A5:2 C6:2 .:2 | D5:1 .:1 F5:2 A5:1 .:1 D6:2 .:2 C6:2 A5:4 |"
            " Bb4:2 D5:2 F5:2 D5:2 Bb5:4 A5:4 | G5:2 E5:2 C5:2 E5:2 G5:4 .:4",
            "..3...5...3...5.", "1.8.1.8.5.8.5.8.", "k...s...k...s.h.",
            over={7: dict(p2=".:14 @bell E7:2", dr="k...s...k...s.x.")}),
        B=S("Dm Gm C7 F Bb Gm C7 F",
            "F5:2 A5:2 D6:4 C6:2 A5:2 F5:4 | G5:2 Bb5:2 D6:4 C6:2 Bb5:2 G5:4 | E5:2 G5:2 Bb5:4 A5:2 G5:2 E5:4 | F5:4 A5:4 C6:4 .:4 |"
            " D6:2 C6:2 Bb5:2 A5:2 Bb5:4 D6:4 | Bb5:2 A5:2 G5:2 F5:2 G5:4 Bb5:4 | C6:2 Bb5:2 G5:2 E5:2 C5:4 E5:4 | F5:2 A5:2 C6:4 F6:4 .:4",
            "..3...5...3...5.", "1.8.1.8.5.8.5.8.", "k...s...k...s.h.",
            over={7: dict(p2=".:13 @bell A6:1 D7:2", dr="k...s...k....x..")}))),
    "hardware": dict(BASE, bpm=125, key="D minor", order="A B", motif="Adventurous overworld loop, instrument swap per region",
                     var={"stationara": {}, "grafikkort": {"lead": "thin", "arp": "pluck"},
                          "kylning": {"lead": "lead25", "arp": "pad", "_dr": {"h": "o"}}}, sec=dict(
        A=S("Dm Bb F C Dm Bb C A7",
            "D5:2 A5:2 G5:2 F5:2 E5:2 F5:2 D5:4 | Bb4:2 F5:2 D5:2 F5:2 G5:2 A5:2 Bb5:4 | A5:3 G5:1 F5:2 C5:2 A4:4 C5:4 | G5:2 E5:2 C5:2 E5:2 G5:4 .:2 A5:2 |"
            " D6:4 A5:2 F5:2 D5:4 F5:2 A5:2 | Bb5:4 F5:2 D5:2 Bb4:4 D5:2 F5:2 | G5:2 A5:2 C6:4 A5:2 G5:2 E5:4 | E5:2 A5:2 C#6:4 B5:2 A5:2 E5:4",
            "1-3-5-8-5-3-1-3-", "1.5.1.5.1.5.8.5.", "k.h.s.h.k.k.s.h.", over={7: dict(dr="k.h.s.h.k.s.ssss")},
            p2v={"grafikkort": "1358135813581358"}),
        B=S("Gm Dm Bb C Gm Bb A7 A7",
            "G5:2 Bb5:2 D6:4 C6:2 Bb5:2 G5:4 | F5:2 A5:2 D6:4 A5:2 F5:2 D5:4 | D5:2 F5:2 Bb5:4 A5:2 F5:2 D5:4 | E5:2 G5:2 C6:4 D6:2 E6:2 G5:4 |"
            " D6:3 C6:1 Bb5:2 G5:2 D5:4 G5:4 | F6:3 D6:1 Bb5:2 F5:2 D5:4 F5:4 | E6:2 C#6:2 A5:4 C#6:2 E6:2 G6:4 | F6:4 E6:4 C#6:4 .:4",
            "1358135813581358", "1.1.8.1.1.1.8.1.", "k.h.s.h.k.h.s.h.", over={0: dict(dr="c.h.s.h.k.h.s.h."), 7: dict(dr="k.s.k.s.tTtTssss")},
            p2v={"grafikkort": "1.351.351.35.35.", "kylning": "1---5---3---5---"}))),
    "ovriga": dict(BASE, bpm=100, key="A minor", order="A B", motif="Sneaky minor key, troll lair",
                   inst=dict(p1="stac", p2="arp", tr="bassst"), sec=dict(
        A=S("Am Am F E Am Dm Bb E7",
            ".:2 A4:1 C5:1 E5:2 .:2 A5:1 G#5:1 A5:2 E5:2 .:2 | .:2 A4:1 C5:1 E5:2 .:2 C6:2 B5:2 A5:2 .:2 |"
            " .:2 F5:1 A5:1 C6:2 .:2 A5:1 F5:1 E5:2 F5:2 .:2 | .:2 E5:1 G#5:1 B5:2 .:2 G#5:1 E5:1 D#5:2 E5:2 .:2 |"
            " .:2 A4:1 C5:1 E5:2 .:2 A5:1 G#5:1 A5:2 C6:2 .:2 | .:2 D5:1 F5:1 A5:2 .:2 F5:1 E5:1 D5:2 A4:2 .:2 |"
            " .:2 Bb4:1 D5:1 F5:2 .:2 D5:1 Bb4:1 A4:2 G#4:2 .:2 | E5:2 G#5:2 B5:2 D6:2 C6:4 B5:2 G#5:2",
            "." * 16, "1..1..5.1..1..5.", "k.....h...s..h..", echo=3),
        B=S("Am G F E Am G F E",
            "A5:1 G#5:1 A5:1 G#5:1 A5:4 E5:2 C5:2 E5:4 | G5:1 F#5:1 G5:1 F#5:1 G5:4 D5:2 B4:2 D5:4 |"
            " F5:1 E5:1 F5:1 E5:1 F5:4 C5:2 A4:2 C5:4 | E5:1 D#5:1 E5:1 D#5:1 E5:4 G#4:2 B4:2 E5:4 |"
            " A5:2 C6:2 E6:4 C6:2 A5:2 E5:4 | G5:2 B5:2 D6:4 B5:2 G5:2 D5:4 | F5:2 A5:2 C6:4 A5:2 F5:2 C5:4 | E5:2 G#5:2 B5:4 G#5:2 E5:2 .:4",
            "." * 16, "1.1.1.1.5.5.5.5.", "k..h..h.k..h.sh.", echo=3, over={7: dict(dr="k.s.k.s.k.kkssss")}))),
    "battle": dict(BASE, bpm=150, key="E minor", motif="Driving, urgent turn-based theme", order="A B A", sec=dict(
        A=S("Em Em C D Em Em C B7",
            "E5:2 E5:1 G5:1 B5:2 G5:2 E5:2 G5:1 B5:1 E6:4 | D6:2 B5:2 G5:2 B5:2 A5:2 G5:2 F#5:2 E5:2 |"
            " C6:2 C6:1 B5:1 G5:2 E5:2 G5:2 C6:1 B5:1 G5:4 | A5:2 F#5:2 D5:2 F#5:2 A5:4 D6:4 |"
            " E6:2 E6:1 D6:1 B5:2 G5:2 B5:2 D6:1 B5:1 G5:4 | E5:1 G5:1 B5:1 E6:1 G6:4 E6:2 D6:2 B5:4 |"
            " C6:2 B5:2 A5:2 G5:2 E5:2 G5:2 C6:4 | B5:2 D#6:2 F#6:4 E6:2 D#6:2 B5:4",
            "1358135813581358", "1.1.8.1.1.1.8.1.", "khhhshhhkhhhshhh", over={7: dict(dr="k.k.s.s.ttttTTss")}),
        B=S("Am Em C B7 Am D G B7",
            "A5:2 C6:2 E6:4 C6:2 A5:2 E5:4 | G5:2 B5:2 E6:4 B5:2 G5:2 E5:4 | E5:2 G5:2 C6:4 G5:2 E5:2 C5:4 | D#5:2 F#5:2 B5:4 A5:2 F#5:2 D#5:4 |"
            " C6:2 E6:2 A6:4 E6:2 C6:2 A5:4 | D6:2 F#6:2 A6:4 F#6:2 D6:2 A5:4 | B5:2 D6:2 G6:4 D6:2 B5:2 G5:4 | F#6:4 D#6:4 B5:4 F#5:4",
            "1-3-5-8-5-3-1-3-", "1.1.1.1.1.1.8.1.", "khhhshhhkhhhshhh", over={0: dict(dr="chhhshhhkhhhshhh"), 7: dict(dr="k.k.s.s.ttttTTss")}))),
    "boss_stage": dict(BASE, bpm=140, key="G minor", motif="Fast, bouncy, urgent", order="A B A",
                       inst=dict(p1="lead25", p2="arp", tr="bass"), sec=dict(
        A=S("Gm Gm Eb F Gm Gm Eb D7",
            "G5:2 G5:1 Bb5:1 D6:2 Bb5:2 G5:2 Bb5:1 D6:1 G6:4 | F6:2 D6:2 Bb5:2 D6:2 F6:2 D6:2 C6:2 Bb5:2 |"
            " Eb6:2 Eb6:1 D6:1 Bb5:2 G5:2 Bb5:2 Eb6:1 D6:1 Bb5:4 | C6:2 A5:2 F5:2 A5:2 C6:4 F6:4 |"
            " G6:2 F6:1 D6:1 Bb5:2 D6:2 G6:2 F6:1 D6:1 Bb5:4 | A5:1 Bb5:1 D6:1 G6:1 Bb6:4 G6:2 F6:2 D6:4 |"
            " Eb6:2 D6:2 C6:2 Bb5:2 G5:2 Bb5:2 Eb6:4 | D6:2 F#6:2 A6:4 F#6:2 D6:2 A5:4",
            "1-3-5-3-1-3-5-3-", "1.8.1.8.1.8.1.8.", "k.hhs.hhk.hhs.hh", over={7: dict(dr="k.k.s.s.ttttTTss")}),
        B=S("Cm Gm Eb D7 Cm F Gm D7",
            "C6:3 Eb6:1 G6:4 Eb6:2 C6:2 G5:4 | Bb5:3 D6:1 G6:4 D6:2 Bb5:2 G5:4 | Bb5:3 Eb6:1 G6:4 Eb6:2 Bb5:2 G5:4 | A5:3 D6:1 F#6:4 D6:2 A5:2 F#5:4 |"
            " Eb6:2 C6:2 G5:2 C6:2 Eb6:4 G6:4 | F6:2 C6:2 A5:2 C6:2 F6:4 A6:4 | G6:2 D6:2 Bb5:2 D6:2 G6:4 Bb6:4 | A6:2 F#6:2 D6:2 A5:2 F#5:4 .:4",
            "1358135813581358", "1.8.1.8.1.8.1.8.", "k.hhs.hhk.hhs.hh", over={0: dict(dr="c.hhs.hhk.hhs.hh"), 7: dict(dr="k.k.s.s.ttttTTss")}))),
    "final_boss": dict(BASE, bpm=160, key="B minor", motif="Noise-drum driven, all channels", order="A B A",
                       inst=dict(p1="lead25", p2="arp", tr="bassst"), sec=dict(
        A=S("Bm Bm G A Bm Bm G F#7",
            "B5:1 B5:1 D6:2 B5:1 B5:1 D6:2 F#6:1 F#6:1 E6:2 D6:2 B5:2 | D6:1 D6:1 F#6:2 D6:1 D6:1 F#6:2 A6:2 F#6:2 D6:2 .:2 |"
            " G5:1 G5:1 B5:2 G5:1 G5:1 B5:2 D6:1 D6:1 C6:2 B5:2 G5:2 | A5:1 A5:1 C#6:2 A5:1 A5:1 C#6:2 E6:2 D6:2 C#6:2 A5:2 |"
            " B5:1 B5:1 D6:2 B5:1 B5:1 D6:2 F#6:2 E6:2 D6:4 | B6:4 A6:2 F#6:2 D6:4 F#6:2 A6:2 | G6:4 F#6:2 D6:2 B5:4 D6:2 G6:2 |"
            " A#5:2 C#6:2 F#6:4 E6:2 C#6:2 A#5:4",
            "1358135813581358", "1111111111111111", "k.h.s.hhk.k.s.hh", over={7: dict(dr="sssssssstTtTkkkk")}),
        B=S("Em G D F#7 Em G A F#7",
            "E6:2 G6:2 B6:4 G6:2 E6:2 B5:4 | D6:2 G6:2 B6:4 G6:2 D6:2 B5:4 | D6:2 F#6:2 A6:4 F#6:2 D6:2 A5:4 | C#6:2 F#6:2 A#6:4 F#6:2 C#6:2 A#5:4 |"
            " G6:1 G6:1 B6:2 G6:1 G6:1 B6:2 E7:2 D7:2 B6:2 G6:2 | B6:1 B6:1 D7:2 B6:1 B6:1 D7:2 G7:2 F#7:2 D7:2 B6:2 | A6:4 C#7:4 E7:4 C#7:2 A6:2 |"
            " F#6:2 A#6:2 C#7:4 A#6:2 F#6:2 .:4",
            "185a185a185a185a", "1111111111111111", "khhhshhhkhkhshhh", over={0: dict(dr="chhhshhhkhkhshhh"), 7: dict(dr="sssssssstTtTkkkk")}))),
    "chase": dict(BASE, bpm=168, key="A minor", motif="Moderator chase: stalking stab riff, then a siren climb, then the riff with a full arp",
                  inst=dict(p1="stac", p2="arp", tr="bassst"), order="A B A2", sec=dict(
        A=CHASE_A, B=S("Dm Bdim Am Bb Dm Bdim E7 E7",
            "@lead25 D6:4 D6:2 F6:2 A6:4 F6:2 D6:2 | D6:4 D6:2 F6:2 G#6:4 F6:2 D6:2 | C6:4 C6:2 E6:2 A6:4 E6:2 C6:2 | D6:4 D6:2 F6:2 Bb6:4 F6:2 D6:2 |"
            " A6:4 F6:2 D6:2 A5:4 D6:2 F6:2 | G#6:4 F6:2 D6:2 B5:4 D6:2 F6:2 | B5:2 D6:2 E6:2 G#6:2 B6:4 G#6:2 E6:2 | E6:1 F6:1 E6:1 D#6:1 E6:4 B5:2 G#5:2 E5:4",
            "1358135813581358", "1.1.1.1.1.1.1.8.", "k.h.s.hhk.h.s.hx", over={0: dict(dr="chh.s.hhk.h.s.hx"), 7: dict(dr="k.s.k.s.ssssTTtt")}),
        A2=dict(CHASE_A, p2="1358135813581358", dr="k.hks.hhk.hks.hh"))),
    # Fridge Doom (docs/GDD-tech.md section 36): a cold C minor loop for Kylskåpet's door screen. The bass climbs root, octave, fifth
    # under a 25 % lead, B turns the lead into stabs over Ab and Bb, and each half ends on G7 back to the top. Nothing in it is from Doom.
    "fridge_doom": dict(BASE, bpm=132, key="C minor", order="A B", motif="Fridge Doom: a cold, chugging minor loop with a stab bridge",
                        inst=dict(p1="lead25", p2="arp", tr="bass"), sec=dict(
        A=S("Cm Cm Ab Bb Cm Cm Fm G7",
            "C5:2 Eb5:2 G5:4 F5:2 Eb5:2 D5:2 Eb5:2 | C5:4 .:2 G4:2 C5:2 D5:2 Eb5:4 | Ab5:3 G5:1 F5:2 Eb5:2 C5:4 Eb5:4 | D5:2 F5:2 Bb5:4 Ab5:2 G5:2 F5:4 |"
            " G5:2 C6:2 Eb6:4 D6:2 C6:2 G5:4 | Eb6:3 D6:1 C6:2 Bb5:2 G5:4 Eb5:4 | F5:2 Ab5:2 C6:4 Bb5:2 Ab5:2 F5:4 | G5:2 B5:2 D6:4 F6:2 D6:2 B5:4",
            "1358135813581358", "1.18.1.51.18.5..", "k.h.s.hkk.h.s.hh", over={0: dict(dr="c.h.s.hkk.h.s.hh")}),
        B=S("Ab Bb Cm Cm Fm Ab G7 G7",
            "@stac C6:1 .:1 C6:1 .:1 Eb6:2 C6:2 Ab5:4 .:4 | D6:1 .:1 D6:1 .:1 F6:2 D6:2 Bb5:4 .:4 | @lead25 Eb6:2 D6:2 C6:2 G5:2 Eb5:4 G5:4 |"
            " C6:4 Bb5:2 G5:2 C6:8 | Ab5:2 C6:2 F6:4 Eb6:2 C6:2 Ab5:4 | Eb6:2 C6:2 Ab5:2 C6:2 Eb6:4 Ab6:4 | G6:4 F6:2 D6:2 B5:4 D6:2 F6:2 |"
            " G6:2 F6:2 D6:2 B5:2 G5:4 .:4",
            "1-3-5-8-5-3-1-3-", "1.1.1.1.5.5.8.5.", "k.hhs.h.k.hhs.hs", over={7: dict(dr="k.k.s.s.ttttTTss")}))),
    "victory": dict(BASE, bpm=140, key="D major", motif="8-bar victory jingle (one shot)", order="A", loop=False, sec=dict(
        A=S("D G A D Bm G A D",
            "D5:2 F#5:2 A5:4 F#5:2 A5:2 D6:4 | B5:2 D6:2 G6:4 D6:2 B5:2 G5:4 | E5:2 A5:2 C#6:4 E6:4 D6:2 C#6:2 | D6:6 A5:2 F#5:4 A5:4 |"
            " B5:2 D6:2 F#6:4 D6:2 B5:2 F#5:4 | G5:2 B5:2 D6:4 G6:4 F#6:2 E6:2 | E6:4 C#6:4 A5:4 C#6:2 E6:2 | D6:8 .:8",
            "1-3-5-8-5-3-1-3-", "1.1.5.1.1.1.5.1.", "k...s...k...s...",
            over={0: dict(dr="c...s...k...s..."), 7: dict(p2="8---------------", tr="1---------------", dr="c...............")}))),
}


# --- output ---------------------------------------------------------------------------------------
def write_wav(path, y, loop):
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(SR)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
    if loop:                                           # smpl chunk: Godot imports it as the loop region
        smpl = struct.pack("<9I", 0, 0, round(1e9 / SR), 60, 0, 0, 0, 1, 0) + struct.pack("<6I", 0, 0, 0, len(y) - 1, 0, 0)
        with open(path, "r+b") as f:
            f.seek(0, 2)
            f.write(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
            size = f.tell() - 8
            f.seek(4)
            f.write(struct.pack("<I", size))


def db(x):
    return round(20 * np.log10(max(x, 1e-9)), 1)


def seam(y):
    """Step across the loop point relative to the track's own 99th-percentile sample step (<= ~1.3: no click)."""
    return round(abs(y[0] - y[-1]) / np.percentile(np.abs(np.diff(y)), 99), 2)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default="assets/audio")
    ap.add_argument("--only", nargs="*", help="track or SFX names (hardware_stationara, hit, ...)")
    ap.add_argument("--ogg", action="store_true", help="also encode music as OGG Vorbis (ffmpeg)")
    args = ap.parse_args()
    out = Path(args.out)
    for d in ("music", "sfx"):
        (out / d).mkdir(parents=True, exist_ok=True)
    rows = []
    masters = tempfile.TemporaryDirectory()
    for tname, spec in TRACKS.items():
        for vname in spec.get("var", {None: 0}):
            name = f"{tname}_{vname}" if vname else tname
            if args.only and name not in args.only and tname not in args.only:
                continue
            y, bars = render_track(spec, vname)
            loop = spec.get("loop", True)
            path = (Path(masters.name) if args.ogg else out / "music") / f"{name}.wav"
            write_wav(path, y, loop)
            if args.ogg:                               # the WAV master lives in a temp dir, so Godot never imports it
                subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(path), "-ac", "1", "-c:a", "libvorbis",
                                "-q:a", "6", "-fflags", "+bitexact", "-flags:a", "+bitexact", str(out / "music" / f"{name}.ogg")], check=True)
            rows.append([f"music/{name}.{'ogg' if args.ogg else 'wav'}", "music", spec["bpm"], spec["key"], bars, round(len(y) / SR, 2), int(loop),
                         0, len(y) - 1 if loop else 0, db(np.abs(y).max()), db(np.sqrt((y ** 2).mean())), seam(y) if loop else "", spec["motif"]])
    for name, spec in SFX.items():
        if args.only and name not in args.only:
            continue
        y = render_sfx(spec)
        write_wav(out / "sfx" / f"{name}.wav", y, spec.get("loop", False))
        rows.append([f"sfx/{name}.wav", "sfx", "", "", "", round(len(y) / SR, 2), int(spec.get("loop", False)),
                     0, len(y) - 1 if spec.get("loop") else 0, db(np.abs(y).max()), db(np.sqrt((y ** 2).mean())),
                     seam(y) if spec.get("loop") else "", ""])
    if not args.only:
        with open(out / "manifest.csv", "w", newline="") as f:
            w = csv.writer(f, lineterminator="\n")
            w.writerow("file kind bpm key bars seconds loop loop_start loop_end peak_db rms_db seam_ratio motif".split())
            w.writerows(rows)
        (out / "manifest.csv.import").write_text('[remap]\n\nimporter="keep"\n')   # Godot must not read it as a translation
    for r in rows:
        print(f"{r[0]:<40} {r[5]:>6.2f}s  peak {r[9]:>6} dB  rms {r[10]:>6} dB  loop {r[6]}  seam {r[11]}")


if __name__ == "__main__":
    main()
