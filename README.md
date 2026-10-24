# SweClockers the Game

An 8-bit game about the SweClockers forum, built with AI for the [SweClockers × ASUS ProArt P16 contest](https://projekt.sweclockers.com/asus/utmaningen). The contest asks entries to be made with AI and to document what went wrong along the way, so the process is part of this repo: see [`docs/LOG.md`](docs/LOG.md).

You play swec-gubben, a bald veteran member with round glasses and a tie, who has to save the pixel-realm *Sajten* (the forum itself) from trolls, bots and chip fanboys.

- **Explore** the forum as a top-down map. Areas are forum sections, rooms are threads or pages.
- **Argue** in turn-based debates against the trolls, bots and Intal, AMDÖ and Nvidja fanboys you meet while walking.
- **Run** through side-scrolling boss stages against overheating hardware and the final troll.
- **Earn Likes**, read the Product Awards on Marknad listings, and never trust one marked *Undvik*.

One first playthrough is planned at 15 to 20 minutes. All in-game text is Swedish; everything else in the repo is English.

## Play

There is no hosted build yet, so this README has no play link. The M3 build (v0.3.0, 19 Oct) exists as two zips, one for the web and one for Windows. The web export is a static site, so any web server can play it (locally: see "Run it"), and the Windows build is one exe in a zip. The web build is to be hosted by Dennis himself, from a Docker image behind Cloudflare ([`docs/HOSTING.md`](docs/HOSTING.md)); [`docs/RELEASE.md`](docs/RELEASE.md) has the steps if itch.io is chosen instead.

## Status

**Vertical slice built (milestone M3, due Fri 6 Nov 2026).** The game opens on a title screen and plays from there: walk the forum, talk to its members, earn Likes with the news comment, a Dagens fynd and a forum help post, buy, haggle and sell on Marknad, fight trolls and bots in turn-based debates, run the four boss stages, rank up and save. The music and sound effects are in the game, the pause menu has the quest log (Uppdrag) and clearing the last boss starts the ending. Nobody has listened to the audio yet, and the last boss, the stage hazards and some of the areas still show code-drawn or reused placeholder art while the sprites are drawn.

| Area | State at the M3 build (2026-10-19) |
|---|---|
| Engine and builds | Godot 4.7.2 project, 320×180 integer-scaled viewport. One command makes the web and Windows zips: `tools/release.sh`. The web export is played in Chromium by smoke tests. The Windows exe boots under Wine in the cloud and is run by hand on a Windows PC |
| Overworld (S2) | 19 rooms in 7 forum sections, doors, gates, pickups, hidden wild encounters |
| Dialogue and text (S3) | Typewriter dialogue box and HUD drawn from the P-06 sprites, choices, a tone prompt, the NPCs and the clerks, all text read from Swedish CSV |
| Encounters and battle (S4, S5) | The `EncounterManager` picks the fight and mode from data. The turn-based battle has four actions, enemy AI, status effects and Product Awards as outcome tiers |
| Boss stages (S7) | Four side-scrolling stages and their bosses, playable from door to exit. Three of the bosses and the stage tiles are drawn; Stortrollet and the hazard strips are not yet |
| Likes, Points, rank, save (S6) | HUD, ranks, HP, autosave in `user://`, Continue |
| Community (S8) | All three actions pay Likes and Points: the news comment, the Dagens fynd threads and forum help |
| Marknad and the bag (S9) | Annonstavlor with Product Award grades, buying, haggling, selling, returns, the bag and worn gear, Grindvakten's gate |
| Title, menus and settings (S11) | Title screen, pause menu, settings (volume, fullscreen) and the About screen |
| Konami cheat (S12) | The Konami code makes the player unhittable; Stammisen drops a hint about it |
| Quest log and ending (S14) | Eight quests with 38 steps, a toast when one ticks, the Uppdrag and Logg screens behind the pause menu, and the ending after the last boss: epilogue, credits, statistics and the choice between roaming and the title |
| Art | Art Bible and a 145-row asset list. 88 of the rows are drawn (142 PNGs, P-06 runs 1 to 8): all 52 first-priority ones and 36 more, among them the area tilesets, three bosses and the stage tiles. The rest is still to come |
| Audio | 9 tracks (11 OGG files) and 21 SFX rendered by a script and played in the game since S10 (music by area, mode and stage, sound by event). No person has listened to it yet |
| Text | 940 Swedish rows in 18 sections. Proofreading follows the milestones |
| Still to come | The other P-06 sprites (Stortrollet, the hazard strips and the overworld leftovers), the M3 playtest and the audio listening check |

The plan, with milestones M0 to M7 and the submission target of Fri 27 Nov 2026, is [`docs/PLAN.md`](docs/PLAN.md). That file is the source of truth for status; this table is only a snapshot, refreshed at M3, M5 and M7.

## Run it

You need [Godot 4.7.2.stable](https://godotengine.org/) (the standard build, not .NET). The version is pinned in `project.godot` and must not be upgraded mid-project.

**In the editor.** Open `project.godot` and press F5. The first import may log errors about the theme and font; close and reopen the project once.

**Exports.** Install the Godot 4.7.2 export templates, then:

```
GODOT=/path/to/godot tools/build.sh          # web and Windows into build/
GODOT=/path/to/godot tools/build.sh web      # web only
python -m http.server 8060 --directory build/web    # then open http://localhost:8060
GODOT=/path/to/godot tools/release.sh        # a release: checks, both exports, the two zips and a play test, into build/release/
```

On Windows, without bash, `tools\build_windows.bat` builds just the exe into `build\windows\` (no checks or tests; set `GODOT` or pass `-Godot <path>`). [`docs/RELEASE.md`](docs/RELEASE.md) has what it needs.

[`docs/RELEASE.md`](docs/RELEASE.md) covers releases and, if wanted, an itch.io page. The title bar (Windows) and the browser console show the version stamp, such as `v0.3.0 (1603fae)`.

The Windows exe is unsigned, so SmartScreen may warn on first launch. Controls: arrow keys or WASD to move, Z or Space for A, X for B, hold X in a battle to flee, X also opens the bag on the map, Esc or P to pause (Enter does not). A browser save lives in that browser's storage (clear the site data to start over).

## Checks

```
GODOT=/path/to/godot tools/check_all.sh                       # every tools/check_*.gd, the text rules and the sprite check
godot --headless --path . --script res://tools/check_s1.gd    # one check; prints "S1 CHECK PASS"
python3 tools/check_strings.py                                # in-game text rules
python3 tools/forge.py --check                                # sprites on disk match their source grids
```

`check_strings.py` needs only Python 3, and `forge.py` needs Pillow. The `tools/smoke_*.cjs` files are Chromium smoke tests for the web export and need Node and the `playwright` package.

## Repository map

| Path | What is in it |
|---|---|
| `scenes/`, `scripts/` | The Godot project: `main.tscn`, the autoloads (`Game`, `Dialogue`, `Profile`, `Save`, `EncounterManager`) and the three game modes |
| `data/` | The tables and text layouts the code reads: constants, items, listings, rooms, doors, encounters, stages, and the master asset list |
| `locale/` | In-game text. One CSV per section in `locale/sections/`, assembled into `locale/strings.csv` by `tools/check_strings.py --assemble`. Rules and glossary in [`locale/README.md`](locale/README.md) |
| `assets/` | Sprites, tiles, music and sound effects. These are generated output. Change the source in `tools/` and re-render |
| `tools/` | Build and release scripts, checkers, smoke tests, the sprite generator (`forge.py`, `forge_art/`) and the chiptune synth (`chip.py`). Not shipped in exports |
| `docs/` | Plan, design chapters, Art Bible, culture sheet and the project records below |

## Documents

| File | Read it for |
|---|---|
| [`docs/PLAN.md`](docs/PLAN.md) | Master plan: scope, milestones, risks, module prompts |
| [`docs/CONCEPT.md`](docs/CONCEPT.md) | Pitch, lore, archetypes, encounter matrix, scope |
| [`docs/GDD-systems.md`](docs/GDD-systems.md), [`GDD-levels.md`](docs/GDD-levels.md), [`GDD-items.md`](docs/GDD-items.md) | Rules and numbers, the 19 rooms and 4 boss stages, items and the Marknad market |
| [`docs/GDD-tech.md`](docs/GDD-tech.md) | Technical design: folders, display, input, autoloads, the `EncounterManager` contract, data formats |
| [`docs/ART-BIBLE.md`](docs/ART-BIBLE.md) | The 16-colour palette and the sprite, tileset and UI spec |
| [`docs/VISUAL-PROFILE.md`](docs/VISUAL-PROFILE.md) | The look of 1.0 on one page, drawn from the game's own art: frame, palette, the seven towns, people, UI, do and don't |
| [`docs/CULTURE.md`](docs/CULTURE.md) | The site culture sheet that every joke and name is checked against |
| [`docs/RELEASE.md`](docs/RELEASE.md) | How to make a release, and how to put it on itch.io if that is chosen |
| [`docs/STORE-PAGE-SV.md`](docs/STORE-PAGE-SV.md) | Draft Swedish itch.io page text, including the Windows warning how-to |
| [`docs/entries/log/`](docs/entries/log/) | Dev log, one file per session: what was tried, what went wrong, the fix and the lesson (`docs/LOG.md` is assembled from them, see [`docs/entries/README.md`](docs/entries/README.md)) |
| [`docs/entries/tokens/`](docs/entries/tokens/) | Token ledger, local against cloud, one file per session (assembled into `docs/TOKENS.md`) |
| [`docs/ASSETS.md`](docs/ASSETS.md) | Every asset with its source, tool or model, and rights |

## Working on it

Open Claude Code in this folder. [`CLAUDE.md`](CLAUDE.md) carries the project brief and conventions, so nothing needs pasting. The short version: typed GDScript, signals for decoupling, data in CSV under `data/` rather than in code, no Swedish literals in code (use `Loc.text("key")`), and nothing that the web export cannot run. Game modes are separate scenes that never reference each other; the `EncounterManager` loads them from data.

## AI use and rights

The game is made with AI, and so is this repo. Tools, models and libraries are listed in [`docs/ASSETS.md`](docs/ASSETS.md), and token use in [`docs/entries/tokens/`](docs/entries/tokens/).

All art and audio are original work made with AI and scripts (mostly the generators in `tools/`). The original SweClockers images (mascot, Likes icon, Product Awards) were used as reference only. They are not in this repo and are never shipped; the game uses its own pixel redraws. Real retailers and chip brands appear only as parody names. No licence has been chosen for the repo yet. Godot Engine is MIT-licensed and its licence text goes into the game's About screen.
