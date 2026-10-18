# GDD technical design (P-09, S1 and S3)

Draft for M0 · 2026-10-17 · Prompt P-09 for system S1 · Inputs: `CLAUDE.md`, `docs/PLAN.md` v0.13, `docs/GDD-systems.md`, `docs/ART-BIBLE.md` (P-05 draft). Section 7 is the contract S4 builds to; section 10 (S3, 2026-10-18) is the contract for text and dialogue. `docs/GDD.md` takes this page at M2.

## 1. Stack and pin

Godot **4.7.2.stable** (official build, commit `ed1daf0bf`), GDScript, Compatibility renderer. The pin is `game/engine_pin` in `project.godot`; `Game` logs an error when another version runs. Never upgrade mid-project. Web uses the single-threaded template (no threads, no extensions, no COOP/COEP headers). Windows is x86_64 with the PCK embedded in one exe. `export_presets.cfg` holds both presets; `tools/build.sh` imports and exports to `build/`.

## 2. Folders

| Path | Holds |
|---|---|
| `scenes/` | Scene files. `main.tscn` is the root. Modes go in `scenes/modes/`, UI in `scenes/ui/`, demo screens that are not part of the game in `scenes/dev/`. |
| `scripts/` | GDScript. `autoload/` has the singletons, `ui/` the UI scripts, `palette.gd` the 16 colours, `loc.gd` the text helpers. |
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

`Game` (S1): `version`, `engine_string()`, locale `sv`, the constants table (`const_int`, `const_float` over `data/constants.csv`), `first_input` and `input_unlocked`, `set_paused` and `pause_changed`. It runs while paused. Audio and the title screen start only after `first_input`, because browsers block audio before a key press or click. `Dialogue` (S3): the dialogue box, choices and the NPC table, section 10. Planned, not yet created: `EncounterManager` (S4), `Save` (S6), `Audio` (S10).

## 6. Scene tree

From S2 on, `main.tscn` becomes the game root: `Main` (Node) holds `ModeHost` (Node, the current mode scene), `Ui` (CanvasLayer 10: HUD; the dialogue box is not here, see section 10) and `Fade` (CanvasLayer 100: ink fade). Modes never reference each other.

## 7. EncounterManager contract (S4)

1. The overworld calls `EncounterManager.start(encounter)` with one data row `{mode, enemy_id, level, area}`.
2. The manager locks input, plays the flash, hides and pauses the overworld (it stays in the tree, so the player returns to the same tile), and instances `res://scenes/modes/<mode>.tscn` into `ModeHost`.
3. A mode root implements `begin(ctx: Dictionary)` and emits `finished(result: Dictionary)`. `ctx` is `{hp, max_hp, likes, points, rank, inventory, equipment, flags}` plus the encounter fields. `result` is `{outcome, hp, likes_delta, points_delta, items_gained, items_lost, tier}` (`GDD-systems.md` section 3).
4. On `finished` the manager frees the mode, applies rewards once, autosaves, fades back and starts the cooldown. Changing an encounter's `mode` string in data swaps the mode with no code change.

## 8. Data formats

- `data/constants.csv`: `name,value,unit,notes`, read by `Game`. Other tables follow `GDD-items.md`.
- Every CSV under `data/` or `assets/` (for example `assets/audio/manifest.csv`) needs a stub `<name>.csv.import` containing `importer="keep"`. Without it Godot imports the table as a translation and writes junk `.translation` files. `tools/build.sh` fails when a stub is missing.
- `locale/strings.csv`: `key,sv,_context,_max_chars`, assembled by P-08 from `locale/sections/*.csv` (a `.gdignore` keeps Godot out of that folder). A leading underscore makes Godot skip a column; without it `context` and `max_chars` become locales. `locale/strings.csv` and the generated `locale/*.translation` files are git-ignored (one assembled file in git would conflict between section PRs); `locale/strings.csv.import` is committed and `locale/strings.sv.translation` is listed under Project Settings, Localization. `tools/build.sh` assembles the text before it imports.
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

## 10. Text and dialogue (S3)

**Text import.** `python3 tools/check_strings.py --assemble` writes `locale/strings.csv`; Godot imports it as `locale/strings.sv.translation` (`compress=0`, so `tr()` of an unknown key returns the key and nothing else; the hashed form could not tell). `\n` in the CSV becomes a real line break. A clone that was never assembled shows raw keys and `Dialogue` logs an error that says what to run.

**`Loc`** (`scripts/loc.gd`, static): `Loc.text(key, vars)` is `tr(key).format(vars)` and warns in debug builds about a `{placeholder}` left unfilled. `Loc.plural(prefix, n, vars)` picks `<prefix>_one` for 1 and `<prefix>_other` for everything else (0 included) and fills `{n}`. `Loc.has(key)` tells whether a key exists. `Loc.series(prefix)` returns the keys of a run: the key itself, or `prefix_1`, `prefix_2`, ... up to the first gap.

