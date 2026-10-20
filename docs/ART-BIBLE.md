# Art Bible

Draft for M2 · 2026-10-17 · Prompt P-05 · Inputs: `docs/CONCEPT.md`, `docs/CULTURE.md` v0.4, `docs/GDD-systems.md`, `docs/GDD-levels.md`, `docs/GDD-items.md`, `data/*.csv`. The master asset list is `data/assets.csv` (145 rows, section 5); this page is its spec. P-06 takes the palette, section 2 and the asset rows as input.

## 1. Palette

16 colours, index = hex digit. The digit is P-06's character map and `.` is transparent. No other colour exists. Sprites are never blended, tinted or alpha-faded; the only alpha is the screen fade to ink.

| # | Key | Hex | Role |
|---|---|---|---|
| 0 | ink | #14121f | Outline, deepest shade, screen bars |
| 1 | dusk | #2b2d4a | Dark panels, the portrait's tie, black-badge plate |
| 2 | steel | #5a6182 | Metal, wall shade, mid neutral, the overworld mascot's tie and trousers |
| 3 | mist | #a9b4cf | Metal light, steam, secondary text |
| 4 | paper | #f1efe6 | Shirt, text, highlights, envelope |
| 5 | brown | #6a4332 | Wood, floor shade, beige shade |
| 6 | sand | #d9a877 | Skin, beige plastic, light wood |
| 7 | maroon | #7d1f3a | Dark red: AMDÖ shade, scorch, hazard shade |
| 8 | red | #d6334a | AMDÖ camp, Undvik, danger |
| 9 | orange | #f08a24 | Toppklass, heat glow, hazard |
| a | gold | #f6c93b | Likes, coins, crown, deal tags |
| b | forest | #1f6b4a | Troll skin, Nvidja shade |
| c | lime | #a0e860 | Nvidja camp, success |
| d | navy | #274bb0 | Intal camp, Utmärkt, link blue |
| e | sky | #5cb7ee | Intal light, coolant, info |
| f | violet | #8a4fc0 | Pedanten, troll lair |

Ramps (shade, base, light): neutral ink, dusk, steel, mist, paper. Skin brown, sand, paper. Red maroon, red, orange. Gold orange, gold, paper. Green forest, lime, paper. Blue dusk, navy, sky. Violet dusk, violet, mist.

Colour language: hazard is orange, red, maroon; reward is gold and lime; info is sky and navy; UI text is paper, secondary text mist. Camps are Intal navy, AMDÖ red, Nvidja lime, and each also has a shape (square flag, pennant with two dots, swallowtail), so no camp depends on hue.

### Accent shift per area

Shared tiles (overworld slots 0 to 40, section 5) are authored once and baked per area by script; props and decor are drawn per set. Tile grids use slot letters instead of digits: F floor, S speck, W wall, R rim, A accent, H accent shade; the bake swaps in the area's colours. Stage tilesets reuse their region's row: B1 = D, B2 = G, B3 = K, B4 = Ö. Fyndtrådar is the Hub set with the lime accent.

| Area | Floor | Speck | Wall | Rim | Accent | Shade | Mood |
|---|---|---|---|---|---|---|---|
| S Startsidan | dusk | ink | steel | mist | sky | navy | calm index |
| M Marknad | brown | ink | dusk | sand | orange | brown | bazaar |
| F Fyndtrådar | dusk | ink | steel | mist | lime | forest | deal threads |
| D Stationära | brown | dusk | sand | paper | sand | brown | beige retro |
| G Grafikkort | ink | dusk | steel | mist | orange | maroon | hot silicon |
| K Kylning | ink | dusk | steel | mist | navy | sky | cold coolant |
| O Övriga | ink | dusk | dusk | violet | violet | dusk | troll lair |

Floors stay dark (ink, dusk, brown), so light fills carry every sprite: paper, sand, gold, mist, sky, lime, orange. Stage and battle backdrops sit at steel or lighter, neutral with at most one thin accent band, so the ink outline carries the sprites there.

