# GDD technical design (P-09, S1 to S9 and S11 to S14)

Draft for M0 · 2026-10-17 · Prompt P-09 for system S1, extended 2026-10-18 for S2 (section 10), S3 (section 11), S4 (section 7), S6 (section 12), S8 (section 13, the news comment), S7 (section 14, the boss stages), S5 (section 15, the battle), S13 (section 16, build and release), S12 (section 17, the Konami cheat and the debug keys) and S9 (section 18, the bag and the markets) · Inputs: `CLAUDE.md`, `docs/PLAN.md` v0.13, `docs/GDD-systems.md`, `docs/GDD-levels.md`, `docs/ART-BIBLE.md` (P-05 draft). Section 7 (S4) is the contract the battle (S5) and the boss stages (S7) build to, section 10 (S2) the contract for the overworld, section 11 (S3) the contract for text and dialogue and section 12 (S6) the contract for Likes, Points, the save and the HUD. `docs/GDD.md` takes this page at M2.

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

Esc leaves browser fullscreen, which is why Enter and P also pause. The Konami code (section 17) is read from the same actions, and the debug function keys F2 to F9 exist only in a debug build or with `?debug`.

## 5. Autoloads

`Game` (S1): `version`, `engine_string()`, locale `sv`, the constants table (`const_int`, `const_float` over `data/constants.csv`), `first_input` and `input_unlocked`, `set_paused` and `pause_changed`. It runs while paused. Audio and the title screen start only after `first_input`, because browsers block audio before a key press or click. `Dialogue` (S3): the dialogue box, choices and the NPC table, section 11. `Profile` and `Save` (S6): the member profile and the one save slot, section 12. `EncounterManager` (S4): section 7. `Audio` (S10): the music and the sound, section 19. The autoload order in `project.godot` is Game, Dialogue, Profile, Save, EncounterManager, Audio. Autoloads reach scripts only after startup: a `--script` file compiles before they exist, so a check script that touches `Game` loads such classes at run time (`tools/check_s2.gd` does) and reaches the others with `root.get_node("EncounterManager")`.

## 6. Scene tree

Since S2, `scenes/main.tscn` is the game root: `Main` (Node, `scripts/main.gd`) holds `ModeHost` (Node, the current mode scene), `Ui` (CanvasLayer 10: HUD; the dialogue box is not here, see section 11) and `Fade` (CanvasLayer 100, `scripts/fade.gd`: ink fade in quarter steps with `await fade_out()` and `await fade_in()`). `Main` instances the overworld into `ModeHost`, hands it the `Fade` and calls `EncounterManager.attach(overworld, ModeHost, Fade)`. Its other children are `Community` (S8), `Cheat` (S12, and `DebugKeys` beside it when they are on) and, last, the `Session` (S6). From then on `EncounterManager` puts each mode scene into `ModeHost` next to the hidden overworld. The S1 test screen lives on as `scenes/dev/s1_test.tscn` (open it with F6). Modes never reference each other.

## 7. EncounterManager (S4)

`EncounterManager` (autoload, `scripts/autoload/encounter_manager.gd`) runs every encounter. `Main` calls `attach(overworld, mode_host, fade)`, which connects the overworld's `encounter_requested` to `start(encounter)`; the first version of this section had the overworld call `start`, but a mode never references another, so it is the signal. A debug shortcut (S12) can call `start({kind, zone_id | stage_id, ...})` itself: keys such as `mode`, `enemy_id` and `level` in the dictionary win over the table. The roll stays the overworld's (`EncounterRoller`).

1. **Pick.** `data/encounters.csv` (`id,kind,enemy_id,weight,level,mode`) is the zone table. The rows of the request's `zone_id` (a room id, `D2w`, ...) or `stage_id` (`B1` to `B4`) are weighted choices; the row gives the enemy, level and mode. A `wild` request needs `wild` rows and a `boss` request `boss` rows. A request that matches nothing is logged as an error and handed straight back.
2. **Transition.** `ENC_TRANSITION_SEC` (1.2 s) split 25/50/25: the ink fades out, a line shows on the covered screen (CanvasLayer 101, above the Fade), then the mode is added and the ink fades in on it. A wild encounter shows one of `battle_encounter_1` to `_3` with the enemy name (`enemy_<x>_name`, taken from the enemy id: `troll_bait` is `enemy_bait_name`); a stage shows `boss_intro_stage`. The line stays up for half of `ENC_TRANSITION_SEC` at least and as long as `Game.read_sec(line)` when that is longer (about 2.5 s for a wild encounter), and btn_a ends it early after `LINE_GUARD_SEC` (0.4 s, game time), so a press meant for the overworld does not skip it. The overworld is already locked by its request.
3. **Mode.** The overworld is hidden, its process is disabled and its camera is switched off (otherwise the fixed overworld camera would stay current and a stage camera could not take over); it stays in the tree, so the player comes back to the same tile. `res://scenes/modes/<mode>.tscn` is loaded into `ModeHost`. Its root implements `begin(ctx: Dictionary)` and emits `finished(result: Dictionary)`. `ctx` is `{hp, max_hp, likes, points, rank, inventory, equipment, flags}` from `player_state` (a Callable S6 sets; a new save's numbers until then), plus the encounter `{kind, zone_id | stage_id, room, area, mode, enemy_id, level}` and `repeat_mult` (the decay of this win, for the drop chance). `result` is `{outcome, hp, likes_delta, points_delta, items_gained, items_lost, tier}`, every key optional. Outcomes: `win`, `lose`, `flee`, `timeout` (battle), `clear`, `fail` (stage); anything else counts as `fail`. Tiers are `toppklass`, `utmarkt`, `bra`, `missar`.
4. **Rewards.** A `win` over an enemy pays `E_<ENEMY>_LIKES` and `_POINTS` times the tier (`RESULT_MULT_*`, `bra` when the tier is missing), the area (`AREA_MULT_*`) and the repeat decay (`REPEAT_DECAY` to the power of the earlier wins over that enemy in that area; Likes never below `REPEAT_FLOOR_LIKES`, Points 0 below `REPEAT_POINTS_CUTOFF`), rounded half up, plus the mode's `likes_delta` and `points_delta`. Every other outcome pays the deltas as they are: a stage computes its own payout. A `lose` also costs `DEFEAT_LIKES_PCT` of the Likes held, at most `DEFEAT_LIKES_CAP`, and sets `respawn`. Likes never go below 0. The decay counters (`snapshot()` and `restore()`) count only wins.
5. **Return.** The manager waits for an open dialogue to close, fades out, frees the mode, shows the overworld again and emits `resolved(plan, result, rewards)` with the screen still covered. `rewards` is `{outcome, tier, likes, points, hp, items_gained, items_lost, respawn, tier_mult, repeat_mult, area_mult}`. Whoever owns Likes, Points, HP, flags and the save (S6) applies it there, once, autosaves, and on `respawn` moves the player to the last Kaffemaskin; handlers must not await. Then the fade-in, `refresh_gates()` after a stage, and `encounter_finished()` (unlock, cooldown). A mode scene that is missing or lacks `begin` and `finished` is logged and skipped, so the game never locks.

**Perks.** `chance_mult()` is x0.8 from Entusiast (rank index 4 up, read from `player_state`) times `REPEL_MULT` while `repel_steps > 0`; the manager writes it to the overworld's `chance_mult` on every room entry and when a Repel starts or ends. `use_repel()` starts a Repel (`REPEL_STEPS`, one per overworld step). S6 calls `refresh_chance()` after a rank-up.

**Stubs.** `scenes/modes/stub_battle.tscn` and `stub_stage.tscn` (`scripts/modes/stub_mode.gd`) show the enemy or stage for a second, or until btn_a, and return `win` and `clear`. A debug start can force the answer with `stub_outcome` and `stub_tier`. S5 and S7 replace them by changing the `mode` column of `encounters.csv` to `battle` and `stage`.

**How to verify.**

1. `godot --headless --fixed-fps 60 --path . --script res://tools/check_s4.gd` prints `S4 CHECK PASS` (expect the two ERROR lines of the missing-mode test). It checks `encounters.csv` against the rooms and `GDD-levels.md` section 4 (zones, weights, levels, and the 8 x 6 reward table through the reward rules), the tier, repeat and defeat rules, a wild encounter rolled by the overworld on `Main` (transition line, hidden overworld, context, reward, same tile, cooldown), a debug defeat, a boss link, a second request, the same zone with another `mode` in the data, a missing mode scene, and the Entusiast and Repel factors.
2. Run (F5), walk to the S2 zone lane and pace it: an ink flash, the line `... dyker upp i tråden!`, the stub screen, and back on the same tile. The console logs `[S4] start`, `result`, `rewards` and `done`.
3. `tools/smoke_web.cjs` plays the same walk in Chromium and waits for `[S4] done`.

ASSUMED (S4):
- A zone range in `GDD-levels.md` section 4 (S2 `1–2`, M2 `2–3`) takes the low end, since "page 1 uses the low end" and both are single-page areas. Change `level` in the table to move it.
- The mode id is the scene's file name, so a `mode` value needs no registry.
- Stage payouts (first clear, coins, time bonus) belong to the stage mode, which reports them as `likes_delta` and `points_delta`; the manager does not know which clear is the first.
- The drop roll belongs to the battle mode (`DROP_CHANCE` x `repeat_mult`); it reports the item in `items_gained`.
- A defeat in the manager is the Likes cost and `respawn: true`; the wake-up at the Kaffemaskin needs the saved Kaffemaskin room, which is S6's.

## 8. Data formats

- `data/constants.csv`: `name,value,unit,notes`, read by `Game`. Other tables follow `GDD-items.md`.
- Every CSV under `data/` or `assets/` (for example `assets/audio/manifest.csv`) needs a stub `<name>.csv.import` containing `importer="keep"`. Without it Godot imports the table as a translation and writes junk `.translation` files. `tools/build.sh` fails when a stub is missing.
- `locale/strings.csv`: `key,sv,_context,_max_chars`, assembled by P-08 from `locale/sections/*.csv` (a `.gdignore` keeps Godot out of that folder). A leading underscore makes Godot skip a column; without it `context` and `max_chars` become locales. `locale/strings.csv` and the generated `locale/*.translation` files are git-ignored (one assembled file in git would conflict between section PRs); `locale/strings.csv.import` is committed and `locale/strings.sv.translation` is listed under Project Settings, Localization. `tools/build.sh` assembles the text before it imports.
- Text rules for S3: placeholders such as `{n}` and `{item}` are filled with `tr(key).format({...})`, plurals are `_one` and `_other` key pairs that code picks from the count, and the charset is printable ASCII plus å ä ö Å Ä Ö. P-08 uses no é, so the é and É cells in the font sheet stay unused.
- Room grids: `data/rooms/<id>.txt`, 11 rows of 20 characters with the legend of `GDD-levels.md` section 1, copied from that chapter (S2). The export presets list `data/rooms/*.txt` in `include_filter`, because Godot exports only imported resources otherwise. Stage grids will be `data/stages/*.txt` (S7).
- Encounter table (S4): `encounters.csv` (`id,kind,enemy_id,weight,level,mode`), one row per enemy of a zone and one per boss stage, with a keep stub; `tools/check_s4.gd` fails when it and `GDD-levels.md` section 4 disagree.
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
| `interacted(target_id, kind)` | A on the faced object; `kind` is npc, news, help, fynd, annons, sell, deal or kaffe, `target_id` is the id in `objects.csv` (`stammisen_s1`, `news_s1`, `help_s2`, `kaffe_s1`) |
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

## 11. Text and dialogue (S3)

**Text that goes away by itself.** Text the player has to read waits for btn_a: the dialogue box, the battle's message box, the result cards and the epilogue. Text that a timer takes down (the line on the ink before a fight, the stage's tips and checkpoint lines, the lost-life line, the quest toasts, the rank-up banner) stays up for at least its own minimum (`ENC_TRANSITION_SEC`, `ST_TOAST_SEC`, `QUEST_TOAST_SEC`, `BANNER_SEC`) and for as long as `Game.read_sec(text)` when that is longer: `READ_BASE_SEC` (0.6 s) plus `READ_SEC_PER_CHAR` (0.06 s, about 16 characters a second) for each character. A new timed text takes the same helper, and a long one that the player needs to act on waits for btn_a instead.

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
| `active`, `started`, `finished`, `blip` | True from the first box until `DIALOGUE_LOCK_SEC` (0.15 s) after the last one closed: the box hides after one frame, the overworld stays locked for the rest, because input arrives before a frame's `process_frame` and `Input.action_release` does not clear `is_action_just_pressed`, so a polling overworld would otherwise see the closing or a mashed press and start the talk again; the HUD hides on it and the Konami buffer ignores input while it is set. `blip` ticks while text types (S10 plays the dialogue blip on it). |
| `flags` | A plain dictionary (`met_stammisen_s1` and so on). S6 assigns the save's `flags` to it at load; both share it by reference. |

`opts` (all optional): `speaker` (key of the name tab), `vars` (placeholder values for every text of the call), `top` (box at the top) or `tile_row` (box flips to the top from `DIALOGUE_FLIP_ROW` down, as Art Bible section 7 asks).

**The box** (`scenes/ui/dialogue_box.tscn`, `scripts/ui/dialogue_box.gd`, instanced by `Dialogue` under its own CanvasLayer 11: above the HUD at 10, below the Fade at 100, so no mode wires anything). 304x48 at (8, 130), 36 columns, 3 lines, pitch 10; name tab above the left edge; choices above the right edge (at the top they sit below). Drawn from P-06's `spr_ui_dialogue_box_nine` (nine-slice, margin 8), `spr_ui_nameplate_tab` (its last `TAB_OVERLAP` = 3 rows cover the box's top edge; for a box at the top the tab hangs below and `TAB_OVERLAP_BELOW` = 4 hides the box's thicker bottom edge, with a copy flipped once at run time because a `StyleBoxTexture` cannot flip), `spr_ui_dialogue_arrow_blink` (the "more" arrow, two frames) and `spr_ui_cursor_idle` (the choice cursor, two frames, at `CURSOR_X`, `CURSOR_TOP` + row * `CHOICE_PITCH`); the choice panel is `spr_ui_battle_menu_nine`. A choice row is the option text after one space, so the label never runs into the cursor. `cursor_index` reads the row the cursor is on. Typewriter speed `DIALOGUE_CPS`; btn_a shows the rest of a box, then advances; btn_up and btn_down move the choice cursor (wrapping); btn_b cancels only when `opts.cancel` is set. While a box is open it takes btn_a, btn_b and the directions, and it releases the btn_a it used (`Input.action_release`, which stops a held-key poll but does not clear `is_action_just_pressed`). Code that polls `Input.is_action_just_pressed(&"btn_a")` is kept from starting the same dialogue again on the press that closed it, or a mashed one, by `locked` staying set for `DIALOGUE_LOCK_SEC`.

**Overworld contract** (agreed with S2). `Dialogue` connects by itself to any node in group `overworld` that has the signal `interacted(target_id: String, kind: String)` (checked deferred after the node enters the tree), and sets the bool `locked` on every node in that group to true when a dialogue opens and false when it closes. The box flips to the top from the tile row of the player or the target: the node's `tile` and `facing`, or an int `interact_tile_row` if it has one.

