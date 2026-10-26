# forge_art

Sprite sources for P-06. Every sprite is a text grid, one character per pixel, built by the Python modules here and rendered to PNG by `tools/forge.py` (Pillow only). The PNGs under `assets/` are output: change the grids and re-run, never edit the PNGs. The one exception is painted art (see "Painted art and the Leonardo cleanup" below), whose PNG is the source.

```
python3 tools/forge.py                 # render everything defined, write tools/forge_review/contact_sheet.png
python3 tools/forge.py --run 2         # rows 13-24 of data/assets.csv (12 rows per run), writes contact_run2.png
python3 tools/forge.py --run 3         # rows 25-36: awards, Likes coin, items, font, dialogue UI
python3 tools/forge.py --run 4         # rows 37-48: interact prompt, HUD, HP bar, FOCUS pips, battle plates and menu, fx
python3 tools/forge.py --run 5         # rows 49-52, the last P0 rows: door ripple, rank-up, cheat flash, Missar malet popup (the 12-row rule
                                       # also names rows 53-60, which print as 'not drawn yet': they are P1)
python3 tools/forge.py --run 6         # the RUNS table in forge.py: the mascot in profile, Grindvakten, three more battle foes, the five stage
                                       # enemies and two battle backdrops (picked by what the merged modules load by name, not by row order)
python3 tools/forge.py --run 7         # the four overworld tilesets of Marknad, Grafikkort, Kylning and Övriga, the boss link, the Marknad
                                       # boards, the Kylning hazards and the three NPCs placed in rooms (Överklockaren, Unet, Webhallon)
python3 tools/forge.py --run 8         # three bosses (Beigetornet, GrillForce, Glödvolt), the stage ground, one-way plates, spike, checkpoint and
                                       # exit, and the four 256x48 stage tilesets, wired by name by the S7 stage art (PR 81)
python3 tools/forge.py --run 9         # Stortrollet (48x48), the eight things of the stages (steam jet, moving platform, Undvik coin, floppy, spam
                                       # wall, ruler, capacitor, lane), the fire and heat shimmer fx and the stage life icon
python3 tools/forge.py --run 10        # the stage HUD parts (boss pips, heat gauge), the Eljätten, Inkomplett and NetOffNet clerks, the Dagens
                                       # fynd board and the five deal posts, and the Voltpryl item icon (row 146)
python3 tools/forge.py --run 11        # the twelve consumable and gear item icons (the first of the three runs that finish the art after the hold)
python3 tools/forge.py --run 12        # the eight key, collectible and junk icons, the status icons, the seller stars, the Marknad panel and the button
python3 tools/forge.py --run 13        # the market row, the six member avatars, the boss explosion and the five 32 px awards
python3 tools/forge.py --only swec_ov  # named asset ids only
python3 tools/forge.py --check         # write nothing, fail if a PNG on disk differs from a fresh render
```

`--check` compares decoded pixels, not PNG bytes, because zlib output differs between versions.

## What `forge.py` checks

Against `docs/ART-BIBLE.md` and `data/assets.csv`: the palette table in `pix.py` equals the Art Bible table, frame counts and frame sizes match the CSV row, only legal characters appear, and the colour budget holds (ink counted: 16x16 = 4, 32x32 = 6, 48x48 = 8, 64x64 painted battle sprites = 10, tiles and tileset cells = 5 per cell, UI parts = 5 per frame, backdrops = 8 in all). The font sheet is checked on import of `font.py`: its glyph order must equal `character_ranges` in `assets/ui/font_main.png.import`, and å ä ö Å Ä Ö must equal the sample block in Art Bible section 6. A tileset must fill its sheet (64 cells of 16x16 in 256x64). A silhouette pixel without a 1 px ink outline is printed as a `note`, not an error: thin details such as antennas and flag poles are drawn that way on purpose.

## Painted art and the Leonardo cleanup

Art from Leonardo (AI, pixel-art styles) is not drawn as a grid here. It goes through `tools/leonardo_clean.py` (library: `leonardo.py`, needs numpy and Pillow), is touched up by hand, and the **PNG under `assets/` is then the source**. List its `data/assets.csv` id in `IDS` of `painted.py` and delete any grid of that id from the other modules: the forge then reads the PNG back as frames and checks its size against the row, that every pixel is one of the 16 colours at alpha 0 or 255, the colour budget and the ink outline, and **never writes the file**. `forge.py --check` fails on a painted PNG that breaks a rule. The raw Leonardo images are not committed; they stay in the project files, and `docs/ASSETS.md` names the tool, model and prompt of each asset.

```
python3 tools/leonardo_clean.py sprite raw/swec_idle1.png raw/swec_idle2.png --size 64x64 --colours 10 \
        --out assets/characters/spr_player_swec_battle_idle.png --preview /tmp/swec_idle.png
python3 tools/leonardo_clean.py backdrop raw/forum.png --size 320x180 --colours 8 --dither --out assets/backdrops/bg_battle_forum.png
python3 tools/leonardo_clean.py dump assets/foes/spr_enemy_troll_bait_idle.png --size 64x64     # the forge's text grid, for the hand pass
python3 tools/check_leonardo.py                  # self-check: builds an AI-looking image of a known grid and checks it is rebuilt
```

`sprite` (one image per frame, in order, written as one strip):

1. **Background.** The median colour of the image border is the key (a flat magenta in the prompts), or `--bg #rrggbb`, or `--bg alpha` for a PNG with transparency. A pixel within `--tol` (redmean distance, default 60) of the key is background. Red `d6334a` is 97 away from the magenta `de308c`, so it survives.
2. **Pixel grid.** A web-app image is an even grid of squares about 16 px wide with soft edges. The cell size and offset are found on each axis by scoring combs of lines against the colour-change profile (the mean on the lines minus the mean between them, so s is told from s/2 and 2s), then fitted to the edges by least squares. `--cells MIN:MAX` bounds the search (the sprite is MIN to MAX art pixels tall, default 24:90), `--grid SX,SY` forces a size.
3. **Cells.** Each cell's colour is the median of its middle 40 %, snapped to the palette (`--palette ink,dusk,...` limits which colours may appear). The report says the **crispness**, the share of those pixels that sit on their cell's colour: 99 % for a clean web-app image, about 75 % for a connector image (the connector mixes 8 and 16 px pixels and has no grid), and under 90 % prints a warning.
4. **Budget.** `--colours N` (ink counted) merges the rarest colour into its nearest one until N are left; `--keep` names colours that are never dropped (default ink).
5. **Fit.** The sprite is placed bottom centre on `--size`. A sprite that fits is **not resampled**; one that does not is shrunk by a majority vote per target pixel (ink counts 1.35 times, so outlines survive). It is never grown, except with `--height`. The frames of one animation share a scale, so the character keeps one pixel density: by default the smallest factor that makes every frame fit the canvas; `--max-height M` is a ceiling under the canvas (the mascot's battle sprite is at most 51 rows, an enemy's 60); `--height H` scales the first frame to H px and gives the others the same factor; `--heights 51,49,50` names one height per frame, for images that came out at different grids. `--pad` keeps empty pixels round it, `--anchor center` centres it vertically.
6. **Tidy.** Loose blobs under `--min-blob` pixels (6) are dropped, and the outer ring of the silhouette is made ink (`--no-outline` skips this).

`--preview` writes the original, the rebuilt grid and the result side by side. Frames of one animation are generated from separate images, so check the strip in the game and fix the registration and the odd pixel by hand.

`backdrop` is for full-frame images with no usable grid (Lucid Origin from the connector, Ideogram lettering): area-average to `--size` (`--fit cover` crops to the aspect, `stretch` squeezes), snap, keep the `--colours` (8, the backdrop budget) the picture uses most, and with `--dither` set a 2x2 Bayer pattern between neighbouring colours (backdrops only; `--strength` is how far a threshold moves a pixel).

## Characters

`.` is transparent. `0`-`9` and `a`-`f` are the palette index (ink 0, dusk 1, steel 2, mist 3, paper 4, brown 5, sand 6, maroon 7, red 8, orange 9, gold a, forest b, lime c, navy d, sky e, violet f). Light comes from the top left, one ink outline outside the silhouette, at most three tones per material.

Tile masters and tilesets also use slot letters `F S W R A H` (floor, speck, wall, rim, accent, accent shade). `forge.py` bakes them per area from the accent shift table in `pix.py` (`AREAS`, `slot_map`). `tile_<id>.png` is the Startsidan bake. The digits stay literal in tiles, so paper, ink, gold and the like never change per area.

## Wall autotile mask

Index = N*1 + E*2 + S*4 + W*8. A bit is set when that neighbour is solid, and a door or the outside of the room counts as solid. The 16 variants sit in one strip, `tile_ov_wall.png`, in mask order (0 = open on all four sides, 15 = fully enclosed).

## Overworld tilesets

`ts_ov_hub_S.png`, `ts_ov_hub_F.png` (one set that Startsidan and Fyndtrådar share, baked twice, each area from its own sheet since the sci-fi towns of 23 Oct) and `ts_ov_stationara.png` are 256x64, 16 slots to a row, no gutter. Slot = column + 16 * row. Fyndtrådar differs only by the lime accent. The Stationära, Grafikkort and Kylning sets are 256x80: a fifth row whose first two slots, 64 and 65, are `ov_stairs_up` and `ov_stairs_down` (the sets with a second floor). Since A5 all seven interior sets are 256x112: slots 64 to 79 as above (blank where there are no stairs), the skin of the interior in 80 to 95 (the wall autotile, `ov_wall_skin`) and 96 to 99 (four floors, `ov_floor_skin`), and 100 to 111 blank (`interiors.py`; the rules are in the next section). Since the physical forum (23 Oct, `docs/ART-BIBLE.md` section 12.9) they are 256x176: four more rows, slots 112 to 175, hold the set's furniture kit (`furniture.py`), and slots 64 and 65 are the new stairs (`interiors.stairs_up`, `stairs_down`).