### Checks

Run by script: WCAG contrast, CIEDE2000 (ΔE) and Machado 2009 colour-blind simulation.

- Closest palette pairs: ink-dusk 10.8, sand-orange 12.6, steel-navy 13.9.
- Camp colours, smallest pairwise ΔE: normal 41, protanopia 37, deuteranopia 25, tritanopia 42. Red and lime were retuned from #d93a3a and #6fcf4a, which sat at 16 under deuteranopia.
- Light fills on ink, dusk and brown floors: contrast at least 3.4 (orange on brown), at least 5.3 on ink and dusk. Red on dusk is 2.8 and on ink 3.9, so red is never a lone fill on a dark floor and always has a paper or ink rim.
- Ink outline on steel 3.05, mist 8.9, sand 8.6. Fills on steel reach only 2.7 to 5.3, so on stages and in battles the outline does the work.
- UI text: paper on dusk 11.6, on ink 16.0; mist on dusk 6.4; gold on dusk 8.5.

## 2. Tech spec

- Screen 320x180, integer scale, nearest filter, no mipmaps, 1-bit transparency, whole-pixel positions, no sprite rotation or scaling.
- Rooms are 20x11 tiles, 320x176. The spare 4 px become 2 px ink bars top and bottom. UI sits on a 40x22 grid of 8 px cells.
- Sizes: tiles, overworld sprites, stage sprites, items, awards and small FX 16x16. Battle portraits, bosses and large FX 32x32; Stortrollet 48x48. UI parts in multiples of 8. Backdrops 320x180.
- Outline: 1 px ink outside the silhouette of every sprite. Inside, use shade and light colours; ink only for eyes, lenses, mouth and tie edge. Tiles have no outline except wall rims.
- Shading: at most 3 tones per material (shade, base, light), light from the top left, no dither in sprites. Backdrops and heat shimmer may use a 2x2 Bayer dither.
- Colour budget per image, ink counted, transparent not: 16x16 four, 32x32 six, 48x48 eight, tiles five, backdrops eight.

| Animation | Frames | fps |
|---|---|---|
| Overworld walk, per direction | 4 | 8 |
| Stage run | 4 | 10 |
| Idle | 2 | 2 |
| Coin spin, pickup bob | 4, 2 | 8, 4 |
| Bursts and popups | 4 to 6 | 12 |
| Fire, vent, shimmer | 4, 3, 4 | 8, 6, 6 |
| Steam jet | off 1, warn 2, on 4 | on 1 s, off 2 s |

Names, lowercase with `_`: sprites `spr_<type>_<id>_<anim>.png` (types player, npc, enemy, boss, award, like, item, ui, fx), one horizontal strip per animation, width = frames × size. Others: `tile_<id>.png`, `ts_<id>.png` (a set shared by two areas bakes `ts_<id>_<area>.png`), `bg_<id>.png`, `font_<id>.png`. Example: `spr_player_swec_ov_walk_d.png`.

Atlases: six pages by group (characters, foes, items with awards and Likes, FX, UI, tiles), each at most 1024x1024, 1 px gutter, packed in CSV order. All sprite, tile and UI pixels together fill 0.17 of one page. Tilesets are bake outputs and backdrops stay single images.

## 3. Mascot: Swec-gubben

