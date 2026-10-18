# forge_art

Sprite sources for P-06. Every sprite is a text grid, one character per pixel, built by the Python modules here and rendered to PNG by `tools/forge.py` (Pillow only). The PNGs under `assets/` are output: change the grids and re-run, never edit the PNGs.

```
python3 tools/forge.py                 # render everything defined, write tools/forge_review/contact_sheet.png
python3 tools/forge.py --run 2         # rows 13-24 of data/assets.csv (12 rows per run), writes contact_run2.png
python3 tools/forge.py --run 3         # rows 25-36: awards, Likes coin, items, font, dialogue UI
python3 tools/forge.py --only swec_ov  # named asset ids only
python3 tools/forge.py --check         # write nothing, fail if a PNG on disk differs from a fresh render
python3 tools/forge.py --legs          # add the mascot trouser options to the contact sheet (always on for --run 2)
```

`--check` compares decoded pixels, not PNG bytes, because zlib output differs between versions.

## What `forge.py` checks

Against `docs/ART-BIBLE.md` and `data/assets.csv`: the palette table in `pix.py` equals the Art Bible table, frame counts and frame sizes match the CSV row, only legal characters appear, and the colour budget holds (ink counted: 16x16 = 4, 32x32 = 6, 48x48 = 8, tiles and tileset cells = 5 per cell, UI parts = 5, backdrops = 8 in all). The font sheet is checked on import of `font.py`: its glyph order must equal `character_ranges` in `assets/ui/font_main.png.import`, and å ä ö Å Ä Ö must equal the sample block in Art Bible section 6. A tileset must fill its sheet (64 cells of 16x16 in 256x64). A silhouette pixel without a 1 px ink outline is printed as a `note`, not an error: thin details such as antennas and flag poles are drawn that way on purpose.

## Characters

`.` is transparent. `0`-`9` and `a`-`f` are the palette index (ink 0, dusk 1, steel 2, mist 3, paper 4, brown 5, sand 6, maroon 7, red 8, orange 9, gold a, forest b, lime c, navy d, sky e, violet f). Light comes from the top left, one ink outline outside the silhouette, at most three tones per material.

Tile masters and tilesets also use slot letters `F S W R A H` (floor, speck, wall, rim, accent, accent shade). `forge.py` bakes them per area from the accent shift table in `pix.py` (`AREAS`, `slot_map`). `tile_<id>.png` is the Startsidan bake. The digits stay literal in tiles, so paper, ink, gold and the like never change per area.

## Wall autotile mask

Index = N*1 + E*2 + S*4 + W*8. A bit is set when that neighbour is solid, and a door or the outside of the room counts as solid. The 16 variants sit in one strip, `tile_ov_wall.png`, in mask order (0 = open on all four sides, 15 = fully enclosed).

## Overworld tilesets

`ts_ov_hub_S.png`, `ts_ov_hub_F.png` (one set, baked twice because Startsidan and Fyndtrådar share it) and `ts_ov_stationara.png` are 256x64, 16 slots to a row, no gutter. Slot = column + 16 * row. Fyndtrådar differs only by the lime accent.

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
| 37-40 | boss link, empty until its row (`ov_boss_link`) is drawn |
| 41-52 | area props. Solid. 41-44 and 45-48 are two 2x2 blocks read TL TR BL BR, then four single tiles |
| 53-63 | decor. Walkable overlays on a transparent background, drawn over a floor tile |

Hub props: 41-44 post block, 45-48 quote block, 49 avatar slot, 50 reply box, 51 pinned note, 52 scrollbar. Hub decor: 53 divider, 54-55 divider ends, 56 quote chevrons, 57 avatar outline, 58 smiley, 59 bullets, 60 vote arrows, 61 reply arrow, 62 text caret, 63 push pin. Stationära props: 41-44 beige tower, 45-48 CRT, 49 floppy stack, 50 cable spool, 51 keyboard, 52 modem. Stationära decor: 53-58 ribbon cable (straight east-west, straight north-south, corners NE, NW, SE, SW), 59 loose floppy, 60 printout, 61 cable tangle, 62 coffee ring, 63 sticky note.

Animated slots hold their frames side by side, so a tile that animates uses two slots. The tileset image has no per-slot metadata: this table is the contract.

## Backdrops

`bg_<id>.png`, 320x180, in `assets/backdrops/`. Built for the battle layout in Art Bible section 7: the enemy stands top right on its plinth and the player lower left, the bottom 64 px sit under the message box and menu. `battle_forum.png` serves Startsidan and Marknad, `battle_stationara.png` serves Stationära datorer. The contact sheet shows each one with the portraits and the UI footprints (preview only).

## Font

