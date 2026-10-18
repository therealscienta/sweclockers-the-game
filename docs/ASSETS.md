# Asset log

Contest rule: disclose every tool, model, library and asset, and guarantee rights. List anything that pre-dates 16 Oct.

| Asset | Source | Tool or model | License or rights | Status |
|---|---|---|---|---|
| swec-gubben.png (mascot reference) | SweClockers mark, supplied by Dennis | none | SweClockers' mark. Decision 2026-10-17: redraw only, SweClockers not asked | Reference only, kept outside the repo. Not shipped. Redraw as own pixel art. |
| gillar.png (Likes icon) | SweClockers mark, supplied by Dennis | none | As above | Reference only. Redraw 16x16. |
| utmarkelser.webp (Awards badges) | SweClockers marks, supplied by Dennis | none | As above | Reference only. Redraw 16x16 without text. |
| Art Bible designs: 16-colour palette, mascot 16x16 anchor, five award badges, Likes icon, å ä ö Å Ä Ö glyphs (`docs/ART-BIBLE.md`) | Own work, drafted by Claude from the culture sheet text. The reference images were viewed in the session for traits only and were not traced or shipped | Claude (project thread), Python with Pillow for preview renders | Own work, AI-assisted, no third-party material | Design spec only. The final PNGs come from P-06 |
| `assets/audio/music/*.ogg`: 9 tracks in 11 files (Title, Hub, Marknad, Hardware in 3 region variants, Övriga ämnen, Battle, Boss stage, Final boss, Victory) | Composed 2026-10-17 as text patterns inside `tools/chip.py` by Claude (claude-sonnet-5-5, project thread), from the music table in the plan. No existing melody, sample or recording is used | Own Python synth, `tools/chip.py` (Python 3, numpy 2.5.3): 2 pulse, 4-bit triangle, shift-register noise. WAV masters encoded to OGG Vorbis q6 with ffmpeg (libvorbis) | Own work with original melodies. AI-assisted composition, disclose in the entry | Draft v1. Checked by script (pitch, key and chords, loop seam, levels), not yet auditioned by a person |
| `assets/audio/sfx/*.wav`: 21 sound effects | Parameter dictionaries inside `tools/chip.py`, written by Claude (claude-sonnet-5-5, project thread) | Same synth, no encoder (16-bit mono WAV, 44.1 kHz) | Own work, original. The cheat jingle is an original Em9 arpeggio, not the Konami melody | Draft v1. Checked by script (pitch sweeps, levels, loop seam on `fan_whirr`), not yet auditioned by a person |
| Godot Engine 4.7.2.stable (runtime in every build) | Official release from github.com/godotengine/godot, SHA-512 checked | none | MIT. Its licence text must appear in the About screen (S11), via `Engine.get_license_text()` | Used |
| assets/ui/font_main.png (placeholder font) | `tools/make_placeholder_font.py` | Claude (project thread), Python and Pillow | Own work. ASCII shapes are the generic 5x7 dot-matrix pattern typed into the script, no third-party font file | Placeholder. P-06's font_main.png replaces it at the same path |
| icon.svg (project icon) | Own pixel-art clock, drawn by a one-off Python script | Claude (project thread) | Own work, palette colours from the Art Bible draft | Used, may be redrawn at S13 |
| Playwright 1.56.1 and Chromium (web smoke test) | npm and Playwright's browser build | none | Apache-2.0 and BSD-style | Test tool only, not shipped |
