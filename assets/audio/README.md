# Audio (P-07)

Everything here is rendered by `python tools/chip.py --ogg` (Python 3 + numpy, ffmpeg with libvorbis for the OGG step). Repeated runs give the same bytes. Change the patterns in `tools/chip.py` and re-render, never edit the files. `manifest.csv` has length, loop points and levels per file. Music is 44.1 kHz mono. With `--ogg` the WAV masters go to a temp folder, so only the OGG files land under `assets/` (without `--ogg` the music is written as WAV into `assets/audio/music/`, which git ignores). OGG q6 is what ships.

## Music (`assets/audio/music/*.ogg`)

| File | Plays in | BPM | Key | Bars | Length |
|---|---|---|---|---|---|
| `title.ogg` | Title screen (starts with a PC POST beep) | 120 | C major | 16 | 32.0 s |
| `hub.ogg` | Startsidan (modem hash in the noise channel on the last bar) | 110 | G major | 16 | 34.9 s |
| `marknad.ogg` | Marknad (cash-register hit on the last bar) | 110 | F major | 16 | 34.9 s |
| `hardware_stationara.ogg`, `hardware_grafikkort.ogg`, `hardware_kylning.ogg` | Stationära datorer, Grafikkort, Kylning och överklockning | 125 | D minor | 16 | 30.7 s |
| `ovriga.ogg` | Övriga ämnen | 100 | A minor | 16 | 38.4 s |
| `battle.ogg` | Turn-based battle | 150 | E minor | 24 | 38.4 s |
| `boss_stage.ogg` | Boss stages | 140 | G minor | 24 | 41.1 s |
| `final_boss.ogg` | Final boss | 160 | B minor | 24 | 36.0 s |
| `victory.ogg` | Victory jingle, plays once | 140 | D major | 8 | 15.7 s |
| `chase.ogg` | The Moderator chase in Övriga ämnen (`mod_chase_start` to `mod_chase_end`) | 168 | A minor | 24 | 34.3 s |

## For the audio manager (S10)

- Every music file except `victory` is a loop. WAV carries the loop region in a `smpl` chunk. For OGG, set `stream.loop = true` in code, so no import file is needed.
- The three `hardware_*` files are the same tune with different instruments and are exactly the same length. On a region change, start the new one at `get_playback_position()` of the old one for a seamless swap.
- Music sits at about -19 dBFS RMS (Marknad and Övriga ämnen are 2 to 3 dB lower, see `rms_db`). SFX sit at about -14 dBFS RMS, so default bus volumes can stay at 0 dB.
- `victory` is a one-shot of 15.7 s whose music ends at 13.6 s; the last 2.1 s of the file are silence. The `handoff` column of `data/audio_music.csv` (13.5) is the second at which a tune that waits for the jingle starts, so the jingle is played to the end of its music even when the player skips the result screen at once.
- Web build: audio starts only after the first key press, which the title screen takes. A web build plays a track as a sample, which decodes the whole track on a start; `Audio` therefore loads and registers every track at boot (`AUDIO_WARM_PER_FRAME`), at a cost of about 145 MB of browser memory at rest (measured in the M6 check).
- Open the project in Godot once to generate the `.import` files for these audio files, then commit them like the other imports. `manifest.csv` has a stub `.import` (`importer="keep"`) so Godot does not read it as a translation.

## SFX (`assets/audio/sfx/*.wav`, 24 files)

`like_earned`, `points_tick`, `hit`, `hurt`, `enemy_defeated`, `door`, `menu_move`, `menu_select`, `buy`, `sell`, `error`, `rank_up`, `dialogue_blip`, `fan_whirr`, `dialup_burst`, `overheat_hiss`, `jump`, `stomp`, `award_miss` (Missar målet), `award_avoid` (Undvik), `cheat_on`, `ban_hammer`, `mod_alert`, `mod_escape`.

- `fan_whirr` is a 1 s loop (smpl chunk). All others play once.
- `dialogue_blip` is one fixed pitch. Vary `pitch_scale` (about 0.8 to 1.3) per speaker.
- `cheat_on` is an original Em9 arpeggio. It is not the Konami melody.
- `mod_alert` is the sting at the Moderator's red exclamation mark: a rising squeal, then a tritone (E and B flat) over a low A. `ban_hammer` is the gavel: a crack, a thud that falls onto A, and a softer second knock 0.19 s later. Both play once. `ban_hammer` peaks at -2 dBFS but sits at about -18 dBFS RMS, because a thud is short.
- `mod_escape` is the chime for getting away from the Moderator (route `mod_chase_end`): a rising A major run (A4, C#5, E5, A5, C#6) and then E6 and A6 held over a low A, 0.75 s. It answers `mod_alert`: the alert held E and B flat (a tritone), the chime holds E and A (a fifth). It sits at about -16 dBFS RMS, with the peak at -2 dBFS.
- `chase` is a loop like the other tunes (set `stream.loop = true` in code). It starts at once with its riff, so give it a short fade-in (`fade` 0.2 in `data/audio_music.csv`). Its first bar is the stalking riff on A minor, bar 9 is where the siren climb starts, and it ends on E7 to fall back into the riff. It is 168 BPM against 100 for `ovriga`.