`assets/ui/font_main.png`, 128x64, 16x8 cells of 8x8, 112 glyphs in the order of `character_ranges` in its `.import` (ASCII 32 to 126, å ä ö Å Ä Ö é É, ↑ ↓ ← →, … » « – ×), the last 16 cells empty. Glyphs are `.` and `#` in `font.py`; `#` renders pure white (255, 255, 255), the only non-palette colour in the project, because every use sets a palette colour as the font colour. The body is 5 px wide in cell columns 1 to 5 and the advance is 8 px: capitals rows 1 to 6, x-height rows 2 to 6, descenders to row 7, accents in rows 0 and 1. Accented capitals have 5-row bodies. The file replaces S1's placeholder at the same path with no import change (the placeholder generator, `tools/make_placeholder_font.py`, is gone so nobody overwrites the real sheet). The contact sheet sets sample text with it at 3x, 2x and 1x.

## UI parts

| File | Size | Holds |
|---|---|---|
| `spr_ui_dialogue_box_nine.png` | 24x24 | Nine-slice, 8 px border (`NinePatchRect` patch margin 8 on all sides). Lit mist rim top and left, steel inner line, 2 px ink shadow right and below, dusk fill |
| `spr_ui_nameplate_tab.png` | 24x16 | Speaker tab: left cap, 8 px middle to stretch, right cap (margin 8 left and right, none top or bottom). It has no bottom edge: place it so its last 3 rows cover the box's top edge (`TAB_OVERLAP` 3, S3's placeholder uses 2). Flip it vertically when the box sits at the top |
| `spr_ui_dialogue_arrow_blink.png` | 16x8 | Two 8x8 frames: paper triangle, then empty. Toggle every 0.4 s |
| `spr_ui_cursor_idle.png` | 16x8 | Two 8x8 frames: paper triangle at x 1 and at x 2, the 1 px nudge toward the option |

The contact sheet assembles the box, tab, arrow, choices and cursor with the font at 1x and 36 columns, so the parts can be judged together.

## Items and Likes

`spr_item_<item_id>_icon.png`, 16x16, four colours, ids as in `data/items.csv` (`con_kaffe`, `con_spamfilter`, `col_forsta_gilla`, `col_diskett` so far). The Likes thumbs-up is `spr_like_likes_coin_icon.png` and the four-frame stage coin `spr_like_likes_coin_spin.png` (full, three-quarter, edge, three-quarter mirrored), both in `assets/items/` with the awards.

## Mascot trousers

The Art Bible's dusk tie and trousers vanish on dusk floors, so the overworld mascot ships with steel ones (Dennis picked this at the run 2 style review). The portrait keeps dusk, which reads on the steel-or-lighter backdrops. `mascot.py` still builds all three options (`dusk`, `steel`, `rim`), `STYLE` picks the one that ships, and `python3 tools/forge.py --legs` puts them side by side on the contact sheet.

## Files

| File | Holds |
|---|---|
| `pix.py` | Palette, `Asset`, grid helpers (`flip_h`, `patch`, `paste`, `shift`, `sub`, `mirror_pairs`) and `Canvas` (ellipse, poly, line, rect, stamp, outline) |
| `mascot.py` | `swec_ov` (15 frames) and `swec_battle`, and the trouser options |
| `npcs.py` | `stammisen` |
| `foes.py` | `troll_bait`, `troll_pedant`, `bot_spam`, `fan_intal`, `fan_amdo` |
| `tiles.py` | `ov_wall`, `ov_floor`, `ov_door_pager`, `ov_door_link`, `ov_lock`, `ov_pickup_base`, `ov_kaffemaskin`, `ov_board_news`, `ov_board_help` |
| `tilesets.py` | `ov_hub` and `ov_stationara`: the shared slots 0-40 from `tiles.py` plus their own props and decor |
| `awards.py` | `toppklass`, `utmarkt`, `bra_produkt`, `missar_malet`, `undvik` and `likes_coin` (its spin frames are cut from the Likes grid): the Art Bible's own grids, checked against the page on import |
| `items.py` | `con_kaffe`, `con_spamfilter`, `col_forsta_gilla`, `col_diskett` |
| `ui.py` | `dialogue_box`, `nameplate`, `dialogue_arrow`, `cursor` |
| `font.py` | `main`: the 112 glyph cells and the two checks on their order and the Nordic letters |
| `backdrops.py` | `battle_forum`, `battle_stationara` |

Each module ends with an `ASSETS` list that `forge.py` imports.

## Adding a sprite

1. Find the row in `data/assets.csv` (id, size, animations and frame counts).
2. Write a function returning the frames as lists of equal-length strings. `Canvas` is faster than typing rows by hand, and the final lists are still plain strings. Hand-typed rows are easy to miscount: `forge.py` fails on any row of the wrong width.
3. Add `Asset("<id>", {"<anim>": [frames...]})` to the module's `ASSETS`, and add a new module to the `from forge_art import ...` line in `load_assets` in `forge.py` if you made one.
4. Run `python3 tools/forge.py --only <id>`, open the contact sheet in `tools/forge_review/`, fix, repeat.
5. Run Godot once (`godot --headless --import`) so the `.png.import` file exists, and commit it next to the PNG.
