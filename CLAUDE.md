# SweClockers the Game

CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).

## Conventions

- Open Claude Code in this folder. This file replaces pasting the Core Block into prompts.
- Typed GDScript. Signals for decoupling. Pin the Godot version in `project.godot` and never upgrade mid-project.
- All in-game text is written per section in `locale/sections/*.csv`; `python3 tools/check_strings.py --assemble` writes `locale/strings.csv`, which is generated and git-ignored: a fresh clone must assemble it before Godot imports (`tools/build.sh` does both; on Windows set `PYTHON=python`). Code reads text with `Loc.text(key, vars)` and `Loc.plural(prefix, n)` and shows it with the `Dialogue` autoload. No Swedish literals in code. Keys are English snake_case. The rules are in `locale/README.md`.
- Godot 4.7.2.stable is pinned (`game/engine_pin` in `project.godot`). Folders: `scenes/`, `scripts/` (`autoload/`), `assets/`, `data/`, `locale/`, `tools/`. Autoloads: `Game` (constants, pause, the `first_input` signal) and `Dialogue` (the dialogue box). Input actions: `btn_up`, `btn_down`, `btn_left`, `btn_right`, `btn_a`, `btn_b`, `btn_pause`.
- Every CSV under `data/` or `assets/` needs a stub `<name>.csv.import` containing `importer="keep"`, and `locale/strings.csv` uses the headers `key,sv,_context,_max_chars`, or Godot imports them as translations.
- Scene tree: `scenes/main.tscn` is `Main` with `ModeHost` (the current mode), `Ui` (HUD) and `Fade`. The dialogue box sits on its own CanvasLayer 11 owned by `Dialogue`, so no scene wires it. Godot exports only imported resources, so data that is not imported (such as `data/rooms/*.txt`) must be listed in `include_filter` of both export presets.
- Game modes (overworld, battle, boss stage) are separate scenes loaded by `EncounterManager`. A mode never references another mode directly. The mode of each encounter is data.
- Data (constants, items, listings, stage layouts) lives in CSV or text files under `data/`, not in code.
- Must run in both the web export and the Windows export from one project: no threads, no native extensions, Compatibility renderer, saves through `user://` only. Test each milestone build in a browser and run the Windows build.
- Pixel-perfect: integer scaling, no texture filtering, 16-colour palette.
- The original SweClockers images (mascot, Likes icon, Awards) are reference only. They live outside this repo and are never committed or shipped. Game art is own pixel redraws.

## Project records (keep current)

- `README.md`: the repo front page. Its status table is a dated snapshot, so refresh it at M3, M5 and M7 and keep `docs/PLAN.md` as the source of truth.
- `docs/PLAN.md`: master plan and milestones (snapshot of the plan file in the project thread).
- `docs/CULTURE.md`: site culture sheet.
- `docs/CONCEPT.md`: Concept Pack v1 (lore, archetypes, encounter matrix, scope). Approved at M1.
- `docs/GDD-systems.md`, `docs/GDD-levels.md`, `docs/GDD-items.md`: design chapters from P-02, P-03 and P-04. `docs/GDD.md` is assembled from them at M2.
- `docs/GDD-tech.md`: technical design chapter from P-09 (S1, S2 and S3: the overworld is section 10, the text and dialogue contract section 11). `docs/GDD.md` takes it at M2.
- `tools/check_s1.gd`, `tools/check_s2.gd`, `tools/check_s3.gd`, `tools/check_s3_overworld.gd` (run `godot --headless --fixed-fps 60 --path . --script res://tools/<name>.gd`; each prints a PASS line), `tools/smoke_web.cjs` and `tools/smoke_s3_web.cjs` (play the web export in Chromium).
- `data/constants.csv`, `data/items.csv`, `data/listings.csv`, `data/sellers.csv`, `data/pickups.csv`, `data/rooms.csv`, `data/doors.csv`, `data/objects.csv`, `data/rooms/*.txt`, `data/dialogues.csv`: the tunable numbers and content tables the code reads.
- `tools/forge.py`, `tools/forge_art/`: the sprite forge (P-06). Grids and shape code render to the PNGs under `assets/`; change them and re-run instead of editing the PNGs. `python3 tools/forge.py --check` fails when a PNG differs from a fresh render.
- `assets/audio/`: music (OGG) and SFX (WAV) with `manifest.csv`, rendered by `tools/chip.py`. Change the patterns in the script and re-render; never edit the files.
- `docs/ART-BIBLE.md`: palette, tech spec and sprite, tileset and UI spec from P-05. `data/assets.csv`: the master asset list (one row per asset, 145 rows) that sprite runs take 12 rows at a time.
- `docs/STORE-PAGE-SV.md`: the Swedish itch.io page text, with the Windows warning how-to (P-08, for P-11).
- `docs/LOG.md`: one row per session, including what went wrong. Feeds the contest write-up.
- `docs/TOKENS.md`: token ledger (local vs cloud, mark estimates with a leading ≈).
- `docs/ASSETS.md`: every asset with source, tool or model, and license.