| Slots | Holds |
|---|---|
| 0-15 | wall autotile, by mask |
| 16-19 | floor variants |
| 20-27 | doors: pager east (2 frames), pager west (2), link north (2), link south (2) |
| 28 | lock overlay, drawn over a closed door |
| 29-30 | pickup base, 2-frame bob |
| 31-32 | Kaffemaskin, 2-frame steam |
| 33-34 | news board, 2-frame blinking dot (not used in Fyndtrådar) |
| 35-36 | help post, 2-frame bob |
| 37-40 | boss link (`ov_boss_link`, 4 frames), in the D, G, K and O sets; blank in the hub sets and Marknad |
| 41-52 | area props. Solid. 41-44 and 45-48 are two 2x2 blocks read TL TR BL BR, then four single tiles |
| 53-63 | decor. Walkable overlays on a transparent background, drawn over a floor tile |
| 64-65 | stairs up and down (`ov_stairs_up`, `ov_stairs_down`) in the D, G and K sets: wood in D, metal in G and K |
| 80-99 | the interior's skin: the wall autotile (80-95) and four floors (96-99), `interiors.py` |
| 112-175 | the furniture kit (the set's look module, `kit()`): pieces of whole tiles read row by row as a `props.csv` rectangle (`w`, `h`), hangings for the face of the north wall, rugs. Slot 142 is the top of the stairs in every set that has stairs. A kit cell holds eight colours (`KIT_BUDGET`) |

Stationära's kit (23 Oct, `look_d.py`, redrawn the same evening in the data city look): 112 a workstation, 2x3 (a slate console with a beige CRT, a tower and a keyboard, the pod chair pulled in, a floor cooler beside it); 114 the same with a plant and a bin; 116 the repair bench with an open beige case, 2x2; 118 a rack of parts, 2x2; 120 a console with a CRT and a tower, 2x2; 122 a stack of beige computer boxes, 2x2; hangings 124 holo screen, 125 and 126 the two halves of the board of pinned threads, 127 digital clock, 140 a framed post, 141 a shelf of floppy boxes, 142 the top of the stairs (beige steps under the face's slate roof); floor decor 143 printouts and 148 a rug of 4x2 (laid in no room for now; Dennis places the rugs). Stationära's slots 41 to 63 are no longer placed by any room and stay drawn until the other areas have their kits.

Marknad's kit (23 Oct, `look_m.py`, the neon night market): 112 a market stall, 2x2 (the hall's awning with a string of lights under it, on two posts over a trestle table with a used graphics card, a box and a neon price tag); 114 crates of used hardware with an old monitor still on, 2x2; 116 a lit glass case of used parts, 2x2; 118 a pegboard of used graphics cards with lit stripes, 2x2; 120 and 121 the ends of the sell counter, 1x1 each (a cash register, paper bags), on each side of the sell spot; hangings 122 a string of lights (repeats tile to tile), 123 the like in red neon, 124 a window on the night, 125 the quote in sky neon, 126 the reply arrow in lime neon; floor decor 148 a rug of 4x2 (laid in no room for now). Marknad's slots 41 to 63 are no longer placed by any room.

Övriga ämnen's kit (23 Oct, `look_o.py`, in the town's neon grid: black and dusk with violet neon): 112 a sofa, 3x2; 115 a TV bench with a flat screen and a console, 3x2; 118 an arcade cabinet, 2x2; 120 a chess table with two stools, 2x2; 122 the throne (a gaming chair on a dais), 2x2; 124 a battlestation with three monitors, 2x2; 152 a drinks cooler, 2x2; 154 an RGB tower, 1x2; 171 a coffee table with the pizza boxes, 3x1; 174 two beanbags, 2x1; hangings 126 window (onto the grid at night), 127 cat poster, 143 dartboard, 155 clock, 156 Stortrollet's banner, 157 film poster; floor decor 144 a rug and 148 the throne room's rug, 4x2 each, drawn but placed in no room for now (Dennis, 23 Oct). Slot 142 stays blank (no stairs). Övriga's slots 41 to 63 are no longer placed by any room and stay drawn.
Grafikkort's kit (23 Oct, `look_g.py`, in the town's dark industrial station look): 112 a workstation, 2x3 (a console bench with a monitor, a keyboard and a glass tower, the chair pulled in, a small fan aimed at the tower); 114 a test bench with a card in a bare board under a monitor, 2x2; 116 a rack of three cards with status lights, 2x2; 118 a burn-in cabinet, 2x2; 120 a stack of card boxes, 2x2; hangings 124 extinguisher, 125 heat warning, 126 and 127 the two halves of a temperature screen, 138 a pressure gauge on a riser off the wall's hot pipe, 139 vent, 140 an orange work light in a cage (the town's lamp), 141 a station clock, 142 the top of the stairs; floor decor 143 a temperature log and 148 an anti-static mat of 4x2 (no room places it for now). Grafikkort's slots 41 to 63 are no longer placed by any room and stay drawn.
Kylning's kit (23 Oct, `look_k.py`, the ice moon colony: the town's habitat colours, its own parts, not `furniture.py`'s): 112 the record bench (a lab console, a board with a pot of liquid nitrogen, a screen with a graph); 114 the coolant station; 116 a cryo chest; 118 an external radiator; 120 a rack of cooling parts; 122 Pastamannen's paste console, all 2x2; hangings 124 the habitat's round frosted window, 125 and 126 the two halves of a records screen, 127 thermometer, 140 the colony's badge, 141 an extract fan, 142 the top of the stairs, 143 a digital clock, 153 a high-voltage sign; floor decor 144 a rubber mat of 4x2 (placed in no room for now), 154 and 155 drifts of moon dust. The hazards `ov_vent` and `ov_pool` are drawn in `area_tiles.py`. Kylning's slots 41 to 63 are no longer placed by any room.
The hub's kits (23 Oct, one sheet an area since the sci-fi towns: `look_s.py` for Startsidan's white hologram city, `look_f.py` for Fyndtrådar's space station port; a slot both use is the same piece in each look). Startsidan: 112 a reading desk with a holo screen and binders, 114 the same with a plant, 116 an archive shelf of thread binders, 118 a lounge sofa (2x2 each); 126 a holo news stand and 127 a plant (1x1, a `props.csv` rectangle of 1x1 on a single block); hangings 156 window, 157 clock, 158 and 159 the two halves of the forum index, 172 a Like panel. Fyndtrådar: 114 a station desk with a screen and a plant, 144 a shelving unit of graphics cards and monitors, 146 cargo crates, 148 a checkout console, 150 a shelving unit of headsets and fans (2x2 each); 120 a display counter of boxed hardware, 6x2; hangings 156 a porthole, 157 a station clock, 173 a deal screen; floor decor 174 a shopping basket. Both: 152 a rug of 4x2 (in no room for now). The map no longer copies the hub's slots 16 to 19, 29 and 30, 35 and 36 and 41 to 63; they are as they were.
The outdoor map (23 Oct, `map_looks.py`, `tilesets_map.py`, `fronts.py`, `town_ground.py`, `town_signs.py`): no kit rows; the map's own sheet is redrawn, first in the physical look and then, the same evening, in a sci-fi look a section (`docs/ART-BIBLE.md` section 12.9, "The outdoor map"), slot by slot in the map's table below ("Overworld map"). Its new slots are each town's street lamp, 340 to 346 (the lanterns) and 356 to 362 (the posts), placed by `build_world.py` (`LAMPS`, `LAMP_TOP`) as two hangings on the north wall of each town, and each town's walls in 384 to 495.

The interactables in slots 31 to 36 (and `tile_ov_sign_crumb.png`) are things in the room since 23 Oct, drawn in fixed colours rather than slot letters so every area shows the same coffee corner, notice board and flip chart, eight colours a frame (`OBJECT_BUDGET`, also for those slots of every tileset).

Hub props: 41-44 post block, 45-48 quote block, 49 avatar slot, 50 reply box, 51 pinned note, 52 scrollbar. Hub decor: 53 divider, 54-55 divider ends, 56 quote chevrons, 57 avatar outline, 58 smiley, 59 bullets, 60 vote arrows, 61 reply arrow, 62 text caret, 63 push pin. Stationära props: 41-44 beige tower, 45-48 CRT, 49 floppy stack, 50 cable spool, 51 keyboard, 52 modem. Stationära decor: 53-58 ribbon cable (straight east-west, straight north-south, corners NE, NW, SE, SW), 59 loose floppy, 60 printout, 61 cable tangle, 62 coffee ring, 63 sticky note.

Animated slots hold their frames side by side, so a tile that animates uses two slots. The tileset image has no per-slot metadata: this table is the contract.

## Backdrops

`bg_<id>.png`, 320x180, in `assets/backdrops/`: the four battle backdrops and `bg_title_screen.png`. They are **painted** (`painted.IDS`): Lucid Origin pictures from the Leonardo connector, shrunk and snapped to at most 8 colours with a 2x2 Bayer dither, and the committed PNG is the source. They carry no plinth: battle code draws the shadow under each combatant. `battle_forum.png` serves Startsidan, Marknad and Fyndtrådar, `battle_stationara.png` serves Stationära datorer, `battle_hardware.png` Grafikkort and Kylning, `battle_ovriga.png` Övriga ämnen (`BattleArt.BACKDROPS`). In battle only the top right, the left middle and the gap between the two fighters show (the plates and boxes cover the rest), so keep those calm: `tools/backdrop_calm.py` is the hand pass that did it for `battle_hardware.png` (run it on the painted PNG from git history, not on its own output).

```
python3 tools/backdrop_prep.py raw.jpg prep.png --lift 0.6          # crop the letterbox, lift the levels, grow sky, darken text zones
python3 tools/leonardo_clean.py backdrop prep.png --palette ink,dusk,steel,mist,paper,sky,navy --dither --out assets/backdrops/bg_battle_forum.png
```

`backdrop_prep.py` exists because the connector's pictures come darker than a backdrop may be (Art Bible: steel or lighter) and sometimes with black bars. `--crop x0,y0,x1,y1` takes a 16:9 window of the source, `--lift` is a gamma (below 1 brightens), `--sky-top PX --stars N` stacks flat sky above a crop that came with bars, and `--ground PX --fade PX` and `--veil x0,y0,x1,y1,alpha,feather` lay soft ink behind text (a smooth ramp in the prep that the shrink turns into Bayer). The title uses both, so the menu, the prompt and the version string read. The exact commands for each backdrop, with their prompts, are in `docs/ASSETS.md`.

## Title logo

`title_logo.py` draws `title_logo` (160x48, the only baked text) from rectangles per letter, in 5 colours: a four-pixel stroke, a paper bevel on the top and left edges, an orange one on the bottom and right, a one-pixel maroon extrusion, chip pins under each letter and chip traces beside the tagline, then the ink outline. It is a redraw of an Ideogram lettering sketch and is not traced from any wordmark. Change the `LETTERS` and `TAG` rectangles and re-run `python3 tools/forge.py --only title_logo`.