Built from the traits bald head with side tufts, round glasses, wide smile, white shirt, dark tie. Original shapes; nothing was traced. Colours: ink, sand (skin), paper (shirt, tufts, lens centres), steel (tie, trousers). The first draft used dusk for both, which vanished on the dusk floors of Startsidan and Fyndtrådar, so the overworld sprite ships steel (Dennis's pick at the P-06 run 2 style review). The portrait keeps dusk and adds mist and brown.

Anchor, `swec_ov` idle_d:

```
.....000000.....
...0044666600...
.44666666666644.
4406666666666044
.40600066000604.
..060400004060..
..060006600060..
..066066660660..
...0660000660...
....06666660....
.....000000.....
...0444114440...
...0444114440...
...0444114440...
....01100110....
....000..000....
```

Dome rows 0 to 3 with a 2 px paper gleam. Paper tufts at the sides. Glasses are two 3x3 ink rings with a paper centre, joined by a 2 px bridge. Smile: ink corners, flat base. Shirt rows 11 to 13 with a 2 px steel tie, steel trousers, ink soles.

**Overworld, 16x16, 8 fps.** West is the east frame flipped and never drawn.

- idle_d: the anchor.
- walk_d (4): frames 1 and 3 are contact, 2 and 4 passing. On contact one foot steps 1 px lower and the other lifts 1 px. On passing the feet meet and the body rises 1 px. The head never changes, so the face does not jitter.
- idle_u: back of the head, same dome and tufts, no glasses, no smile, plain white back.
- walk_u (4): walk_d from behind.
- idle_r: profile. Head 2 px narrower, one tuft at the back, one lens ring at the front edge with an arm line to the tuft, a 2 px smile curve on the front edge, tie hanging as a steel column.
- walk_r (4): walk_d in profile; the tie swings 1 px back on passing frames.

**Side view, 16x16, 10 fps** (`swec_side`, boss stages, facing right).

- idle: standing in profile, tie straight.
- run (4): leans 1 px forward, legs scissor, tie streams back 2 px on frames 1 and 3, 1 px on 2 and 4.
- jump: legs tucked, tie flicks up.
- fall: legs apart, tie straight up, 2 px paper glint on the lens.
- stomp: legs together pointing down, head tucked 1 px, a 1 px paper speed line over the dome.
- hurt: head tilted back, glasses pushed up, mouth an ink "o". The blink is engine-side.

**Battle portrait, 32x32** (`swec_battle`, six colours). Three-quarter view facing the enemy up and right, so lenses and smile stay visible.

- idle (2, 2 fps): upright, hands behind. Frame 2 drops the shoulders 1 px and moves the 2 px mist lens glint from left to right.
- attack: lunges 3 px toward the enemy, one arm out with a pointing finger, tie flipped back, smile unchanged.
- hurt: leans back 2 px, eyes become ink dashes, smile a flat 4 px line, tufts stand 1 px out.

## 4. Awards and Likes (16x16, no text)

Each badge is a round plate: ink outline, paper rim, plate colour, one glyph, readable at 1x. The five `_big` versions at 32x32 are redrawn from these at P2.

- Toppklass: orange plate, paper star.
- Utmärkt: navy plate, two thumbs-up, paper in front and sky behind, with a plate-coloured halo.
- Bra produkt: dusk plate, one paper thumbs-up.
- Missar målet: paper plate, ink target rings, orange bullseye, a red arrow landing beside it and poking outside the plate.
- Undvik: red plate, paper thumbs-down.
- Likes: no plate, gold thumbs-up, ink outline, orange cuff, paper highlight. As the stage coin it spins in 4 frames: full, three-quarter, edge, three-quarter mirrored.

```
Toppklass  Utmärkt
.....000000..... .....000000.....
...0044444400... ...0044444400...
..004499994400.. ..0044dddd4400..
.00499999999400. .004eeeddddd400.
.04999944999940. .04deeedddddd40.
0449999449999440 044deeed444dd440
0499444444449940 04ddeeed444ddd40
0499944444499940 04ddeddd444ddd40
0499994444999940 04ddedee44444d40
0499994444999940 04ddddee4444dd40
0449944994499440 044dddee44444440
.04994999949940. .04dddeed44dd40.
.00499999999400. .004dddddddd400.
..004499994400.. ..0044dddd4400..
...0044444400... ...0044444400...
.....000000..... .....000000.....

Bra_produkt  Missar_målet
.....000000..... .....000000...88
...0044444400... ...0044444400.88
..004411114400.. ..004444444408..
.00411444111400. .00440000004800.
.04111444111140. .04400444408440.
0441114441111440 0440044004800440
0411114441111140 0440440448440440
0413344444441140 0440404994040440
0413344444411140 0440404994040440
0413344444441140 0440440440440440
0443344444411440 0440044004400440
.04331444441140. .04400444400440.
.00411111111400. .00440000004400.
..004411114400.. ..004444444400..
...0044444400... ...0044444400...
.....000000..... .....000000.....

Undvik  Likes
.....000000..... ................
...0044444400... ................
..004488884400.. ......000.......
.00338444448400. .....04aa0......
.04334444448840. .....04aa0......
0443344444448440 .....0aaa0......
0483344444488840 ...000aaa000....
0483344444448840 ..099aaaaaaa0...
0488884448888840 ..099aaaaaa0....
0488884448888840 ..099aaaaaaa0...
0448884448888440 ..099aaaaaa0....
.04888444888840. ..0990aaaaa0....
.00488888888400. ...00.00000.....
..004488884400.. ................
...0044444400... ................
.....000000..... ................
```

## 5. Master asset list

`data/assets.csv`, columns `id,type,size,frames,area,priority,description`. Frames read `anim:count;anim:count`, descriptions are at most 15 words. It holds 145 rows: 576 baked tileset cells and 510 drawn frames (219 sprite, 121 tile, 53 UI, 112 glyphs, 5 backdrops). Order is P0 first, mascot first, so P-06 takes rows in file order, 12 per run (P0 needs five runs).

| Type | Rows | Notes |
|---|---|---|
| player | 3 | Swec-gubben: overworld, side, battle |
| npc | 8 | Stammisen, Grindvakten, Överklockaren, five clerks (Unet and Webhallon clerks double as store reps) |
| enemy | 13 | 8 portraits at 32x32; 5 stage sprites at 16x16 for trolls and bots, none for fanboys |
| boss | 4 | Beigetornet, GrillForce, Glödvolt, Stortrollet |
| tile, tileset | 33, 10 | 6 overworld sets (Hub serves S and F), 4 stage sets |
| backdrop | 5 | 4 battle, 1 title |
| award, like | 10, 1 | 5 badges at 16x16 and 32x32; coin |
| item | 24 | Ids and icon text from `items.csv` |
| ui, font | 22, 1 | Section 7 pieces, bitmap font |
| fx | 11 | Hit, popups, rank-up, cheat flash, poof, fire, shimmer, explosion |

Priority: P0 is the vertical slice, 52 rows (Hub and Stationära datorer sets, mascot, Stammisen, the five enemies of S2, D2 and D3, five awards, Likes coin, UI core, FX core). P1 is the full game, 85 rows. P2 is polish, 8 rows: `_big` awards, title screen, explosion, member avatars.

Tileset slots, 16 per row. Overworld 256x64, 64 slots; stage 256x48, 48 slots.

| Overworld | Stage |
|---|---|
| 0 to 15 wall autotile | 0 to 15 ground autotile |
| 16 to 19 floor | 16 to 18 one-way |
| 20 to 27 pager and link doors | 19 spike |
| 28 to 36 lock, pickup base, Kaffemaskin, news and help boards | 20 to 23 checkpoint |
| 37 to 40 boss link | 24 to 25 exit |
| 41 to 52 area props | 26 to 40 area hazards |
| 53 to 63 decor | 41 to 47 decor |

## 6. Font

`font_main.png`, 128x64: 16x8 cells of 8x8, 112 glyphs. ASCII 32 to 126, å ä ö Å Ä Ö é É, arrows ↑ ↓ ← →, and … » « – ×. Monospace. Pure white on transparent: every use sets a palette colour as the font colour, so text lands exactly on the palette. On backdrops add a 1 px ink drop shadow.

Metrics: body 5 px wide in columns 1 to 5. Baseline row 6, capitals rows 1 to 6, x-height rows 2 to 6, descenders row 7. Accents live in rows 0 and 1. The small ä and ö keep an empty row 1 under their dots (5-row bodies, rows 2 to 6). The capitals Ä and Ö are the plain A and O (6-row bodies, rows 1 to 6) with the dots in row 0 touching the top bar, so they are as tall as every other capital and Ö no longer draws as ö. Å has a 5-row A (rows 2 to 6) under its ring, because the ring needs three rows, and the ring of å and Å closes on the top bar. Line pitch is 10 px, which keeps accents from touching the descenders above. The dialogue box fits 36 columns, 288 px of its 304 px, and 3 lines.

```
..###... ..#.#... ..#.#... ..###... ..#.#... ..#.#...
..#.#... ........ ........ ..#.#... ..###... ..###...
..###... ..###... ..###... ..###... .#...#.. .#...#..
.....#.. .....#.. .#...#.. .#...#.. .#...#.. .#...#..
..####.. ..####.. .#...#.. .#####.. .#####.. .#...#..
.#...#.. .#...#.. .#...#.. .#...#.. .#...#.. .#...#..
..####.. ..####.. ..###... .#...#.. .#...#.. ..###...
........ ........ ........ ........ ........ ........
```

å, ä, ö, Å, Ä, Ö. Checked at 6x and at 1x: ring and dots tell å from ä, and A from Ä from Å; a capital is never the same cell as its small letter (`forge_art/font.py` `check_capitals` fails the render if it is, which is what happened to Ö until 20 Oct 2026).

## 7. UI layouts

40x22 cells of 8 px; the ink bars are not drawn. `#` wall, `.` floor, `@` player, `I` icon, `B` award badge, `A` avatar (all 16x16), `E` enemy portrait and `P` player portrait (32x32), `c` Spambotten copy, `M` mascot, `$` Likes icon and `*` seller star (8x8). All text comes from `tr()`; the layouts use English placeholders.

**HUD** (rows 0 to 5 of an overworld room)

```
HP[========] 35/35  ####################
$ 644   2041p       ####################
##....................................##
##....................................##
##....................................##
##....@...............................##
```

A 160x16 band over the top-left wall row, never over floor: HP bar and numbers, then the Likes icon, Likes and Points. S2 has top doors at x = 2, 6, 10, 14 and 18, so its band sits bottom-left. The band hides during dialogue. Rank shows on the status screen and as a banner on rank-up. In boss stages the band swaps HP for life icons and `boss_pips` sit top right.

**Dialogue box** (rows 11 to 21)

```
##........................+----------+##
##........................|> Saklig  |##
##........................|  Syrlig  |##
#+---------+..............|  Snäll   |##
#+Stammisen+..............+----------+##
#+------------------------------------+#
#|Line 1: up to 36 characters         |#
#|Line 2                              |#
#|Line 3                              |#
#|                                   v|#
#+------------------------------------+#
```

Box 304x48, nine-slice with an 8 px border, 36 columns and 3 lines at 10 px pitch. Name tab above left, blinking arrow lower right, up to 3 choices above right. The box flips to the top when the player or speaker stands on tile row 7 or lower.

**Battle**

```
.............................!..........
.+----------------+....cc...EEEE........
.|Enemy name  Lv 3|....cc...EEEE..cc....
.|HP[========] T L|.........EEEE..cc....
.+----------------+....cc...EEEE........
.......................cc...............
........................................
........................................
....PPPP.............+----------------+.
....PPPP.............|Swec-gubben Lv 3|.
....PPPP.............|HP[=====] 35/35 |.
....PPPP.............|FOCUS ooo...    |.
.....................+----------------+.
........................................
.+------------------++----------------+.
.|A wild X          ||> Attack        |.
.|appears!          ||  Defend        |.
.|                  ||  Special       |.
.|                  ||  Item          |.
.|                  ||  Flee          |.
.|                  ||                |.
.+------------------++----------------+.
```

Enemy plate top left, portrait top right with the red "!" intent marker above it. Spambotten copies use the 16x16 stage sprite. Player portrait lower left, plate right, then the message box and the menu. The menu is a list of five rows with a cursor (Argumentera, Håll god ton, Källhänvisning, Prylar, Lämna tråden), labels up to 14 characters, in a 154x64 box. The message box is 154x64 too, 17 columns by 4 lines: a longer event wraps between words and is paged. S5 chose this layout (19 Oct) because the P-08 labels do not fit the 2x2 grid of 7-character slots; the nine-slices stretch, so P-06's art is used as drawn.

**Marketplace**

```
#Marknad#########################$ 644##
########################################
 II Listing title, up to 30 chars BB$105
 II                               BB
>II Second annons                 BB$60
 II                               BB
 II Third annons                  BB$60
 II                               BB
 II Fourth annons                 BB$60
 II                               BB
 II Fifth annons                  BB$60
 II                               BB
 II Sixth annons                  BB$60
 II                               BB
+--------------------------------------+
| AA Seller_Name   ***.. 12 sold       |
| AA Shown award: B                    |
| Description: 36 characters per line  |
| Second line                          |
+--------------------------------------+
 [ Buy ] [ Haggle ] [ Back ]

```

Six rows of 16 px show at a time (8 annonser per cycle, the list scrolls). Row: cursor, icon, title up to 30 characters, shown award, price. The panel shows the selected seller: avatar, name, stars, sales, description of 2 lines. Dagens fynd threads reuse the screen with the clerk as seller and no Haggle button.

**Title**

```
........................................
........................................
........................................
..........====================..........
..........====================..........
..........=====LOGO 160x48====..........
..........====================..........
..........====================..........
..........====================..........
........................................
........................................
......MMMM..............................
......MMMM......> Continue..............
......MMMM......  New game..............
......MMMM......  Settings..............
................  About.................
........................................
........................................
.............Press any key..............
........................................
........................................
.v0.1...................................
```

Logo 160x48 is the only baked text. The first state shows "Press any key", which also unlocks web audio; the menu replaces it.

## 8. Rules

1. Do outline in ink outside the shape. Don't outline in any other dark colour or draw ink lines inside.
2. Do stay inside the 16 colours and the per-size budget. Don't blend, dither sprites, anti-alias or fade with alpha.
3. Do carry sprites on light fills over dark floors. Don't use red, maroon, steel or violet as the main fill of anything the player must read there.
4. Do pair every camp and state colour with a shape. Don't rely on hue alone.
5. Do draw from the traits and your own shapes. Don't trace, import or recolour any SweClockers original, use real logos, real staff or real members, or put text in sprites except `title_logo`.

ASSUMED:

- The asset list is `data/assets.csv`, not a CSV block, because 145 rows would break the word cap; the page keeps its spec.
- Rows beyond the brief: title screen, 5 `_big` awards, 6 member avatars, UI pieces. The three clerks without an NPC tile (Eljätten, Inkomplett, NetOffNet) appear as post avatars.
- Overworld tilesets need 64 slots, not about 48, because shared tiles plus decor fill 50 to 59.
- The HUD overlays the wall row, because rooms are 320x176 and leave 4 px. S2 is the exception.
- Battle portrait is three-quarter, not a back view, to keep the traits visible.
- Font is an 8x8-cell sheet; P-09 confirms the import format at M0 (BMFont or Godot image font).
- Colour-blind checks are simulation only; no testers.
- Tileset bake script ships with P-06's first run.
- Priority P0 is the M3 vertical slice plus the enemies of S2, D2 and D3; sprite frame counts and fps are starting values that P-10 may retune on the build.