**`data/dialogues.csv`**: `id,when,kind,speaker,text,sets,notes`. `id` is the target id from the overworld. Rows of one id are tried in file order and the first whose `when` holds is played: `when` is a space separated list of flags that must all be set, `!flag` for "not set", empty for always. `kind` is `boxes` (`Dialogue.start(text)`) or `bark` (`Dialogue.bark(text)`); `speaker` is the key of the name tab; `sets` lists flags set after the dialogue finished. Every id must end in a row with an empty `when`. Rows exist for the seven characters you talk to: `stammisen_s1`, `stammisen_d1`, `stammisen_o1`, `grindvakten`, `overklockaren`, `rep_webhallon`, `rep_unet` (the ids of `data/objects.csv`). Quest-dependent lines (`..._after_news`, `..._after_help`, the hints) and the shops (clerks, Grindvakten's gate) belong to S8 and S9, which add rows or call `Dialogue` directly. S8 added the first two rows after the intro of `stammisen_s1` (section 13).

**How to verify.**

1. `tools/build.sh web`, or `python3 tools/check_strings.py --assemble` plus `godot --headless --path . --import`.
2. `godot --headless --path . --script res://tools/check_s3.gd` prints `S3 CHECK PASS`: every key in `strings.csv` resolves and round-trips, every character has a glyph, plurals, placeholders and series work, every table row resolves, and a scripted run of key presses covers boxes, typewriter, choices, cancel, a refused second call, box position, the overworld contract .
3. Open `scenes/dev/dialogue_demo.tscn` and press F6: Z talks to Stammisen (five boxes, then barks), X runs a news comment with the tone choice, Up shows a plural, Down shows Grindvakten with the box at the top.
4. `godot --headless --fixed-fps 60 --path . --script res://tools/check_s3_overworld.gd` prints `S3 OVERWORLD CHECK PASS`: the real overworld of S2, driven by key presses, talks to Stammisen and Grindvakten in Swedish, is locked while the box is open, is not restarted by the press that closed it, and walks on afterwards. `tools/check_s2.gd` closes the Stammisen dialogue the same way.
5. `GODOT=<path> NODE_PATH=$(npm root -g) node tools/smoke_s3_web.cjs` exports that demo for the web and plays it in Chromium (the official web templates refuse a scene on the command line, so it exports a temporary copy with the demo as main scene).

## 12. Profile, save, HUD and gates (S6)

**`Profile`** (autoload, `scripts/autoload/profile.gd`) holds what the member has and the rules that go with it (`GDD-systems.md` sections 2, 9 and 10). Every number comes from `data/constants.csv`. Systems call it and listen to its signals; none keeps its own copy of Likes, Points or HP.

| Member | Does |
|---|---|
| `likes`, `points`, `hp`, `playtime_sec`, `flags`, `rest` | The state. `rank` (0 Nybörjare to 5 Legend, from Points), `max_hp`, `atk` and `def` are derived (`HP_BASE`, `HP_PER_RANK`, `ATK_*`, `DEF_*`, plus `gear.hp`, `gear.atk` and `gear.def`, which S9 sets and which are not saved). |
| `add_likes(n)`, `spend_likes(cost)` | Likes never fall below 0; `add_likes` returns what really changed, `spend_likes` is all or nothing. The Likes lost on a defeat are the EncounterManager's rule (`rewards.likes`). |
| `add_points(n)` | Points only rise (a negative call is ignored with a warning). Crossing a `RANK_POINTS_*` threshold heals fully to the new max HP and emits `rank_up(rank, old_rank)` once, even over several ranks. |
| `set_hp`, `heal_full`, `damage(n)`, `hazard(pct)` | HP between 0 and max. `flags.invincible` (the Konami cheat) turns damage into 0. `hazard` is a `~` step: `OW_HAZARD_PCT` of max HP, at least 1, never the last HP. |
| `stage_lives()` | `ST_LIVES`, plus `PERK_LEGEND_LIVES` at Legend. The encounter chance (Entusiast x0.8, Repel x0.3) is the EncounterManager's, section 7. |
| `gate_check(atom)` | Answers one atom of a door's `gate`: `boss:N` (the flag `boss_N`), `rank:GATE_RANK_*` (a constant of `constants.csv` or a plain index) and `flag:NAME`. An unknown atom stays shut and logs an error, so a typo in `doors.csv` shows as a padlock. `clear_boss(n)` sets `boss_n` and emits `boss_cleared`. |
| `set_flag`, `has_flag` | Story flags. `Dialogue.flags` is this same dictionary (assigned once in `_ready` and only cleared and refilled after that, so a load cannot leave Dialogue holding a stale one). |
| `rest`, `set_rest`, `wake_at_rest()` | The tile beside the last Kaffemaskin used (`{room, col, row, facing}`; S1's at a new game). `wake_at_rest()` heals and returns it. |
| Signals | `likes_changed`, `points_changed`, `hp_changed`, `rank_up`, `boss_cleared`, `standing_changed` (rank or a flag changed: gates and the encounter chance need a refresh) and `reset` (a new game or a load). |
| `new_game()`, `to_dict()`, `from_dict(data)` | `START_LIKES`, no Points, full HP. `from_dict` takes a save: a missing or wrongly typed field falls back to the new-game value, Likes and Points are clamped at 0 or more and HP to 1..max, so an edited file cannot break a rule. |

**`Save`** (autoload, `scripts/autoload/save.gd`) owns `user://save.json`, one slot. The file is JSON written with its keys in insertion order, so `version` (`SAVE_VERSION`) comes first. Keys: `version`, `likes`, `points`, `hp`, `playtime_sec`, `flags`, `rest`, `position` (the overworld's `snapshot()`: room, col, row, facing and the collected pickup ids) and one key for each registered section. The write goes to `save.json.tmp` and is renamed over the save. `load_game()` returns false with `error` set to `MISSING`, `CORRUPT` (the file is moved to `save.json.bad`, so the next autosave cannot overwrite it) or `NEWER` (written by a newer build: the file is kept). A version below `SAVE_VERSION` goes through `_migrate`, which is empty until the first bump.

- `register(section, collect, apply)`: any system with state to keep adds a top-level key (`encounters` is the EncounterManager's repeat counters and Repel, registered by `Session`; S7, S8 and S9 add `stage_clears`, `payouts`, `inventory`, `equipment` and `market`, the names of `GDD-systems.md` section 10). `collect` returns a JSON-friendly value; `apply` receives the saved value, or `null` when the file lacks it (a new game, an older save) and must then reset to its default. JSON numbers come back as floats, so convert with `int()`.
- `autosave()` schedules one write at the end of the frame, however many calls it gets. It does nothing unless `Profile.in_game`, so test scenes and checks never write by accident. `write(silent)` writes at once (`silent` skips the `saved` signal and with it the HUD's "Sparat." toast).
- `Session` autosaves after every change of Likes, Points or standing (a rank-up, a boss, a flag set through `Profile.set_flag`) and after every room change. An encounter's result is applied by `Session` and saved the same way; S7 and S9 call `Save.autosave()` once their state changes; flags that `Dialogue` sets directly ride along with the next save.
- A headless run (the `tools/check_*.gd` scripts) uses `user://save_headless.json`, and `Main` always starts a new game there, so a check can never read or overwrite a player's save.

**`Session`** (`scripts/session.gd`, a child of `Main`, group `session`) starts the game and ties the overworld to `Profile`, `Save` and the HUD, so the overworld stays a mode that knows nothing of Likes or the disk. `begin(overworld, hud, fresh)` sets `gate_check`, forwards `hazard_stepped` to `Profile.hazard` and autosaves on `room_changed`. It also ties in the EncounterManager (section 7): it sets `EncounterManager.player_state` (`hp`, `max_hp`, `likes`, `points`, `rank`, `flags` and, as extra keys for the battle, `atk` and `def`), registers the `encounters` section of the save, calls `EncounterManager.refresh_chance()` whenever the standing changes (a rank-up) and applies each `resolved(plan, result, rewards)` once: `Profile.set_hp(rewards.hp)` first, so a rank-up from the new Points still heals fully, then `add_likes(rewards.likes)` (a defeat's cost is already in it) and `add_points(rewards.points)`; a `clear` of a boss plan sets `boss_N` from the stage id (`B2` is boss 2); `rewards.respawn` calls `wake_at_rest()`; then one `Save.autosave()` (an encounter that only costs HP changes no counter). Items are S9's. It then runs `continue_game()` (`Save.load_game()` and `overworld.restore(Save.position)`) unless `fresh`, or when there is no usable save, and falls back to `new_game()`. Until the title screen (S11) has its menu, `Main` continues the autosave unless the page URL has `?new_game` (desktop: `-- --new-game`). `wake_at_rest()` puts the player back beside the last Kaffemaskin with full HP (for a defeat). The Kaffemaskin (`interacted` with kind `kaffe`) heals fully, records the tile as the rest point, saves and says `ui_coffee_use`. `Overworld.restore` falls back to a new game's start when the saved room or tile does not exist.

**HUD** (`scenes/main.tscn` `Ui/Hud`, `scripts/ui/hud.gd`, Art Bible section 7). A 160x16 band: the HP bar (lime above half, gold above a quarter, red below) and `30/30`, then the Likes icon, Likes and `N poäng`. It sits over the top wall row at the left, or over the bottom wall row in a room whose top row has doors in that span (S2). The rim only borders the side that faces the floor. It hides while a dialogue is open; while the EncounterManager runs a mode (`EncounterManager.running`, polled by `Session`) the HUD is off, because a battle or a stage draws its own screen, and the rank-up banner waits for it to return. `flags.invincible` shows `Odödlig` in place of the HP numbers. A rank-up queues a banner (`Ny rang!`, `Du är nu {rank}.`, 2.5 s) that waits for the HUD to be visible. The band is P-06's `spr_ui_hud_panel_cap_l`, 18 `_mid` and `_cap_r` (flipped when it sits at the bottom), the HP bar is the battle's `HpBar` with six cells, the rank-up banner's panel is the dialogue box's nine-slice and the 8x8 Likes icon is `spr_ui_hud_like_icon.png`. Nothing in the HUD is code-drawn any more. Rank itself is shown on the status screen (later) and in the banner. The theme font draws its caps 3 px below the top of a Label, which `TEXT_RISE` compensates; the real font has the same cell layout.

**Hand-offs.**
- S4: done in `Session` (above). A mode only reports `{outcome, hp, likes_delta, points_delta, ...}`; it never touches `Profile`. S5 may read `atk` and `def` from its `ctx`.
- S7: `Profile.stage_lives()`; Likes coins are paid through `add_likes` at stage exit.
- S8: `add_likes`, `add_points`; flags through `Profile.set_flag`.
- S9: `spend_likes`, `Profile.gear` after equipment changes, `EncounterManager.use_repel()` for the Ignoreringslista, `Save.register("inventory", ...)` and the other sections.
- S11: `Session.continue_game()`, `Save.has_save()` and `Save.error` for the "Sparfilen gick inte att läsa" notice; `Save.delete()` and `Session.new_game()` for New game.
- S12: `Profile.set_flag("invincible")` and `cheat_konami`; `Profile.add_likes(KONAMI_LIKES)`.

**Verify.**

1. `godot --headless --fixed-fps 60 --path . --script res://tools/check_s6.gd` prints `S6 CHECK PASS`: the rank table against `GDD-systems.md` section 2, the rules above, every gate atom of `doors.csv`, the file (round trip, a second Godot process that loads what the first wrote, garbage, a newer version, wrongly typed and hand-edited files, a position that does not exist, one write per frame), then the real overworld through `Session` with real input (autosave on events, gates that open on a boss or a rank without a room change, hazards, the Kaffemaskin, the HUD, the rank-up banner, Continue), and real encounters through the EncounterManager and its stub modes (the mode's context, the reward paid once and saved, a rank-up on a win, a defeat that wakes the player at the Kaffemaskin, a boss stage that clears or fails, a flee that only costs HP, the wins and the Repel coming back with Continue and clearing on a new game). The `ERROR` and `WARNING` lines it prints are the cases it provokes on purpose.
2. `GODOT=<path> tools/build.sh web`, then `NODE_PATH=$(npm root -g) node tools/smoke_s6_web.cjs`: Chromium starts a new game, walks into S2, adds Likes and Points through the `?test_hooks` page hooks, wins an encounter (`window.sweclockersTest.fight()`), reloads the page and prints `SMOKE PASS` when the counters and the tile came back from the browser's storage and a second win pays the decayed reward (the repeat counter came back too); `?new_game` then starts over with a full reward.

ASSUMED (S6):
- Likes, Points, HP and the flags live in one `Profile` autoload and the file in `Save`, so a system can ask "how many Likes" without knowing about the disk; the plan's single `Save` autoload became two.
- `boss_1` to `boss_4` are the boss flags; stage ids `B1` to `B4` map to the boss number.
- The save keeps `rest` at the top level, not inside `position` as the section 10 table words it.
- The EncounterManager owns the repeat counters and the Repel (S4's `snapshot()` and `restore()`), so they are saved under the key `encounters` (`{repeat, repel_steps}`), not as the separate `repeat` row of `GDD-systems.md` section 10 or a top-level `repel_steps`. The steps and zone steps since the last fight are not saved: a load starts with the room grace, which costs nothing.
- Winning (`clear`) a boss plan is what sets the boss flag; the stage mode reports no flag of its own.
- The HUD is off for the whole of an encounter, stages included. S7 can show its own lives and coins.
- Hazard steps do not autosave by themselves; HP rides along with the next save.

## 13. Community actions (S8)

**`Community`** (`scripts/community.gd`, a node `Main` adds after `Trade`, named `Community`) is the home of the three things a member does on the forum to earn Likes and Points without a fight: the news comment, the Gilla on the Dagens fynd board and the answer to a forum help post. It is a listener like the EncounterManager and `Session`: `begin(overworld, market)` reads `data/news.csv` and `data/help.csv`, registers the save section `payouts`, and connects to `interacted(target_id, kind)`, and the overworld still knows nothing of Likes. It takes the `Market` because the Dagens fynd board shows the cycle's four posts (`Market.daily_posts()`). It is a node, not an autoload: it keeps two numbers of its own (the `payouts` section, below) and the rest is profile flags, so it goes when `Main` goes and a check can start a game as often as it likes. `Dialogue` is the UI for the news comment and for every line told; the Dagens fynd list and the help answers are a `TradeScreen` list with a card (section 18), because a choice in the dialogue box is one line and the player has to read and compare.

| Member | Does |
|---|---|
| `comment_on(board_id)` | The whole news comment at a board (awaitable). Ignored while a dialogue is open or another board runs. A board that is done opens one box, `community_news_done`. |
| `is_done(board_id)` | The board's flag `<board id>_done` (`news_s1_done`) is set in `Profile.flags`. |
| `worth(board_id, tone)` | What a comment is worth without paying it: `{mult, likes, points, penalty}`. |
| `visit_fynd()` | The whole Dagens fynd board (awaitable): intro, list of the four posts, confirmation, result. |
| `daily_state()` | `open`, `tried` (a Gilla in this cycle) or `capped` (`DAILY_MAX_PAYOUTS` paid in this save). |
| `daily_worth(flag)` | What a Gilla on a `bargain`, `bot` or `legit` post is worth: `{likes, points, penalty}`. |
| `answer_help(thread_id)` | The whole help post (awaitable): the question, the answers as a list, the answer posted, the reply. |
| `help_state(thread_id)` | `open`, `solved` (answered right) or `closed` (both answers wrong). |
| `help_worth(thread_id, tone, second_try)` | What an answer is worth without paying it: `{mult, likes, points}`. |
| `help_tried(thread_id)` | The tones already answered wrong, from the flags. |
| `commented(board_id, tone, likes, points)` | After the last box of a news comment. `likes` is the real change (negative for a penalty, 0 when the player had none), `points` what was added. |
| `liked(post_id, flag, likes, points)` | After the last box of a Gilla. |
| `helped(thread_id, tone, likes, points)` | After the last box of a help post that is over (right, or the second wrong answer). `tone` is the last answer. |

The three flows share one frame: `_enter()` refuses while a flow, a dialogue or an encounter runs and locks the overworld, `_leave()` closes the list and gives the overworld back one frame later (the B press that closes a list is still "just pressed" that frame, and `Trade` would open the bag on it), and `_relock()` locks it again whenever a box inside a flow ends and `Dialogue` unlocks it.

**The comment** (about 10 s for a reader who waits for every box, measured by `tools/check_s8.gd`; `ACTION_SEC_AVG` is 17 s, the limit 30 s):

1. Boxes read from the board, speaker `thread_obj_news` (Nyheter): the headline (`thread_<id>_headline`), then the article (`<text>_body_1`, `_2`). The headline is the hint: Stammisen says to read it first.
2. `Dialogue.ask_tone()`: Saklig, Syrlig or Snäll. It cannot be cancelled; the answer is final.
3. Paid at once, in one frame, so one autosave: the flag, `Profile.add_points`, `Profile.add_likes`. A tab closed during the reaction keeps what was earned.
4. The player's comment (`<text>_reply_<tone>`, speaker Swec-gubben), the community's reaction (`<text>_react_<tone>`), and the payout line: `community_paid_*` (`+16 upp-tummar`, `+60 poäng`) or, for a penalty, `community_news_lost_*` (not shown when the player had no Likes to lose).

**Pay** (`GDD-systems.md` section 6, constants in `data/constants.csv`): Likes are `NEWS_LIKES_BASE` (16) and Points `NEWS_POINTS_BASE` (60), each times the multiplier, rounded.

| Tone | The article's best tone | Another tone |
|---|---|---|
| Saklig | x1 (`NEWS_MULT_BEST_SAKLIG`) | x0.7 (`NEWS_MULT_OTHER_SAKLIG`) |
| Snäll | x1 (`NEWS_MULT_BEST_SNALL`) | x0.5 (`NEWS_MULT_OTHER_SNALL`) |
| Syrlig | x1.4 (`NEWS_MULT_BEST_SYRLIG`) | x0: no pay and `NEWS_FAIL_LIKES` (4) Likes lost, never below 0 |

**`data/news.csv`**: `id,best_tone,headline,text,notes`. `id` is the board's id in `data/objects.csv` (`news_s1`, `news_d1`, `news_g1`, `news_k1`, `news_o1`), `best_tone` is `saklig`, `snall` or `syrlig`, `headline` is a text key and `text` the P-08 prefix of the article (`npc_hub_news_s1` for `_body_1`, `_reply_<tone>`, `_react_<tone>`). The best tones are Snäll (S1, K1), Saklig (D1) and Syrlig (G1, O1), as P-08 wrote them. `NEWS_MAX_PAYOUTS` (5) is the number of boards, and the check fails if the table grows past it.

### Dagens fynd

The board is the object `fynd_f1` (kind `fynd`) in room F1, the first thread of Dagens fynd, reached by the page turn at the east end of S2. It lists what `Market.daily_posts()` returns for the cycle: one bargain, one bot and two legit posts, from the retailers' threads (not Marknad). The player may Gilla one post per Market cycle.

1. `visit_fynd()` calls `market.refresh_if_due()` first, so a board visited after a boss or after the playtime step sees the new cycle. `capped` and `tried` say one box (`npc_fynd_board_done`, `npc_fynd_board_already`) and leave.
2. The intro (`npc_fynd_board_intro`, `npc_fynd_board_pick`, speaker `thread_obj_daily`) is said once per cycle (`_intro_cycle`, not saved: it is only a greeting).
3. A `TradeScreen` list of the four posts and a last row, `Hoppa över`. Each row is the post's title and price, its card is `TradeScreen.listing_card` (the same card as the retailer threads: seller, grade, price, the market's own hint). A post that is no longer `open` (bought in the thread) is not selectable and has `Borta` where the price was. B or the last row leaves without using the cycle's try.
4. A pick asks `community_fynd_confirm` (Ja / Nej, B is Nej). No goes back to the list, Yes closes it and runs `_gilla`.
5. `_gilla` spends the try (`daily_cycle = market.cycle`), pays in one frame (Points, Likes, `Market.hold`), autosaves once, and then tells it. The heading of the list is `thread_obj_daily` (Dagens fynd-lista) and not a longer name: the title is left-aligned and the Likes counter is right-aligned in the same row, so a heading over about 25 characters ran into it.

| Post | Likes | Points | Text |
|---|---|---|---|
| Bargain | `DAILY_LIKES_BASE` (20) x (1 + `DAILY_RANK_BONUS` (0.1) x rank), rounded: 20, 22, 24, 26, 28, 30 at Nybörjare to Legend | `DAILY_POINTS_BASE` (60) | `npc_fynd_board_success`, then `community_paid_*` |
| Bot | -`DAILY_FAIL_LIKES` (6), never below 0 | 0 | `npc_fynd_board_bot` for the full loss; `community_fynd_bot_part_*` when fewer than 6 Likes were left; `community_fynd_bot_none` when none |
| Legit | 0 | 0 | `npc_fynd_board_legit` |

`DAILY_MAX_PAYOUTS` (6) is the number of bargains that may pay in one save. Only a Gilla that paid Likes counts toward it, a legit post or a bot does not, and the cycle's try is spent either way.

**The bargain is held for the player.** `npc_fynd_board_success` promises it, and S9's `Market.buy` already holds the retailer rules, so S8 adds no Likes to posts. `Market.hold(listing_id)` marks one open retailer bargain (`held_id`, saved as `held` in the `market` section; a new Gilla replaces the old). `Market.start_cycle()` takes `held()` before it redraws and `_carry_held` puts that listing back into the new cycle's threads, at its old price, unless the new cycle drew the same template at the same retailer (then the new one stands and nothing is held). It leaves the list by being bought (`Market.buy` moves a bargain to `gone`) or by the next held one. `daily_posts()` is not touched, so a held post from the last cycle is in its thread but not on the board.

### Forum help

Each forum region has one help post, an object of kind `help` in the second room of its section (S2, D2, G2, K2, O2). The five rows of `data/help.csv` are `id,asker_tone,correct_tone,subject,text,notes`. `id` is the thread's id in `data/objects.csv` (`help_s2`, `help_d2`, `help_g2`, `help_k2`, `help_o2`), `subject` the text key of the thread title, `text` the P-08 prefix: `<text>_q` is the question (two boxes), `<text>_a_<tone>` the three answers, `_right`, `_tone_bonus`, `_wrong_1` and `_wrong_2` the asker's replies. `HELP_MAX_REQUESTS` (5) is the number of rows. The pay follows the area of the room the post stands in (`EncounterManager.AREA_MULT_KEYS`: S 1.0, D 1.0, G 1.25, K 1.5, O 1.75; `Community` reads it from `objects.csv` and `rooms.csv` in `begin`).

1. `answer_help()` on a solved or closed post says `community_help_solved` or `community_help_closed` and leaves.
2. The question, in two boxes, speaker `thread_obj_help` (Obesvarad fråga).
3. A list of the answers not yet tried, labelled Saklig, Syrlig or Snäll (the order of `Dialogue.TONES`). Each row's card is the thread subject, the question lines and the answer text, so the player reads the whole answer before posting it. B leaves with nothing spent: the thread stays open.
4. The answer is posted (speaker Swec-gubben), then the asker replies. A right answer sets `<id>_done` and `<id>_solved`, pays in one frame and autosaves, then says `_right`, `_tone_bonus` if the tone is the asker's, and `community_paid_*`. A wrong one sets `<id>_tried_<tone>`, says `_wrong_1` and goes back to the list with the two answers left. A second wrong one sets `<id>_done` and says `_wrong_2`: the asker has moved on, nothing is paid.

Pay is `HELP_LIKES_BASE` (18) and `HELP_POINTS_BASE` (70) times the area multiplier, times `HELP_SECOND_TRY_MULT` (0.5) on the second answer, times `HELP_TONE_MATCH_MULT` (1.2) when the answer's tone is the asker's, each rounded:

| Area | First try | Second try |
|---|---|---|
| S, D (x1.0) | 22 Likes, 84 Points | 11, 42 |
| G (x1.25) | 27, 105 | 14, 53 |
| K (x1.5) | 32, 126 | 16, 63 |
| O (x1.75) | 38, 147 | 19, 74 |

Those are the numbers for an answer in the asker's tone. The rounding is half-up with a hair on top (`_round`), because 70 x 1.05 is 73.49999999999999 in floating point and the plain `roundi` would pay 73 instead of 74. The check pins every cell of the table, and it dies on a round-down mutant.

**Record.** The flags `<id>_done`, `_solved` and `_tried_<tone>` are in `Profile.flags`, which `Save` already writes and `Profile.new_game()` clears. A player who leaves after a wrong answer comes back to the second try, also after a reload. `dialogues.csv` asks the same flags: Stammisen (S1, D1, O1), Grindvakten (G1, only with the gate open, because a shut gate is Trade's question) and Överklockaren (K1) each have a hint row that replaces their idle barks until the post is closed (`!help_<id>_done`) and a thanks row once (`help_<id>_solved !heard_after_help_<id>`), the same pattern as the news comment. The hints are P-08's.

### Save section `payouts`

`Save.register("payouts", _collect, _apply)`: `{"daily": <bargains that paid>, "daily_cycle": <the Market cycle of the last Gilla>}`. `_apply(null)` (a new game) resets both and `_apply` reads defensively (a missing or wrongly typed field is 0, never below 0). The news and help records are flags, so they are not in this section. `Community` is added to `Main` after `Trade`, so `Market` has registered its section when the session loads the game and `daily_cycle` is compared with a restored `market.cycle`.

**Verify.**

1. `python3 tools/check_strings.py --assemble`, `godot --headless --path . --import` twice, then `godot --headless --fixed-fps 60 --path . --script res://tools/check_s8.gd` prints `S8 CHECK PASS`:
   - Data: `news.csv` against the news boards of `objects.csv`, every key of every article, each board's best tone against its P-08 `_context`, the multipliers against the GDD, the typing time of the longest comment, `help.csv` against the five help objects and their areas, every help key, the constants of Dagens fynd and help, and each NPC's hint, thanks and bark cycle.
   - News, through the real overworld in `Main` with real key presses: a slow reader's comment on Startsidan (the 7 boxes in order, the payout, the HUD, the autosave, under 30 s), the four other boards with the other tones (x1.4, x0.7, x0.5 and the penalty), the Likes floor, a board that pays once, a dialogue that is already open, and the flags after a load and after a new game.
   - Dagens fynd: the list and its cards, B, the skip row, No at the confirmation, a slow reader's bargain (about 11 s), one try per cycle, a legit post, the three bot texts, a Veteran's 24 Likes, the cap of six, save and load, a new game, a post that is gone, an open dialogue; and the hold: bought bargains leave it, a held post stays through a new cycle, a new Gilla replaces it.
   - Help: the pay table for every area and try, a slow reader's S2 (about 13 s), a wrong answer then the right one at D2, two wrong answers at G2, B and a second try that survives a save and a load at K2, O2, and the flags.
2. `GODOT=<path> tools/build.sh web`, then `NODE_PATH=$(npm root -g) node tools/smoke_s8_web.cjs`: Chromium walks to the Startsidan board and comments with the keyboard, then to the Dagens fynd room: B leaves, the skip row leaves, the bargain is found from the `[S8] fynd cycle` log line and Gilla'd with a confirmation (+20 Likes, +60 Points in the autosave), a second visit says the try is spent, and a reload keeps it spent. Then the help posts at Startsidan (right: +22 and +84) and Stationära datorer (wrong, then right: +11 and +42), and a reload that finds both solved. It checks the console for errors, takes screenshots of the list, a card and the help card, and prints `SMOKE PASS`.
3. By hand: from Startsidan (S1) turn the page east to S2 (the help post is the board at (12, 8)), then east again through the page turn at (19, 5) to Dagens fynd F1, where the list board is at (1, 3). Press Z at the board or the post.

ASSUMED (S8):
- A board pays once, whatever the tone: the answer is final and the penalty too. A retry would make Syrlig a free probe that costs 4 Likes.
- The tone prompt cannot be cancelled with btn_b. `Dialogue.ask_tone` has no cancel option (three tones, no fourth entry), and a comment is 15 to 30 s.
- Likes and Points are paid right after the tone is chosen, before the comment is shown, and rounded to whole numbers (16 x 1.4 is 22).
- The headline is its own first box. P-08 wrote it as the board headline and the Stammisen hint says to read it.
- Stammisen's tone hint replaces his idle barks until the news is commented, and a player who never met him still gets the intro first. The help hints do the same for their NPC until their post is closed.
- Stammisen spells out the Konami code once (`npc_hub_stammisen_hint_konami`, the flag `heard_konami_hint`, M3 polish) after the news comment and once the S2 help post is closed: the row sits after both hint rows and before the barks, so the hints that point at the quests always come first, and every later talk is a bark.
- The blinking dot of the news board tile (`ov_board_news`) goes on blinking after the comment: swapping the tile is S2's and P-06's, and nothing reads it.
- "One try" on Dagens fynd is one Gilla per Market cycle, not one visit. B and the skip row spend nothing. A Gilla on a legit post or a bot spends the cycle's try like a bargain does.
- `DAILY_MAX_PAYOUTS` counts the Gillas that paid Likes, so a bot or a legit post never moves the player towards the cap.
- "It is held for you at its price" is `Market.hold`: one held bargain at a time, carried into the next cycle's thread, and no Likes on posts (S9's rule). The held post is bought through the ordinary `Market.buy`.
- The wrong answer on a help post is final per tone: the second try offers the two tones left, never the one already tried. B at the list spends nothing and the tried tones persist (flags), so a player cannot reset a try by walking away.
- The x1.2 for the asker's tone is paid on the right answer when its tone is the asker's. In P-08's content the correct answer is always in the asker's tone (the `correct_tone` and `asker_tone` columns of `help.csv` agree on all five rows), so the multiplier is paid on every right answer. The column exists so a later row can differ.
- The help question and the answers are read from a list screen, not from dialogue choices, because the longest answer is three lines and a box choice is one.
- Help is paid by the area the thread is in, which is why the same answer is worth 22 Likes in S2 and 38 in O2.
- The list headings are the short `thread_obj_daily` and `thread_obj_help` (from P-08's `thread_obj_*` section) so they stay left of the Likes counter.

## 14. Boss stages (S7)

**`Stage`** (`scenes/modes/stage.tscn`, `scripts/modes/stage.gd`) is the mode of the four `boss` rows of `data/encounters.csv` (`B1` to `B4`, mode `stage`). The `EncounterManager` adds it next to the overworld, calls `begin(ctx)` and takes `finished(result)` back (section 7). A stage reports `{outcome: clear|fail, hp, likes_delta, points_delta, tier}` and never touches `Profile`; `Session._on_resolved` pays it and sets `boss_N` (section 12). The stage has its own camera, its own HP for the run, lives, a bag of Like coins and a clock.

| Script | Does |
|---|---|
| `stage.gd` (`Stage`) | The flow: phases, camera, lives, HP, checkpoints, the coin bag, the arena, rewards. |
| `stage_data.gd` (`StageData`) | Reads a stage: the text layout `data/stages/b<N>.txt` and its rows in `stages.csv`, `stage_movers.csv` and `stage_tips.csv`. |
| `stage_world.gd`, `stage_body.gd` | The tiles and the moving platforms, and the mascot's physics (custom AABB at 60 Hz, no `CharacterBody2D`, so a bot can run the same code on a copy). |
| `stage_player.gd`, `stage_actor.gd` | The mascot (reads `btn_left`, `btn_right` and `btn_a`/`btn_up`; `input_source` replaces the keyboard for a bot) and the base of every enemy, hazard and boss (`tick`, `hit_rect`, `on_player_touch`, `die`). |
| `stage_enemies.gd` | The five stage enemies: Betestrollet, Pedanten (and its ruler), Gnällspiken, Spambotten, Skalpbotten. One stomp kills each (`SE_ENEMY_HP`). |
| `stage_hazards.gd` | What the bosses throw: floppy disks, floor lanes, capacitors, bait coins, the spam wall. They die with the boss and come back with `reset_cycle()` after a lost life. |
| `stage_boss.gd`, `stage_bosses.gd` | The shared boss rules (hit count, stomp only while `vulnerable()`, flicker after a hit, defeat) and the four bosses with `StageBosses.create(id)`. |
| `stage_view.gd`, `stage_art.gd`, `scripts/ui/stage_hud.gd` | The drawing (P-06's strips and tileset sheets by their asset-list names, and code-drawn shapes in the Art Bible palette for whatever is not in the repo yet, see **Art** below) and the HUD (HP bar, lives, coins, time, boss name and pips, the heat gauge, the bark line, the clear and fail cards). |

**Layouts** (`data/stages/b<N>.txt`): 11 rows, one glyph per tile, the legend in the header of `stage_data.gd` and in `GDD-levels.md` section 1. The arena is always the last 20 columns, from the last `C` to the `X`. The files are not imported, so `data/stages/*.txt` is in the `include_filter` of both export presets. `stages.csv` is `id,file,boss,tileset,music,enemies` (the `enemies` column lists the types of the `b` glyphs left to right: `bait`, `pedant`, `whiner`, `spam`, `scalper`); `stage_movers.csv` is `stage,col,row,dx,dy,sec,dwell,phase` for the `m` glyphs; `stage_tips.csv` is `stage,col,key` for the one-line tips that show on a first clear.

**Phases.** `GO` (`ST_GO_SEC`: the stage is frozen while the start call shows), `PLAY`, `DYING` (`ST_DEATH_SEC`, then the respawn or the fail), `TALK` (the boss's lines and the outro, in the `Dialogue` boxes at the top; the stage waits), `DEFEAT` (the beaten boss blinks out for `BOSS_DEFEAT_SEC`, then has its last line), `ENDING` (the clear or fail card; `btn_a` or `btn_b` after `RESULT_INPUT_DELAY`) and `DONE`.

**Rules** (constants in `data/constants.csv`, `ST_*`, `SE_*` and `BOSS_*`; the numbers are `GDD-systems.md` section 5):

- The stage has the mascot's max HP and starts full; a checkpoint heals fully (`ST_CHECKPOINT_HEAL_PCT`). A hit takes a share of max HP (contact 20%, spike and fire 25%, fire also burns 4% a second for 3 s, steam 15%, a boss 30%, a heat zone 5% a second after 1 s), gives `ST_INVULN_SEC` of invulnerability and a knockback. A pit costs a life, so does HP 0. Lives are `ST_LIVES` (3, plus `PERK_LEGEND_LIVES` at Legend). A respawn is at the last checkpoint with full HP and `ST_SPAWN_INVULN_SEC`.
- **Stomp.** Falling with the feet above the top of the target (`ST_STOMP_MARGIN`, a little more at speed) is a stomp: it kills an enemy, bounces the mascot (`ST_STOMP_BOUNCE`, or a full jump with the button held) and counts as a boss hit only while the boss is `vulnerable()` and not flickering. For `STOMP_POSE_SEC` (0.15 s) after a stomp nothing hurts the mascot, so the bounce does not turn into a second, unfair hit.
- **Coins.** A Like coin goes into the bag. A checkpoint banks what is in it; a lost life empties the unbanked part and the coins are in the world again. Gnällspiken drops `SE_WHINER_COIN_LOSS` unbanked coins (they cannot be picked up again for 1.5 s), Skalpbotten holds `SE_SCALPER_COIN_STEAL` of them: a stomp gives them back, a thief that gets away drops them. The bag is separate from the gold coins of Stortrollet, which only charge the stomp.
- **Boss.** The boss keeps its hits when the mascot loses a life; its pattern starts again (`reset_cycle()`). A boss stage is finished when the boss is down, its last line is read and the mascot reaches the exit.
- **Rewards** (`Stage.rewards()`, first clear only; a replay pays nothing): Likes `ST_COIN_LIKES` per coin plus `ST<N>_CLEAR_LIKES` times the tier multiplier; Points `ST_CLEAR_POINTS` times the multiplier, plus `ST_COIN_POINTS` per coin, plus `ST_TIME_POINTS_PER_SEC` per whole second under `ST<N>_PAR_SEC` (at most `ST_TIME_POINTS_MAX`). The tier is by hits taken in the run: 0 Toppklass, 1 Utmärkt, up to 3 Bra produkt, more Missar målet (`RESULT_MULT_*`: 1.5, 1.25, 1.0, 0.7). A fail with all lives gone pays and costs nothing.
- **HP.** The stage returns the forum HP it was handed (`ctx.hp`) on a clear and on a fail: its own HP is for the run only. `Profile` heals on a rank-up as always, so a clear that crosses a rank ends with full HP.

**The bosses.**

| Boss | Pattern (constants `BOSS_*`) |
|---|---|
| Beigetornet (B1) | Winds up for 2 s, rams at 140 px/s to the wall, is dazed for 3 s (the top fan is the weak point), recovers for 1.5 s and returns. Floppy disks fall and roll, at most 3 on the floor, one every 2 s. 3 stomps. |
| GrillForce Ugn 9000 (B2) | The heat climbs from 0 to 100 in 6 s. From 50 the arena is hot (steam jets fire, the shimmer burns). At 100 it throttles for 4 s: blue, stompable. One stomp resets the heat after 3 s of cool-down. 3 stomps. |
| Glödvolt 850 (B3) | Two of the floor lanes spark for 0.8 s and burn for 1.2 s, 1.5 s apart. Three capacitors ride the moving platforms and pop when stomped, then the core can be stomped. 3 + 1 hits. A lost life keeps the popped capacitors. |
| Stortrollet (B4) | Throws a bait coin every 1.6 s; 40% are red (Undvik, hurt), the rest gold. Catching 3 gold coins charges a stomp. Every 8 s a wall of two stacked spam bots (32 px) sweeps the floor (warned 1 s ahead, 60 px/s, jumpable, a stomp only bounces). 3 charged stomps. |

**Art** (the stage art wiring). Everything the Art Bible lists for stages is loaded by its asset-list name (`StageArt`), and a thing whose file is not in the repo yet is drawn in code at the same size, so a PNG that lands replaces its stand-in with no code change. Sprites are `spr_<type>_<id>_<anim>.png`, one strip of square frames per animation, anchored bottom middle on the feet, drawn facing right and mirrored for west (bosses: facing left, mirrored only when `facing` turns right). Tiles are 16x16 and anchored top left.

| Thing | Loaded from | What it shows |
|---|---|---|
| Mascot | `spr_player_swec_side_<pose>` | idle, run (4 frames, 10 a second), jump, fall, stomp, hurt. His stage body (`ST_BODY_W` x `ST_BODY_H`, 10x14) sits inside his 14x16 silhouette. |
| Enemies | `spr_enemy_<id>_st_<anim>` | `walk` (4 frames, 8 a second); `act`, frame by state: Betestrollet pop-out for the tell and lunge for the lunge (hidden it is a code mound), Pedanten wind-up for the tell and throw for 0.2 s after the ruler leaves, Skalpbotten crouch for the tell and dash for the dash; `hurt`, left behind for `ST_HURT_FRAME_SEC` when a stomp lands (a `StageArt.Ghost`, which is no actor, so a respawn need not know it). Gnällspiken and Spambotten have `walk` and `hurt` only. |
| Bosses | `spr_boss_boss_<id>_<anim>` (the forge's name; `spr_boss_<id>_<anim>` is read too) | 32x32, Stortrollet 48x48. Beigetornet: `idle` (calm, recovering, returning), `telegraph` (the wind-up, which shakes 1 px), `ram`, `dazed` (the fan spins: the weak point). GrillForce: `idle`, `hot` (rising from 50 heat), `throttle`. Glödvolt: `idle`, `lane` (a lane is lit), `vent` (for 1.2 s after a capacitor pops), `core` (the hatch is open). Stortrollet: `idle`, `throw` (3 frames across the 0.3 s of the throw), `taunt` (as the spam wall comes). `hurt` stands in for the first half of the flicker after a hit and for the blink-out of the defeat; the red mark over a boss that acts or can be stomped is drawn on top of either. |
| Ground, plates, spike, checkpoint, exit | `ts_<tileset>.png` (the `tileset` column of `stages.csv`: `st_beige` ...), 256x48, 16 slots to a row; then `tile_st_<id>[_<anim>].png` | Slots 0 to 15 ground by neighbour mask (N 1, E 2, S 4, W 8), 16 to 18 one-way plate (left end, middle, right end; a lone plate is a left end), 19 spike, 20 to 23 checkpoint (idle 2 frames, active 2), 24 and 25 exit (shut, open). A slot P-06 left transparent counts as not drawn. Slots 26 to 40 (area hazards) and 41 to 47 (decor) are not read: the hazards below are separate strips. |
| Things in the world | `tile_st_steam_jet_{off,warn,on}` (the emitter tile, 1, 2 and 4 frames; the 3-tile plume above it is still drawn in code), `tile_st_moving_platform_{l,m,r}`, `tile_st_undvik_coin` (4), `tile_st_floppy` (4; the falling disk shows the first), `tile_st_spam_wall` (4; one 16 px segment per stack level, two high), `tile_st_ruler` (2), `tile_st_capacitor_{idle,popped}` (2, 1: a stomp leaves the popped frame for `ST_HURT_FRAME_SEC`), `tile_st_lane_{idle,spark,burn}` (1, 2, 2: one tile per tile of the lane, standing on the floor line), `spr_fx_fire_flame` (the `F` tile, 4), `spr_fx_heat_shimmer_wave` (the `~` tile, 4), `spr_like_likes_coin_spin` (the Like coin, 4) | Each switches by its state: the emitter and the lane by their phase, the platform pieces by their place in the platform, the coin, flame and shimmer by the clock. |
| HUD | `HpBar` (`spr_ui_hp_bar_*`), `spr_ui_life_{full,empty}`, `spr_ui_boss_pips_{full,empty}`, `spr_ui_heat_meter_{cap,cool,hot,throttle,empty}`, `spr_ui_hud_like_icon` | All 8x8. The lives are a row of `ST_LIVES` icons (text while the strips are missing), the pips follow the boss's name, the heat gauge is a cap and four cells that fill pixel by pixel (cool under half, hot from half, throttle while throttled; 40x8), and the coins are the Likes icon and a number. |

**Hit boxes** are in `data/stage_boxes.csv` (`id,w,h,frame,note`), sized to the silhouettes and not to the frames, standing on the feet and centred: Betestrollet 12x14, Pedanten 12x14, Gnällspiken 14x14 (the rain cloud counts as the target), Spambotten 12x10, Skalpbotten 12x14, Beigetornet 28x30, GrillForce 30x22, Glödvolt 30x28, Stortrollet 36x44. `StageData.box(id)` reads them. The boss boxes used to be 30x42, 44x28, 36x32 and 36x44, which did not fit the 32x32 frames the asset list gives three of them. The rule the check holds a drawn sprite to: the box is not bigger than the union of the silhouettes of the `walk` (enemy) or `idle` (boss) frames and covers at least half of its area. The spam wall is `BOSS_TROLL_WALL_BOTS` (2) segments of 16 px, 32 px high, instead of three bots of 12 px (36 px), so it tiles like the `st_spam_wall` tile.

**Verify.**

1. `python3 tools/check_strings.py --assemble`, `godot --headless --path . --import` twice, then `godot --headless --fixed-fps 60 --path . --script res://tools/check_s7.gd` prints `S7 CHECK PASS` (about 90 s). It has seven parts, each of which can be run alone (`-- data`, `physics`, `rules`, `bosses`, `clears`, `flow`, `art`): the constants against the GDD, the Swedish text, the four layouts against the GDD's coordinates (checkpoints, boss, exit, coins, enemy mix, pits no wider than 3, steps no higher than 3, a weak body that is 10% slower and jumps 7% lower still crosses everything); the physics (jump height, coyote, buffer, movers, one-way floors); the rules above; every boss pattern timed against its constants; a bot (`tools/stage_bot.gd`, a look-ahead player that never touches a spike, fire strip or Undvik coin) that plays each of the four stages from the door to the exit with the weak body and has to take every checkpoint, land every boss hit and be paid exactly as the formula says; and the real flow through `main.tscn` (the door in D3 starts B1, the clear is paid once and saved, a replay pays nothing, two failed B2 runs cost nothing). Each rule was broken once on purpose to prove the check notices (25 mutations of the rules, the constants and the layouts, 25 caught). The `art` part reads the hit boxes against the asset list and the drawn silhouettes, the tileset slot table of the Art Bible against `StageArt`, the animation names of the asset list against the ones the code asks for, and then which strip and frame each state of an enemy, a boss and the HUD shows, with generated strips standing in for the art that is not drawn yet (every strip it touches is pinned as present or missing, so a real file landing in the repo later does not change what it expects; 28 mutations, 28 caught). It is the part that tells P-06 to settle `stage_boxes.csv` when a new sprite is drawn smaller or bigger than its box.
2. `GODOT=<path> tools/build.sh web`, then `NODE_PATH=$(npm root -g) node tools/smoke_s7_web.cjs`: Chromium starts B1 through the page hooks, runs and jumps with the keyboard, then walks into the arena of each of the four stages, clicks through the boss's line and checks the boss is in the arena.
3. By hand: in the browser, `?test_hooks` and `sweclockersTest.stage("B1")` (or `("B3", "arena")`); the real route to B1 is the boss link at the top of page 2 of the thread "Intal eller AMDÖ?" (room D3, tile (16, 0)).

ASSUMED (S7):
- The stage returns the forum HP on both outcomes. `GDD-systems.md` leaves it open and "the door heals fully" is the stage's own HP.
- Only the first clear pays and a replay pays nothing, as the table says; `stage_clears` (best time and tier per stage) is not saved yet, because nothing reads it until S11's menu.
- The sound names the stage emits (`Stage.sfx`) are real files of `assets/audio/sfx`, and the stage music ids in `stages.csv` are tracks of `data/audio_music.csv`: the `AudioDirector` (section 19) plays them (a jump, a stomp, the tune of the stage, the `victory` jingle at the clear card).
- Where P-06 has not drawn a stage sprite or tile yet it is a code-drawn placeholder in the palette, at the size of its frame, so the game is playable and checkable now. The mascot, the five stage enemies and the Like coin are P-06's; the bosses, the stage tiles, the stage fx and the HUD parts are loaded by name and switch to P-06's files when they land (the list of names still missing is in the S7 handover).
- The asset list leaves a few things open that the wiring had to read one way: the exit's two frames are shut and open (not a two-frame idle), the boss strips face left (Stortrollet too), the steam jet's `on` frames are the emitter tile and the plume above it stays code (mist 3 and paper 4 in alternating 4 px segments, standing on the top edge of the emitter tile), the lane tile stands on the floor line, and the stage tileset's slots 26 to 40 are not read. P-06 confirmed each of these readings on 19 Oct, so they are the contract and no longer assumptions.
- The weak body of the reach rule (10% slower, 7% lower jump) is a design margin of the check and not a game mode.
- A beaten boss blinks out and has one last line before the exit opens, so the player can see the fight end. This was found by the check: the first version of the stage never removed the beaten boss.
- Stomping a boss or the spam wall makes the mascot safe for 0.15 s. Without it the bounce through the boss's body counted as touching the boss a tick later (also found by the check).

## 15. Battle (S5)

**The mode.** `scenes/modes/battle.tscn` (root `Battle`, `scripts/modes/battle.gd`) is the `battle` mode of every wild row of `data/encounters.csv` (47 rows; the four boss rows run the `stage` mode, section 14). The EncounterManager adds it to `ModeHost`, calls `begin(ctx)` and waits for `finished(result)`, exactly as for the stub (section 7). The mode never touches `Profile` and never references another mode: Likes and Points are the manager's (`rewards_for` reads the table, the tier and the repeat decay), and the battle reports only its own deltas.

| File | Does |
|---|---|
| `scripts/modes/battle_rules.gd` (`BattleRules`) | The whole rules model of `GDD-systems.md` section 4 with no node in it. Every number is a row of `data/constants.csv`; what is code is each enemy's one pattern. `tools/check_s5.gd` plays it with forced dice and plays thousands of fights on it. |
| `scripts/modes/battle.gd` (`Battle`) | Shows the rules: plates, the two portraits, the message box that types each event, the menu, the item list, the flee hold, the result screen. |
| `scripts/modes/battle_art.gd` (`BattleArt`) | Loads P-06's textures by their Art Bible file names. A part that is not drawn yet falls back to the nearest drawn one or to a code-drawn stand-in of the same size, so the PNG replaces it with no code change. After P-06 run 4 (merged) the plates, the menu frame, the HP bar, the FOCUS pips, the intent marker and the effects are drawn; the stand-ins left are the foes `troll_whiner`, `bot_scalper` and `fan_nvidja` and the backdrops `bg_battle_hardware` and `bg_battle_ovriga` (run 5). |
| `scripts/ui/hp_bar.gd` (`HpBar`) | The HP bar of Art Bible section 7: six 8 px cells in lime above half, gold above a quarter, red below, with P-06's `spr_ui_hp_bar_*` cells or rectangles until they exist. |

**`ctx`** is the S4 context (`hp`, `max_hp`, `likes`, `points`, `rank`, `inventory`, `equipment`, `flags`, `kind`, `zone_id`, `room`, `area`, `mode`, `enemy_id`, `level`, `repeat_mult`) plus `atk` and `def` as `Profile` has them. Two debug keys, read from a debug `EncounterManager.start({...})` (the S12 shortcuts and the checks use them): `seed` fixes the dice, `fast` skips typing, tweens and waits. `Battle.choose(action, item_index)` answers the menu from code. The signal `event_played(event)` fires as each event starts, so the sound effects (S10) can hang on `event.fx` (`player_hit`, `enemy_hit`, `player_miss`, `defend`, `heal`, `enemy_special`, `enemy_out`, `flee_ok` and so on) without the battle knowing about them.

**`result`** is `{outcome, hp, likes_delta, points_delta, items_gained, items_lost, tier}` plus `rounds`, `drop` and `drop_full` for the result screen. `outcome` is `win`, `lose`, `flee` or `timeout`; `tier` is `toppklass`, `utmarkt`, `bra` or `missar` on a win and `""` otherwise. `points_delta` is always 0. `likes_delta` is `-stolen` after a defeat or when Skalpbotten got away, else 0 (the Likes a Gnällspik took come back on a win, a flee and a timeout). `items_lost` is every stack the player used or a Skalpbotten that left took, as `{item_id, grade, qty}`; `items_gained` is the drop as `{item_id, grade, qty: 1}`. The battle closes its own dialogue box and waits for A on the result screen before it emits `finished`, so the manager hands the overworld back at once.

**A round** (`BattleRules`): `begin_round()` works out Pedanten's block and `intent()` returns what the enemy shows (`special` is the red "!" over its head); the scene opens the menu; `play_round(action, item_index)` returns the events in the order they happened. A refused action (blocked, not enough FOCUS, nothing to use) returns one event with `fx` `refused` and costs nothing. Each event is `{key, keys, text, fx, view}` plus `dmg`, `heal`, `crit`, `speaker`: `text` is the finished Swedish line, `fx` names the animation and `view` is the state after that event, so the scene replays a round event by event while the rules are already at its end. The higher SPD acts first (`SPD_PLAYER` 5, a tie goes to the player).

**The screen** (320x180, Art Bible section 7, one layout for the whole mode): enemy plate top left with its name, level, HP bar and one status line (`Spamkopior: 2`, `Klockfrekvens ×3`, `Reflekt`, `Spärrad`); enemy portrait top right; mascot lower left; the mascot's plate (name, HP bar with numbers, six FOCUS pips, Tilt and Lagg) middle right; message box lower left (4 lines of 17 columns, a longer event is paged between words and a speaker's name sits on a tab above it); menu lower right. P-08's labels are up to 14 characters and the Art Bible sketch has 7-character slots in a 2x2 grid, so the menu is a list of five rows with the cursor, which fits every label, and the nine-slice frames stretch to the box (no redraw of `spr_ui_battle_menu_nine.png`). The menu's help line types into the message box as the cursor moves. Flee is a hold: B anywhere in the menu, or A on "Lämna tråden", for `B_FLEE_HOLD_SEC`; a fill bar grows behind the row, then the 60% roll (`B_FLEE_CHANCE`) decides, and a failed one costs the turn. The item list takes the menu's rows (consumables only, the Ignoreringslista is for the overworld) and shows the item's help in the message box. Typing is 60 characters a second, and a page stays up until btn_a closes it (a ↓ blinks in the box's corner; the first press shows the rest of a page that still types, the second moves on), as in the dialogue box: nothing in the battle goes by on a timer. `fast` in the context still shows and closes every page at once. A round is as long as the player reads, so `BATTLE_SEC_AVG` 26 is a pacing figure for a player who reads each line once.

**Tunables.** The constants are `B_*`, `TRICK_*`, `TILT_*`, `LAGG_*`, `TRI_*`, `LVL_*`, `E_<ENEMY>_*` and `DROP_CHANCE`, plus `B_DROPS_ENABLED` (S5 shipped it at 0 so no line promised an item that never arrived; S9 set it to 1 when the bag took `items_gained`). Code-only flavour: `BARK_CHANCE` 0.25 (an enemy bark after its turn) and `LOW_HP_SHARE` 0.25 (its "low HP" line) in `battle_rules.gd`; typing speed and holds in `battle.gd`.

**Verify.**

1. `python3 tools/check_strings.py --assemble`, `godot --headless --path . --import`, then `godot --headless --fixed-fps 60 --path . --script res://tools/check_s5.gd` prints `S5 CHECK PASS`: data (47 wild rows run `battle`, every `E_*` constant and enemy line exists, every constant and string key the battle code names exists), the rules with forced dice (damage formula, speed order, each action, each enemy's trick, tiers, the turn limit, the drop), 12,600 played fights as a sanity band (it prints the win rate and HP lost per area), then the scene through the real EncounterManager on `Main`: a win, a defeat, a flee, a timeout, an item used, the keys (cursor, item list, B back, the flee hold) and the rewards Profile took.
2. `GODOT=<path> tools/build.sh web`, then `NODE_PATH=$(npm root -g) node tools/smoke_s5_web.cjs`: Chromium starts a Spambotten through the `?test_hooks` hook `sweclockersTest.battle(enemy, level, withItems)`, opens the item list with the keyboard, plays to the result screen, then holds X to flee a Betestrollet. It prints `SMOKE PASS` and saves screenshots.
3. By hand: walk into the S2 zone lane in Startsidan until an encounter rolls, or run with `?test_hooks` and call `sweclockersTest.battle("fan_intal", 3, true)` in the console.

ASSUMED (S5):
- Timed statuses (Tilt, Lagg, Reflekt) count the player's actions: one the enemy applies covers the player's next `TILT_ROUNDS` or `LAGG_ROUNDS` actions, the same round's included when the enemy is faster.
- Betestrollet's "!" (every 3rd action): a plain Attack is countered at x1.5 instead of its normal hit, a Defend staggers it (the next Attack deals x1.5), a Special or an Item leaves the bait hanging.
- Pedanten blocks the action the player used last round (not in round 1). A blocked action is refused and costs no turn. An Item counts as an action.
- Gnällspiken's Gnäll (every 3rd action) is Tilt and no damage. Every other action that lands and is not answered with Defend takes 1 Like.
- Spambotten adds a copy a round up to `TRICK_SPAM_COPY_MAX`; its line sums its own hit and every copy's. The third copy gives Lagg. A Special or a Spamfilter wipes the copies; an Attack does not target them.
- Skalpbotten acts first (SPD 8): in `TRICK_SCALPER_STEAL_ROUND` it takes a random consumable (Likes if the bag has none) and leaves at the end of that round as a `timeout`; a win before that returns the loot. The player therefore gets two actions, and at higher levels only a Special in round 1 can win.
- Intal-fanboy gains a Klockfrekvens stack after each action (+15% damage, at most 5); Defend resets them. AMDÖ-fanboy heals 20% of its max HP whenever the player uses an Item. Nvidja-fanboy raises Reflekt on its 3rd action for 2 player actions; a Special in that window comes back at the player at full damage and the enemy takes none.
- The faction triangle is the Chip slot's camp: the player deals x1.25 / x0.8 and the fanboy deals the reverse (x0.8 / x1.25); no chip or no match is neutral. The intro says which.
- Defend heals 10% of max HP (at least 2, never past the maximum) and gives +2 FOCUS in place of the round's +1. A crit shows the Toppklass icon, a miss the Missar målet icon.
- The tier is worked out at the end of a win from the HP share and the round count; a flee, a timeout or Skalpbotten leaving has no tier and no reward.
- The Konami flag (`Profile.FLAG_INVINCIBLE`) makes the player unhittable; everything else plays.
- A defeat while Gnällspiken has Likes keeps them gone on top of the manager's `DEFEAT_LIKES_PCT` cost; the manager caps the sum at the Likes the player has.

## 16. Build and release (S13)

**The presets.** `export_presets.cfg` holds two presets that must stay alike: `Web` (`build/web/index.html`, single-threaded template, no extensions, no COOP/COEP headers needed, so itch.io's iframe can run it) and `Windows Desktop` (`build/windows/SweClockers_the_Game.exe`, x86_64, PCK embedded in the exe, no encryption). Both list the same `include_filter`, because Godot exports only imported resources: `data/*.csv` (each also has a `keep` stub), `data/rooms/*.txt`, `data/stages/*.txt` and `data/build_info.cfg`. A new kind of data file that the game reads at run time and that has no import (a `.txt`, `.json` or `.cfg`) must be added to that filter in both presets; `tools/check_s13.gd` fails when a file under `data/` or `assets/` would not ship.

**Version stamp.** `config/version` in `project.godot` (`0.<milestone>.<n>`, `0.3.0` at M3) is `Game.version`. `tools/build.sh` writes `data/build_info.cfg` (`[build]`, `commit`, `date`, `dirty`; git-ignored) before it imports, so the file is in both exports. `Game.build_id` reads it (`dev` when the file is missing, `+dirty` appended for a build from a changed tree) and `Game.version_string()` gives `v0.3.0 (1603fae)`. `Game._ready` sets the window title to `<name> <stamp>` through `get_window().title` (`DisplayServer.window_set_title` is overwritten by the root window) and prints `[Game] <stamp> Godot <version>`, the line a bug report from the browser console starts with. A menu or title screen shows `Game.version_string()`; it must not read `build_info.cfg` itself.

**The pipeline.** `tools/release.sh` runs `tools/build.sh all`, `tools/check_all.sh` (every `tools/check_*.gd`, `check_strings.py`, `forge.py --check`; a new check needs no registration, the glob finds it), `tools/pack_release.py` and the two smoke tests below. `pack_release.py` refuses a build whose exe was not exported from the commit in `build_info.cfg` (it looks for the stamp inside the exe), a dirty tree, a web export over itch.io's limits (1000 files, 500 MB in all, 200 MB a file, 240-character paths), an `index.html` with absolute paths and a Web preset with threads. It writes reproducible zips (sorted, the commit's time as timestamp), `SHA256.txt` and `BUILD.txt` to `build/release/`. `tools/itch_push.sh` pushes them with butler to the channels `web` and `windows` and is run by the page's owner only.

| File | Does |
|---|---|
| `tools/release.sh` | build, checks, pack, play the zips |
| `tools/check_all.sh` | runs every check, one line each |
| `tools/pack_release.py` | the itch.io limits, the two zips, hashes |
| `tools/smoke_release_web.cjs` | plays the unpacked web zip in a cross-origin 960×540 iframe: stamp, canvas size, a key press, a save across a reload |
| `tools/smoke_windows_wine.sh` | boots the exe under Wine with a virtual screen, records a frame, reads the window title |
| `tools/itch_push.sh` | `butler push` of both zips, after `sha256sum -c` |
| `tools/check_s13.gd` | the stamp (version, build id, a clean, a dirty and a missing `build_info.cfg`) and the presets (same filter, no threads, embedded PCK, every data file ships) |

**What each test proves.** The web zip is the file that goes up, played in Chromium under conditions like itch.io's (another origin, an iframe, no isolation headers); the older `tools/smoke_*_web.cjs` play the same files from `build/web` in more depth. The Windows exe under Wine proves that it starts, reads its embedded PCK, draws with the Compatibility renderer on software GL and writes its save to `%APPDATA%`; it does not prove anything about a real GPU, SmartScreen, fullscreen or antivirus. Wine needs two DLLs switched off in a container (`setupapi`, `winebus.sys`): without them Godot's joypad start crashes, which comes from the missing HID devices and not from the game. The Windows exe is run by hand on a Windows PC at each milestone (`docs/RELEASE.md`).

**How to verify.**

1. `godot --headless --path . --script res://tools/check_s13.gd` prints `S13 CHECK PASS`. It was shown to fail for a stray `data/foo.json`, a version of 0.0.1, thread support turned on and two different filters.
2. `GODOT=<path> tools/release.sh` on a clean commit ends with `release ready: build/release/` after `RELEASE SMOKE PASS` and, where Wine is installed, `WINE SMOKE PASS`.

## 17. Konami cheat and debug shortcuts (S12)

**What it is.** Up, up, down, down, left, right, left, right, B, A (`docs/GDD-systems.md` section 8) works in the overworld, in the menus of a battle and in a boss stage, while a game runs. The first activation per save pays `KONAMI_LIKES` (99) Likes, fills HP, turns invincibility on and sets `cheat_konami`; every later one flips invincibility (and fills HP again) without paying. A box shows a joke line (`ui_konami_first`, `ui_konami_on`, `ui_konami_off`), a short burst flashes on the mascot, and the final A is swallowed.

| File | Does |
|---|---|
| `scripts/konami.gd` (`Konami`) | The rolling buffer with no node in it. `feed(action, now)` forgets everything after `timeout_sec` without a press, keeps the last `length` presses (`KONAMI_BUFFER_LEN`, at least 10) and answers whether they end in the code; a match clears it. Only the four directions, `btn_b` and `btn_a` count. |
| `scripts/cheat.gd` (`Cheat`) | The node that listens (`_input`), decides whether a press may count (`available()`), applies the effects (`activate()`) and shows the line. `Main` adds it before the `Session`, so the Session stays the last child (`check_s6` relies on that). It joins the group `cheat`. |
| `scripts/ui/cheat_flash.gd` (`CheatFlash`) | CanvasLayer 12, above the dialogue box (11) and below the fade (100): plays P-06's `assets/fx/spr_fx_cheat_flash_burst.png` (run 5: a 128x32 strip of 4 frames of 32x32, 12 fps). When the file is missing it draws gold and sky rays in code instead (the fallback, same size and colours); a new strip of the same shape needs no code change. |
| `scripts/debug_keys.gd` (`DebugKeys`) | The function-key shortcuts below. `Main` adds it only when `DebugKeys.enabled()`. |

**When a press counts.** `Cheat.available()` is true only when all hold, and a press while it is false also clears the buffer, so a half-typed code never survives a locked moment: `Profile.in_game`; no activation running; `Dialogue.active` false; no `block()` held; the tree not paused; and either (a) an encounter runs and its mode scene (`EncounterManager.mode_node`) has no `cheat_ready()` or answers true, or (b) the overworld exists, is not `locked` and not `is_fading()`. A held key repeats as echo events, which do not count, and a stick counts only on the event that crosses its dead zone. The title screen and the settings never need a check of their own: both run with `Profile.in_game` false (a contract S11 has to keep), and a settings overlay that opens during a game calls `block`.

**One input event.** The buffer is fed in `Cheat._input`, which runs before any node's `_unhandled_input`. On the final A, `activate()` runs synchronously up to the point where the dialogue box opens, so by the time anything else polls `btn_a` the overworld is locked by `Dialogue.active`, a stage is in `Phase.TALK`, and `set_input_as_handled()` has already kept a battle menu from selecting. Nobody talks to the NPC in front of the player, the stage does not jump and the menu does not pick Argumentera.

**Mode hooks** (all optional; a mode without them, such as a stub, is treated as ready and gets only the generic box):

| Hook | Does | Battle | Stage |
|---|---|---|---|
| `cheat_ready() -> bool` | False while the cheat must wait | Only in `State.MENU` with no outcome (while a round plays, the rules have already decided it) | Only in `Phase.GO` or `Phase.PLAY` (not while it talks, loses a life or ends) |
| `cheat_applied(invincible)` | The cheat has filled `Profile` HP and set the flag; the mode updates its own copy | `rules.invincible`, `rules.hp = max_hp`, plate refreshed | `hp = max_hp` and `ctx["hp"] = max_hp`, so full HP also comes back out of the stage |
| `cheat_say(key, vars)` | Shows the line the mode's way, awaitable | not used (the box over the battle, at the top) | `talk()` (the stage freezes while the box is open) |
| `cheat_spot() -> Vector2` | Screen position for the flash | `PLAYER_POS + (16, 16)` | the mascot's middle |

In the overworld the box follows the usual rule for its row (`tile_row` of the player) and the flash goes on `Overworld.player_center()`. `EncounterManager.mode_node` is the running mode scene, set when it is added to `ModeHost` and cleared before it is freed.

**For other systems.** `Cheat.activated(first, invincible)` fires after the effects and before the line, so S10 can play `assets/audio/sfx/cheat_on.wav` from one connection. A screen that opens inside a game and must not be cheated in (the Marketplace, S9; settings, S11) calls `get_tree().call_group(&"cheat", "block", &"<reason>")` while it is open and `unblock` after it; a screen that sets `Overworld.locked` needs nothing. The ending screen (no step owns it yet) reads `Profile.has_flag("cheat_konami")` for the line `ending_stats_cheat`.

**Debug shortcuts.** They exist in a debug build (`OS.is_debug_build()`), on the web with `?debug` in the URL and on desktop with `-- --debug`; a release build and a plain web build have none, and `tools/smoke_s12_web.cjs` checks that F7 does nothing there. Each prints `[S12] debug <id> ok` or `ignored` and `DebugKeys.run(id, shift)` returns the same answer. F5, F11 and F12 stay free (the engine, fullscreen and the browser use them).

| Key | Id | Does |
|---|---|---|
| F2 | `zones` | Shows or hides the encounter lanes of the room (`Overworld.show_zones`) |
| F3 | `fight` | A wild battle with the next row of this tile's zone in `data/encounters.csv` (enemy, level and mode from the row), so repeated presses walk through every enemy of a zone |
| F4 | `stage` | The next boss stage, B1 to B4; Shift+F4 starts it at the arena (`debug_start: "arena"`) |
| F6 | `rank` | Adds the Points up to the next rank threshold (ignored at Legend) |
| F7 | `likes` | +100 Likes |
| F8 | `god` | Flips invincibility and fills HP, without the Konami payout or its flag |
| F9 | `warp` | The next room of `data/rooms.csv`, one tile inside the first door that leads to it (the room's start tile when none does) |

Fight, stage, rank, god and warp wait for a free overworld (no encounter, no dialogue, not locked, no step or fade) and print `ignored` otherwise; zones and likes work anywhere in a game. Fight and stage lock the overworld before `EncounterManager.start` the way a rolled encounter does, so `encounter_finished()` hands control back.

**Tunables.** `KONAMI_BUFFER_LEN`, `KONAMI_TIMEOUT_SEC` and `KONAMI_LIKES` in `data/constants.csv`. In code: `DebugKeys.DEBUG_LIKES` (100), the key table and the flash's frame timing.

**Verify.**

1. `python3 tools/check_strings.py --assemble`, `godot --headless --path . --import`, then `godot --headless --fixed-fps 60 --path . --script res://tools/check_s12.gd` prints `S12 CHECK PASS`. Six parts, each marked at its end so a crash cannot still print PASS: data (constants, the three line keys, the code), the buffer on its own (the code, a wrong order, the timeout, longer input before the code, echo, the stick), the overworld through the real `Main` with real input events (the payout once, HP, flags, the final A talking to nobody, the HUD tag, the autosave, a second and a third code flipping invincibility, and every blocked case: dialogue, `block`, locked, paused, no game, fading, a 1.2 s gap, a code cut by a lock), a battle menu, a boss stage (`hurt_player` false while invincible, true after the flip, full HP handed back) and the debug keys (including a warp through every room). The check was also run against 40 deliberate rule breaks (a missing clear, an echo counted, the dialogue ignored, the pause ignored, a wrong HP, a swallowed A that is not swallowed and so on); all 40 fail it.
2. `GODOT=<path> tools/build.sh web`, then `NODE_PATH=$(npm root -g) node tools/smoke_s12_web.cjs`: Chromium types the code with the keyboard in the overworld (119 Likes, HP 30, invincible), in a real battle menu (invincibility off, Argumentera not chosen) and in stage B1 (on again, the mascot stands still while the line shows). It prints `SMOKE PASS` and saves four screenshots.
3. By hand: start a new game, type the code with the arrow keys, X and Z; walk into a fight and type it in the menu; start a boss stage and type it after the GO line. On the web, add `?debug` to try F2 to F9.

ASSUMED (S12):
- A battle accepts the code only in its menus, and a stage only while it runs (GO or PLAY), because the round or the death animation is already decided by then. The GDD only says "works in all three modes".
- The first activation per save is the one that turns `cheat_konami` on, not the first time the flag is off: it pays once and every later code only flips invincibility. A new game clears the flags, so it pays again.
- Full HP in a stage also sets the `hp` the stage hands back, so the cheat refills the forum HP, not only the run's.
- The joke line and the flash show on every activation. The flash plays P-06's strip; the code-drawn rays are only the fallback for a missing file.
- Stammisen's Konami hint line `npc_hub_stammisen_hint_konami` has its `data/dialogues.csv` row since M3 polish (section 13 says when). The cheat does not need it.
- The function keys F2 to F9 (F5 left out) are this module's choice; the PLAN names no keys. F6 and F8 are also run shortcuts of the Godot editor; the game gets them when its own window has focus, and this was not tried with the game embedded in the editor.

## 18. Marknad, the bag and the trade flows (S9)

**What it is.** The bag (12 stacks of 9, the key items outside them, three gear slots), Marknad's member annonser, the five retailers' deal threads in Fyndtrådar, selling, the Garantibevis and the Returkvitto, Grindvakten's Crysis gate and the pickups of the map. Three nodes and one screen, all added by `Main` before `Session` so their save sections exist when `Session` loads the game. `Profile` stays the owner of Likes, Points, HP and flags, `Save` of the disk; the bag only tells `Profile` the gear bonus (`Profile.set_gear`, which holds HP to the new maximum).

| File | Does |
|---|---|
| `scripts/items.gd` (`Items`) | Static lookups on `data/items.csv`: type, award grade, `effect` parsed (`slot:chip;atk:4`), the grade tables (`GRADE_POWER_*`, `GRADE_PRICE_*`), the fair value at a grade, the effect lines of an item card. |
| `scripts/inventory.gd` (`Inventory`) | The bag. Stacks `{item_id, grade, qty}` (plus `nocable` on Inkomplett gear), key items on a list outside the stacks (`covers` on a Returkvitto), gear slots `{item_id, grade, nocable?}`. `add/remove/take_unit/can_add/equip/unequip/use/apply_result/best_grade/has_cable/gear_bonus/battle_stacks/equipment_ids`. The grade is the item's true grade, so a scam's Undvik is Undvik in the stack, in the bonus and in the price. Every change emits `changed`, which updates the gear bonus and autosaves. Save sections `inventory` and `equipment`; a hand-edited file is read defensively (unknown items, bad grades, empty or oversize stacks and a thirteenth stack are dropped). |
| `scripts/market.gd` (`Market`) | The cycle, the listings and the rules of buying, haggling, selling and returning. Holds state, shows nothing. Save section `market` (cycle, the cycle's listings, the Daily find ids, the sellers' stars and sales, the bot accounts). |
| `scripts/trade.gd` (`Trade`) | Every flow, as a listener on the overworld like `Community`: the four annonstavlor, the sell spot, the five deal posts, Grindvakten, pickups, the bag screen (B), the first-visit rules popup and the new-annonser notice. Questions and answers are `Dialogue` boxes; the lists are `TradeScreen`. |
| `scripts/ui/trade_screen.gd` (`TradeScreen`) | A list with a cursor above a card. Rows are `{label, right, card, selectable, dim}`; it reports a pick (`wait_pick()`) and knows nothing of money or items. Input counts only once every key has been let go and while no dialogue is open. While a question is open over a row that has a card (`Dialogue.asking`, which `Dialogue.ask` sets from the box's first line to its answer) the list hides and the card moves up to the top of the screen, so the box never covers the card's price; it goes back when the question is answered. It joins the group `modal_screen` while open; `Session` hides the HUD for as long as that group has a member. |

**The overworld hooks** (S2's `Overworld` stays free of Likes and items): `pickup_check` (a `Callable` that says whether a pickup fits the bag), the signal `pickup_blocked` (the player stepped on one that does not: the pickup stays), `place_object` (a `Callable` that answers where an object stands; Grindvakten steps aside to `(10, 4)` once `crysis_open` is set, with `(10, 6)`, `(12, 4)` and `(12, 6)` as fallbacks) and `refresh_objects()`. `RoomData` objects now carry `home`, the tile of `data/objects.csv`, and `room.objects` is keyed by the tile an object stands on.

**The listings.** `data/listings.csv` templates become listing dictionaries `{id, template, item_id, venue, seller, shown, true_award, flag, ask, board, state, haggle, flash, staple}`. `shown` is the grade the card names; `true_award` is what arrives (`undvik` for a scam, `none` for a bot). The price is `price_of()`: the ask, 5% less from a five-star veteran, less the haggled share, rounded once. A cycle (one counter for Marknad and the five threads) starts at the first visit, after each boss and after `MARKET_REFRESH_SEC` of `Profile.playtime_sec`, checked when the player enters a Marknad or Fyndtrådar room and when a board or a post is opened. It draws 8 annonser (9 from Veteran) with at most two of an item and spreads them over the four boards. Cycle 1 holds one cheap Undvik scam (an ask of at most `MARKET_FIRST_SCAM_MAX_ASK`), every cycle holds a legit consumable, and from boss 1 until the gate is open or a Toppklass card is held the Crysis pair (M01 legit, its Undvik decoy) hangs side by side on one board. Each retailer thread lists its staples (a legit post at exactly its fair value, always in stock) and `DEAL_POSTS_PER_THREAD` more; Webhallon marks one legit post as the flash deal at `FLASH_DEAL_MULT`; the Daily find is four of the cycle's retailer posts (1 bargain, 1 bot, 2 legit) stored as `daily_ids`.

**Buying** (`Market.buy`, called by `Trade` after it has asked the player): the result is `{ok, reason}` (`gone`, `poor`, `full`) or `{ok, outcome, price, item_id, grade, refund, stars, receipt, nocable, covered}`. `outcome` is `delivered`, `scam` (an Undvik arrives and the seller's stars do not move) or `bot` (nothing arrives, and the account's other annonser vanish). A delivered Marknad purchase gives the seller a sale and a star (to 5). A held Garantibevis is offered on a Marknad purchase; used, it pays back `WARRANTY_REFUND` of the price on a scam or a bot and is used up either way. Inkomplett gear arrives `nocable` and runs at `CABLE_PENALTY` until a Strömkabel is held; the cashier offers one after the purchase. A NetOffNet purchase brings a Returkvitto (`BAG_RECEIPT_MAX` 1: a new one replaces the old) that takes the purchase back once per cycle for `RETURN_RATE`. **Haggling** is Marknad only, from Medlem, one try: the ask less 5, 10 or 15% with `HAGGLE_P_*` plus the tone (`HAGGLE_TONE_SNALL`, `HAGGLE_TONE_SYRLIG`); a refusal withdraws the annons; bargains and every retailer post are fixed. **Selling** pays `SELL_RATE` of the fair value at the true grade (`PERK_HEDERSMEDLEM_SELL_BONUS` more from Hedersmedlem), one unit at a time; key items are never offered. The data keep a buy-and-sell loop from paying: the cheapest legit or bargain price is `MIN_BUY_RATIO` of the fair value, above the best sell rate (`tools/check_s9.gd` checks it for every template).

**Grindvakten.** `data/dialogues.csv` plays his table row first (the greeting, then one of `trade_grind_wait_*`, or an idle line once the gate is open); `Trade` then asks "Kan den köra Crysis?" and takes the best true grade of the `key_monsterkort` held: Toppklass sets the flag `crysis_open` and he steps aside, Undvik is named as the decoy, anything else is "not Toppklass". The card is not used up.

**The bag screen** (B on the overworld): the three gear slots, then the stacks, then the key items. A on a worn slot takes the piece off, A on gear puts it on (the old piece goes back to the bag, or nothing happens when it has nowhere to go), A on a heal or a Repel uses it (`roundi(heal × grade power)`; Repel calls `EncounterManager.use_repel()`), A on anything else only shows the card. The battle reads the bag through `Session._player_state()` (`inventory`, `equipment`) and gives back what it used, lost and won (`items_lost`, `items_gained`) in `_on_resolved`; `B_DROPS_ENABLED` is 1 from S9.

**Contracts for the other systems.**

- **S8** (Dagens fynd, the daily find on the `fynd` boards): `Market.daily_posts()` returns the cycle's four posts (flag `bargain`, `bot` or `legit`), `Market.cycle_started(cycle)` says when they change. The payout and the Gilla action are S8's; the posts hold no Likes of their own.
- **S10** (audio): `Trade.bought(listing_id, result)`, `Trade.sold(result)`, `Trade.gate_opened`, `Market.cycle_started`, `Inventory.changed`; the typing blip is `Dialogue.blip` as before.
- **S12** (Konami, section 17): every screen of this section runs with `Overworld.locked` set, which already makes the cheat unavailable and clears its buffer, so none of them calls `Cheat.block`. The bag's own B is the other way round: B on the overworld opens the bag, and it is also the ninth input of the code, so `Trade` asks the buffer first (`Konami.awaiting_final()`, true when the counted inputs end with the code up to its B) and leaves that press alone; the A after it then fires the code. The bag and every Marknad flow also need a running game (`Profile.in_game`), like the cheat.
- **Text:** the P-08 keys of Marknad, Fyndtrådar, Grindvakten and the items are used as written; the new keys are in `locale/sections/trade.csv` (prefix `trade_`).

**Constants added:** `HAGGLE_MIN_RANK`, `BARGAIN_PERK_MIN_RANK`, `SELL_BONUS_MIN_RANK`, `MARKET_BOARDS`, `MARKET_BARGAINS_BASE`, `MARKET_WEIGHT_LEGIT`, `MARKET_WEIGHT_SCAM`, `MARKET_WEIGHT_BOT`, `BAG_RECEIPT_MAX`, `MARKET_FIRST_SCAM_MAX_ASK`; `B_DROPS_ENABLED` is now 1. `INV_SLOTS`, `STACK_MAX`, the `GRADE_*`, `HAGGLE_*`, `REP_*` and the rest were already in `data/constants.csv`.

**Verify.**

1. `python3 tools/check_strings.py --assemble`, `godot --headless --path . --import`, then `godot --headless --fixed-fps 60 --path . --script res://tools/check_s9.gd` prints `S9 CHECK PASS`: the data (every item and template has its text, the price bands, the pickups, the map), the bag (stacks, gear and the cable, use, hand-edited saves), the cycle over 60 seeds (8 annonser, two per item, a cheap scam in cycle 1, the Crysis pair, the Daily find, staples, the flash deal), buying a legit, a scam and a bot annons, the Garantibevis, haggling (acceptance rates over 2,000 tries each), selling, the Returkvitto, the save, and then the real overworld with real key presses: a pickup, a pickup that stays in a full bag, the rules popup, an annonstavla with buy and haggle, the sell spot, the five deal posts, Grindvakten's four answers and the walk through the gap, the bag screen, a battle's items and a save and load.
2. `GODOT=<path> tools/build.sh web`, then `NODE_PATH=$(npm root -g) node tools/smoke_s9_web.cjs`: Chromium plays the same flows with the keyboard (the `?test_hooks` hooks `teleport`, `give`, `clearBoss`, `clearBag`, `bagState`, `marketState` only place the player and hand over items), reloads the page and finds the bag, the worn chip, the market and the open gate again. It prints `SMOKE PASS` and saves screenshots.
3. By hand: from Startsidan take the Marknad link in Sidan 2, read the rules, buy from an annonstavla, sell at the spot in M1; Fyndtrådar is the page turn east of Sidan 2. After boss 1, buy the Monsterkort that is not suspiciously cheap and show it to Grindvakten in Grafikkort.

ASSUMED (S9):
- Marknad is its own area of member annonser; the retailers' deal posts are in Fyndtrådar and nowhere else (Dennis).
- The Garantibevis is asked for on every Marknad purchase while one is held, and is used up when the player says yes, whether or not the purchase turns out bad.
- A haggle that succeeds keeps the annons at the new price (the player can still walk away); a refused one withdraws it, as `HAGGLE_MAX_TRIES` says.
- A return takes the item from the bag or the worn gear and the receipt with it; it is refused when the item is gone.
- Every gear piece bought from Inkomplett is cableless, bargains included.
- The Webhallon flash deal is drawn among all its legit posts, staples included, so a staple can cost less than its fair value for one cycle.
- A new cycle's notice (`npc_marknad_refresh`) is said only in Marknad and only from cycle 2; the retailers' clerks greet again instead.
- Selling is offered per stack, one unit at a time, at the true grade; key items are shown dimmed and answer "you cannot sell that".
- A pickup that does not fit the bag stays on its tile and says so every time the player steps on it.
- A swap of gear in a full bag works when the new piece's stack empties and frees its place for the old piece; otherwise nothing changes.
- The Toppklass card is shown, not handed over, so the player keeps it.

## 19. Audio manager (S10)

**What it is.** The music that follows the player from the title to the boss and the sound of everything that happens, built on the files P-07 rendered (`assets/audio/music/*.ogg`, `assets/audio/sfx/*.wav`, `assets/audio/manifest.csv`). Two halves: the autoload `Audio` is the service (it plays what it is asked and knows nothing of the game) and the node `AudioDirector` is the policy (it listens to the game and decides what to ask for). A new tune or a new sound is a file and a row of data; a changed mapping is one cell.

| File | Does |
|---|---|
| `scripts/autoload/audio.gd` (`Audio`) | Three music players that crossfade, a pool of `AUDIO_SFX_POOL` (8) SFX players, the two sliders and their file, the web unlock. API: `play_music(id, fade)`, `stop_music(fade)`, `current_music()`, `music_position()`, `music_voices_playing()`, `sfx(id, pitch) -> bool`, `pitch_for(speaker)`, `sfx_playing(id)`, `get_volume(bus)`, `set_volume(bus, 0..1)`; signals `music_changed(id)`, `volume_changed(bus, value)`, `sfx_played(id, pitch)`. Runs while paused. |
| `scripts/audio_director.gd` (`AudioDirector`) | The node `Main` adds before `Menus` and `Session`. Listens to the overworld, `EncounterManager`, `Profile`, `Dialogue`, `Trade`, `Cheat` and the HUD, and to the optional signals of a mode scene. `play_route(kind, key, pitch)`, `event(key, pitch)`, `area_track(area)`, `encounter_track(plan)`, `refresh()` (the area's music, when a game runs and no encounter does). |
| `data/audio_music.csv` | `id,loop,sync,gain_db,fade,note`: the 11 tracks. `loop` 0 is a jingle (only `victory`); `sync` names a group (the three hardware tunes); `gain_db` is the track's own level (Marknad and Övriga ämnen +2 dB: P-07 rendered them 2.4 and 3.3 dB under the rest); `fade` is the track's own fade in seconds when the caller does not ask for one (the title: 0.1, so its BIOS beep is not faded away). |
| `data/audio_sfx.csv` | `id,gain_db,cooldown_ms,voices,cuts,note`: the 21 sounds. `cooldown_ms` is the shortest time between two starts of one sound (real time), `voices` how many of it may sound at once, `cuts` the sounds it stops (the rank-up fanfare cuts the Like and the Points tick it sits on). |
| `data/audio_routes.csv` | `kind,key,target,note`: what plays when. See below. |
| `default_bus_layout.tres` | The buses `Music` (1) and `SFX` (2), both into Master at 0 dB. S10 owns both names. |
| `data/constants.csv` | `AUDIO_MUSIC_FADE_SEC` 0.8, `AUDIO_ENCOUNTER_FADE_SEC` 0.4, `AUDIO_SYNC_FADE_SEC` 0.25, `AUDIO_JINGLE_DUCK_SEC` 0.3, `AUDIO_PAUSE_DUCK_DB` -9, `AUDIO_MUSIC_GAIN_DB` 0, `AUDIO_SFX_GAIN_DB` -3, `AUDIO_SFX_POOL` 8, `AUDIO_BLIP_PITCH_MIN` 0.8, `AUDIO_BLIP_PITCH_MAX` 1.3, `AUDIO_CHEAT_OFF_PITCH` 0.75. |

**Music.** `play_music(id)` fades the old track out as the new one fades in. Both fades are sine, one in and one out, so the sum keeps its power and there is no dip in the middle. A track already playing and looping is left alone, so the hub's tune goes on from S1 to S2 and from the hub to a Fyndtråd. The fade is the caller's, else the track's `fade`, else `AUDIO_MUSIC_FADE_SEC` (a jingle: `AUDIO_JINGLE_DUCK_SEC`). The three hardware tunes share a `sync` group and one length, so a move between two of their rooms starts the new tune at the old one's position, over `AUDIO_SYNC_FADE_SEC` (the instruments swap, the tune does not restart). A track with `loop` 0 plays once; the music ducks under it and nothing replaces it until the director asks again. **Loops are set in code**: the OGG import leaves `loop` off, so `Audio` sets `stream.loop` from the table on every start (all tracks but `victory`). On the web build `get_playback_position()` keeps counting past the end of a loop, so `music_position()` folds it back with `fposmod`.

**Sounds.** `sfx(id, pitch)` takes a free player of the pool; a sound already at its `voices` takes over its own oldest player; a pool that is full gives up its oldest player. A sound inside its cooldown is dropped (`sfx` answers false). Every file plays once (`fan_whirr.wav` carries a loop in the file; `Audio` turns it off). The dialogue blip's pitch is fixed per speaker: `pitch_for(name)` is one of eight steps between `AUDIO_BLIP_PITCH_MIN` and `_MAX` taken from the name's hash, and the narrator (no name) is 1.0.

**Volume.** `Audio` owns both sliders (0 to 1) and both buses. The bus is `AUDIO_*_GAIN_DB` + `linear_to_db(slider)`, muted below 0.001, and the Music bus also carries the pause duck (`AUDIO_PAUSE_DUCK_DB` while the tree is paused, set on `Game.pause_changed` and checked every frame in case something unpauses the tree directly). The volumes are kept in `user://audio.cfg` (`[audio] music=, sfx=`), written 0.6 s after the last change; a headless run reads and writes `user://audio_headless.cfg`. S11's `Settings` hands its steps over as `Audio.set_volume(bus, step / steps)` (section 20); 100% is the designed level, so the sliders start at the top step.

**The web lock.** A browser plays no sound before a key press (`Game.first_input`). Until then `Audio.unlocked` is false, the last music asked for is kept with its fade, and sounds are dropped; on the key the kept track starts. The title screen's first key is that key.

**What the director listens to.** One row of `data/audio_routes.csv` per choice; a target is one id or several separated by spaces; an empty target is silence on purpose; a missing row is a warning and no sound.

| Kind | Key | Plays |
|---|---|---|
| `area` | the area letter of `rooms.csv` (`S F M D G K O`) | the music of the room the player stands in: `hub` for S and F, `marknad`, `hardware_stationara`, `hardware_grafikkort`, `hardware_kylning`, `ovriga`. Read on every `room_changed`, and after an encounter. |
| `mode` | the encounter's mode | `battle` for `battle`, `boss_stage` for `stage`. A stage with a `music` in `data/stages.csv` plays that instead (`final_boss` for the last). |
| `start` | `wild`, `boss` | the sound at the flash of an encounter (`error`, `dialup_burst`); the tune follows over `AUDIO_ENCOUNTER_FADE_SEC`. |
| `fx` | `event.fx` of a battle event | the sound of that event; a Toppklass hit is `player_crit`. A key with no row is listed in `AudioDirector.unmapped` and warned about. |
| `event` | `door`, `door_blocked`, `pickup`, `pickup_blocked`, `hazard`, `likes`, `points`, `rank_up`, `buy`, `buy_scam`, `sell`, `gate_open`, `cheat_on`, `cheat_off` | the sound of everything else. |

A door makes its sound only when the overworld is fading (a warp or a load into a room is no door). The Likes and Points sounds play only for a gain and only in a game. The dialogue blip is not a route: `Dialogue.blip` plays `dialogue_blip` at the speaker's pitch.

**The mode contract (an extension of section 7).** `EncounterManager.mode_entered(mode)` fires after the mode scene is in `ModeHost` and before `begin(ctx)` runs. The director wires three optional signals of the mode to itself: `event_played(event)` (the battle: `event.fx` picks a route), `sfx(sound)` (a sound file's name, from a mode, the dialogue box or the trade screen) and `jingle(id)` (a track that plays once: `victory`, from the battle's result screen on a win and from the stage's clear card). A new mode that wants sound declares those signals; it never names `Audio`. The same goes for any screen that plays on a cursor move: it emits `sfx` and a listener forwards it (`Dialogue.sfx`, `TradeScreen.sfx`). The director connects to those with methods and not lambdas, because `Dialogue` outlives `Main` and a reloaded `Main` must not connect twice.

**For other systems.**
- **S11** is wired: `Menus` plays `menu_move` and `menu_select`, asks for `title` when the title opens, and calls `AudioDirector.refresh()` when a game starts; `Settings` talks to `Audio.get_volume/set_volume`. Each by name at run time, so S11's code compiles without an `Audio`.
- **A new sound:** drop `<id>.wav` in `assets/audio/sfx/` (it needs its `.import` from Godot's first run), add a row to `data/audio_sfx.csv`, and name it in a route or in an `sfx` signal. `tools/check_s10.gd` fails on a sound file with no row, and on a row with no file or no use.
- **A new tune:** the same with `music/<id>.ogg` and `data/audio_music.csv`; a stage names its tune in `data/stages.csv`.
- **A check that boots `Main`** reads the audio by signals (`Audio.music_changed`, `Audio.sfx_played`) and puts `Audio.persist` to false first; `Audio` names no class of a mode, so no check needs to load it at run time except through the autoload's name.

**Verification.**
- `tools/check_s10.gd` (about 15 s) prints `S10 CHECK PASS`. Eight parts: the data (the buses, the three tables against the files of P-07 and its manifest, every route target, every sound a mode or screen can emit, no file unused, the constants); the manager on the dummy driver (crossfades with one voice left afterwards, the swap at the same position, loops, the jingle, the pool, cooldowns, cuts, the web lock with its kept fade) with the bus peaks read to see that sound reached them; the sliders and the pause; the real `Main` with a new game (the music of every area, the door and its sound, a warp that is no door); a battle won and lost (the tune, the sounds of its events, the jingle); two boss stages (their own tunes, jump, stomp, the jingle at the clear card); the hooks (the dialogue blip pitch, Likes, Points, the rank-up banner, Marknad, the cheat on and off, a route with no row); and the title (the theme, `menu_move` and `menu_select` from `Menus`, the sliders reaching `Audio`, the hub tune taking over, the pause duck, the way back to the title). Each part ends in a marker, so a part that stops on a script error fails the run.
- `tools/smoke_s10_web.cjs` plays the web export in Chromium and listens to the page's own Web Audio graph (a tap on every connection to the destination, read as RMS every 25 ms), so it checks what the browser mixes and not what the game says: silence before the first key, the title theme and its opening beep on the key, the menu sounds, the crossfade into the hub and into Marknad with no gap (`min` of the series above 0), a tune that moves on in real time, two hardware tunes that swap at the same position, a loop with no gap and no restart, each slider silencing its bus, the pause duck, a battle (tune, sounds, victory jingle, the area's tune back), a boss stage's tune and the jump sound, and no console error. Run `GODOT=godot tools/build.sh web`, then `NODE_PATH=$(npm root -g) node tools/smoke_s10_web.cjs`; it takes about a minute and a half.
- `tools/check_s11.gd` sets the real `Audio` aside (renames it for the length of the run) so `Settings` finds only its stand-in, and `tools/smoke_s11_web.cjs` plays the real one (both sliders start at step 10).
- By hand (Dennis): see the listening list in the handover of the PR; no check hears a mix.

**Decisions taken without a person (ASSUMED).** Music at 0 dB and SFX at -3 dB on their buses (P-07's files sit at about -19 and -14 dBFS RMS); Marknad and Övriga ämnen +2 dB; the pause duck -9 dB and it stays a bus level and not a fade; crossfades 0.8 s between areas, 0.4 s into an encounter, 0.25 s inside the hardware group; the hub's tune for Startsidan and for Fyndtrådar both; `error` at the flash of a wild encounter and `dialup_burst` at a boss link; `award_miss` for a missed attack and `award_avoid` for a stolen or fatal blow (the award sounds were rendered for these); the rank-up fanfare cuts the Like and Points sounds under it; no sound on the encounter's end other than the victory jingle.

**Open items.** Nothing here has been heard by a person: levels, the length of the crossfades, the wild `error` sting and the boss `dialup_burst` need ears (the handover lists what to listen for). The victory jingle is cut when the area's tune returns after the rewards; a player who skips the result screen quickly will not hear it to the end. A hidden browser tab suspends the Web Audio context; a tune that was playing resumes where it was. The first OGG of a session decodes when it first plays, which may cost a frame on a slow machine (not measured). Firefox, Safari and the Windows export are not heard either.

## 20. Title, pause menu, settings and About screen (S11)

**What it is.** The first screen of the game and the menus around a running one: the title (`Fortsätt` when there is a save, `Nytt spel`, `Inställningar`, `Om spelet`), the pause menu (`Fortsätt`, `Uppdrag` (S14, section 21), `Inställningar` and, when it is safe, `Till titelskärmen`), the settings (music, sound effects, fullscreen, the controls list) and the About screen with the contest code. Nothing here owns game state: a game starts and ends through `Session` (section 12), and the settings have a file of their own.

| File | Does |
|---|---|
| `scripts/menus.gd` (`Menus`) | The node `Main` adds before `Session` (so `Session` stays `Main`'s last child). Builds the four screens, owns the flows below, and emits `started(kind)` (`&"new"` or `&"continue"`), `to_title_requested`, `moved` and `picked` (the last two for S10's menu sounds). |
| `scripts/settings.gd` (`Settings`) | Static, no node: the volume steps (handed to `Audio`) and fullscreen, and the file of fullscreen. |
| `scripts/ui/menu_screen.gd` (`MenuScreen`) | Base of the four screens: a CanvasLayer 30 (above the dialogue 11, the cheat flash 12 and the HUD 10, below the fade 100) with `process_mode` always, `open()`/`close()`, a `root` Control and the helpers `make_panel`, `make_label` and `make_ink`. An open screen is in the group `modal_screen` (the HUD hides, `Session`), except the pause menu (`hides_hud` false: it is a small box and HP and Likes stay readable beside it). |
| `scripts/ui/menu_list.gd` (`MenuList`) | A column of rows `{label, value, bar, enabled, id}` with the cursor (the 2-frame `spr_ui_cursor_idle`), signals `moved`, `activated(i)`, `adjusted(i, step)` and `cancelled`. A row with `bar` draws a slider of `bar_steps` cells. It reads `btn_*` from `_input` and marks them handled; the arrows repeat, A and B do not, and a list ignores the press that opened it (an armed frame). |
| `scripts/ui/prompt_box.gd` (`PromptBox`) | A framed question or notice with answers: `await ask(text, answers, start, cancel)` returns the index (`-1` after `dismiss()`). |
| `scripts/ui/title_screen.gd` (`TitleScreen`) | The title. See below. |
| `scripts/ui/settings_screen.gd` (`SettingsScreen`) | The settings and, as a second view, the controls list. Signal `volume_changed(bus, step)`. |
| `scripts/ui/about_screen.gd` (`AboutScreen`) | The credits, the version and the contest code. |
| `scripts/ui/pause_menu.gd` (`PauseMenu`) | The pause menu and the "back to the title?" question. |

**Boot.** `Main` loads and applies the settings, then starts the title (`Main.show_title`, left unset it follows `_wants_title()`). With `?new_game` in the page URL (desktop: `-- --new-game`) the title is skipped and a new game starts; with `?continue` (`-- --continue`) the game continues from the autosave at once; a headless run starts a new game. The play tests use these flags (`tools/smoke_*_web.cjs`), and a player never needs them. `Session.begin(world, hud, fresh, start)` only wires when `start` is false and the title's pick starts the game: `Session.continue_game()` or `Session.new_game()`. Until a game has started the overworld is `locked` and `Profile.in_game` is false, so the Konami cheat and the autosave stay off, which is the contract section 17 asked of the title.

**The title.** The first thing it shows is "Tryck på valfri tangent", because the first key (or click) of a browser page is what lets the page play sound and go fullscreen. The prompt does not mark the event handled, so `Game` still sees it and emits `first_input` (S10 waits for it); the same key applies a stored fullscreen request. A title the game comes back to (`Till titelskärmen`) skips the prompt. The logo is `assets/ui/spr_ui_title_logo_logo.png` (160 x 48) and the backdrop `assets/backdrops/bg_title_screen.png` (320 x 180) once P-06 has drawn them (`title_logo` is P1 and `title_screen` P2 in `data/assets.csv`); until then the logo is the title in two lines of 2x letters with a hard shadow and the backdrop a code-drawn skyline, both in palette colours. The mascot is `BattleArt.player("idle")` at 2x. The version string (`Game.version_string()`) sits in the bottom left corner.

**The flows** (`Menus`).

- **Fortsätt:** fade out, `Session.continue_game()` (the player is back in the saved room on the saved tile, facing as saved), fade in, unlock the overworld. When the file cannot be read (`Save.error` is `CORRUPT`, moved to `.bad`; `MISSING`; `NEWER`) the title fades back in, shows `ui_save_corrupt` with OK, and a new game starts. A save written by a newer build (`NEWER`) is treated the same way for now and the new game replaces it.
- **Nytt spel:** starts at once when there is no save; with one it asks (`ui_new_confirm`, Ja and Nej with the cursor on Nej, B is Nej) and the answer Ja deletes the save through `Session.new_game()`.
- **Pause:** `Game` toggles the tree's pause on `btn_pause` (Esc, Enter, P) and `Menus` opens the pause menu from `Game.pause_changed`. A pause on the title, or while a game starts or ends, is reverted at once. Resuming from the menu waits two frames (`RESUME_FRAMES`) before the tree runs again: polling code (the overworld's A, the bag's B) sees a press for the whole frame it arrived in, so the key that picked Fortsätt must not also act in the game. The pause key itself resumes at once and closes whatever is open (the settings, a question).
- **Till titelskärmen:** offered only when no encounter and no dialogue runs, because both are coroutines that cannot be cut off. The question has the cursor on Nej. On Ja: `Save.write(true)` (so "from the latest autosave" is the latest state), unpause, fade out, `to_title_requested`, and `Main.return_to_title()` reloads the scene. The next `Main` always shows the title (`Menus.arrive_covered`, which also makes it fade in from ink), whatever the page URL asks for.

**Settings.** `Settings` keeps music and sound effects as steps `0..SET_VOLUME_STEPS` (10, `data/constants.csv`) and fullscreen. Fullscreen is in `user://settings.cfg` (a headless run uses `user://settings_headless.cfg`); the volumes are the audio manager's (below). The file is separate from the save on purpose: a new game deletes the save, and how the window is set belongs to the player. A file that is missing, not a settings file or hand-edited falls back (a non-bool fullscreen is off). A fullscreen change applies and is written at once (`set_fullscreen`); a volume change goes to `Audio` at once (`set_music`, `set_sfx`).

- **The volumes.** They are S10's audio manager's (the autoload `Audio`, section 19): a step is `Audio.set_volume(bus, step / steps)` (1.0 is its designed level), `Audio` keeps the two volumes itself in `user://audio.cfg` and puts them on the buses `Music` and `SFX`, and the screen shows `Audio.get_volume` as steps, so both sliders start at the top step. `Settings.music` and `Settings.sfx` are read from `Audio` when `Main` starts. `Audio` is reached by name at run time (`Settings.audio()`), so the code compiles in a `--script` check before the autoloads exist; with no `Audio` (a check) the steps are only remembered, from the top one. The fallback that S11 had before S10 merged (`Settings` setting the buses, the `[audio]` keys of `settings.cfg`, `volume_db`, `SET_VOLUME_DEFAULT`) is gone.
- **Fullscreen.** `DisplayServer.window_set_mode`. A browser only goes fullscreen right after a key press or click, so the toggle in the settings works (it is one) and a stored "on" is applied again on the first key of the title; Esc leaves fullscreen in a browser, which is why the row shows the window's real state (it follows the player's Esc) and not the stored request. A headless run has no window and answers with the request.
- **The controls list** is four lines of text (`ui_controls_*`): arrows or WASD, Z or Space, X (hold to flee), Esc, Enter or P. The keys are not remappable.

**The contest code.** The SweClockers contest gives its top 3 a personal code that has to be shown in the project (`docs/PLAN.md` section 1, finding 6). It is the constant `CONTEST_CODE` in `data/constants.csv`, empty until the code exists. The About screen shows it after "Tävlingskod" in gold, or "(ingen kod ännu)" in steel while it is empty, and nothing else changes with it: **to show the code, put it in that row** (spaces around it are trimmed). `Game.const_text(key)` reads a constant that is text.

**The pause menu during a battle, a stage or a dialogue** has only `Fortsätt` and `Inställningar`. The bag (B) and any quest log are not part of it.

**Contracts for the other systems.**

- **S10 (audio):** `Menus` already calls the audio manager when the build has it: `Audio.sfx(&"menu_move")` on every cursor move (every list and question of the four screens) and on an SFX slider step (so the player hears the level), `Audio.sfx(&"menu_select")` on every pick, `Audio.play_music(&"title")` when the title opens, and `AudioDirector.refresh()` (the node beside `Session`) when a game starts from the title, so the area's music takes over. `dialup_burst` is not used; it would suit Nytt spel if Dennis wants it. The signals `Menus.moved`, `Menus.picked` and `SettingsScreen.volume_changed` stay for anyone else.
- **S12 (the cheat):** nothing to call. The title, the About screen and the settings run with `Profile.in_game` false, and the pause menu and the settings over it run with the tree paused, so `Cheat.available()` is false in all of them (checked in `tools/check_s11.gd`). A new full-screen overlay that opens inside a game still needs `Overworld.locked` or `Cheat.block` (section 17).
- **Anything that reloads or ends a game** goes through `Session` and `Menus`: `Menus.to_title_requested` and `Main.return_to_title()`.
- **Text:** the keys are in `locale/sections/ui.csv` (`ui_title*`, `ui_menu_*`, `ui_pause_*`, `ui_settings_*`, `ui_controls_*`, `ui_about_*`, `ui_save_corrupt`, `ui_new_confirm`); the About screen's credit lines are `[CHECK]` with Dennis (his name and the AI credit are his call).

**Verification.** `tools/check_s11.gd` plays the real `Main` with real key presses in five parts: the data; `Settings` (steps with no audio manager, then the volumes read from and handed to a stand-in for S10's `Audio`, the file that holds only fullscreen, a hand-edited file and an old file with `[audio]` keys); the title (the prompt, the first key still unlocking audio, the menu with and without a save, the settings and About screens, the contest code shown and empty, Nytt spel); the pause menu (open and resume, the settings over it, no title row during a dialogue, the question with Nej and an abandoned question, Ja, Continue back on the saved tile, Nytt spel over a save); and a save that cannot be read; the pause part also checks the menu sounds and the title music against the stand-in. It was run against eight mutations of the code (a prompt that swallows the key, a leave that does not save, a confirm with the cursor on Ja, a step 0 that does not mute, a title row during a dialogue, a return that does not force the title, a Continue that ignores the tile, an About screen that never shows the code) and caught each. `tools/smoke_s11_web.cjs` plays the same flows in Chromium on the web export through the real title, and `tools/smoke_release_web.cjs` now goes through the title too.

**Open items.** Mouse and touch do not drive the menus (keys only; the first click does leave the prompt). A save from a newer build is replaced by a new game and not kept. On Windows the toggle in the settings is the only way into fullscreen (there is no key for it). Controls cannot be remapped.

## 21. Quest log and ending (S14)

**What it is.** The log of what the player has set out to do (seven quests, 34 steps, a toast when one starts or moves, a screen under `Uppdrag` in the pause menu) and the ending (what plays when the Stortrollet is beaten: the title card, six epilogue boxes, the credits, the statistics and a last question). Neither owns game state. The log reads `Profile` and a few facts it notes itself; the ending reads `Profile` and the log's numbers. Both are listeners, like `Trade`, `Community` and `Session`: the overworld, the stages and the markets know nothing of them.

| File | Does |
|---|---|
| `data/quests.csv` | `id,start,notes`: the seven quests in log order (`s` Startsidan, `m` Marknad, `f` Dagens fynd, `d` Stationära datorer, `g` Grafikkort, `k` Kylning och överklockning, `o` Övriga ämnen) and the condition that starts each. |
| `data/quest_steps.csv` | `quest,step,text,vars,cond,show,gate,notes`: one row per step. `text` is a key of `locale/sections/quest_log.csv`; `vars` is `name=key;name=key` (the value is a text key, so `boss=boss_name_beige` fills `{boss}`). |
| `scripts/quests.gd` (`Quests`) | The node: the tables, the facts, the conditions, the state and the save section. Signals `quest_started`, `step_done`, `quest_done` and `toast(kind, text)`. |
| `scripts/ui/quest_toast.gd` (`QuestToast`) | A CanvasLayer 13 (above the dialogue 11 and the cheat flash 12, below the screens 30 and the fade 100) with one framed box under the HUD band. |
| `scripts/ui/quest_screen.gd` (`QuestScreen`) | A `MenuScreen` (section 20) with the tabs Uppdrag and Logg. |
| `scripts/ending.gd` (`Ending`) | The node that starts the ending, keeps the overworld locked, computes the numbers and acts on the answer. |
| `scripts/ui/ending_screen.gd` (`EndingScreen`) | A `MenuScreen` at layer 31 with the five parts, each an awaitable function. |
| `scripts/menus.gd`, `scripts/ui/pause_menu.gd` | The Uppdrag row (`PauseMenu.show_pause(can_leave, has_log)`), the log screen, the group `no_pause` and `Menus.leave_to_title()`. |
| `data/constants.csv` | `QUEST_TOAST_SEC` 2.5, `CREDITS_SPEED` 22 (px/s), `CREDITS_FAST_MULT` 4, `CREDITS_END_HOLD_SEC` 2. |

**Conditions.** A condition is alternatives joined by `|`, each a list of atoms joined by `+`. An atom is `always`, `fact:NAME`, or one of the door gate atoms that `Profile.gate_check` answers: `flag:NAME`, `boss:N`, `rank:CONSTANT`. So the log and the doors read the same standing, and a quest that changes with the game's rules (a new rank constant) changes in the table. Every atom of every door gate in `data/doors.csv` is the `cond` of a step with `gate` 1 (checked), so the padlocks of the world are the "Låst" quests of the log.

**Facts.** What nothing else records, `Quests.note(fact)` keeps for the rest of the game: `room:ID` (the overworld's `room_changed`), `used:OBJECT` (`interacted`: an annonstavla opened, a help post answered), `stage:B1` (a boss link taken, from `encounter_requested`), `sold` (`Trade.sold`), `card_toppklass` (`Trade.bought` of the key card at Toppklass, delivered), `bought_retail_gear` (a gear piece from a retailer's thread, not from Marknad) and `fynd_bargain` (`Community.liked` on a bargain). A module that raises something a step should wait for calls `note` on the node, which is in the group `quests` (`get_tree().call_group(&"quests", "note", "name")`).

**The state.** A step ticks once its condition holds and stays ticked (a rank that falls back, a flag that is cleared, does not untick it). A quest is **started** when its `start` holds or, for a quest with gate steps, when every gate step is ticked; **done** when started and every step is ticked. Its status in the log is `done`, `open`, `locked` (not started and it has a gate step) or `hidden` (not started and it has none: Marknad and Dagens fynd stay out of the list until the player comes). A locked quest lists its gate steps only, which is what the door asks for. A step with a `show` condition stays out of the list until that holds or it is ticked (Marknad's card step waits for boss 1).

**When it is evaluated.** `refresh()` runs one deferred call after any event that can matter (`Profile.standing_changed`, a room, an interaction, a sale, an encounter resolved, `Dialogue.finished`, a load) and once a second as well: a flag that `Dialogue` sets by itself raises no signal. It does nothing until a game runs (`Profile.in_game`).

**The toasts.** A new quest says "Nytt uppdrag:" and its title, a finished one "Uppdrag klart:" and its title, a tick says "Uppdraget har uppdaterats." (one per refresh, and none when the same refresh started or finished the quest or ticked a hidden step). `QuestToast` keeps the last four and shows one at a time for `QUEST_TOAST_SEC` or as long as `Game.read_sec` says its text takes to read, if that is longer; it waits while the game is not free (paused, a dialogue, an encounter, a full screen: the box on screen hides and starts over) and `clear()` drops the lot (the ending does).

**The save section `quests`** (`Save.register`): `{started, done, ticked, facts, wins}`, all lists of strings but `wins`. A save with no section (older than the log, or a new game: `apply(null)`) is a **silent baseline**: the first refresh records what the player has already done and says nothing; only a new game (no Points, no flags, no time) is news, so the first quest toasts. A saved value of the wrong type is read as empty. A new game forgets the log.

**The screen.** Left and Right switch the tabs. **Uppdrag** lists the quests that are not hidden with their status; under the panel one line says what the player is on (the first step not ticked of the quest under the cursor); A opens a quest with its steps and checkboxes (a ticked one has a lime box and dimmed text), Left and Right then go to the next or previous quest, B goes back. **Logg** shows the play time, the collectibles of five, the boss stages of four and the battles won (`Quests.wins`: the wild encounters won, counted from `EncounterManager.resolved`). B on the list closes it and the pause menu is back; Esc closes both. The pause menu offers the row only when it also offers the way to the title (no encounter, no dialogue), because the log is a full screen and a dialogue is a coroutine.

**The ending.** It starts from two places and plays once per game:

- **A cleared B4.** `Ending` listens to `EncounterManager.resolved` and starts at once when the plan is the boss stage `B4` and the outcome is `clear`. That signal fires while the fade still covers the screen, so the ending screen is up before the fade back and the overworld never shows between the stage and the ending (`tools/check_s14.gd` reads `Ending.running` inside a second `resolved` listener to prove it).
- **A load.** `Save.loaded` starts it when the game then has boss 4 and no `ending_done` (the player quit during the ending, or the save is older than the ending). It waits three frames for the title to close and the session to start.

`Profile.set_flag("ending_done")` and an autosave happen when the credits are over, so a quit after that does not repeat it, and a replayed B4 or a later load does not either. A new game forgets the flag. While it runs `Ending` sets `Overworld.locked` every frame (the `EncounterManager` unlocks it when it hands back), clears the toasts, and the screen is in the groups `modal_screen` (the HUD is gone) and `no_pause` (the pause menu does not open: `Menus` reverts a pause while a member of the group is up).

The sequence, each part an `await` of `EndingScreen`: **the title card** ("Sajten är räddad!" in gold on a maroon shadow at 2x on the ink; A moves on after 1.2 s, at the latest it goes by itself after 3.5 s); **six epilogue boxes** (`ending_epilogue_1` to `6`) typed at `DIALOGUE_CPS` in a box at the bottom over a skyline of dusk buildings with the mascot at 2x, whose windows light up box by box (`LIT`: 12, 25, 40, 60, 85 and 100 per cent) and whose sky goes from ink through dusk to the navy of daytime; A shows the rest of a box and then moves on; **the credits** (the title, the eight cast entries, the thanks and the closing line, centred, scrolling up at `CREDITS_SPEED`, A held at `CREDITS_FAST_MULT` times, B skips to the end, then `CREDITS_END_HOLD_SEC`); **the statistics** (time, rank, Likes, Points, collectibles of five, a line for the Konami cheat only when `cheat_konami` is set, and the verdict `ending_rank_N` for the rank at the foot); and **the last question**, "Slut. Tack för att du spelade." with `Utforska Sajten igen` and `Till titelskärmen`.

- **Utforska Sajten igen** fades out, closes the screen, drops the toasts, asks the audio director for the area's tune again, fades in and unlocks the overworld. Nothing is reset: the player stands where B4 sent them back and can finish whatever is left.
- **Till titelskärmen** is `Menus.leave_to_title()`: the same save, fade and reload as the pause menu's, without its question (the ending asked its own).

The music is S10's `hub` loop (`Audio.play_music(&"hub")`, requested one frame after the start, since the audio director's own return to the area's tune is deferred to the end of the frame the encounter resolved in).

**Contracts for the other systems.**

- **A new quest or step** is two rows (`quests.csv`, `quest_steps.csv`) and its strings in `quest_log.csv`; `tools/check_s14.gd` fails on an unknown atom, a missing key, a placeholder left unfilled or a door gate with no gate step.
- **A module that wants to tick a step** calls `Quests.note("name")` and the step's `cond` says `fact:name`.
- **S7 (stages):** the ending needs the stage `B4` to end with the outcome `clear`; a clear card or a result screen that comes before `resolved` is fine.
- **S10 (audio):** the ending asks for the track `hub` and has no tune of its own. A dedicated `ending` track (a calm version of the hub's loop, then a longer end) would be one id in `Ending.MUSIC`.
- **A new full screen** that must not be paused over joins the group `no_pause` while it is open (`Menus.NO_PAUSE_GROUP`).
- **Text:** `quest_*` and `ending_*` in `locale/sections/quest_log.csv` and `ending.csv` (P-08); every step, title, toast line, epilogue line, credits line and statistic fits its room (`check_s14.gd` measures them with the real font: a step at most 36 characters of 8 px beside its checkbox in the 316 px panel).
- **`PauseMenu._init` calls `super()` now** (it did not: the base `_init` never ran, so the pause menu sat at layer 1 with its box and "Pausad" drawn in the top left corner of every game from the start; seen in the S14 screenshots).

**Verification.** `tools/check_s14.gd` (about 3 s) prints `S14 CHECK PASS`. Six parts, each ends in a marker: the data (both tables, the keep stubs, every key, every condition, the door gates against the gate steps, the constants); the rules on the real `Main` (statuses of a new game, the toasts and their order, a flag found by the poll, one toast for two steps, Marknad opened by a room and its hidden step, the four annonstavlor needed together, the rank gate opening a quest and a tick surviving a falling rank, bosses, the shared card fact, the numbers, `format_time`, the save round trip, a save with no section loaded silently, a new game forgetting it, the toast box itself: shown, hidden by a dialogue, back, gone, the queue of four); the log screen with real key presses (the row, the list against `Quests.list()`, the line under it, Logg, a quest in detail, Left and Right between quests, B back, Esc closing both, no row during a dialogue); the widths of every text of the log, the toasts and the ending against their rooms; the ending with real key presses (the title card not skipped by an early press, the six boxes with their skyline and typing, A showing the rest, the credits at `CREDITS_SPEED` and faster with A held, B skipping, the statistics against `Ending.numbers()` and the verdict by rank, the flag saved, both answers, which parts of the screen show in each phase, the pause menu staying shut, the toasts gone); and the two ways in (B4 lost, B1 cleared and B4 cleared again start nothing, a cleared B4 starts it before the fade back and the hub's tune is playing, a loaded boss 4 with no flag starts it, with the flag or before boss 4 it does not). `tools/smoke_s14_web.cjs` plays the web export in Chromium: a new game's toast, the pause menu and every view of the log, Marknad's quest from a step into it, boss 4 and a reload with `?continue` starting the ending from the load, every part of it with a screenshot, Utforska Sajten igen and the free overworld, a second visit with no ending, and Till titelskärmen. It needs the log lines `[S14] ...` and the hooks `sweclockersTest.endingPlay()` and `questState()` that `Main` installs with `?test_hooks`.

**Decisions taken without a person (ASSUMED).** The ending starts when B4 is cleared, not when the Konami cheat or a dialogue says so (the docs name no trigger); what the quest log tracks (one quest for the hub, Marknad and Dagens fynd as quests that appear when the player comes, one for each gated area, with the steps of the table above; the docs name no list); a quest is never "failed" and a step never unticks; the steps of an area are its news board, its help post, the boss link and the boss, plus what is special to it (Marknad: read the annonser and sell; Dagens fynd: Gilla the bargain and buy gear; Grafikkort: the card and the guard; Kylning: reach the help post past the baffles; Övriga ämnen: the derail page); play time is `Profile.playtime_sec`; the statistics screen shows the rank's name and the Likes held (not earned); the ending plays once and a replay of B4 is not an ending; "Utforska Sajten igen" keeps the save as it is; the Konami line appears only when the cheat was used; the music is the hub's loop.

**Open items.** `ending_vote` ("Gillade du spelet? Gilla det.") is `[CHECK]` with Dennis: no link and no contest claim is in it. There is no ending music of its own and no sound on the lit windows. The font draws a capital Ö, Ä and Å as the small letter ("AMDö?", "Överklockaren" as "överklockaren"), which the credits and the log show; it is a font matter (P-05/P-06) and the strings are right. A finished game cannot be reached from the title again (there is no "watch the ending" row). The log has no map marker. A save from before the log counts everything the player has done and says nothing; a player cannot tell which step they did when. Mouse and touch do not drive the screens (keys only, as in section 20).