## Font

`assets/ui/font_main.png`, 128x64, 16x8 cells of 8x8, 112 glyphs in the order of `character_ranges` in its `.import` (ASCII 32 to 126, å ä ö Å Ä Ö é É, ↑ ↓ ← →, … » « – ×), the last 16 cells empty. Glyphs are `.` and `#` in `font.py`; `#` renders pure white (255, 255, 255), the only non-palette colour in the project, because every use sets a palette colour as the font colour. The body is 5 px wide in cell columns 1 to 5 and the advance is 8 px: capitals rows 1 to 6, x-height rows 2 to 6, descenders to row 7, accents in rows 0 and 1. Accented capitals have 5-row bodies. The file replaces S1's placeholder at the same path with no import change (the placeholder generator, `tools/make_placeholder_font.py`, is gone so nobody overwrites the real sheet). The contact sheet sets sample text with it at 3x, 2x and 1x.

## UI parts

| File | Size | Holds |
|---|---|---|
| `spr_ui_dialogue_box_nine.png` | 24x24 | Nine-slice, 8 px border (`NinePatchRect` patch margin 8 on all sides). Lit mist rim top and left, steel inner line, 2 px ink shadow right and below, dusk fill |
| `spr_ui_nameplate_tab.png` | 24x16 | Speaker tab: left cap, 8 px middle to stretch, right cap (margin 8 left and right, none top or bottom). It has no bottom edge: place it so its last 3 rows cover the box's top edge (`TAB_OVERLAP` 3; 4 when it hangs below a box at the top, as `dialogue_box.gd` does). Flip it vertically when the box sits at the top |
| `spr_ui_dialogue_arrow_blink.png` | 16x8 | Two 8x8 frames: paper triangle, then empty. Toggle every 0.4 s |
| `spr_ui_cursor_idle.png` | 16x8 | Two 8x8 frames: paper triangle at x 1 and at x 2, the 1 px nudge toward the option |

The contact sheet assembles the box, tab, arrow, choices and cursor with the font at 1x and 36 columns, so the parts can be judged together.

Run 4 adds the HUD, the battle screen and the interact prompt:

| File | Size | Holds |
|---|---|---|
| `spr_ui_interact_prompt_bob.png` | 32x16 | Two 16x16 frames: paper speech bubble with a gold A button and a tail that points down at the target; frame 2 sits one row lower. Float it above an NPC or object and swap the frames every 0.4 s. The A is a control glyph, not text, so it needs no translation |
| `spr_ui_hud_panel_cap_l.png`, `_mid.png`, `_cap_r.png` | 8x16 | The 160x16 HUD band is `cap_l`, 18 `mid`, `cap_r`. Ink panel with a 1 px mist rim along the bottom (and up the right end of `cap_r`); the left cap only rounds the corner where it meets the screen. For a band at the bottom of the room, flip it vertically and move the content down 1 px, as `hud.gd` does |
| `spr_ui_hud_like_icon.png` | 8x8 | The Likes thumbs-up at (2, 8) in the band. `hud.gd` already loads this path |
| `spr_ui_hp_bar_cap_l.png`, `_cap_r.png`, `_empty.png`, `_fill_hi.png`, `_fill_mid.png`, `_fill_lo.png` | 8x8 | `HP[===]`: a bracket piece (one steel column, the last of `cap_l` and the first of `cap_r`), then 8 px cells, then the other bracket. Six cells give the 50x6 steel frame `hud.gd` builds with `HpBar`. A fill cell clips to any width, because its pattern repeats every 2 px. The state is told by pattern as well as colour: `fill_hi` lime, solid, above 50%; `fill_mid` gold with a dashed top edge, above 25%; `fill_lo` red with vertical stripes below. `empty` is the dusk tray |
| `spr_ui_focus_pips_empty.png`, `_full.png` | 8x8 | One FOCUS pip: a sky disc with a paper gleam, or the same ring hollow |
| `spr_ui_battle_menu_nine.png` | 24x24 | Nine-slice (margin 8) like the dialogue box but with a sky inner line, so the box that takes input stands out |
| `spr_ui_battle_plate_nine.png` | 24x24 | Nine-slice (margin 8) for the enemy and player plates: the dialogue frame with a 1 px shadow, so a plate sits close to the portrait |
| `spr_ui_intent_marker_idle.png` | 16x8 | Two 8x8 frames: the red `!` over the enemy portrait, bobbing 1 px |

The menu's cursor row is the run 3 cursor (`spr_ui_cursor_idle.png`), not a new part. The contact sheet assembles the HUD band in three HP states and flipped for the bottom, and a whole battle screen on the forum backdrop (plates, portraits, intent marker, bars, pips, message box, menu with the five labels from `locale/sections/battle.csv`, a hit spark and a Likes popup).

## Effects

`assets/fx/spr_fx_<id>_<anim>.png`, one strip of frames per effect: 16x16 with four colours at most, 32x32 with six. Play them at 12 fps.

