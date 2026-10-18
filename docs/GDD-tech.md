# GDD technical design (P-09, S1 and S2)

Draft for M0 · 2026-10-17 · Prompt P-09 for system S1, extended 2026-10-18 for S2 (section 10) · Inputs: `CLAUDE.md`, `docs/PLAN.md` v0.13, `docs/GDD-systems.md`, `docs/GDD-levels.md`, `docs/ART-BIBLE.md` (P-05 draft). Sections 7 and 10 are the contract S4 builds to. `docs/GDD.md` takes this page at M2.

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

`Game` (S1): `version`, `engine_string()`, locale `sv`, the constants table (`const_int`, `const_float` over `data/constants.csv`), `first_input` and `input_unlocked`, `set_paused` and `pause_changed`. It runs while paused. Audio and the title screen start only after `first_input`, because browsers block audio before a key press or click. Planned, not yet created: `EncounterManager` (S4), `Save` (S6), `Audio` (S10). Autoloads reach scripts only after startup: a `--script` file compiles before they exist, so a check script that touches `Game` loads such classes at run time (`tools/check_s2.gd` does).

## 6. Scene tree

Since S2, `scenes/main.tscn` is the game root: `Main` (Node, `scripts/main.gd`) holds `ModeHost` (Node, the current mode scene), `Ui` (CanvasLayer 10: HUD, dialogue) and `Fade` (CanvasLayer 100, `scripts/fade.gd`: ink fade in quarter steps with `await fade_out()` and `await fade_in()`). `Main` instances the overworld into `ModeHost`, hands it the `Fade`, and holds a stub encounter handler (an ink flash, then back) until S4. The S1 test screen lives on as `scenes/dev/s1_test.tscn` (open it with F6). Modes never reference each other.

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
- Room grids: `data/rooms/<id>.txt`, 11 rows of 20 characters with the legend of `GDD-levels.md` section 1, copied from that chapter (S2). The export presets list `data/rooms/*.txt` in `include_filter`, because Godot exports only imported resources otherwise. Stage grids will be `data/stages/*.txt` (S7).
- Room tables (S2): `rooms.csv` (`id,area,safe,zone_scale,split_x,hazard`), `doors.csv` (`room,col,row,kind,to,to_col,to_row,gate`; kind `pager`, `link` or `boss`), `objects.csv` (`room,col,row,kind,id,sprite`), and the pickups in `pickups.csv`. All need keep stubs. `tools/check_s2.gd` fails when a grid, a table or `GDD-levels.md` section 5 disagree.
- Save: `user://save.json`, one slot, `version` first (`GDD-systems.md` section 10).

## 9. S1 test scene and how to verify (since S2: `scenes/dev/s1_test.tscn`; the web smoke test now covers S2)

`scenes/main.tscn`: `Main` (Control, full rect, `main.gd`) with `Bg` (ColorRect, dusk), `Frame` (ReferenceRect, 1 px steel, `editor_only` off), `Title`, `Info`, `TestString` (autowrap, 288 px), `Glyphs`, `PressedLabel`, `Pressed`, `Pause` and `Swatches` (HBoxContainer of the 16 palette colours). Label text holds `dev_` keys that Godot translates.

1. Install Godot 4.7.2 (not .NET) and its export templates. Open `project.godot`; the first import may log errors, reopen once.
2. Run (F5): the Swedish line and the glyph row show å ä ö Å Ä Ö; Z, X, arrows and Enter update the last-pressed line or pause.
3. Headless: `godot --headless --path . --script res://tools/check_s1.gd` prints `S1 CHECK PASS`.
4. Export: `GODOT=<path> tools/build.sh`, then `python -m http.server 8060 --directory build/web` and open `http://localhost:8060`.
5. Run `build/windows/SweClockers_the_Game.exe` once (SmartScreen may warn: unsigned).

## 10. Overworld (S2)

`scenes/modes/overworld.tscn` (`Overworld`, group `overworld`) is the first mode. Tree: `Overworld` (Node2D) holds `World` (Node2D at (0, 2): a room is 320×176 in the 320×180 view, and the spare 4 px are the ink bars) with `View` (`RoomView`, draws walls and floor), `Props` (doors, objects, pickups), `Player` and `Prompt`, plus a fixed `Camera` (Camera2D at (160, 90), since every room is one screen). `start(room_id, tile, facing)` enters a room; with no tile it uses the room's `P`, so `start()` is a new game in S1.

**Movement.** Tile-stepped: one step is one 16 px tile at `OW_SPEED`, 0.25 s, the unit of the P-03 route model (793 steps, about 3:20) and of the encounter counters. A held key chains steps without a stall, the latest pressed direction wins, a push into a blocker only turns the player, and a started step always finishes. Walls, objects (`N`, `A`, `S`, `K`) and closed gates block. `I`, `~`, `Z`, doors and boss links are walked onto. Sprites sit on whole pixels, and west is the east strip flipped. `locked` stops new steps, interaction and rolls (S3 sets it during dialogue).

