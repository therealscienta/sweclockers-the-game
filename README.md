# SweClockers the Game

An 8-bit game about the SweClockers forum, built with AI for the [SweClockers × ASUS ProArt P16 contest](https://projekt.sweclockers.com/asus/utmaningen). The contest asks entries to be made with AI and to document what went wrong along the way, so the process is part of this repo: see [`docs/LOG.md`](docs/LOG.md).

You play swec-gubben, a bald veteran member with round glasses and a tie, who has to save the pixel-realm *Sajten* (the forum itself) from trolls, bots and chip fanboys.

- **Explore** the forum as a top-down map. Areas are forum sections, rooms are threads or pages.
- **Argue** in turn-based debates against the trolls, bots and Intal, AMDÖ and Nvidja fanboys you meet while walking.
- **Run** through side-scrolling boss stages against overheating hardware and the final troll.
- **Earn Likes**, read the Product Awards on Marknad listings, and never trust one marked *Undvik*.

One first playthrough is planned at 15 to 20 minutes. All in-game text is Swedish; everything else in the repo is English.

## Status

Early. The design is written and the content pipelines run, but there is **no playable game yet**: the only scene is the S1 skeleton test screen (placeholder font, Swedish test string, input check, pause). Gameplay starts with the overworld (S2).

| Area | State on `main` |
|---|---|
| Engine skeleton | Godot 4.7.2 project, 320×180 integer-scaled viewport, input map, `Game` autoload. Web export smoke-tested, Windows exe run once by hand |
| Design | Concept Pack, systems, levels (19 rooms, 4 boss stages) and items chapters, technical design |
| Art | Art Bible, 145-row asset list, first 12 rows drawn as run 1 of 5 (mascot, Stammisen, five foes, overworld wall, floor and doors). Runs 2 to 5 follow a style review |
| Audio | 9 tracks (11 OGG files) and 21 SFX rendered by a script. Not yet listened to by a person |
| Text | 920 Swedish rows in 16 sections. Proofreading is still to do |

The plan, with milestones M0 to M7 and the submission target of Fri 27 Nov 2026, is [`docs/PLAN.md`](docs/PLAN.md). That file is the source of truth for status; this table is only a snapshot (2026-10-18).

There is no hosted build yet. The first web and Windows builds are scheduled for milestone M3.

## Run it

You need [Godot 4.7.2.stable](https://godotengine.org/) (the standard build, not .NET). The version is pinned in `project.godot` and must not be upgraded mid-project.

**In the editor.** Open `project.godot` and press F5. The first import may log errors about the theme and font; close and reopen the project once.

**Exports.** Install the Godot 4.7.2 export templates, then:

```
GODOT=/path/to/godot tools/build.sh          # web and Windows into build/
GODOT=/path/to/godot tools/build.sh web      # web only
python -m http.server 8060 --directory build/web    # then open http://localhost:8060
```

The Windows exe is unsigned, so SmartScreen may warn on first launch. Controls: arrow keys or WASD to move, Z or Space for A, X for B, Enter, P or Esc to pause.

## Checks

```
godot --headless --path . --script res://tools/check_s1.gd    # prints "S1 CHECK PASS"
python3 tools/check_strings.py                                # in-game text rules
python3 tools/forge.py --check                                # sprites on disk match their source grids
```

`check_strings.py` needs only Python 3, and `forge.py` needs Pillow. `tools/smoke_web.cjs` is a Chromium smoke test for the web export and needs Node and the `playwright` package.

## Repository map

| Path | What is in it |
|---|---|
| `scenes/`, `scripts/` | The Godot project: `main.tscn` and the `Game` autoload |
| `data/` | CSV tables the code reads: constants, items, listings, sellers, pickups, and the master asset list |
| `locale/` | In-game text. One CSV per section in `locale/sections/`, assembled into `locale/strings.csv` by `tools/check_strings.py --assemble`. Rules and glossary in [`locale/README.md`](locale/README.md) |
| `assets/` | Sprites, tiles, music and sound effects. These are generated output. Change the source in `tools/` and re-render |
| `tools/` | Build script, checkers, the sprite generator (`forge.py`, `forge_art/`) and the chiptune synth (`chip.py`). Not shipped in exports |
| `docs/` | Plan, design chapters, Art Bible, culture sheet and the project records below |

## Documents

| File | Read it for |
|---|---|
| [`docs/PLAN.md`](docs/PLAN.md) | Master plan: scope, milestones, risks, module prompts |
| [`docs/CONCEPT.md`](docs/CONCEPT.md) | Pitch, lore, archetypes, encounter matrix, scope |
| [`docs/GDD-systems.md`](docs/GDD-systems.md), [`GDD-levels.md`](docs/GDD-levels.md), [`GDD-items.md`](docs/GDD-items.md) | Rules and numbers, the 19 rooms and 4 boss stages, items and the Marknad market |
| [`docs/GDD-tech.md`](docs/GDD-tech.md) | Technical design: folders, display, input, autoloads, the `EncounterManager` contract, data formats |
| [`docs/ART-BIBLE.md`](docs/ART-BIBLE.md) | The 16-colour palette and the sprite, tileset and UI spec |
| [`docs/CULTURE.md`](docs/CULTURE.md) | The site culture sheet that every joke and name is checked against |
| [`docs/STORE-PAGE-SV.md`](docs/STORE-PAGE-SV.md) | Draft Swedish itch.io page text, including the Windows warning how-to |
| [`docs/LOG.md`](docs/LOG.md) | Dev log: what was tried, what went wrong, the fix and the lesson |
| [`docs/TOKENS.md`](docs/TOKENS.md) | Token ledger, local against cloud |
| [`docs/ASSETS.md`](docs/ASSETS.md) | Every asset with its source, tool or model, and rights |

## Working on it

Open Claude Code in this folder. [`CLAUDE.md`](CLAUDE.md) carries the project brief and conventions, so nothing needs pasting. The short version: typed GDScript, signals for decoupling, data in CSV under `data/` rather than in code, no Swedish literals in code (use `tr("key")`), and nothing that the web export cannot run. Game modes are separate scenes that never reference each other; the `EncounterManager` loads them from data.

## AI use and rights

The game is made with AI, and so is this repo. Tools, models and libraries are listed in [`docs/ASSETS.md`](docs/ASSETS.md), and token use in [`docs/TOKENS.md`](docs/TOKENS.md).

All art and audio are original work made with AI and scripts (mostly the generators in `tools/`). The original SweClockers images (mascot, Likes icon, Product Awards) were used as reference only. They are not in this repo and are never shipped; the game uses its own pixel redraws. Real retailers and chip brands appear only as parody names. No licence has been chosen for the repo yet. Godot Engine is MIT-licensed and its licence text goes into the game's About screen.