**One naming rule, two uses.** P-08 numbers both text boxes that are read in order (`npc_hub_stammisen_intro_1` to `_5`) and bark variants where one is picked (`npc_hub_stammisen_idle_1` to `_3`). The key cannot tell them apart, so the caller does: `Dialogue.start(prefix)` plays every box, `Dialogue.bark(prefix)` plays one random variant and never the one shown last.

**`Dialogue`** (autoload, `scripts/autoload/dialogue.gd`). Every function that shows something can be awaited; call it without `await` to fire and forget.

| Call | Does |
|---|---|
| `say(keys, opts)` | Shows the texts one box after the other. |
| `ask(prompt, options, opts)` | Shows `prompt`; when it is typed the options open at the right of the box. Returns the index, or -1 if refused. `opts.cancel` is the index btn_b picks. |
| `ask_tone(opts)` | The mascot is silent, so talks offer a tone: returns `&"saklig"`, `&"syrlig"` or `&"snall"`. |
| `start(prefix)`, `bark(prefix)` | Boxes of a key prefix, or one variant. |
| `start_for(target_id)` | Plays `data/dialogues.csv` for an id (below). An id with no row is tried as a text key. |
| `on_interacted(target_id, kind)` | For the overworld's `interacted` signal. Only `kind == "npc"` is dialogue. |
| `active`, `started`, `finished`, `blip` | True from the first box until the frame after the last one closed; the HUD hides on it and the Konami buffer ignores input while it is set. `blip` ticks while text types (S10 plays the dialogue blip on it). |
| `flags` | A plain dictionary (`met_stammisen_s1` and so on). S6 assigns the save's `flags` to it at load; both share it by reference. |

`opts` (all optional): `speaker` (key of the name tab), `vars` (placeholder values for every text of the call), `top` (box at the top) or `tile_row` (box flips to the top from `DIALOGUE_FLIP_ROW` down, as Art Bible section 7 asks).

**The box** (`scenes/ui/dialogue_box.tscn`, `scripts/ui/dialogue_box.gd`, instanced by `Dialogue` under its own CanvasLayer 11: above the HUD at 10, below the Fade at 100, so no mode wires anything). 304x48 at (8, 130), 36 columns, 3 lines, pitch 10; name tab above the left edge; choices above the right edge (at the top they sit below). Drawn from `StyleBoxFlat` in palette colours until P-06 delivers `dialogue_box`, `nameplate`, `dialogue_arrow` and `cursor`; then the styles become `StyleBoxTexture` and nothing else changes. Typewriter speed `DIALOGUE_CPS`; btn_a shows the rest of a box, then advances; btn_up and btn_down move the choice cursor (wrapping); btn_b cancels only when `opts.cancel` is set. While a box is open it takes btn_a, btn_b and the directions, and it clears the btn_a it used with `Input.action_release`, so code that polls `Input.is_action_just_pressed(&"btn_a")` cannot start the same dialogue again on the press that closed it.

**Overworld contract** (agreed with S2). `Dialogue` connects by itself to any node in group `overworld` that has the signal `interacted(target_id: String, kind: String)` (checked deferred after the node enters the tree), and sets the bool `locked` on every node in that group to true when a dialogue opens and false when it closes. The box flips to the top from the tile row of the player or the target: the node's `tile` and `facing`, or an int `interact_tile_row` if it has one.

**`data/dialogues.csv`**: `id,when,kind,speaker,text,sets,notes`. `id` is the target id from the overworld. Rows of one id are tried in file order and the first whose `when` holds is played: `when` is a space separated list of flags that must all be set, `!flag` for "not set", empty for always. `kind` is `boxes` (`Dialogue.start(text)`) or `bark` (`Dialogue.bark(text)`); `speaker` is the key of the name tab; `sets` lists flags set after the dialogue finished. Every id must end in a row with an empty `when`. Rows exist for the seven characters you talk to: `stammisen_s1`, `stammisen_d1`, `stammisen_o1`, `grindvakten`, `overklockaren`, `rep_webhallon`, `rep_unet` (the ids of `data/objects.csv`). Quest-dependent lines (`..._after_news`, `..._after_help`, the hints) and the shops (clerks, Grindvakten's gate) belong to S8 and S9, which add rows or call `Dialogue` directly.

**How to verify.**

1. `tools/build.sh web`, or `python3 tools/check_strings.py --assemble` plus `godot --headless --path . --import`.
2. `godot --headless --path . --script res://tools/check_s3.gd` prints `S3 CHECK PASS`: every key in `strings.csv` resolves and round-trips, every character has a glyph, plurals, placeholders and series work, every table row resolves, and a scripted run of key presses covers boxes, typewriter, choices, cancel, a refused second call, box position, the overworld contract (with `interact_tile_row` and with `tile` and `facing`) and the btn_a clear.
3. Open `scenes/dev/dialogue_demo.tscn` and press F6: Z talks to Stammisen (five boxes, then barks), X runs a news comment with the tone choice, Up shows a plural, Down shows Grindvakten with the box at the top.
4. `GODOT=<path> NODE_PATH=$(npm root -g) node tools/smoke_s3_web.cjs` exports that demo for the web and plays it in Chromium (the official web templates refuse a scene on the command line, so it exports a temporary copy with the demo as main scene).