**Doors.** Stepping onto a door fades out, enters the partner room on the tile just inside its door, facing in, and fades in. `gate` in `doors.csv` is atoms joined by `+` (`boss:1`, `rank:GATE_RANK_STATIONARA`); `gate_check` (a Callable, default open) answers one atom, S6 supplies it, and `refresh_gates()` redraws the padlocks after a boss falls. A refused gate blocks the step and emits `door_blocked`. A boss link (`B`, kind `boss`) is walked onto and requests a stage; a stage returns the player to that tile.

**Signals.**

| Signal | Carries |
|---|---|
| `room_changed(room_id)` | after every room entry, also from `start` and `restore` |
| `stepped(at)` | every finished step |
| `interacted(target_id, kind)` | A on the faced object; `kind` is npc, news, help, fynd, annons, sell, deal or kaffe, `target_id` is the id in `objects.csv` (`stammisen_s1`, `rep_unet_f3`, `news_s1`, `help_s2`, `kaffe_s1`); the NPC ids match the rows of S3's `dialogues.csv`, and `interact_tile_row` holds the player's tile row for that call |
| `pickup_collected(pickup_id, item_id)` | once per `pickups.csv` row; `snapshot()` keeps the collected ids |
| `hazard_stepped(damage_pct)` | `OW_HAZARD_PCT` for a `~` step; whoever owns HP applies it |
| `door_blocked(gate)` | a push against a refused gate |
| `encounter_requested(encounter)` | `{kind: "wild", zone_id, room, area}` or `{kind: "boss", stage_id, room, area}` |

**Encounters.** `EncounterRoller` holds the section 3 counters of `GDD-systems.md`: no roll for `ENC_ROOM_GRACE_STEPS` after entering a room or `ENC_COOLDOWN_STEPS` after a fight, a forced one after `ENC_PITY_STEPS` zone steps, the roll `ENC_CHANCE_STEP` × the room's `zone_scale` × `chance_mult` (S4 and S6 set the Entusiast and Repel factors). A request locks the overworld. The handler calls `encounter_finished()`, which unlocks and starts the cooldown. Zone ids are room ids, and `D2` and `G2` split into `w` and `e` at `split_x`. The enemy, level and mode come from S4's zone table, so the request holds none of them.

**Art.** `Art` looks a tile up in the room's area tileset by the slot table in `tools/forge_art/README.md` (walls 0 to 15, floors 16 to 19, doors 20 to 27, lock 28, pickup base 29 and 30, Kaffemaskin 31 and 32, news 33 and 34, help 35 and 36, boss link 37 to 40), then in `tile_<id>.png`, then draws a placeholder in the same size. A tileset that is empty at a slot counts as missing, so the boss link stays a placeholder until it is drawn. NPCs use `spr_npc_<id>_idle.png`, pickups float `spr_item_<item_id>_icon.png` over their base, and the A prompt is `spr_ui_interact_prompt_bob.png`. Area props and decor (slots 41 to 63) are not placed: the level grids have no glyph for them.

**Verify.**

1. Install Godot 4.7.2, run `godot --headless --path . --import` twice, then `godot --headless --fixed-fps 60 --path . --script res://tools/check_s2.gd`. It prints `S2 CHECK PASS` after checking the 19 rooms against `GDD-levels.md`, walking with real input actions, doors, gates, pickups, hazards, the roll with its grace, cooldown and pity, and the fade.
2. Run (F5). Arrow keys or WASD walk, Z or Space talks to what you face. The console logs `[S2] room`, `interact`, `pickup` and `encounter` lines.
3. Walk east through the S1 door into S2. The ink fade runs and you stand at the S2 west door.
4. Pace the lane in the lower left of S2. Within 40 zone steps an ink flash and `[S2] encounter` appear and you can walk on.
5. `GODOT=<path> tools/build.sh web`, then `NODE_PATH=$(npm root -g) node tools/smoke_web.cjs`. It plays the same walk in Chromium and prints `SMOKE PASS`. Add `?log_steps` to the URL to read the steps in the console by hand.

ASSUMED (S2):
- Movement is tile-stepped, not free, because the plan's route model and encounter counters count steps.
- The wild roll lives in the overworld (`EncounterRoller`) and S4 consumes `encounter_requested`, since the S2 done-when needs a working trigger.
- `data/rooms/*.txt` is copied from `GDD-levels.md`, which stays the design page; the checker compares counts and flags, not every glyph.
- Gate atoms in `doors.csv` follow `GDD-systems.md` section 9 and `GDD-levels.md` section 2; the thread-end links in D3, G3 and K3 need only the boss.
- Sprites that P-06 has not drawn are placeholders from code, in palette colours, and are never committed as files.
