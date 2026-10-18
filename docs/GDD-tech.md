# GDD technical design (P-09, S1)

Draft for M0 · 2026-10-17 · Prompt P-09 for system S1 · Inputs: `CLAUDE.md`, `docs/PLAN.md` v0.13, `docs/GDD-systems.md`, `docs/ART-BIBLE.md` (P-05 draft). Section 7 is the contract S4 builds to. `docs/GDD.md` takes this page at M2.

## 1. Stack and pin

Godot **4.7.2.stable** (official build, commit `ed1daf0bf`), GDScript, Compatibility renderer. The pin is `game/engine_pin` in `project.godot`; `Game` logs an error when another version runs. Never upgrade mid-project. Web uses the single-threaded template (no threads, no extensions, no COOP/COEP headers). Windows is x86_64 with the PCK embedded in one exe. `export_presets.cfg` holds both presets; `tools/build.sh` imports and exports to `build/`.

## 2. Folders

| Path | Holds |
|---|---|
| `scenes/` | Scene files. `main.tscn` is the root. Modes go in `scenes/modes/`, UI in `scenes/ui/`. |
| `scripts/` | GDScript. `autoload/` has the singletons, `palette.gd` the 16 colours. |
| `assets/` | Art and audio under the Art Bible names, for example `assets/ui/font_main.png`. |
| `data/` | CSV tables. Each needs a keep stub (section 8). |
| `locale/` | `strings.csv` (P-08) and `dev.csv` (skeleton test keys, `dev_` prefix). |
| `tools/` | Build, checks, placeholder generators. Left out of every export. |

## 3. Display and font

Viewport 320×180, stretch mode `viewport`, scale mode `integer`, default window 1280×720, nearest filtering, 2D transforms and vertices snapped to pixels, clear colour ink. Nodes sit on whole pixels and are never rotated or scaled. Letterbox bars are black, not ink (known, polish list).

The font is Godot's image font import of `assets/ui/font_main.png`, laid out as Art Bible section 6 (16×8 cells, glyph order fixed by `character_ranges` in the `.import`, ascent 7, descent 1). `assets/ui/theme_main.tres` is the project theme: size 8, paper text, 1 px ink shadow, line spacing 2 (pitch 10). P-06's real sheet replaces the placeholder at the same path with no other change.

## 4. Input

Physical keys, so layouts do not matter. Controller events are present but a Could.

| Action | Keys | Pad |
|---|---|---|
| `btn_up`, `btn_down`, `btn_left`, `btn_right` | Arrows, WASD | D-pad, left stick |
| `btn_a` | Z, Space | A |
| `btn_b` | X | B |
| `btn_pause` | Esc, Enter, P | Start |

Esc leaves browser fullscreen, which is why Enter and P also pause.

## 5. Autoloads

`Game` (S1): `version`, `engine_string()`, locale `sv`, the constants table (`const_int`, `const_float` over `data/constants.csv`), `first_input` and `input_unlocked`, `set_paused` and `pause_changed`. It runs while paused. Audio and the title screen start only after `first_input`, because browsers block audio before a key press or click. Planned, not yet created: `EncounterManager` (S4), `Save` (S6), `Audio` (S10).

## 6. Scene tree

From S2 on, `main.tscn` becomes the game root: `Main` (Node) holds `ModeHost` (Node, the current mode scene), `Ui` (CanvasLayer 10: HUD, dialogue) and `Fade` (CanvasLayer 100: ink fade). Modes never reference each other.

## 7. EncounterManager contract (S4)

1. The overworld calls `EncounterManager.start(encounter)` with one data row `{mode, enemy_id, level, area}`.
2. The manager locks input, plays the flash, hides and pauses the overworld (it stays in the tree, so the player returns to the same tile), and instances `res://scenes/modes/<mode>.tscn` into `ModeHost`.
3. A mode root implements `begin(ctx: Dictionary)` and emits `finished(result: Dictionary)`. `ctx` is `{hp, max_hp, likes, points, rank, inventory, equipment, flags}` plus the encounter fields. `result` is `{outcome, hp, likes_delta, points_delta, items_gained, items_lost, tier}` (`GDD-systems.md` section 3).
4. On `finished` the manager frees the mode, applies rewards once, autosaves, fades back and starts the cooldown. Changing an encounter's `mode` string in data swaps the mode with no code change.

## 8. Data formats

- `data/constants.csv`: `name,value,unit,notes`, read by `Game`. Other tables follow `GDD-items.md`.
- Every CSV under `data/` or `assets/` (for example `assets/audio/manifest.csv`) needs a stub `<name>.csv.import` containing `importer="keep"`. Without it Godot imports the table as a translation and writes junk `.translation` files. `tools/build.sh` fails when a stub is missing.
- `locale/strings.csv`: `key,sv,_context,_max_chars`, assembled by P-08 from `locale/sections/*.csv` (a `.gdignore` keeps Godot out of that folder). A leading underscore makes Godot skip a column; without it `context` and `max_chars` become locales. Generated `locale/*.translation` files are git-ignored; S3 lists `locale/strings.sv.translation` under Project Settings, Localization.
- Text rules for S3: placeholders such as `{n}` and `{item}` are filled with `tr(key).format({...})`, plurals are `_one` and `_other` key pairs that code picks from the count, and the charset is printable ASCII plus å ä ö Å Ä Ö. P-08 uses no é, so the é and É cells in the font sheet stay unused.
- Room and stage grids: one character per tile, as in `GDD-levels.md` (assumed `data/rooms/*.txt` and `data/stages/*.txt`, owned by S2 and S7).
- Save: `user://save.json`, one slot, `version` first (`GDD-systems.md` section 10).

## 9. S1 test scene and how to verify

`scenes/main.tscn`: `Main` (Control, full rect, `main.gd`) with `Bg` (ColorRect, dusk), `Frame` (ReferenceRect, 1 px steel, `editor_only` off), `Title`, `Info`, `TestString` (autowrap, 288 px), `Glyphs`, `PressedLabel`, `Pressed`, `Pause` and `Swatches` (HBoxContainer of the 16 palette colours). Label text holds `dev_` keys that Godot translates.

1. Install Godot 4.7.2 (not .NET) and its export templates. Open `project.godot`; the first import may log errors, reopen once.
2. Run (F5): the Swedish line and the glyph row show å ä ö Å Ä Ö; Z, X, arrows and Enter update the last-pressed line or pause.
3. Headless: `godot --headless --path . --script res://tools/check_s1.gd` prints `S1 CHECK PASS`.
4. Export: `GODOT=<path> tools/build.sh`, then `python -m http.server 8060 --directory build/web` and open `http://localhost:8060`.
5. Run `build/windows/SweClockers_the_Game.exe` once (SmartScreen may warn: unsigned).