| File | Frames | Holds |
|---|---|---|
| `spr_fx_hit_spark_burst.png` | 4 | Hit spark: small cross, star, big paper star with gold tips, scattered sparks. Play once over the target |
| `spr_fx_like_plus_pop.png` | 4 | The Likes thumbs-up (the HUD icon) rising 6 px, with a sparkle on the last frame. Digits are drawn with the font beside it |
| `spr_fx_pickup_glint_glint.png` | 4 | Four-point paper and gold sparkle that grows and shrinks. It has no ink outline, so it floats over any floor. Loop it over a pickup |
| `spr_fx_poof_poof.png` | 5 | Enemy poof: a mist puff that grows into a cloud, splits into puffs and scatters into specks. Mist with a paper lit edge and a steel shaded one, ink outline |
| `spr_fx_door_ripple.png` | 4 | Link door ripple, 16x16, centred on the door tile: sky rings spread out with a navy ring trailing each and thin into broken arcs. No outline, so it floats over the door and any floor. Play once on entering |
| `spr_fx_rankup_burst.png` | 6 | Rank-up burst, 32x32, centred on the 16x16 mascot (draw it 8 px up and left of the mascot's cell). A centre flash, then a ring of eight gold stars (paper core, orange tips) that opens, swells and scatters into sparks. The middle stays clear from frame 2 so the mascot shows. Ink outline; no frame touches the cell edge |
| `spr_fx_cheat_flash_burst.png` | 4 | Cheat-on flash, 32x32: tapering gold and sky rays round a paper core grow from 8 to 16 and reach the cell edge, then break into dashes. Original art, nothing of any logo. No outline: it floods the screen, so frame 3 hides the mascot behind its core, which is meant |
| `spr_fx_miss_popup_miss.png` | 6 | Missar malet popup, 32x32: a small bullseye at the lower right, and a red arrow with paper fletching and mist streaks flies in from the left, passes a few pixels above the target (which wobbles) and leaves. The Award icon and the words are drawn by the game. Ink outline, six colours |

## Items and Likes

`spr_item_<item_id>_icon.png`, 16x16, four colours, ids as in `data/items.csv` (`con_kaffe`, `con_spamfilter`, `col_forsta_gilla`, `col_diskett` so far). The Likes thumbs-up is `spr_like_likes_coin_icon.png` and the four-frame stage coin `spr_like_likes_coin_spin.png` (full, three-quarter, edge, three-quarter mirrored), both in `assets/items/` with the awards.

## Run 11: the consumable and gear icons

The first of three runs that draw what `data/assets.csv` still had undrawn on 20 Oct (the items, the UI and the effects; runs 12 and 13 follow). `RUNS[11]` lists the twelve ids. Each icon is 16x16 with four colours, ink counted, a 1 px ink outline and light from the top left.

| File (`spr_item_<id>_icon.png`) | Holds |
|---|---|
| `con_pizza` | LAN-pizza: a white box seen from above, a gold pie with red pepperoni and a 60 degree wedge gone |
| `con_ignorelista` | Ignoreringslista: a paper scroll with mist rolls, four blocked names and a red cross over them |
| `con_omstart` | Omstartsknapp: a round red button in a mist bezel with a paper reload arrow |
| `con_energi` | Energidryck: a tall sky can with mist rims and a gold lightning bolt |
| `chip_dualcore` | A mist chip with gold pins and two gold cores, its top right corner burnt away and sooted |
| `chip_quadcore` | The same chip, clean, with four gold dots |
| `chip_karnkraft` | A big chip with eight cores (3 by 3 without the middle), gold with a paper spark |
| `chip_intal` | A chip under a navy heat spreader with sky pins, and a square navy flag on a pole (the Intal shape) |
| `chip_amdo` | A chip under a red heat spreader with red pins, and a dashed paper coupon torn off at its corner |
| `chip_nvidja` | GrillForce Spis: a graphics card that is a stove, a forest hob with two fan-burners over a lime front, knobs and an oven door |
| `cool_orkan` | A tower cooler seen from the front: a mist fin stack and a big paper fan disc with four swirling steel blades |
| `psu_stabil` | A mist box with three steel vent slits and a gold label, a steel cable bundle leaving it for a gold plug |

The chips share `_chip_body` (a mist square, a lit top and left edge, a row of pins on every side), so the six read as one family and only the cap, the cores and the flag tell them apart. Where the colour budget has no room for a lit edge (the Intal chip, which needs navy and sky) the edge is left mist.

The game shows an item icon in two places: floated over a pickup in a room (`Art.item`, the pickups of `data/pickups.csv`) and, since this run, in front of the headline of a card in the bag, the market and the deal threads (`TradeScreen`, the card's `item` key). The contact sheet adds a block with every icon of the run as a pickup on the Startsidan, Marknad and Grafikkort floors.

## Run 12: the key and collectible icons, status icons, stars, market panel and button

The second of the three runs (see run 11). `RUNS[12]` lists the eight item ids and the four UI assets. The icons are 16x16 with four colours, ink counted; the UI parts follow the five-colours-a-frame budget.

| File | Holds |
|---|---|
| `spr_item_key_monsterkort_icon` | Monsterkortet: a huge graphics card from the front, a mist shroud with three steel fans, a gold stripe and gold edge teeth |
| `spr_item_key_kabel_icon` | Strömkabel: a steel cable coiled into a loop, its tail running to a mist plug with two gold prongs |
| `spr_item_key_garantibevis_icon` | Garantibevis: a paper certificate folded in three, small print, a turned corner and a red wax stamp |
| `spr_item_key_returkvitto_icon` | Returkvitto: a long paper receipt with a torn foot and a sky return arrow |
| `spr_item_col_flakt_icon` | Trasig fläkt: a square mist fan frame, three paper blades round a steel disc, the fourth gone, and a crack |
| `spr_item_col_kylpasta_icon` | Tom tub kylpasta: a flat squeezed-out tube with a sky label stripe, its cap lying beside it |
| `spr_item_col_bannhammare_icon` | Bannhammaren: a small gavel with a brown head, a red band at each end and a sand handle |
| `spr_item_junk_guldkabel_icon` | Guldkabeln Järv 3000: a gold-plated cable loop with an orange underside and a paper price tag |
| `spr_ui_status_icons_<tilt,lagg,overclocked,reflect,blocked>` | The five battle status icons, 8x8, one file each (see below) |
| `spr_ui_stars_<full,empty>` | The seller's rating star, 8x8: gold with a glint, or the same shape hollow (mist outline on dusk) so the count reads by shape |
| `spr_ui_market_panel_nine` | 24x24 nine-slice with 8 px margins: the dusk panel with a sand rim and a brown line inside, the Marknad's own frame |
| `spr_ui_button_<up,down,disabled>` | 24x16 nine-slice buttons with 8 px caps: raised, pressed and greyed |

What the game shows: the item icons float over a pickup in a room (`col_flakt`, `col_kylpasta`, `col_bannhammare` are pickups) and head the card in the bag. The stars follow the seller's line of an annons or a deal thread card (`TradeScreen`, the card keys `stars` and `stars_line`), and the market panel is the frame of the Marknad and the deal threads (`TradeScreen.open(..., market := true)`; the bag keeps the dusk frame). `npc_marknad_card_stars` is now the label only (`Stjärnor:`), the icons are drawn after it. A headline that the item icon pushes into the type beside it (`Guldkabeln Järv 3000` and `Samlarobjekt`) moves the type to the first line under it.

The status icons are the battle's: the file names are `spr_ui_status_icons_<id>.png` for the ids `tilt`, `lagg`, `overclocked`, `reflect` and `blocked`. The battle plates show them (`BattleArt.status_icon`): the enemy's line has the icon before its text (`overclocked`, `reflect`, `blocked`; Spambotten's copies have none), and the mascot's Tilt and Lagg are two icons after his name, words only while an icon is not drawn. The buttons are the answers of the Marknad's questions (`DialogueBox`, `Trade._ask_actions`): the one under the cursor is `down` with gold text, the others `up`, a dimmed one (Pruta when the listing cannot be haggled) `disabled`; the rest of the menus are still text rows. The contact sheet adds a block with the item icons as pickups and a mock of the market panel (a list, a card with the item icon and stars, buttons and a battle plate with the five status icons).

## Run 13: the market row, member avatars, explosion and the 32 px awards

The last of the three runs. `RUNS[13]` lists `market_row`, `avatar_member`, `explosion` and the five `_big` awards.

| File | Holds |
|---|---|
| `spr_ui_market_row_<row,row_sel>` | 24x16 listing row of the Marknad: an 18 px well (ink, in a steel rim, or an orange one when selected) for the item icon, then a body of which columns 18 to 23 are repeated to the width wanted: a steel line under the row, or a brown bar with a sand line above and below. Colours: 0, 2, 9, 5, 6 |
| `spr_ui_avatar_member_<a1..a6>` | Six 16x16 member pictures in an ink frame, four colours each: a smiling member with brown hair, a cat, a penguin, a coffee mug, a toadstool, a member in sunglasses. None of them says what kind of seller it is |
| `spr_fx_explosion_boom` | The boss's death blast, 32x32, six frames at 12 fps: a gold and paper flash, a fireball (paper core, gold heart, orange body, red edge), the widest lumpy cloud, the cloud burning out round a dark red ring, drifting maroon and red embers, and the last sparks. 1 px ink outline, 6 colours (ink, paper, gold, orange, red, maroon); no frame touches the edge of its cell (the forge asserts it) |
| `spr_award_<toppklass,utmarkt,bra_produkt,missar_malet,undvik>_big_icon` | The five badges at 32x32 (`awards.py`). Run 13 drew them from the 16 px ones with shape code. Since 26 Oct they are Dennis's Leonardo picks redrawn by hand (docs/ASSETS.md, "Leonardo assets"): a plate built in code (`_disc`: ink outline, a flat 2 px paper rim, the plate with a shaded crescent on its lower right) and a glyph grid with its own ink outline: a chunky paper star on orange, two thumbs-up (a sky hand behind on the upper right with its wrist hidden, a paper hand in front on the lower left) on navy, one paper thumb on dusk, three ink rings with an orange bullseye and a red arrow in it whose feather strokes poke out of the plate, and the thumb turned over on red. Six colours at most, ink counted |

The thumb is one 17x18 grid (`THUMB_UP` in `awards.py`) that Bra produkt draws as it is and Undvik draws turned over; Utmärkt draws a smaller hand (`THUMB_SMALL`, 14x14) twice, the one behind in sky with its cuff cut off.

What the game shows: the explosion plays over a defeated boss (`StageBoss._paint_blasts`: three blasts, on the middle of the body and a little to each side, starting 0, 0.25 and 0.45 s after the last hit, while the boss blinks out for `BOSS_DEFEAT_SEC`). The avatar sits beside the grade badge on the card of an annons and of a deal-thread post of a member (`TradeScreen`, the card key `avatar`; the seller's avatar is a column of `data/sellers.csv`, scattered over the archetypes on purpose, and the clerks of the Dagens fynd threads have none). The market row is the list of Marknad's boards and the retailers' threads (`TradeScreen.open(..., strips := true)`): four rows of it in the panel, the strip repeated to 288 px, the item icon in the well, the title and the price; the row under the cursor is `row_sel` and stands in for the cursor arrow. The shown award is left to the card (a 28 character title, a three digit price and a 16 px badge together are wider than the panel); the contact sheet shows the row with it. The 32 px awards are the badge in the top right corner of a boss stage's clear card (`StageHud._show_badge`, the clear's grade: Toppklass, Utmärkt, Bra produkt or Missar målet) and the reveal over the list after a Marknad purchase (`TradeScreen.show_reveal`: the grade that arrived, Undvik for a scam, nothing for a bot). `BattleArt.award(tier, true)` loads them. The Dagens fynd board, the sell spot, the bag, the ending and the quest log have no use for them yet.

## Mascot jacket (run 14)

Swec-gubben wears a suit jacket in every frame of `swec_ov` (15) and `swec_side` (9), still four colours: ink, sand, paper and steel. Jacket and trousers are one steel suit (the run 2 pick of steel over dusk, which vanished on dusk floors). The shirt shows as a paper V under the chin and the tie is ink, which replaces the steel tie of run 2: a steel tie on a steel jacket would disappear, ink reads on the jacket and on the paper.

| View | Torso |
|---|---|
| Front (`idle_d`, `walk_d`) | Three rows under the unchanged head: a paper collar between steel lapels, two paper edges round the ink tie knot, the tie hanging to the hem. The passing frames lose the last row, as before, so the tie bobs |
| Back (`idle_u`, `walk_u`) | Steel jacket with a 2 px paper collar at the nape |
| Profile (`idle_r`, `walk_r`) | Steel jacket, the shirt as a paper edge at the front and the ink tie below it |
| Stage profile (`swec_side`) | A steel body with the paper shirt on the front column and the ink tie beside it; in the run frames the tie lifts and streams back as ink pixels over the jacket |

The head rows never change, so the face does not jitter. The battle portrait `swec_battle` is untouched (the 64x64 battle sprites replace it). `python3 tools/forge.py --run 14` writes the 12 PNGs and a contact sheet with the mascot on the dusk, brown, ink and steel floors; it replaces the old `--legs` sheet, which compared three trouser options that no longer exist.

## Run 6: the profile mascot, the stage enemies and the last battle foes

`RUNS` in `forge.py` maps a run number to asset ids. Runs 1 to 5 were 12-row slices of `data/assets.csv`; run 6 is picked by what the merged modules load by name and fall back from (the code stand-in is replaced by the PNG with no code change), so it is a table.

| File | Size | Holds |
|---|---|---|
| `spr_player_swec_side_{idle,run,jump,fall,stomp,hurt}.png` | 16x16 (`run` 4 frames) | The mascot in profile, facing right (the stage flips for west). Bald head with a round lens and a nose, tie that flaps in the run frames, and (from run 14) a steel jacket and trousers like the overworld. `jump` has the legs tucked, `fall` splayed with a glint on the lens, `stomp` has the feet together and a speed line, `hurt` leans back with the glasses pushed up the dome and an open mouth. Four colours |
| `spr_npc_grindvakten_idle.png` | 16x16, 2 frames | Grindvakten: steel helmet with an orange crest, stern face, arms crossed, the huge monitor against his side and the tiny gate by his boots. Frame 2 sags 1 px and the screen flickers |
| `spr_enemy_{troll_whiner,bot_scalper,fan_nvidja}_{idle,hurt}.png` | 32x32, `idle` 2 frames | Gnällspiken (pale hunched troll under a rain cloud), Skalpbotten (slim robot with a gold price-tag head and a sack of parts) and the Nvidja fanboy (green cap and scarf, a swallowtail flag, chin up). Six colours each. These replace `BattleArt.FOE_COLORS` |
| `spr_enemy_<id>_st_{walk,act,hurt}.png` | 16x16, `walk` 4 frames, `act` 2 | The stage enemies (`troll_bait`, `troll_pedant`, `troll_whiner`, `bot_spam`, `bot_scalper`). Whiner and Spam have no `act`. They face right. None uses steel, because the stage walls and floors are steel; Spam is mist, paper and red, Skalp brown, gold and mist, Pedant dusk, violet and gold, Bait forest, lime and paper, Whiner dusk with sky and mist |
| `bg_battle_hardware.png`, `bg_battle_ovriga.png` | 320x180 | Battle backdrops for Grafikkort and Kylning (heatsink fins, radiator tubes, a thin orange accent band) and Övriga ämnen (the dim lair with speech bubbles, a violet band and gold sparks). Seven colours each, and the bottom 64 px stay quiet under the message box |

The contact sheet adds two context mocks: the mascot and the five stage enemies on a steel wall with a dusk floor (4x, enemies mirrored, a gold ruler for scale), and four battle panels with the new foes on the new backdrops.

Not drawn yet and still code: the boss sprites, the `st_*` tiles and tilesets, `boss_pips`, `life` and `heat_meter`. They need S7 to load them by name first (`stage_art.gd`, `stage_bosses.gd`).

## Run 7: the area tilesets and what stands in the rooms

Run 7 is also picked by what the game shows as a placeholder. `ts_ov_marknad.png`, `ts_ov_grafikkort.png`, `ts_ov_kylning.png` and `ts_ov_ovriga.png` replace the Startsidan tiles that those areas borrowed, so `Art.TILESETS` finds them with no code change. They use the same 64-slot layout as the hub and Stationära sets (the slot table above): the shared tiles 0 to 40 baked in the area's accent, then twelve props and eleven decor tiles of their own. `ts_ov_stationara.png` is rebaked with the boss link in slots 37 to 40.

| Set | Props 41-52 (two 2x2 blocks, then four singles) | Decor 53-63 |
|---|---|---|
| Marknad (M) | 41-44 striped market stall, 45-48 crate stack, 49 brass scale, 50 cash box, 51 price-tag flag, 52 parcels | 53 bunting, 54-55 bunting ends (post left, post right), 56 price tag, 57 coin, 58 receipt, 59 tape roll, 60 sold sticker, 61 flyer, 62 bubble wrap, 63 cardboard scrap |
| Grafikkort (G) | 41-44 graphics card with two fans, 45-48 heatsink tower, 49 case fan, 50 PCIe slot, 51 power connector, 52 hot vent wall | 53-56 PCB trace (east-west, north-south, north-east, south-west), 57 heat shimmer, 58 scorch mark, 59 solder blobs, 60 screw, 61 spark, 62 thermal paste, 63 RGB LED strip |
| Kylning (K) | 41-44 radiator, 45-48 coolant reservoir, 49 fan, 50 pump, 51 voltage warning sign, 52 tube coil | 53-56 coolant tube (east-west, north-south, north-east, south-west), 57 coolant puddle, 58 frost, 59 warning tape, 60 zip tie, 61 drips, 62 fitting, 63 temperature probe |
| Övriga (O) | 41-44 two crossed-out doors, 45-48 bin of random things, 49 bait barrel, 50 signpost, 51 gaming chair, 52 rope coil | 53 typing bubble, 54 question bubble, 55 big question mark, 56 banana peel, 57 sock, 58 confetti, 59 floor crack, 60-61 cobweb (north-west, south-east corner), 62 rubber duck, 63 doodle |

Only the four corner and straight pieces named above exist for traces and tubes, because a decor tile cannot be rotated. Props and decor are drawn with literal palette digits, since each of these sets bakes for one area. Props and decor are placed in the rooms by `data/props.csv` (a prop on a `#` tile of the room's grid, decor on a `.` or `Z` tile; `tools/check_props.gd` checks it). Neither Marknad room has a 2x2 `#` block, so the market stall and the crate stack (41 to 48) are not placed.

Tiles looked up by name (`tile_<id>.png`, area-independent) in `assets/tiles/`:

| File | Frames | Holds |
|---|---|---|
| `tile_ov_boss_link.png` | 4 | Boss link in the top wall of the last page of a thread: the section link door's grammar (button, arrow, underlined text) in red, with the rim pulsing maroon, red, paper, red. It is also in slots 37-40 of the D, G, K and O sets, where `Art.tile` finds it first |
| `tile_ov_shop_annons.png` | 2 | Annonstavla: a brown frame round a cork board with three pinned ads and orange price tags that flutter |
| `tile_ov_shop_sell.png` | 2 | Sell spot: a desk with a small scale, an open crate of coins and a coin that hops |
| `tile_ov_vent.png` | 3 | Hazard vent (K2): a slatted floor grille glowing orange, with steam that rises higher each frame |
| `tile_ov_pool.png` | 3 | Hazard pool (K3): spilled coolant with a dashed orange and ink warning edge and a ripple that widens |

NPCs, 16x16 with two idle frames in `assets/characters/`: `spr_npc_overklockaren_idle.png` (K1: orange frizz, frosted goggles, a thermos), `spr_npc_unet_idle.png` (F3: apron, clipboard, a tower of parcels) and `spr_npc_webhallon_idle.png` (F2: red cap and vest, megaphone, price tags that flash). Eljätten, Inkomplett and NetOffNet clerks (rows 56 to 58) are not placed in any room yet and are left for a later run, as are the Fyndtrådar deal posts and the Dagens fynd board (rows 73 and 76 to 80).

The contact sheet adds a real room of each area from `data/rooms` drawn from its baked set: M1, G1, G3, K1, K2, K3, O1 and O3, with the boss link, the Marknad boards, the hazards, the room's NPC and a scatter of props and decor.

## Run 8: the boss stages

The S7 thread wires the stage art by asset-list name (`StageArt`, `stage_boxes.csv`, the `art` part of `check_s7.gd`), so run 8 takes the boss and stage rows in the order the stages need them. Boss strips are in `assets/foes/`, stage tiles and sets in `assets/tiles/`.

Bosses, 32x32, six colours for the whole asset with the ink, **facing left** (the stage mirrors a boss only when it turns right), feet on the bottom row (the stage anchors a boss bottom middle). The `idle` silhouettes, outline included, are held to `data/stage_boxes.csv` by `check_s7.gd -- art`: Beigetornet 28x32 (box 28x30), GrillForce 31x31 (30x22) and Glödvolt 32x32 (30x28).

| File | Frames | Colours | Holds |
|---|---|---|---|
| `spr_boss_boss_beige_{idle,telegraph,ram,dazed,hurt}.png` | 2, 1, 2, 2, 1 | ink, sand, paper, brown, steel, red | Beigetornet, a beige tower case seen from the front with a side panel, two floppy-drive bays for angry eyes (red LEDs) and a grille for teeth. The fan on the top is the weak point: a dark well with a paper hub, and a white blur (then a slant) while it is dazed, when the eyes are crossed out and stars circle it. `idle` blinks, `telegraph` leans back with the bays glowing red, `ram` leans forward with speed streaks, `hurt` flashes paper |
| `spr_boss_boss_gpu_{idle,hot,throttle,hurt}.png` | 2, 2, 2, 1 | ink, dusk, mist, orange, red, sky | GrillForce Ugn 9000, a flat triple-fan card on two stubby legs, the I/O plate toward the mascot. The fans are its eyes: heavy lidded and smug in `idle` (orange LED strip and slits), wide open under angry brows in `hot` (red, the second frame a fast blur), half shut and blue in `throttle`, crossed out in `hurt`. Steam is drawn without an outline |
| `spr_boss_boss_psu_{idle,lane,vent,core,hurt}.png` | 2, 2, 2, 1, 1 | ink, dusk, steel, orange, gold, mist | Glödvolt 850, a scorched box with a fan-grille eye, a sooty vent for a mouth, three swollen gold capacitors on top and cable tentacles with gold plugs. `lane` lights the eye and the floor under it with the plugs on the ground and sparks, `vent` has the right capacitor popped and smoke over it, `core` opens the hatch (the glowing bar where the mouth was) |

Stortrollet (48x48) is in run 9.

Stage tiles, 16x16, drawn once in slot letters and written twice: as `tile_st_*.png` baked for Startsidan (the stage reads them second) and into the first 26 slots of the four stage tilesets `ts_st_beige.png` (D), `ts_st_gpu.png` (G), `ts_st_psu.png` (K) and `ts_st_troll.png` (O), 256x48, which it reads first:

| Slots | Holds |
|---|---|
| 0-15 | Ground by neighbour mask (N 1, E 2, S 4, W 8, set when that neighbour is ground): a dusk plate with an ink edge on every open side, a lit rim and an accent stripe on top, a shade inside the right and bottom edges. Every set has its own plate pattern: drive bays (B1), heatsink fins (B2), a cracked casing with embers (B3), a quote box with its bar (B4) |
| 16-18 | One-way plate, left end, middle, right end: a thin riveted plate in the top five rows |
| 19 | Floor spike strip: four tall teeth with red tips and an ink outline so they read on the steel wall |
| 20-23 | Checkpoint, a bookmark flag on a post: grey and drooping (idle, 2 frames), gold and waving (active, 2 frames) |
| 24-25 | Exit, a link door: shut (a grey gate under a red light) and open (the rim in the stage accent, the arrow and the underlined link text) |
| 26-47 | Blank. The S7 code reads no area hazards or decor in a stage (its README table and `stage_art.gd` agree), so there is nothing to draw |

The stripe and the open exit use the stage's accent, the colour of the code's backdrop band: sand (B1), orange (B2), gold (B3, a literal digit because K bakes its accent navy) and violet (B4). The strips `tile_st_ground.png` (16 frames by mask), `tile_st_oneway_{l,m,r}.png`, `tile_st_spike.png`, `tile_st_checkpoint_{idle,active}.png` and `tile_st_exit.png` are the plain version (four rivets) baked for the hub.

The steam, the smoke, the sparks and the stars around a boss are drawn without an outline on purpose (the forge notes them as silhouette pixels without ink). `forge.py` notes nothing else.

The contact sheet adds each stage tileset on a steel wall and a stage window in the code's own look (steel wall with dusk ribs and the accent band): ground by mask, a pit, a raised block, a one-way plate, spikes, both checkpoints, the exit shut and open, the mascot and the boss.

The last two HUD parts of the stages, `boss_pips` and `heat_meter`, are in run 10.

## Run 9: Stortrollet, the things in the stages and the stage life

The rest of the stage art but two HUD parts (rows 72, 89 to 96, 132, 136 and 137 of `data/assets.csv`; the plan splits the last 30 files over runs 9 and 10). The stage loads every file by its asset-list name (`StageArt`, GDD-tech section 14 "Art"), so each shows up in the game with no code change, and `check_s7.gd -- art` holds the boss to its box.

`boss_troll` is in `bosses.py`, **48x48, facing left**, eight colours for the whole asset with the ink: dusk, violet, lime, forest, gold, red and paper. A huge troll in a violet hoodie on a gaming chair, a cracked gold crown over the hood, an innocent little smile and pink cheeks; the chair's casters are the feet on the bottom row. The idle silhouette is 43x44 with the outline (box 36x44): the chair and the crown reach past the box, as the hit boxes note says.

| File | Frames | Holds |
|---|---|---|
| `spr_boss_boss_troll_idle.png` | 2 | The second frame sinks 1 px and blinks |
| `spr_boss_boss_troll_throw.png` | 3 | The three frames of the 0.3 s throw: the arm up at (8, 13), where the coin leaves the hand (`start = position + (-16, -34)` in `stage_bosses.gd`), the arm out left, the arm coming down |
| `spr_boss_boss_troll_taunt.png` | 1 | The roar when the spam wall comes: both fists up, the mouth wide open |
| `spr_boss_boss_troll_hurt.png` | 1 | The flinch: crossed-out eyes, the head knocked aside, the crown knocked up |

The things in the world are in `stage_hazards.py`, 16x16 strips the stage loads as `tile_st_<id>[_<anim>].png`, literal palette digits (so every area bakes them alike), five colours a frame at most:

| File | Frames | Holds |
|---|---|---|
| `tile_st_steam_jet_{off,warn,on}.png` | 1, 2, 4 | The emitter, a floor tile (lit rim, orange stripe, plate) with a louvred vent: steel bars when shut, glowing orange bars and puffs over the rim when warning, a vent full of steam with a stem through the rim when blowing. The plume above is still the code's |
| `tile_st_moving_platform_{l,m,r}.png` | 1 each | A slab with a lit top and a sky stripe and a gold cog turning under it, one cog to a tile; the slab is the tile's top nine rows, the physics rect is the whole tile |
| `tile_st_undvik_coin.png` | 4 | The bait coin: the Likes coin turned over and painted red, a thumbs-down of the same shape and size, with the same four-frame turn. Shape and colour both tell it from a Like |
| `tile_st_floppy.png` | 4 | The rolling floppy: a navy square with a mist shutter and a paper label that tumbles on its corners, turned 0, 22, 45 and 67 degrees with its lowest point on the floor |
| `tile_st_spam_wall.png` | 4 | One segment of the wall: a boxed envelope with a mist flap and a red banner whose paper dashes march 2 px a frame. The outline is the same in every frame, so two segments stack in any phase |
| `tile_st_ruler.png` | 2 | Besserwissern's ruler, flying right: a gold rule with ink ticks, level and then turned a quarter |
| `tile_st_capacitor_{idle,popped}.png` | 2, 1 | A navy can with a swollen mist top that bulges more on the second frame and leaks an orange bead; popped it is open and scorched with smoke over it |
| `tile_st_lane_{idle,spark,burn}.png` | 1, 2, 2 | One 16 px tile of the lane, standing on the floor line: a dull plate; the plate glowing with gold sparks; a strip of flames up to 10 px (the lane's box). Both burn frames end at the same height on both edges, because adjacent tiles show different frames |

`fx.py` has the two effects the stage loads from `assets/fx/`: `spr_fx_fire_flame.png` (4 frames, three tongues of flame, red, orange and a gold core, with an ink outline) and `spr_fx_heat_shimmer_wave.png` (4 frames of dotted wavy lines, mist and orange in turn, the 2x2 dither the Art Bible allows heat shimmer; the wave is 16 px long so tiles join and the frames loop). `ui.py` has the stage life, `spr_ui_life_{full,empty}.png` (8x8): the mascot's head with steel lenses and a smile, and the same head in dusk with a steel outline when the life is gone.

The contact sheet adds a window of the things at 1x (the steam jet in its three states with a plume like `StageArt.draw_steam`, a platform, the lane in its three states, the floppy's four turns, the spam wall, the capacitors on a plate, the Undvik coin over the Likes coin, the ruler, a flame, the shimmer and the lives) and the stage window of `st_troll` now has Stortrollet in it.

## Run 10: the stage HUD parts, three clerks, the Fyndtrådar tiles and the Voltpryl

The last stage files and the overworld leftovers (rows 56 to 58, 73, 76 to 80, 133, 134 and 146 of `data/assets.csv`). With it every file the stage loads is drawn. The 12 rows are batched by where they show: the two HUD parts, the three NPCs, the six Dagens fynd tiles and the one item.

`ui.py` has the stage HUD parts, 8x8, five colours a part at most, steel outlines because both sit on dark ground (the ink band at the top, the dark ground strip at the bottom right):

| File | Frames | Holds |
|---|---|---|
| `spr_ui_boss_pips_{full,empty}.png` | 1 each | The boss's hit pips: a pip left is a lit red bead with an orange glint and a maroon underside, a pip hit is a hollow steel ring over a dusk tray, so the state is in the shape and not in the hue alone |
| `spr_ui_heat_meter_cap.png` | 1 | The gauge's cap, a small flame (red, orange, gold), so the gauge says what it measures |
| `spr_ui_heat_meter_{empty,cool,hot,throttle}.png` | 1 each | The cells, drawn like the HP bar: a steel frame on rows 1 and 6 round a 4 px tray. `empty` is the dusk tray; the fills `cool` (gold over orange, smooth), `hot` (a row of red flames with orange tips over a maroon base) and `throttle` (sky and navy in level stripes) differ in pattern as well as hue. `StageHud` clips a fill cell from x 0 to any width, so the patterns repeat every 2 or 4 px |

`npcs.py` has the three clerks the plan says double as post avatars (no room places them yet), 16x16, four colours for the whole sprite, a 2-frame idle that sags 1 px:

| File | Holds |
|---|---|
| `spr_npc_eljatten_idle.png` | A green vest two sizes too big over a paper shirt and a grin that takes up half the face, holding out a brochure that lifts on the second frame. Ink, sand, forest, paper |
| `spr_npc_inkomplett_idle.png` | An orange shirt, a mist till carried in both arms and a loose cable hanging from the pocket that swings on the second frame. Ink, sand, orange, mist |
| `spr_npc_netoffnet_idle.png` | A navy polo, a steel headset with the microphone at the mouth, a coil of cable on the chest and half-shut eyes over shadows that shut on the second frame. Ink, sand, navy, steel |

`area_tiles.py` has the Dagens fynd tiles of F1, looked up by name (`tile_<id>.png`, no slot letters), five colours a frame at most, placed by `data/objects.csv`:

| File | Holds |
|---|---|
| `tile_ov_board_fynd.png` | The Dagens fynd board: a steel frame with a lit rim round a paper list of three deals, each a line of small print with a gold price tag; the tags take turns to glint. Not the Marknad board (brown cork with big ads) |
| `tile_ov_shop_deal_unet.png` | A stack of two taped parcels with a label, the top one leaning, and a clipboard with a gold clip |
| `tile_ov_shop_deal_webhallon.png` | A gold megaphone on a steel stand that jumps as it shouts, with a red price tag on each side that flash in turn (a lit tag is gold) |
| `tile_ov_shop_deal_eljatten.png` | A green banner with a gold warranty seal and lines of print, its hem swaying, over a brochure rack with leaflets, one of them pulled up on the second frame |
| `tile_ov_shop_deal_inkomplett.png` | A mist till with an orange display of ticking digits, a block of keys and an orange drawer, and a loose cable on the floor beside it |
| `tile_ov_shop_deal_netoffnet.png` | A steel headset on a navy desk mat, a sky light blinking on one ear cup, and two loops of cable tangled on the mat |

`items.py` has `con_voltpryl` (`spr_item_con_voltpryl_icon.png`, 16x16, ink, mist, gold, orange): a mist battery pack with a gold label and a dark bolt on it, two terminals with bare orange wires leaning out, a gold spark between them and a corner burnt away and blackened. Its row (146) comes from the Överklockaren Voltpryl pull request; nothing draws the icon yet, and the bag, the pickup float and the battle's item list load `spr_item_<id>_icon.png` by item id.

The contact sheet adds the stage HUD parts on the ink band and on the dark ground strip (the gauge cool, hot, full and throttled), and F1 from the hub tileset baked for the F area, with the board, the five posts and their clerks in front of them (the clerks are there for the preview only).

## Run 15: the world map tileset

The overworld is one scrolling map, `MAP` (60x44), and it has its own sheet, `ts_ov_map.png` (256x512, 16 slots to a row, thirty-two rows since the sci-fi map of 23 Oct, twenty-four since A5), named by the `tileset` column of `rooms.csv`. It keeps the slot contract above, so `Art.SLOTS` stays one table; the five tiles the map adds (`ov_road`, `ov_tangle`, `ov_barrier`, `ov_door_building`, `ov_sign_door`) are in it now, and the other sets leave those slots empty and fall back to `tile_<id>.png`. Two assets in `tilesets_map.py`: `ov_map` and `ov_sign_crumb` (a `tile_` file, because the crumb stands in the pinned threads, which draw from their own area sheets).

| Slots | Holds |
|---|---|
| 0-15 | The wall autotile between the towns, dark server racks since the sci-fi map (23 Oct): slate tops in rows between ink aisles with a vent and a status LED; with the town or the road south of it, a face of dusk drive slots with green and blue LEDs on an ink foot; any other open side a lip, lit on the north and west (`map_looks.autotile`). Eight colours a frame |
| 16-19 | The map's own floor, where a field is not a town's paving: since the sci-fi map a dark grid (dusk with slate lines on the foot and right, a steel node, a navy bit) |
| 29-30, 35-36 | The pickup base and the help post from `tiles.py`, as every set has them (the help post on Startsidan's square) |
| 41-63 | Blank since 23 Oct: no prop or decor of the map uses them (the hub's copy is gone, so the hub set can change these slots) |
| 20-28, 31-34, 37-40 | Blank: doors, lock, Kaffemaskin, news board and boss link are not used on the map |
| 64-111, 112-123, 128-139, 144-155 | The town fronts, a kit of four columns by three rows each, read row by row: S 64, M 68, F 72, D 76, G 112, K 116, O 120. Column 0 is the left end, 1 the door piece, 2 a middle piece that repeats and 3 the right end; the map loader assembles a small (`0,1,3`), medium (`0,1,2,3`) or large (`0,2,1,2,2,3`) front from them (`RoomData.FRONT_COLUMNS`), so every motif is drawn to fit side by side (`fronts.py`) |
| 124-127 | `ov_road`, four variants picked by tile position: since the sci-fi map a data lane, dusk plates with a navy joint on the top and left and a few bits of data (an azure dash with a sky head), different on each variant; no edges (the walls draw them) |
| 140-141 | `ov_tangle`, two variants: since the sci-fi map a snarl of network cables on ink, sky and lime along and red across, each with an ink side, the first coming back over the one across. Each cable meets the tile edge at the same row or column on both variants (the second bends them the other way), so a field has no seam |
| 142 | `ov_barrier`: a red and paper striped bar on two splayed metal legs with an orange lamp, in an ink contour (`trestle`). Each barrier tile is a whole trestle, so a pair reads as a barricade whether the road runs along or across it |
| 143 | `ov_door_building`: since 23 Oct the light in the ground before the door (a sky line over an azure one); the door itself is drawn in the front, at x 3 to 12 of the door column to row 46 |
| 156-157 | `ov_sign_door`: a holo terminal on a slate pole, an azure frame round a navy screen with the thread's title as an ice line and two lines of sky print; both frames the same. `RoomView` draws the road under it when it stands in a street |
| 160-171, 176-187, 192-203 | The two landmark halls, 6x3 tiles of their own read row by row, the door at the third column of the bottom row: `hall_d` (Beigetornet's hall, slots 160 to 165 on the top row, 176 to 181 and 192 to 197 below) and `hall_o` (Stortrollet's hall, 166 to 171, 182 to 187, 198 to 203). `RoomData.LANDMARK_BASE` names the first slot |
| 172 | `ov_door_boarded`: three red light bars between two slate emitters with a no-entry sign over the door tile of a locked house (laid in place of `ov_door_building`) |
| 173-174 | `ov_sign_closed`: the closed notice beside a locked house, a red holo panel with hazard stripes over a line of print on the door sign's pole; both frames the same |
| 175 | `ov_barrier_stub`: a stub road's gate, the barrier's trestle in orange and ink stripes with a red lamp and a notice (`locked_road`), not the boss barrier |
| 256-311 | A5, the town ground: eight 16x16 tiles for each town, S from 256, M 264, F 272, D 280, G 288, K 296 and O 304 (`town_ground.py`). Since the sci-fi map (23 Oct): paper tiles with aqua nodes, brick herringbone at night, a mist deck, a motherboard, slate diamond plate, pewter moon dust, black with a plum grid. Six plain variants and two with a feature (a holo pad, a puddle, a lime guide, a chip, a warning light, a crater, a lilac diamond), each a function of the pixel's place modulo 16 so tiles meet without a seam; `RoomView` picks one by the tile's position and takes the strip of the town the tile lies in (`Art.ground`) |
| 312-339 | A5, the town signs: four cells for each town, two frames of 2x1 tiles (frame 0's left and right half, then frame 1's), S from 312, M 316, F 320, D 324, G 328, K 332 and O 336 (`town_signs.py`). One detail of each moves: an unread dot blinks, pennants sway, a price tag swings, an LED blinks, fans turn, bubbles run, a question mark bobs. `data/town_signs.csv` hangs them on the north hedge; no text is drawn. Since 23 Oct the picture is on a plate on two posts (`plate`, rows 3 to 10 and columns 3 to 28) in the town's family of look (a holo screen for S, D and O, a steel panel for F, G and K, a board with a neon tube for M) and a cell holds eight colours |
| 340-346, 356-362 | The street lamps (23 Oct), one a town in the order S M F D G K O, 16x32 in two cells: the top (340 on) and the post under it (356 on); `map_looks.LAMPS` draws them: a white post under an aqua ring, Marknad's lantern, a light panel, a holo orb, a caged work light, a beacon mast, a rod of violet light. Both cells are hangings in `props.csv`: the post on the face of a town's north wall, the top on the wall tile above it |
| 347-355, 363-383, 496-511 | Free |
| 384-495 | The walls of each town (the sci-fi map, 23 Oct), 16 frames each in the mask order of slots 0-15: S 384 (white blocks with an aqua seam), M 400 (the box hedge at night), F 416 (hull plates over a bulkhead with stars), D 432 (beige PC towers), G 448 (gunmetal with a hot pipe and hazard stripes), K 464 (frosted crater ridges), O 480 (black blocks with violet light). `RoomView` draws a wall tile within two tiles of a town's rectangle from its town's strip (`RoomData.wall_town_at`, `Art.town_wall`) |
| 208-210, 224-227, 240-242 | The open-lot kit, since the sci-fi map a building slot of dusk deck behind a fence of light (slate emitters, sky beams): the back fence (left, middle, right), the middle row (left fence, deck with a holo board and a plus, deck with two cargo boxes, right fence) and the front fence; `props.csv` lays them over each plot's footprint, three or four tiles wide |

**The interior skin (A5, `interiors.py`).** A house's inside repeats its front, so each interior set carries a skin beside the plain wall and floor. The wall autotile keeps the contract (mask N=1 E=2 S=4 W=8, a set bit for a solid neighbour): a wall with floor to its south (mask 11 on the north side of a room) is the FACE, the front's look seen from the inside, one tile that repeats every 16 px (Marknad's awning over a shelf, Stationära's drive bays, the hub's notice wall in the town's accent, Grafikkort's heatsink over a red board, Kylning's pipe over a radiator, Övriga ämnen's tent over cardboard); every other tile is the FILL, the town's wall material, with an ink contour and a lit lip along each open side (a north lip only where the south side is solid, because the face has its own top); so the 16 frames are 12 different pictures. The four floors are the town's ground indoors (Marknad planks, Stationära carpet, dusk slabs, plates, litter). *Since 23 Oct* Stationära's skin is the first in the look of the physical forum (`interiors.NEW_LOOK`), its exit and boss doors drawn from the skin; the same evening it took the data city's look: the town's beige towers for walls, a quiet motherboard floor, and a face that is the inside of the post (a slate roof, an ochre title bar, a cloud card, an azure strip) with no lit lip at its ends. `RoomView` wears the skin in the rooms of houses whose size `SKIN_SIZES` of `data/constants.csv` lets through (3 all, 2 large and medium, 1 large only, 0 none: the roadmap's cut order), and `Art.skin` answers null for a set that does not draw it. `tools/check_interiors.gd` checks the sheets and the engine.

The fronts share a footprint: an ink ring, row 0 the roof, row 1 the windows, row 2 the wall, the door piece at column 1, row 2. A cell holds eight colours at most since 23 Oct (five before), ink counted, which fixes the palettes of each column and row. `tools/forge_art/fronts.py` draws all seven and the pieces below, and `tools/shoot_map.gd` shows them on the real map:

| Town | Look | Colours besides ink |
|---|---|---|
| S Startsidan | A forum post, white: a cloud roof, a teal title bar with paper print, a paper card with a teal avatar and pewter lines, a footer with a like, an aqua strip, a teal sliding door under a number badge | cloud, paper, teal, aqua, pewter, mist, ice, gold |
| M Marknad | The brick market hall at night (`map_looks.night`): its windows lit gold, the awning orange, and three neon signs on the roof, a sky quote, a red like and a lime reply | walnut, maroon, brown, orange, mist, gold, sky, navy, red, lime, forest, dusk, sand |
| F Fyndtrådar | A station cabin: a hull roof of pewter plates with a vent, cloud walls with portholes on space (navy glass, a star), a lime band over a pewter skirt, an airlock hatch in hazard stripes | pewter, slate, cloud, mist, steel, navy, ice, paper, lime, forest, gold |
| D Stationära | A forum post, beige: a slate roof with its units, an ochre title bar, a cloud card with a navy avatar and steel lines, a dusk footer with the like, an azure strip, a slate sliding door | slate, pewter, dusk, steel, ochre, gold, paper, cloud, mist, navy, sky, azure |
| G Grafikkort | Works on a dark station: a slate roof with a hot pipe and vents, steel walls with orange heat windows, hazard stripes, a hatch with an orange window and a red light over it | slate, steel, rust, orange, maroon, dusk, pewter, gold, red |
| K Kylning | A moon habitat: a vaulted white roof with ribs and a solar panel, icicles, cloud walls with frosted round windows, a teal band, a hatch with an aqua window | paper, cloud, mist, pewter, steel, navy, azure, ice, aqua, teal, gold |
| O Övriga | A forum post in violet neon: an ink roof with a violet edge, a plum title bar with lilac print, a dusk card in a violet edge, lilac lines, a violet strip, an ink sliding door | violet, plum, lilac, dusk, gold |

Before 23 Oct (A4) the fronts were flat pictures of the topic (a forum page, a bazaar stall, a beige case on its side, a graphics card's shroud, a radiator, a crooked tent); the physical forum made them houses, and the sci-fi map, the same evening, the buildings of each section's look (`docs/ART-BIBLE.md` section 12.9, "The outdoor map"). Beigetornet's hall is the beige tower between two Stationära posts; Stortrollet's is a big top of plum and dusk stripes with violet tubes, the troll's notes on its walls.

The contact sheet adds a 1x preview of the whole map (`map_preview.py` reads `data/rooms/MAP.txt` and the `MAP` rows of `props.csv`, `doors.csv` and `objects.csv`, so it shows whatever layout is in the repo).

## Run 16: the Moderator

`moderator.py` holds `ov_moderator` (16x16, `spr_npc_ov_moderator_<anim>.png`), the chaser of the Moderator build (S16, `/mnt/project-files/moderator/design.md`). Four colours: ink for the body, steel for the lit rim of the hood, the ring round the face, shoulders, belt, hem and the hammer's handle, mist for the hammer head and red for the eyes. Ink is a dark colour on the map (the dusk floor, the ink hedge fill), so the steel is what draws him: the road is steel and he stands out against it as a black shape.

| Anim | Frames | Holds |
|---|---|---|
| `walk_d`, `walk_u` | 2 | Facing the player (red eyes, the hammer upright at his left) and facing away (the seam of the hood, the hammer at his right). The second frame lifts the robe 1 px and drops the hammer 1 px, so he bobs along |
| `walk_r` | 2 | Profile, one red eye in a ring turned to the right, the hammer carried behind him |
| `walk_l` | 2 | `walk_r` mirrored with `flip_h`; the build can use it or flip `walk_r` |
| `swing` | 1 | The catch: he leans in, the hammer head comes down on the floor on his right and the ground jumps (steel specks) |

The strips are 32x16 (16x16 for `swing`), frames side by side like every character. The hammer in `walk_d` and `walk_r` is clipped by the left edge of the tile (its head is 5 px wide there, 6 px elsewhere).

## Run 17: the eight small-house NPCs (A6)

`npcs.py` holds the eight people V9 put into the small houses, which wore Stammisen's sprite until A6 (`data/objects.csv` names each one's `sprite` now). Each is `spr_npc_<id>_idle.png`, 16x24 with two frames, a hand-written grid on the skeleton of the Swec and the A3 eight: head rows 0 to 11 (the dome, the face from row 4, the chin on row 10, the ink of the neck on row 11), body rows 12 to 19, legs rows 20 to 23. Six colours each with ink counted (`TALL_BUDGET`). Frame 2 is frame 1 with the head one pixel lower. The look of each follows the person's name tag and first talk in `locale/sections/`, and no two share a hat, a hair colour and a body colour, so a house is told from the next by its person.

| File | House | Holds |
|---|---|---|
| `spr_npc_regelvakten_idle.png` | S2, Forumregler | Neat steel-blue hair, flat stern brows, a frown, a mist jacket and a red rulebook held in both hands. Colours 0 2 6 3 8 4 |
| `spr_npc_nyamedlemmen_idle.png` | S3, Ny medlem? | Tousled brown hair, wide white eyes with the pupils turned to you, a sky bead of sweat at the temple, a sky hoodie and a paper name tag with two ink lines. Colours 0 5 6 e 4 2 |
| `spr_npc_buggjagaren_idle.png` | S4, Förslag och buggrapporter | A lime bucket hat and vest over brown trousers, a jar with a red bug in it at the side. Colours 0 c 6 5 e 8 |
| `spr_npc_kopesokaren_idle.png` | M3, Köpesökaren | A wide brown flat cap, two gold teeth in a grin, a gold coat, and a brown notice board with a paper note and two lines of text hung on the chest. Colours 0 5 6 a 4 2 |
| `spr_npc_kvittomannen_idle.png` | F4, Kvittoarkivet | A green eyeshade on a bald head, an archive box with sheets sticking out of it and one very long receipt hanging down between the legs. Colours 0 6 b 4 2 5 |
| `spr_npc_chassifragaren_idle.png` | D4, Vilket chassi? | A violet hoodie with the hood up, one eyebrow higher than the other, the mouth off to one side, and a beige case with two drive bays and a power button beside the figure. Colours 0 f 6 5 4 2 |
| `spr_npc_kortagaren_idle.png` | G4, Mitt grafikkort går varmt | Blond hair, a red face and red hands, two flying sweat drops, a paper tee and a mist graphics card with two ink fans held against the chest. Colours 0 a 8 4 3 2 |
| `spr_npc_pastamannen_idle.png` | K4, Termisk pasta | A chef's toque, a small smile, a double-breasted paper jacket with a sky neckerchief and a syringe of paste (paper barrel, mist paste, steel plunger) held up at the side. Colours 0 4 6 e 3 2 |

`python3 tools/forge.py --only regelvakten nyamedlemmen buggjagaren kopesokaren kvittomannen chassifragaren kortagaren pastamannen` writes the eight strips and a contact sheet (kept as `tools/forge_review/contact_a6_npcs.png`). `docs/screenshots/a6-npcs/` has each person in their house, as `tools/shoot_room.gd` draws it. If a Leonardo pick from batch 5 replaces one (`docs/ASSETS.md`), move its id to `painted.IDS` and delete its grid.

## Files

| File | Holds |
|---|---|
| `pix.py` | Palette, `Asset`, grid helpers (`flip_h`, `patch`, `paste`, `shift`, `sub`, `mirror_pairs`) and `Canvas` (ellipse, poly, line, rect, stamp, outline) |
| `mascot.py` | `swec_ov` (15 frames), `swec_battle` and `swec_side` (the profile for boss stages); the suit jacket of run 14 is in the overworld and profile frames |
| `moderator.py` | `ov_moderator`: the Moderator, 9 frames |
| `npcs.py` | The eight small-house NPCs of V9 (A6, 16x24): `regelvakten`, `nyamedlemmen`, `buggjagaren`, `kopesokaren`, `kvittomannen`, `chassifragaren`, `kortagaren`, `pastamannen`. The A3 eight (`stammisen`, `unet`, `webhallon`, `eljatten`, `inkomplett`, `netoffnet`, `grindvakten`, `overklockaren`) are painted |
| `foes.py` | `troll_bait`, `troll_pedant`, `bot_spam`, `fan_intal`, `fan_amdo`, `troll_whiner`, `bot_scalper`, `fan_nvidja` |
| `stage_foes.py` | The five 16x16 stage enemies: `troll_bait_st`, `troll_pedant_st`, `troll_whiner_st`, `bot_spam_st`, `bot_scalper_st` |
| `tiles.py` | `ov_wall`, `ov_floor`, `ov_door_pager`, `ov_door_link`, `ov_lock`, `ov_pickup_base`, `ov_kaffemaskin`, `ov_board_news`, `ov_board_help` (the last three redrawn as things in the room on 23 Oct) |
| `tilesets.py` | `ov_hub` and `ov_stationara`: the shared slots 0-40 from `tiles.py` (the boss link in 37-40 for Stationära) plus their own props and decor; the stairs of `interiors.py` in slots 64 and 65 of the Stationära, Grafikkort and Kylning sets (`with_stairs`), the skin in 80 to 99 and the kit rows of `furniture.py` from 112 |
| `tilesets_areas.py` | `ov_marknad`, `ov_grafikkort`, `ov_kylning`, `ov_ovriga`: the same layout, built with `tilesets.tileset()` |
| `tilesets_map.py` | `ov_map` (the world map's 512-slot sheet) and `ov_sign_crumb`; `map_preview.py` draws the whole map from it for the contact sheet |
| `map_looks.py` | The sci-fi map (23 Oct): the look of each town, the wall autotile between the towns (server racks) and of each town (slots 384 to 495), each town's street lamp (340 to 346 and 356 to 362), and `night()`, Marknad's ramp |
| `interiors.py` | A5: the wall autotile of 16 frames and the skin's place in slots 80 to 99, written by `tilesets.tileset()` from the look modules (the hub's in slot letters, so Startsidan and Fyndtrådar bake from one drawing); since 23 Oct also the stairs and the exit and boss doors of the new look |
| `furniture.py` | The physical forum (23 Oct): the parts every area's furniture is built from (a desk, a CRT, a tower, a keyboard, an open case, a chair, a box fan, a bin, a plant, a carton, a metal shelf), the shared hangings (a window, a pinboard, a clock), the rug and the printouts, `kit()` that slices pieces into the kit rows (slots 112 to 175) and the top of the stairs |
| `look_s.py`, `look_f.py`, `look_m.py`, `look_d.py`, `look_g.py`, `look_k.py`, `look_o.py`, `looks.py` | One module an interior set: its skin (`fill`, `face`, `floor`), its lip colours, `NEW_LOOK`, `DOORMAT`, `STAIRS`, its kit (`kit()`) and the names of its pieces (`KIT_WHAT`); `looks.py` collects them for `interiors.py`, `tilesets.py` and `tools/world_rooms.py`. One module an area, so the areas are redrawn in parallel without editing the same lines |
| `town_ground.py` | A5: the paving of the seven towns, eight tiles each, written to slots 256 to 311 of the map sheet (in each town's sci-fi look since 23 Oct) |
| `town_signs.py` | A5: the seven town signs, two frames of 2x1 tiles each, written to slots 312 to 339 of the map sheet |
| `fronts.py` | The seven town fronts in the four-column kit, the two landmark halls, the boarded door, the closed sign, the stub barrier and the open-lot kit, drawn on a `Canvas` (A4; since 23 Oct the sci-fi kits: `post_card`, `cabin`, `works`, `habitat`, the market hall at night) |
| `area_tiles.py` | `ov_shop_annons`, `ov_shop_sell`, `ov_boss_link`, `ov_vent`, `ov_pool`, `ov_board_fynd` and the five `ov_shop_deal_*` posts |
| `bosses.py` | `boss_beige`, `boss_gpu`, `boss_psu` (32x32) and `boss_troll` (48x48), all facing left |
| `stage_tiles.py` | `st_ground`, `st_oneway`, `st_spike`, `st_checkpoint`, `st_exit` (slot letters) and the four stage tilesets `st_beige`, `st_gpu`, `st_psu`, `st_troll` (256x48) built from them |
| `stage_hazards.py` | `st_steam_jet`, `st_moving_platform`, `st_undvik_coin`, `st_floppy`, `st_spam_wall`, `st_ruler`, `st_capacitor`, `st_lane`: the things in the boss stages, as tile strips |
| `awards.py` | `toppklass`, `utmarkt`, `bra_produkt`, `missar_malet`, `undvik` and `likes_coin` (its spin frames are cut from the Likes grid): the Art Bible's own grids, checked against the page on import; the five `_big` badges are a plate made in code and the hand-redrawn glyph grids of Dennis's Leonardo picks |
| `items.py` | `con_kaffe`, `con_spamfilter`, `col_forsta_gilla`, `col_diskett`, `con_voltpryl` and (run 11) `con_pizza`, `con_ignorelista`, `con_omstart`, `con_energi`, `chip_dualcore`, `chip_quadcore`, `chip_karnkraft`, `chip_intal`, `chip_amdo`, `chip_nvidja`, `cool_orkan`, `psu_stabil` |
| `ui.py` | `dialogue_box`, `nameplate`, `dialogue_arrow`, `cursor`, `interact_prompt`, `hud_panel`, `hud_like`, `hp_bar`, `focus_pips`, `battle_menu`, `battle_plate`, `intent_marker`, `life` (the stage life), `boss_pips` and `heat_meter` (the stage HUD); `frame()` builds every nine-slice |
| `fx.py` | `hit_spark`, `like_plus`, `pickup_glint`, `poof`, `door`, `rankup`, `cheat_flash`, `miss_popup`, `fire`, `heat_shimmer` |
| `font.py` | `main`: the 112 glyph cells and the two checks on their order and the Nordic letters |
| `title_logo.py` | `title_logo`: the blocky SWECLOCKERS lettering with the tagline, chip pins and traces |
| `painted.py`, `leonardo.py` | The painted ids (the four battle backdrops and the title screen so far) and the Leonardo cleanup library |

Each module ends with an `ASSETS` list that `forge.py` imports.

## Adding a sprite

1. Find the row in `data/assets.csv` (id, size, animations and frame counts).
2. Write a function returning the frames as lists of equal-length strings. `Canvas` is faster than typing rows by hand, and the final lists are still plain strings. Hand-typed rows are easy to miscount: `forge.py` fails on any row of the wrong width.
3. Add `Asset("<id>", {"<anim>": [frames...]})` to the module's `ASSETS`, and add a new module to the `from forge_art import ...` line in `load_assets` in `forge.py` if you made one.
4. Run `python3 tools/forge.py --only <id>`, open the contact sheet in `tools/forge_review/`, fix, repeat.
5. Run Godot once (`godot --headless --import`) so the `.png.import` file exists, and commit it next to the PNG.
