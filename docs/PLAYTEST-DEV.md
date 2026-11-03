# Playtest kit: dev notes

The plan asks for at least 3 external playtests before M6 (Wed 25 Nov), with the web and the Windows build both in them (`docs/PLAN.md` section 4.2). `docs/PLAYTEST-SV.md` is what a tester gets: a Swedish guide to starting the game, what to play, and a form. This note is for Dennis and the dev threads: what to fill in before sending, how the questions map to the open items of plan section 10, and how to read the answers. Nothing here goes to a tester.

## Before sending

| Fill in or check | Where in `PLAYTEST-SV.md` |
|---|---|
| The build. The kit is written for `v1.3.0 (4fb043a)` since 1 Nov (its zips are on the GitHub Release `v1.3.0`, and the web link is `https://swecthegame.se/`, which plays the newest release); before that for `v1.2.0 (d7852a8)` from 26 Oct, `v1.1.0 (4011642)` and, from 25 Oct, `v1.0.0 (47d3103)`, the first public release. It was written for `v0.4.0 (b52c5a1)`, the zips in `/mnt/project-files/s13-release/` (main at PR #144), and the checks below that name `v0.4.0` were run on that build. A later cut changes the version, the file names and the SHA-256 | Section 1 (the bold version line, the Windows file name and hash, the web zip name), section 5 (the console line), and the form's A1 needs no edit |
| The web link, or a decision not to offer the web build | `[LÄNK TILL WEBBVERSIONEN]` in section 1 |
| Which build each tester is told to start with | Section 1 says the sender tells them |

The form is one fenced text block, so it survives being pasted into a mail or a chat. `pandoc docs/PLAYTEST-SV.md -o speltest.html --standalone` (or `.docx`) gives a file to attach if a mail client mangles Markdown.

## The web build needs a host

A web zip opened from disk (`index.html` by double-click) does not run: the browser blocks the fetch of `index.wasm` and `index.pck` from a `file://` origin (checked in Chromium: "Cross origin requests are only supported for protocol schemes"). The zip served from any web server runs, and the title shows `v0.4.0 (b52c5a1)` with the console line `[Game] v0.4.0 (b52c5a1) Godot 4.7.2.stable`. Hosting is still open (plan section 10, Dennis decides before M7), so for the playtests the options are:

- **A link** on any static host (`docs/RELEASE.md`: unzip and serve the folder; no special headers; the itch.io steps there stay ready, with the page set to Restricted). A private link is enough for three testers. This is the only option a tester without Python can use. Dennis chose this on 21 Oct and asked about a Cloudflare Worker, which works with one change (next section).
- **Dennis's own host** (22 Oct): a Docker image behind his reverse proxy and Cloudflare, `docs/HOSTING.md`. Same as a link for a tester; the version line on the title says which build runs.
- **The local server** in the guide (`python -m http.server`), which works for SweClockers readers who have Python and is a poor first impression for anyone else.
- **Windows only** for the testers who cannot reach a link. The plan wants both builds tested, so at least one tester should still get the web build.

## Hosting on a Cloudflare Worker

Cloudflare's static assets hold at most 25 MiB a file (Workers, Free and Paid; Pages has the same limit), and the web build's `index.wasm` is 37.7 MiB. So the build cannot be uploaded as it is. `tools/pack_cloudflare.py` makes a deployable folder: the wasm goes in gzipped (`index.wasm.gz`, 9.6 MiB, the whole site 17 MiB) and `tools/cloudflare/worker.js` serves it as `/index.wasm` with `Content-Encoding: gzip`; the Worker runs only for that path, every other file is a plain static asset. The Worker has to pass `encodeBody: "manual"`, or the runtime gzips the bytes a second time and the browser fails with "expected magic word 00 61 73 6d" (found in the first try).

```
python3 tools/pack_cloudflare.py /mnt/project-files/s13-release/SweClockers_the_Game_web_v0.4.0_b52c5a1.zip
cd build/cloudflare
npx wrangler login      # once, in the browser, needs Node
npx wrangler deploy     # prints https://sweclockers-playtest.<your-subdomain>.workers.dev
```

Open the printed address once and check that the title shows the version, then put the address in `[LÄNK TILL WEBBVERSIONEN]`. The address is public to anyone who has it, which is what a private link means here; Cloudflare Access would lock it, and three testers do not need that. A new release cut needs the first command and the deploy again.

Checked here: Wrangler 4 serving the folder in its local Workers runtime (workerd), Chromium booting it to the title with `[Game] v0.4.0 (b52c5a1)` and `Content-Length` 10,054,769 for the wasm. Not checked: a real deploy, because that needs Dennis's Cloudflare account. The Free plan's limits (100,000 Worker requests a day; static asset requests do not count) are far above three testers, but that is from Cloudflare's docs and not something run here.

## Suggested mix of the three testers

Not decided by anyone yet. Three testers cannot cover everything, so one choice per tester helps: someone on Windows with a real graphics card (performance, SmartScreen and "Behåll" wording, the exe icon, Helskärm), someone in a browser on a laptop or a modest machine (load time, audio, memory), someone who has a pad (I5), and someone with a phone (an iPhone and an Android if two can): the touch pad of the page around the game, whether the sound comes on at the first tap, whether the tab survives a few areas and a fight (memory), and the first load on mobile data (`docs/GDD-tech.md` section 35, "Not tried"). A SweClockers regular reads the Swedish and the jokes best (H1 to H3). The guide's A5 records experience, so a button masher and a careful player can be told apart in D1 to D4.

## What each question decides

Each row is an open item of plan section 10 or a settled one that the plan says the playtest re-checks. Numbers in "Reference" come from `/mnt/project-files/balance/tables.md` (the simulator's, not a real player's).

| Item | Questions | Decides | Reference |
|---|---|---|---|
| Legend threshold, `RANK_POINTS_LEGEND` 2,200 (Dennis, 21 Oct: stays until the play test counts the optional Points) | C2, C3, C4 | Whether to raise it (the balance pass suggested about 2,700, unmeasured). The count is Points at the last boss (C3) and at the end (C2), and what a tester did beyond the route (C4): news boards pay `NEWS_POINTS_BASE` 60 times the tone, help posts `HELP_POINTS_BASE` 70 times the area, Dagens fynd `DAILY_POINTS_BASE` 60, a wild fight 12 to 22, a stage coin 1, the Moderator's first escape `MOD_ESCAPE_POINTS` 30 | Careful play after boss 4: 2,448 (10th to 90th: 2,374 to 2,526); the Attack-only casual run: 1,441; the playthrough bot: 2,590 |
| Late fights for a button masher, `LVL_HP_STEP` and `LVL_ATK_STEP` 0.2 (Dennis, 21 Oct: keep; "if the M7 play test shows real players stuck, 0.17 is the first step") | A5, C1, C5, D1 to D4 | "Stuck" is a tester who stopped (C1) or lost often (C5) in the fights and played Attack-only (D2). My suggestion, not a rule: two of three testers like that means 0.17; otherwise keep | Attack-only (casual) loses about 27% of the fights in Kylning och överklockning and Övriga ämnen, 12.7% over the whole run; 0.17 takes the run's 12.7% to 6.6% |
| Övriga ämnen level 10 cells: Spambotten beats a careful player in about 10% of fights, the Intal-fanboy runs out the round limit in about 18% | D3 (asks for the enemy and its "Nivå N") | Make those rows level 9 in `data/encounters.csv` if two testers name the same enemy as unfair | Level 9: Spambotten 2.8% |
| Battle pace and the encounter line ("A wild X appears!", Swedish `battle_encounter_1` to `3`; PR #87 made each page wait for A) | E1, E2 | The typing speed `CPS` in `scripts/modes/battle.gd`, `READ_BASE_SEC` and `READ_SEC_PER_CHAR`, and for the line itself `ENC_TRANSITION_SEC`; `ENC_CHANCE_STEP` and `ENC_COOLDOWN_STEPS` if E2 says "too often" or "too seldom" | Encounter rate 8% per zone step, about 10 fights on the route |
| The eight battle rules S5 assumed (`docs/GDD-tech.md` section 15) | D5 | Which of Triggad, Lagg, Fokus, Spamkopior, the bait "!" or Besserwissern's block players do not understand | The balance pass recommends keeping all eight |
| Boss battles: each boss's rule understood, fight length (the side-scroll stages are dormant since 1.0.0) | E3, C5 | The `BB_*` and `E_BOSS_*` rows of `data/constants.csv` (`docs/GDD-bosses.md`) | |
| Screen shake and hit-stop (PR #139) | E4 | The `FX_*` rows; a tester who is bothered by the shake supports a default of Av | Shake sizes 1 to 3 px, hit-stop 0.03 to 0.07 s |
| Moderator numbers: a ban costs 40% of Likes (at most 120), the first escape pays 30 Points, no new warning after an escape (Dennis's three defaults), and his pace of 0.30 s a tile against the player's 0.25 | F1 to F4, C5, G4 | `MOD_BAN_LIKES_PCT`, `MOD_BAN_LIKES_CAP`, `MOD_ESCAPE_POINTS`, `MOD_STEP_SEC`; F4 is Dennis's small call about paying Likes on the first escape. The invincible joke line is not asked, because it needs the cheat | `check_s16` wins an escape with 2 tiles to spare; standing still is caught at 3.0 s |
| Victory jingle: the area's tune now waits for it, 13.5 s | G2 | `handoff` of `victory` in `data/audio_music.csv` | The jingle plays after every won fight and every stage clear card |
| The mix: loudness, crossfades, loop seams, the title beep, the slider | G1, G5, B2 | `AUDIO_SFX_GAIN_DB` and the rows of the audio CSVs. Four of the ten listening points are not asked (the `error` and `dialup_burst` stings, the pause level, the blip pitches, the battle sound mapping): they stay Dennis's | Plan section 10, "listen to the mix" |
| The Nytt spel chime and the Moderator audio (chase tune, hammer, escape chime) | G3, G4 | Whether `new_game` and `mod_escape` sound like themselves and not like the Like sound; whether `chase` wears thin | |
| A hidden tab (S10 limit) | G6 | Only a first look: Chromium's hidden tab was never tried | |
| Controller: pad names come from pieces of the reported name | I5 | `Pad.PLAYSTATION_NAMES`, `NINTENDO_NAMES`. A pad that reports only "Wireless Controller" gets Xbox names, and a pad press never unlocks the browser's sound | Nothing was tried with a real pad |
| Performance on a real GPU and the Windows exe; memory (about 145 MB for the audio warm-up) | A2, A3, I1 | A screen at 40 fps or less is worth a profile (`tools/perf_web.cjs` on Dennis's PC is still his). A low-RAM machine with trouble points at `AUDIO_WARM_PER_FRAME` | Headless Chromium with software GL (PRs #141 and #144): about 60 fps on every screen measured, the battle (45 fps before the shadow fix) included |
| SmartScreen wording, the browser's "Behåll" warning, the exe icon, Helskärm on Windows | B1, I2 | Fix the store page text and `docs/RELEASE.md`, not the code. "Behåll" is the one wording nobody has checked | |
| Menus take no mouse or touch (S11 limit); on a phone the page's touch pad does the work (section 35) | I4 | Whether it is worth a mouse and tap path | |
| Map taste calls: the cable tangle field, Startsidan's square with no wild fights, the loose floppies in D2 and D3 | C4 (fights), E2, I3 | Indirect only. Dennis walking the map himself is still the real check | |
| Dagens fynd scams and Marknad's Undvik: neither model plays them | D6 | Whether a bluff is readable | |
| Swedish proofread and jokes | H1 to H3 | Fixes in `locale/sections/*.csv`. Dennis's own three taste calls from PR #131 are not asked. H3 doubles as a check that no joke lands on a real person or company | |
| How long a first run takes | C2 (Speltid), E5 | Against the plan's 20 minutes; the bot needs 9.5 to 11 minutes with no reading time | |
| Where players get lost | D4 | Quest log and Stammisen's hints | |

## Reading the replies

- Put one row per tester in a sheet with the columns A2, A5, C1, C2, the four C3 stops, C4, C5, D1 (four values), D2, E1 to E4, F1 to F3, G1, G2 and K2, and keep the free text in a note beside it. Everything the form asks as a number or a choice is there.
- A bug in J1, a fight in D3 or a text error in H1 becomes a row of the P-10 bug table (id, severity, repro, suspected system, owner). P-10's input is "raw playtest notes and a bug list" (plan section 9), so paste the replies as they came.
- Keep the testers' SHA-256 or version (A1) with their row: two builds can both say `v0.4.0` until `config/version` moves, and the commit is what tells them apart.
- Nothing in the kit promises the testers anonymity or a mention. If their words go into the contest write-up (P-11 needs honest "what went wrong" items), ask first.

## What I checked

- The web zip, served over `http://localhost`, boots in Chromium to the title; the title shows `v0.4.0 (b52c5a1)` and the console prints the `[Game]` line the guide names. Opened from disk it fails as described above.
- The SmartScreen steps and the folder text are copied from `docs/STORE-PAGE-SV.md`, which Dennis checked on 19 Oct. The SHA-256 of both zips and of the exe match `SHA256.txt` and `BUILD.txt`.
- The menu, battle, HUD and setting names in the guide and the form were read from `locale/sections/*.csv`; the optional-Points sources from `data/constants.csv`, `data/news.csv` and `data/help.csv`; the Moderator's doors and numbers from `docs/` and `data/doors.csv`.
- Not checked: the Windows exe (nothing here can run it), a real pad, Firefox or Safari, and playing the Moderator chase after the ending (the code has no ending check on the derail doors, but nobody has walked it).
