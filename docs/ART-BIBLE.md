# Art Bible

Draft for M2 · 2026-10-17 · Prompt P-05 · Inputs: `docs/CONCEPT.md`, `docs/CULTURE.md` v0.4, `docs/GDD-systems.md`, `docs/GDD-levels.md`, `docs/GDD-items.md`, `data/*.csv`. The master asset list is `data/assets.csv` (146 rows, section 5); this page is its spec. P-06 takes the palette, section 2 and the asset rows as input.

Changed 2026-10-20 (art redo, Dennis's decisions of 20 Oct): the screen, the palette, the no-anti-aliasing rule and the per-image colour budgets hold for every asset. Overworld and stage sprites stay 16x16, and Swec-gubben wears a steel suit with an ink tie on them (section 3). Battle sprites grow to 64x64 and come from Leonardo art (section 8). The map tileset `ts_ov_map.png` has its own section (9). How Leonardo is used, and what it may and may not receive, is section 10. Rules moved to section 11. Sections 1 to 7 keep their numbers. Sources: `/mnt/project-files/art-redo/handover.md`, `/mnt/project-files/world-map/tile-list.md`, `/mnt/project-files/world-map/engine-handover.md`.

Planned 2026-10-21 (Art and world overhaul, Dennis's interview, section 12): overworld characters move to 16x24, the bosses leave the side-scroll stages for the turn-based battle and get 64x64 battle sprites (Dennis's decision the same evening), the world gets a house kit in three sizes with interiors that repeat their fronts, and Leonardo is tried for the 16x24 characters. Nothing in section 12 is drawn yet; until a redraw lands, sections 2, 3, 9 and 10 describe the art that exists.

Summary 2026-10-24: the settled look of 1.0 is on one page in `docs/VISUAL-PROFILE.md` and `docs/VISUAL-PROFILE.png` (the frame, the palette, the seven towns outside and in, the people, the game in play, type and UI, do and don't), drawn from the game's own PNGs and engine shots by `tools/visual_profile.sh`. This page stays the source of truth behind it; an art change that the profile shows redraws it.

## 1. Palette

32 colours: the 16 of P-05 (index = hex digit, `0` to `f`) and, since 23 Oct, 16 mid-tones for the world (`g` to `v`). The character is P-06's character map and `.` is transparent. No other colour exists. Sprites are never blended, tinted or alpha-faded; the only alpha is the screen fade to ink.

The mid-tones are for the world only: tiles and tilesets (floors, walls, furniture, the interactables of a room, later the map). A character, an item icon, a battle sprite, a UI part and a painted sprite keep the first 16, and `forge.py` holds that (a world colour is not a legal character outside a tile or tileset). Dennis's call of 23 Oct: the 8-bit look is a style, not a technical limit, and what matters is that everything is coherent; the world needed wood, plaster, glass and leaves in three tones each, which 16 colours could not give (section 12.9).

| # | Key | Hex | Role |
|---|---|---|---|
| 0 | ink | #14121f | Outline, deepest shade, screen bars, the 16x16 mascot's tie |
| 1 | dusk | #2b2d4a | Dark panels, black-badge plate |
| 2 | steel | #5a6182 | Metal, wall shade, mid neutral, the 16x16 mascot's suit |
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
| f | violet | #8a4fc0 | Besserwissern, troll lair |
| g | slate | #42476a | Between dusk and steel: wall tops, chairs, dark metal |
| h | pewter | #7e87a7 | Between steel and mist: desk fronts, shelving, cases |
| i | cloud | #d3d9e7 | Between mist and paper: desk tops, tiles, lit metal |
| j | walnut | #45291f | Under brown: dark wood, skirting, the shade on brown |
| k | oak | #9a6a44 | Between brown and sand: wooden floors, wainscot, crates |
| l | cream | #efd8ad | Between sand and paper: plaster, beige cases, card |
| m | rust | #a8472f | Brick, terracotta, clay pots |
| n | ochre | #c08d2c | Brass, mustard, the shade on gold |
| o | pine | #163f33 | Under forest: screens, circuit boards, deep leaves |
| p | leaf | #4f9a3e | Between forest and lime: plants, felt, board traces |
| q | teal | #237876 | Coolant pipes, tiles, a cool accent |
| r | aqua | #6cc5b8 | Teal's light: coolant, glass edges |
| s | azure | #3b7fd8 | Between navy and sky: screens, posters, rugs |
| t | ice | #bfe5f7 | Glass, window panes, screen glare |
| u | plum | #4b2a6b | Under violet: Övriga's shade, velvet |
| v | lilac | #c29ae6 | Violet's light: Övriga's lit edge, notes |

Ramps (shade, base, light): neutral ink, dusk, steel, mist, paper. Skin brown, sand, paper. Red maroon, red, orange. Gold orange, gold, paper. Green forest, lime, paper. Blue dusk, navy, sky. Violet dusk, violet, mist.

The world's ramps (shade, base, light, highlight), with the mid-tones: neutral ink, dusk, slate, steel, pewter, mist, cloud, paper. Wood walnut, brown, oak, sand, cream. Brick maroon, rust, orange. Brass brown, ochre, gold. Green pine, forest, leaf, lime. Teal pine, teal, aqua, ice. Blue navy, azure, sky, ice. Violet plum, violet, lilac. Closest pairs by CIEDE2000 with the mid-tones: dusk-slate 8.7, steel-slate 9.0, brown-walnut 10.0, mist-cloud 10.5, cloud-ice 10.7 (the old closest, ink-dusk, is 10.8); slate was moved from #3c405f (6.2 from dusk) to sit halfway.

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
- Light fills carry sprites only if they differ in lightness from what they touch, not only in hue. Sand and orange are the closest warm pair (12.6), so a sand face under orange hair needs an ink line between them; a steel figure on a steel road, or a dusk crawler on a steel wall, is carried by its outline alone and gets a mist or paper body instead (P-06 legibility pass, PR #133).
- UI text: paper on dusk 11.6, on ink 16.0; mist on dusk 6.4; gold on dusk 8.5.

## 2. Tech spec

- Screen 320x180, integer scale, nearest filter, no mipmaps, 1-bit transparency, whole-pixel positions, no sprite rotation or scaling.
- Rooms are 20x11 tiles, 320x176. The spare 4 px become 2 px ink bars top and bottom. UI sits on a 40x22 grid of 8 px cells. Planned (section 12): a house is a room of 9x6, 14x8 or 20x11 tiles, centred on the screen, and overworld characters are 16x24.
- Sizes: tiles, overworld sprites, stage sprites, items, awards and small FX 16x16. Battle sprites (Swec-gubben and the 8 enemy types) 64x64 (section 8). Bosses and large FX 32x32; Stortrollet 48x48. UI parts in multiples of 8. Backdrops 320x180; `title_logo` 160x48.
- Outline: 1 px ink outside the silhouette of every sprite. Inside, use shade and light colours; ink only for eyes, lenses, mouth, the tie edge and the 16x16 mascot's tie. Tiles have no outline except wall rims.
- Shading: at most 3 tones per material (shade, base, light), light from the top left, no dither in sprites. Backdrops and heat shimmer may use a 2x2 Bayer dither.
- No anti-aliasing anywhere, whatever tool made the image. Every asset, forge-drawn or from Leonardo, uses only the palette: the 16 colours, and the world's mid-tones in tiles and tilesets (section 1).
- Colour budget per image, ink counted, transparent not: 16x16 four, 32x32 six, 48x48 eight, 64x64 eight to ten (suggested; section 8), tiles five, backdrops eight; since 23 Oct a cell of an interior set's furniture kit and an interactable that stands in a thread (the coffee corner, the boards, the breadcrumb sign) eight (section 12.9).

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

Built from the traits bald head with side tufts, round glasses, wide smile, suit jacket, white shirt, dark tie. Original shapes; nothing was traced. He wears a suit jacket everywhere: overworld, stages, battle and title (Dennis, 20 Oct 2026).

**16x16 colours.** The budget is four: ink, sand (skin), paper (shirt V, tufts, lens centres), steel (suit). With four colours the jacket and trousers are one steel suit, and the tie is ink on a paper shirt V. History: the first draft had a dusk tie and trousers, which vanished on the dusk floors of Startsidan and Fyndtrådar, so P-06 run 2 shipped a steel tie and steel trousers on a white shirt (Dennis's pick). The jacket now takes steel, and the tie moves to ink, which reads on the paper V on any floor. The 64x64 battle sprite has its own colours (section 8).

Anchor, `swec_ov` idle_d, with the jacket. Art redo job 1 (P-06 run 14, PR #110) drew it in all 24 frames of `swec_ov` and `swec_side` in `tools/forge_art/mascot.py`. The front torso is rows 11 to 13 (collar, tie knot between paper edges, tie), and the passing frames have two rows. The side view has the shirt on the front column and the ink tie beside it. The head rows are unchanged.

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
...0244004420...
...0224004220...
...0222002220...
....02200220....
....000..000....
```

Dome rows 0 to 3 with a 2 px paper gleam. Paper tufts at the sides. Glasses are two 3x3 ink rings with a paper centre, joined by a 2 px bridge. Smile: ink corners, flat base. Rows 11 to 13 are the steel jacket, open in a paper V that narrows downward, with a 2 px ink tie down the middle; steel trousers, ink soles.

**Overworld, 16x16, 8 fps** (`swec_ov`, 15 frames). West is the east frame flipped and never drawn.

- idle_d: the anchor.
- walk_d (4): frames 1 and 3 are contact, 2 and 4 passing. On contact one foot steps 1 px lower and the other lifts 1 px. On passing the feet meet and the body rises 1 px. The head never changes, so the face does not jitter.
- idle_u: back of the head, same dome and tufts, no glasses, no smile, plain steel jacket back.
- walk_u (4): walk_d from behind.
- idle_r: profile. Head 2 px narrower, one tuft at the back, one lens ring at the front edge with an arm line to the tuft, a 2 px smile curve on the front edge, steel jacket with a paper shirt edge at the front and the tie hanging as an ink column.
- walk_r (4): walk_d in profile; the tie swings 1 px back on passing frames.

**Side view, 16x16, 10 fps** (`swec_side`, 9 frames, boss stages, facing right). Same four colours and the same steel suit, paper V and ink tie as the overworld sprite.

- idle: standing in profile, tie straight.
- run (4): leans 1 px forward, legs scissor, tie streams back 2 px on frames 1 and 3, 1 px on 2 and 4.
- jump: legs tucked, tie flicks up.
- fall: legs apart, tie straight up, 2 px paper glint on the lens.
- stomp: legs together pointing down, head tucked 1 px, a 1 px paper speed line over the dome.
- hurt: head tilted back, glasses pushed up, mouth an ink "o". The blink is engine-side.

**Battle sprite, 64x64** (`swec_battle`): section 8.

## 4. Awards and Likes (16x16, no text)

Each badge is a round plate: ink outline, paper rim, plate colour, one glyph, readable at 1x. The five `_big` versions at 32x32 are redrawn from these. As drawn in P-06 run 13 (PR #121; six colours at most): a round plate with an ink outline, a 2 px paper rim shaded in a crescent on its lower right, the plate lit on its upper left and shaded on its lower right; the thumbs come from one 22 px polygon scaled to fit and flipped for Undvik, and the arrow of Missar målet pokes out of the corner of the cell. They are shown in two places (PR #132): the top right corner of a boss stage's clear card, 6 px in from the corner, for the clear's grade, and a 48x48 market panel over the middle of Marknad's list after a purchase, for the grade that arrived (Undvik for a scam, nothing for a bot's empty parcel). All five are used.

**Redraw of the utmärkelser (26 Oct, Dennis's picks).** The 16 px thumbs were the weak part: at 10 px a block-and-stem thumb read as a "T" (Undvik) or a smudge (Utmärkt), and in greyscale the orange, navy and red plates had the same grey, so only the glyph told Toppklass from Undvik. The three thumbs are redrawn by hand from one silhouette: the thumb stands on the left of the palm, the cuff sits on the left, and the right edge steps in three finger bumps. Bra produkt is it turned up, Undvik the same turned over, Utmärkt the same on a navy plate with a sky-blue echo one pixel up and to the left (two thumbs do not survive 16 px; the 32 px badge keeps two). The glyph has no ink outline at 16 px, because an outline ate a fifth of the glyph and ran into the plate's own. The five `_big` badges at 32x32 come from Dennis's Leonardo picks (web app, Nano Banana 2.1, text prompts only, logged in `docs/ASSETS.md`): the picks were not on one even grid, so each glyph was sampled to 32x32 and redrawn by hand into `tools/forge_art/awards.py` on a plate built in code, which keeps the five rings round and alike. A 32 px glyph keeps the pick's ink outline. Toppklass is a chunky paper star of 16 by 14 (an 18 by 18 one was tried on 26 Oct; Dennis kept the smaller), Utmärkt two thumbs: a sky hand behind on the upper right with its wrist hidden and its fingers showing, a paper hand in front on the lower left (the pick's layout, sky above and to the left with both cuffs showing, read as a muddle at 8x and was turned round the same day), Bra produkt one thumb on a dusk plate, Missar målet three ink rings with the arrow in the bullseye and its feather strokes poking out of the corner, Undvik the thumb turned over on red. Toppklass and Missar målet keep their 16 px grids.

- Toppklass: orange plate, paper star.
- Utmärkt: navy plate, a paper thumbs-up with a sky-blue echo behind it (32 px: two thumbs-up, a sky hand behind on the upper right and a paper hand in front on the lower left).
- Bra produkt: dusk plate, one paper thumbs-up.
- Missar målet: paper plate, ink target rings, orange bullseye, a red arrow landing in it (16 px: beside it) and poking outside the plate.
- Undvik: red plate, paper thumbs-down.
- Likes: no plate, gold thumbs-up, ink outline, orange cuff, paper highlight. As the stage coin it spins in 4 frames: full, three-quarter, edge, three-quarter mirrored.

```
Toppklass  Utmärkt
.....000000..... .....000000.....
...0044444400... ...0044444400...
..004499994400.. ..0044eedd4400..
.00499999999400. .004dee4dddd400.
.04999944999940. .04dde44ddddd40.
0449999449999440 044dde444dddd440
0499444444449940 04deee444deddd40
0499944444499940 04deee444444dd40
0499994444999940 04deee444eeddd40
0499994444999940 04deee444444dd40
0449944994499440 044dee444eddd440
.04994999949940. .04ddd44444dd40.
.00499999999400. .004dddddddd400.
..004499994400.. ..0044dddd4400..
...0044444400... ...0044444400...
.....000000..... .....000000.....

Bra_produkt  Missar_målet
.....000000..... .....000000...88
...0044444400... ...0044444400.88
..004411114400.. ..004444444408..
.00411143111400. .00440000004800.
.04111443111140. .04400444408440.
0441114443111440 0440044004800440
0411114443111140 0440440448440440
0411334444441140 0440404994040440
0411334441111140 0440404994040440
0411334444441140 0440440440440440
0441334441111440 0440044004400440
.04111444441140. .04400444400440.
.00411111111400. .00440000004400.
..004411114400.. ..004444444400..
...0044444400... ...0044444400...
.....000000..... .....000000.....

Undvik  Likes
.....000000..... ................
...0044444400... ................
..004488884400.. ......000.......
.00488888888400. .....04aa0......
.04888444448840. .....04aa0......
0448334448888440 .....0aaa0......
0488334444448840 ...000aaa000....
0488334448888840 ..099aaaaaaa0...
0488334444448840 ..099aaaaaa0....
0488884443888840 ..099aaaaaaa0...
0448884443888440 ..099aaaaaa0....
.04888443888840. ..0990aaaaa0....
.00488843888400. ...00.00000.....
..004488884400.. ................
...0044444400... ................
.....000000..... ................
```

## 5. Master asset list

`data/assets.csv`, columns `id,type,size,frames,area,priority,description`. Frames read `anim:count;anim:count`, descriptions are at most 15 words. It held 145 rows at P-05 (576 baked tileset cells and 510 drawn frames: 219 sprite, 121 tile, 53 UI, 112 glyphs, 5 backdrops); row 146 is the Voltpryl icon, and rows 147 to 149 are the map tileset `ov_map`, the crumb sign `ov_sign_crumb` and the Moderator `ov_moderator`. Order is P0 first, mascot first, so P-06 takes rows in file order, 12 per run (P0 needs five runs). The art redo of 20 Oct redraws most rows; the counts above are from before it.

| Type | Rows | Notes |
|---|---|---|
| player | 3 | Swec-gubben in his suit jacket: overworld 16x16, side 16x16, battle 64x64 (section 8) |
| npc | 9 | Stammisen, Grindvakten, Överklockaren, five clerks (Unet and Webhallon clerks double as store reps), the Moderator. The Moderator is ink with a steel rim (a dark figure needs a lit rim to read on dusk and ink), red eyes and a mist hammer head, in four colours; 16x24 since the cohesion pass of 23 Oct (12.2), with the steel rim on every edge that faces the light from the top left |
| enemy | 13 | 8 battle sprites at 64x64 from Leonardo (section 8); 5 stage sprites at 16x16 for trolls and bots, none for fanboys |
| boss | 4 | Beigetornet, GrillForce, Glödvolt, Stortrollet |
| tile, tileset | 34, 11 | 6 overworld sets (Hub serves S and F), 4 stage sets and the map set `ts_ov_map.png` (section 9); the tiles include the crumb sign |
| backdrop | 5 | 4 battle, 1 title. Painted with the Leonardo connector and shrunk (section 10, PR #112) |
| award, like | 10, 1 | 5 badges at 16x16 and 32x32; coin |
| item | 25 | Ids and icon text from `items.csv` |
| ui, font | 22, 1 | Section 7 pieces, bitmap font. `title_logo` is sketched in Ideogram and redrawn in `tools/forge_art/title_logo.py` (section 10) |
| fx | 11 | Hit, popups, rank-up, cheat flash, poof, fire, shimmer, explosion |

The rows `swec_battle` and the 8 enemy rows in `data/assets.csv` still say 32x32; they read 64x64 once the battle sprites land. Who makes what: tiles, UI, item icons and effects are drawn by the forge (`tools/forge.py`); the 64x64 battle sprites, the backdrops and the title come through Leonardo (section 10).

Legibility pass (PR #133, 20 Oct): four 16x16 sprites are redrawn in the forge with the same sizes, frames and budgets. Grindvakten is in mist with a big orange monitor in an ink bezel at his side and his tiny gate in front of his boots (ink, mist, sand, orange). Överklockaren has ragged hair with an ink brow line between it and his face, and a thermos with its own ink outline and an orange band, held out at his side (ink, orange, sand, sky). Gnällspiken's stage sprite `troll_whiner_st` is a dusk back and a dusk storm cloud with a mist rim around a light mist face, which carries it on the steel stage walls, with sky rain (ink, dusk, mist, sky). A Kylning hazard pool cell (`ov_pool`) is a full 16x16 sheet of sky coolant with a navy bevel on its lower right, so a `~` block reads as one pool, under a dashed orange and ink edge on all four sides with orange corners; one ripple ring, paper on its upper left and navy on its lower right, grows over the three frames and fades, with a paper drip in frame 0 and an orange spark with a paper heart that jumps between corners (ink, orange, navy, sky, paper).

Priority: P0 is the vertical slice, 52 rows (Hub and Stationära datorer sets, mascot, Stammisen, the five enemies of S2, D2 and D3, five awards, Likes coin, UI core, FX core). P1 is the full game, 85 rows. P2 is polish, 8 rows: `_big` awards, title screen, explosion, member avatars.

Tileset slots, 16 per row. Overworld 256x64, 64 slots; stage 256x48, 48 slots. The map set is 256x160, 160 slots, and keeps the overworld slot contract below (section 9).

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

40x22 cells of 8 px; the ink bars are not drawn. `#` wall, `.` floor, `@` player, `I` icon, `B` award badge, `A` avatar (all 16x16), `E` enemy portrait and `P` player portrait (32x32 in the battle grid below, which predates the 64x64 battle sprites), `c` Spambotten copy, `M` mascot, `$` Likes icon and `*` seller star (8x8). All text comes from `tr()`; the layouts use English placeholders.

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

With 64x64 battle sprites (section 8) each `EEEE` and `PPPP` block becomes 8x8 cells; the plates and boxes stay. As built (art redo job 3b, PR #116, `scripts/modes/battle.gd`): cells are 64x64, bottom-aligned with the figure centred. The mascot's cell has its top left at (32, 37), so his feet are on row 100 and the oval under them clears the message box's name tab (it starts at y 102); his head may be at most 51 rows tall to clear the enemy plate `Rect2(4, 4, 144, 46)`, which ends at y 49. The plate is 144 px wide for the names up to 16 characters and grows to the name for a longer one (GrillForce Ugn 9000 is 19 characters and gives a plate of 168 px, which still ends at x 172, well before the enemy's cell); the mascot's plate is `Rect2(172, 66, 144, 46)`, its right edge the menu box's, and the speaker tab over the message box is as wide as the name and moves left when a long name would reach the mascot's plate (`check_s5.gd` part `names` measures all twelve foes). The enemy's cell has its top left at (216, -3), so its feet are on row 60 and its oval clears the mascot's plate (it starts at y 66); an enemy figure may be at most 60 rows tall. An old 32x32 strip is drawn on the same feet, centred.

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

Six rows of 16 px show at a time (8 annonser per cycle, the list scrolls). Row: cursor, icon, title up to 30 characters, shown award, price. As built (PR #132) the list is four rows of 16 px, because the card under six would be too short for its text: a row is the `market_row` strip repeated to 288 px, the item icon in its 18 px well, the title from x 22 and the price right-aligned at x 284, and the row under the cursor is `row_sel`, which replaces the cursor arrow. The shown award is on the card only, since an icon, a 30 character title, the award and a three digit price are wider than the 296 px panel; the scroll arrows sit past the strip. The Dagens fynd board, the sell spot and the bag keep text rows. Köp, Pruta and Tillbaka are the answers of the annons question, drawn as `button` nine-slices in a row above the dialogue box on the right (16 px high, widths from the text, 4 px apart): `up` for an answer, `down` with gold text for the one under the cursor, `disabled` with steel text (mist while the cursor is on it) for Pruta when it cannot be done. Left and right move the cursor. The panel shows the selected seller: avatar, name, stars, sales, description of 2 lines. Dagens fynd threads reuse the screen with the clerk as seller and no Haggle button. As drawn in P-06 run 12 (PR #119): `market_panel` is the dusk panel with a sand rim and a brown inner line, and frames Marknad, the sell spot and the deal threads; the seller stars are 8x8, gold or hollow (a mist outline on dusk), drawn after `Stjärnor:` on the annons card. The same run drew the five 8x8 battle status icons (Triggad, Lagg, Överklockad, Studs, Spärrad; up to five colours, ink outline) and the 24x16 button nine-slice with 8 px caps (`up` a lit mist rim, `down` a dusk face with an ink rim, `disabled` flat dusk with a steel outline). The battle plates show the status icons (PR #125): before the word on the enemy's status line, and as two icons after the mascot's name for Triggad and Lagg. P-06 run 13 (PR #121) drew `market_row` (24x16: an 18 px icon well and a body whose columns 18 to 23 repeat to the width; `row_sel` is a brown bar with sand edges and an orange well rim), which is the list above since PR #132, and the six member avatars (16x16 in an ink frame, four colours), which as built sit beside the grade badge of an annons card, not before the seller's name.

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

Logo 160x48 is the only baked text. It sits at (80, 14) in five colours (ink, gold, paper, orange, maroon): four-pixel strokes, a paper top-left and orange bottom-right bevel, a one-pixel maroon extrusion, chip pins and the tagline in a 6x7 face. The backdrop keeps the sky calm behind the logo and the menu, with a soft ink veil behind `MENU_AT`, and the bottom 30 px dark behind the prompt and the version string. The mascot is the 64x64 battle idle at 1x (PR #123); the old 32x32 portrait was shown at 2x, in the same 64 px footprint. The first state shows "Press any key", which also unlocks web audio; the menu replaces it.

## 8. Battle sprites (64x64)

Swec-gubben and the 8 enemy types are 64x64 in battle (Dennis, 20 Oct 2026). Leonardo's web app draws on an even grid of about 16 to 17 px per pixel, so a 1024x1024 image is about 60 pixels across and 64x64 is its natural size. The 16x16 stage sprites and the 16 px Spambotten copy stay as they are.

| Id | Frames | Facing |
|---|---|---|
| `swec_battle` | idle 2, attack 1, hurt 1 | three-quarter view, turned right toward the enemy |
| `troll_bait`, `troll_pedant`, `bot_spam`, `fan_intal`, `fan_amdo`, `troll_whiner`, `bot_scalper`, `fan_nvidja` | idle 2, hurt 1 each | left, toward the player |

28 frames in all. The player stands lower left and the enemy upper right (section 7), so enemies face left. The looks of each enemy are its row in `data/assets.csv`; camps keep their colour and their flag shape (section 1).

**Colour budget.** Eight to ten colours per 64x64 image, ink counted, transparent not (suggested; the cleanup script holds the number it is given). Only the 16 palette colours, 1 px ink outline outside the silhouette, no anti-aliasing, no gradients, no dither, light from the top left, at most 3 tones per material.

**Swec-gubben.** The same traits as section 3 with the suit jacket: bald dome with small tufts, round black-rimmed glasses, wide smile, jacket, white shirt, dark tie, trousers. The battle prompt (section 10) asks for a dark navy jacket and grey trousers, but navy is not in the prompt's palette line, so the cleanup snaps the jacket to the nearest listed colour (dusk). Settled on the first cleaned images (PR #123): the jacket is dusk `#2b2d4a`, the trousers steel `#5a6182`, the shirt paper and the skin sand. Over all four frames Swec uses ink, sand, dusk, paper, steel, mist, brown and maroon (8 colours). **Shaded** (24 Oct, Dennis's pick, because beside Betestrollet and the fanboys he was the only flat sprite): light from the top left in the colours he already had, so still 8. Brown runs down the right of the head (1 px on the dome, 2 px from the brows down) and under the chin, and on the right edge of a hand; the jacket has a steel lit edge on its left and top; the trousers turn dusk on their right; the shirt is mist only where it meets the right lapel, so it stays white beside the tie. Hand touches add the ear's front edge, the nose's shade under its glint, a lit left lapel, a fold above the left elbow and a shine on each shoe. The script that did it and the flat frames are kept outside the repo with the other hand-pass scripts; the PNGs stay the source.

- idle (2, 2 fps): upright, ready to argue. Frame 2 drops the shoulders a pixel or two and moves the mist lens glint from left to right.
- attack: lunges toward the enemy, one arm out with a pointing finger, tie flipped back, smile unchanged.
- hurt: leans back, eyes become ink dashes, smile a flat line, tufts stand out.

**Enemies.** idle (2, 2 fps) and hurt (1), as before. The hurt frame is a redraw of the idle pose, not a recolour.

**The oval.** The battle backdrops have no plinths, so the battle draws an oval under each pair of feet in code (`GroundShadow`): ink, 49 px wide and 9 high, solid in the middle with a checkerboard rim, centred on the row below the feet. It is ink, not dusk, because dusk is the wall colour of two backdrops.

**Where they come from.** Dennis generates them in the Leonardo web app, the cleanup script snaps them to the palette, and a hand pass fixes what it misses (section 10). The touched-up PNG is the committed source: `forge.py --check` checks its palette and size instead of drawing it.

**As delivered** (art redo job 3, PR #123, 20 Oct). 19 web-app images by Dennis (1024x1024, magenta background, private mode, one pick per prompt of `art-redo/battle-sprites/prompts.md`), cleaned with `tools/leonardo_clean.py sprite`: a palette per character, a budget of 10, `--max-height 51` for Swec and 60 for an enemy, one shared scale for the frames of a sprite. Every image but one sat on a grid of about 17.6 px, so it was rebuilt at scale 1.0 with no resampling. Pedanten (`troll_pedant`) came out on a 10.24 px grid and is shrunk to 0.698, a thin figure 19 px wide with no readable face; Dennis kept him. The hand pass (scripts and raw images in `art-redo/battle-sprites/wip/`): idle frame 2 from frame 1 (head and shoulders 1 px lower, one torso row dropped so the feet stay put); Betestrollet's fishing line and Gnällspiken's raindrops drawn again in paper; the AMDÖ face shading moved from red and orange to brown and sand; the floor line taken out of Swec's hurt frame and his hair wisps redrawn in mist. The feet are fixed: Swec's attack frame is lined up by his head (he lunges with the body), every hurt frame by the centre of its feet. Colours per asset over all frames: `swec_battle` 8, `troll_bait` 9, `troll_pedant` 9, `troll_whiner` 8, `bot_spam` 9, `bot_scalper` 8, `fan_intal` 9, `fan_amdo` 10, `fan_nvidja` 9. The hurt frames lose small loose flecks (stars, sparks) because the cleanup drops blobs under 6 px; the battle plays its own hit spark. The `forge.py --check` notes on `troll_bait` (the 1 px fishing line) and `troll_whiner` (the raindrops) about silhouette pixels without an ink outline are by design.

To redo one sprite (Besserwissern, or Skalpbotten as the Skalperare person): clean the new images with `tools/leonardo_clean.py sprite --max-height 60` at one shared scale for idle and hurt (add `--cells 60:140` when the grid is finer than about 17.6 px), make idle 2 by the shift above, align the hurt frame by the centre of the feet, put the PNGs in `assets/foes/`, then run `forge.py --check`, `tools/shoot_battle.gd` and `tools/check_all.sh`. A rename by itself needs no file change, because the ids stay `bot_scalper` and `troll_pedant` unless the build thread renames them.

## 9. Map tileset (`ts_ov_map.png`)

The world map `MAP` (60x44 tiles, scrolls) draws from `ts_ov_map.png` (`rooms.csv`, `MAP` row, `tileset` column). The full plan, tile by tile, is `/mnt/project-files/world-map/tile-list.md`; this section is its summary. All tiles 16x16, palette and tile budget as section 2. Forge-drawn; Leonardo only for town concepts.

The sheet is 16 slots wide and 10 rows (256x160). It shares the slot contract of the other overworld sets (section 5, `tools/forge_art/README.md` "Overworld tilesets"): `Art.SLOTS` is one table for all of them, so slots 0 to 40 keep their meaning and the map adds its own ids in slots no other set uses.

| Slots | Holds |
|---|---|
| 0 to 15 | Wall autotile, redrawn for the map: a hedge of server racks and cable trays, with the mist rim on sides that face a road. Mask 15 (fully enclosed) fills the interior and must be dark and quiet |
| 16 to 63 | As the hub set (floor, pickup base, help post, Startsidan props and decor); slots not used on the map may stay blank |
| 64, 68, 72, 76, 112, 116, 120 | Building fronts, 4x3 tiles each, read row by row, 16 slots to a row: S Startsidan, M Marknad, F Fyndtrådar, D Stationära datorer, G Grafikkort, K Kylning och överklockning, O Övriga ämnen |
| 124 to 127 | `ov_road`, 4 variants picked by tile position |
| 140 to 141 | `ov_tangle`, 2 variants: the cable tangles of the encounter field |
| 142 | `ov_barrier`, a closed road while the gate is shut |
| 143 | `ov_door_building`, laid over a front's door tile |
| 156 to 157 | `ov_sign_door`, 2 frames that bob |
| 158 to 159 | Free |

**Building fronts.** One design per town, reused for every building of the town; the door sign tells them apart. Row 0 is roof, row 1 windows, row 2 wall. The door is the bottom row, second column, so that tile is a plain wall; back doors sit on a side tile of row 1, which stays free of windows. Each front's look and its roof and accent colours follow the area's accent row (section 1); the list is in `tile-list.md`.

**As drawn** (P-06 run 15, PR #115, `tools/forge_art/tilesets_map.py`). Every cell holds five colours at most, which `forge.py` checks. The hedge is server racks with a dark quiet fill and a mist rim and cable-tray band on each side that faces a road; the floor, pickup base, help post and Startsidan props are copied from the hub set, and its unused door slots are blank. The fronts are a forum page, a bazaar stall, a shop with price tags, a beige case, a graphics card, a radiator and a cardboard tent; D's front keeps column 3 and G's and K's keep column 0 of row 1 free of windows for the back doors. The road stays steel, because Swec-gubben's steel jacket still reads on it by its outline and paper collar, and each barrier tile is a whole trestle.

**Stand-in ids.** The engine's stand-ins in the 16 colours (`Art`) and the Startsidan files stay as fallbacks. The five map ids are in `Art.SLOTS`, and `ov_sign_crumb` is the file `tile_ov_sign_crumb.png`, frames of 16x16 side by side. The table lists what each stand-in looked like.

| Id | Stand-in today | Frames |
|---|---|---|
| `ov_road` | steel with mist specks | 4 |
| `ov_tangle` | lime and forest cable strands on dark ground; must read as "you will be stopped here" without text | 2 |
| `ov_barrier` | red and paper bar on two posts | 1 |
| `ov_door_building` | brown door in an ink frame | 1 (2 would animate) |
| `ov_sign_door` | paper and orange crate | 2 (bob) |
| `ov_sign_crumb` | paper and gold crate; drawn as a gold chevron on a paper signboard | 2 (bob) |
| building front | ink outline, mist wall, coloured roof, a row of windows | slots 64 and up |

`ov_sign_crumb` is not on the map: it stands in the six pinned threads, which draw from their own area sheets, so it stays a file, `tile_ov_sign_crumb.png`. Grindvakten now stands on the road at MAP (51,21) and must read on road tiles as well as on the floor. He does: his uniform and helmet are mist, lighter than the road and the floor (P-06 legibility pass, PR #133).

## 10. Leonardo pipeline

Leonardo.ai makes two kinds of input: battle sprites (web app) and backdrops and the title (connector). Everything else is drawn by the forge: tiles, the map tileset, UI, item icons, effects, the 16x16 sprites and the bosses. Nothing from Leonardo is committed as it comes out; it goes through the cleanup script and a hand pass first.

| Tool | Used for | Not used for |
|---|---|---|
| Leonardo web app (Dennis, 1024x1024, Nano Banana 2.1 with Style None, 4 to 8 images per subject) | The 64x64 battle sprites, the four bosses' among them since the overhaul; the 16x24 characters as a trial (section 12) | Tiles and anything at 16x16 |
| Leonardo connector, Lucid Origin ($0.0075 at 1024x576, $0.0164 at 1536x864) | The 4 battle backdrops, `title_screen`, concepts (such as town looks for the map), contest images | Sprites: it mixes 8 and 16 px pixels and ignores pose instructions, and it has no negative prompt, style preset or reference image |
| Leonardo connector, Ideogram 3.0 | A lettering sketch for `title_logo`, which is then redrawn by hand or in the forge | A final logo |
| `tools/forge.py` | Tiles, UI, item icons, effects, every 16x16 sprite | |

**What Leonardo may receive.** Text prompts, and as an image guide only our own redraws. Never the original SweClockers mascot, Likes icon or Awards, not even as a reference: draw by eye. No real logos, brands, staff or members in a prompt. `title_logo` must never imitate SweClockers' real logo.

**Battle prompt** (web app, 1024x1024), Swec-gubben:

```
Pixel art battle sprite for a retro RPG, NES 8-bit style, on a 64 by 64 pixel grid. A cheerful bald man in three-quarter view turned to the right, full body, standing ready to argue. Big round shiny bald head with small grey tufts at the sides, round black-rimmed glasses, wide friendly smile, dark navy suit jacket, white shirt, dark tie, grey trousers. 1-pixel black outline, flat colours from this palette only: #14121f #2b2d4a #5a6182 #a9b4cf #f1efe6 #6a4332 #d9a877 #7d1f3a. Hard square pixels, no anti-aliasing, no gradients, no dithering. Plain flat magenta background.
```

Negative prompt:

```
blurry, anti-aliasing, gradient, soft shading, 3D, realistic, fine detail, text, logo, watermark, several characters, scenery, drop shadow
```

Shared style block, the prompt's last three sentences, reused word for word in every enemy prompt; only the palette line changes, and only where an enemy needs its camp colour:

```
1-pixel black outline, flat colours from this palette only: #14121f #2b2d4a #5a6182 #a9b4cf #f1efe6 #6a4332 #d9a877 #7d1f3a. Hard square pixels, no anti-aliasing, no gradients, no dithering. Plain flat magenta background.
```

Enemy prompts describe the asset row's look, face left, and end with the style block. They are written in the art thread and logged in `docs/ASSETS.md` as they are used.

**Backdrops and title.** Generated at 16:9 with the connector, then shrunk to 320x180 and snapped by the cleanup script. A 2x2 Bayer dither is allowed in backdrops, and the colour budget is eight. They sit at steel or lighter with at most one thin accent band (section 1), so the ink outline carries the sprites; the title and Övriga ämnen are darker. A hand pass may follow: in battle only the top right, the left middle and the gap between the two fighters show, so what is busy there (the hardware backdrop's pipe loop round the mascot, the glowing beam down to his plate, the radiator behind the boss's head) is wiped to the wall by `tools/backdrop_calm.py` (22 Oct, after Dennis's walk of the GrillForce battle). The connector's result states each cost, and each cost is shown to Dennis. As made in job 5 (PR #112): generate at 1024x576 (Lucid Origin, style None; with no negative prompt, the prompt says what the picture holds and ends with the backdrop style block `Hard square pixels, flat colours, light checkerboard dither, no anti-aliasing. No text, no letters, no logos, no watermark.`, after a palette sentence that names the colours in words, because hex codes did nothing), then `tools/backdrop_prep.py` (crop away letterbox bars, lift the mid tones, and for the title extend the sky, add stars, darken the foreground and lay ink veils behind the text), then `tools/leonardo_clean.py backdrop` (area average to 320x180, palette snap, 2x2 Bayer dither), then a hand pass. The PNG is the source (`tools/forge_art/painted.py`). A backdrop has no baked plinth: the battle draws the oval (section 8). Only the top right and the left middle show in battle, so the busy parts sit under the plates and boxes and the sprite zones stay calm. Ideogram is for lettering sketches only.

**Cleanup script** (art redo job 4, `tools/leonardo_clean.py`, built from `leonardo-test/shrink.py`):

1. Find the image's pixel grid (cell size and offset) from the colour edges.
2. Take the median colour of each cell's centre.
3. Snap each cell to the nearest of the 16 colours.
4. Make the background transparent (backdrops keep theirs).
5. Hold the colour budget it is given (8 to 10 for a battle sprite, 8 for a backdrop).
6. Add a 1 px ink outline outside the silhouette (sprites only).

The frames of one sprite are fitted together at one shared scale (PR #107), so idle, attack and hurt keep one pixel density: `--max-height` sets a ceiling (51 rows for the mascot, 60 for an enemy, from the battle layout), `--height` scales the first frame and gives the others its factor, and `--heights` gives one height per frame for images that came out on different grids.

Then a hand pass fixes what the script missed. The touched-up PNG is the committed source; `forge.py --check` checks that it uses only the palette, stays in its budget and has the right size, instead of comparing it to a render.

**Downloads.** A cloud session reaches `cdn.leonardo.ai` only if Dennis has added the domain to the project's cloud environment (allowed domains). Try one download first; if it is blocked, Dennis downloads the image and uploads it.

**Rights and logging.** Dennis confirmed on 20 Oct that his paid Leonardo plan gives him ownership of the output (Leonardo's terms, updated 19 Jan 2026, clause 8.3; the API FAQ says the same for API generations), which the contest needs, since he guarantees his rights and licenses the entry to SweClockers and ASUS. That holds on three conditions: generate privately (private mode in the web app, `public: false` through the API), since public outputs are licensed to every Leonardo user; never use free-plan outputs, which belong to Leonardo; and never prompt for the likeness of a real person (ToS 5.2(h)(iii)). Every Leonardo asset is logged in `docs/ASSETS.md` with tool, model, prompt and cleanup step, and the Leonardo spend goes beside `docs/TOKENS.md`.

## 11. Rules

1. Do outline in ink outside the shape. Don't outline in any other dark colour or draw ink lines inside (eyes, lenses, mouth, tie edge and the 16x16 mascot's tie excepted).
2. Do stay inside the 16 colours and the per-size budget, whatever tool made the image. Don't blend, dither sprites, anti-alias or fade with alpha.
3. Do carry sprites on light fills over dark floors. Don't use red, maroon, steel or violet as the main fill of anything the player must read there. The 16x16 mascot's steel suit is carried by his sand head, paper V and ink outline.
4. Do pair every camp and state colour with a shape. Don't rely on hue alone.
5. Do draw from the traits and your own shapes. Don't trace, import or recolour any SweClockers original, use real logos, real staff or real members, or put text in sprites except `title_logo`.
6. Do give Leonardo only text prompts and our own redraws. Don't upload the original SweClockers mascot, Likes icon or Awards to it, and don't commit its output before the cleanup script and a hand pass.
7. Do log the tool, model and prompt of every asset in `docs/ASSETS.md`, and the Leonardo spend beside `docs/TOKENS.md`.
8. Do generate Leonardo images privately on the paid plan (private mode in the web app, `public: false` through the API). Don't use free-plan or public outputs, and don't prompt for the likeness of a real person.

ASSUMED:

- The asset list is `data/assets.csv`, not a CSV block, because 145 rows would break the word cap; the page keeps its spec.
- Rows beyond the brief: title screen, 5 `_big` awards, 6 member avatars, UI pieces. The three clerks without an NPC tile (Eljätten, Inkomplett, NetOffNet) appear as post avatars, and since PR #135 stand behind their deal posts in F1 as scenery (`data/clerks.csv`); since 24 Oct the posts stand a row into the room with all five clerks behind them, Unet's and Webhallon's included, clear of the HUD band.
- A board that has nothing more to give (a paid news board, a solved or closed help post, a spent Dagens fynd board) is not drawn again: `Art.used` takes the last frame of its strip and maps its colours to the palette's greys (`USED_GREY`: ink, dusk, steel, mist and paper stay, dark accents go to steel and light ones to mist), so it needs no PNG or `data/assets.csv` row and follows any redraw of the board (PR #135).
- Overworld tilesets need 64 slots, not about 48, because shared tiles plus decor fill 50 to 59.
- The HUD overlays the wall row, because rooms are 320x176 and leave 4 px. S2 is the exception.
- Battle portrait is three-quarter, not a back view, to keep the traits visible.
- Enemies face left, toward the player (from the art redo hand-over of 20 Oct; the page did not say before).
- The 16x16 jacket anchor in section 3 is a target for the forge redraw, not a drawn frame; job 1 may adjust it.
- The battle sprite's jacket colour is open until the first cleaned image (section 8).
- Font is an 8x8-cell sheet; P-09 confirms the import format at M0 (BMFont or Godot image font).
- Colour-blind checks are simulation only; no testers.
- Tileset bake script ships with P-06's first run.
- Priority P0 is the M3 vertical slice plus the enemies of S2, D2 and D3; sprite frame counts and fps are starting values that P-10 may retune on the build.

## 12. Overhaul for 1.0.0 (planned)

Source: Dennis's interview of 21 Oct 2026 and his boss decision of the same evening (the side-scroll stages leave 1.0.0 and the bosses are fought in the battle, `/mnt/project-files/ideas/boss-and-progression-decisions.md`); the schedule is `docs/ROADMAP-1.0.md` (A1 to A6) and the world is `docs/WORLD-1.0.md`. The pictures are in `docs/screenshots/art-overhaul/` and are mock-ups drawn over the game's own tiles and sprites, not final art: `1-interior-marknad.png` and `2-interiors-stationara-fyndtradar.png` (interiors, option B against today), `3-exterior-marknad.png` and `4-exteriors-three-towns.png` (towns), `5-house-kit-marknad.png` and `6-house-kit-stationara.png` (the house kit at three sizes, outside and inside).

### 12.1 What stays and what changes

| Stays | Changes |
|---|---|
| 320x180, the 16 colours, integer scale, no anti-aliasing, the colour budgets (section 2) | Overworld characters: 16x24 instead of 16x16 |
| 16x16 tiles, the slot contract of the tilesets (section 5, `tools/forge_art/README.md`) | The four bosses: 64x64 battle sprites (12.7) |
| The 64x64 battle sprites and the backdrops (done, not reworked); the side-scroll stage art, dormant with the stages | The house kit, the town ground, the interiors (12.3 to 12.5) |
| Swec-gubben's suit jacket, bald dome, round glasses, tufts, tie | The pipeline: Leonardo is tried for 16x24 characters (12.6) |
| The Moderator, 16x16 (until the cohesion pass of 23 Oct made him 16x24 like the rest, 12.2) | Shadows under props and characters, shade under walls (12.5) |

### 12.2 Characters at 16x24

- **Size.** An overworld character frame is 16 px wide and 24 px tall; a strip is `16 x frames` wide. The engine takes the frame height from the file, so 16x16 and 16x24 characters stand on one screen (the Moderator was the last 16x16 one until the cohesion pass of 23 Oct; if the redraw of the existing NPCs is cut they stay 16x16 beside a 16x24 Swec). Tiles stay 16x16.
- **Anchor.** The feet are on the bottom row of the frame, and the frame's bottom edge is the bottom edge of the tile the character stands in; the head overlaps the tile above. Collision stays one tile. A character is drawn in front of what is behind it and behind what is in front of it, by the row of its feet. On a room's top row the head is under the HUD band, which fades while it is (GDD-tech section 26), so the top two rows of the head need no special care.
- **Proportions.** A tall chibi: the head about 9 to 10 rows (the big round dome of the battle sprite, so the glasses, tufts and smile read), the body 8 rows, the legs 6. His look follows the battle sprite, not the other way round: bald dome with side tufts, round glasses, wide smile, suit jacket, white shirt, dark tie.
- **Colours.** Budget **six with ink counted** (fixed by the first cleaned frame, as for the battle sprite; `forge.py` holds a 16x24 asset to it): ink, sand (skin), paper (shirt, tufts, lens centres), steel (trousers), dusk (jacket) and mist (the shirt's shade). The legibility rule stands (section 11 rule 3): on dusk floors the suit is carried by the outline, the sand head and the paper collar, and every frame is checked on the Startsidan and Fyndtrådar floors.
- **Frames, overworld** (`swec_ov`, the same 15 as today): idle_d, idle_u, idle_r (1 each) and walk_d, walk_u, walk_r (4 each, 8 fps); west is the east strip flipped. Contact frames drop one foot a pixel, passing frames lift the body a pixel, the head never changes so the face does not jitter (section 3).
- **Stage frames: none.** The side-scroll stages leave 1.0.0, so `swec_side` and the five stage enemies (`spr_enemy_*_st_<anim>`) stay 16x16 as drawn and are not redrawn.
- **NPCs.** The eight NPCs (every `npc` row of `data/assets.csv` but the Moderator's) follow at 16x24 (A3). Their strips keep the names `spr_npc_*_idle`; the Moderator's strips stayed 16x16 until the cohesion pass, and the 64x64 battle strips are not touched. **Done (22 Oct):** all eight are in as two-frame idles from Leonardo picks plus a hand pass (section 12.6, `docs/ASSETS.md`). **New NPCs (A6, 22 Oct):** the eight small-house people of V9 (S2 Regelvakten, S3 Nya medlemmen, S4 Buggjägaren, M3 Köpesökaren, F4 Kvittomannen, D4 Chassifrågaren, G4 Kortägaren, K4 Pastamannen), who wore Stammisen's sprite, are drawn in the forge (`tools/forge_art/npcs.py`) on the same skeleton and the same six-colour budget, `spr_npc_<id>_idle.png`, two frames each. They are a hat, a hair colour or a hood, a body colour and one prop each, so no two houses show the same person; `docs/screenshots/a6-npcs/` has each in its house. They ship as drawn unless a Leonardo pick from batch 5 beats them.
- **Cohesion pass (23 Oct).** The whole cast was lined up on dusk, brown and steel floors. Two rules came out of it and are kept from now on: a character's one strong hue may cover the hair or hat and the top, never the trousers (steel or brown, with ink shoes); and the face is two 1x2 ink eyes at columns 5 and 10 of rows 6 and 7 (row 7 and 8 in idle frame 2), with expression carried by the brows on row 5 and the mouth, unless glasses or goggles are the character's trait. Överklockaren's legs went from orange to steel and Eljätten's cross eyes became the shared eyes (a hand pass on the painted PNGs), and the Moderator was redrawn on the 16x24 skeleton (`tools/forge_art/moderator.py`: an ink cowl on rows 0 to 11 and a robe to row 22, the steel rim drawn on every ink pixel whose left or upper neighbour is empty). A shade tone on every NPC's clothes was tried and left out: it read only at 4x and cost one or two colours over the budget of six.
- **Women among the NPCs (25 Oct).** Dennis found no women in the cast, so five of the sixteen are women: Unet's, Inkomplett's and NetOffNet's clerks, Nya medlemmen and Buggjägaren (`tools/forge_art/npcs.py`; the three clerks left `painted.IDS`). The cue is the silhouette: long hair that frames the face from the brow to the shoulders (hair on columns 1 to 3 and 12 to 14 down to row 12, where its ends lie on the shoulders) with an ink lash at the outer corner of each eye on row 5. A bun, pigtails or a ponytail were tried and read as odd hair at 1x, so they are not used. Hair colour, a fringe and a hat tell the women apart; a skirt (steel, rows 20 and 21, sand legs on row 22) is optional. NetOffNet's clerk has brown skin (the skin ramp's `5`), the first NPC not in sand. Names ending in -mannen stay men, and so do Regelvakten and Kortägaren (Dennis).
- **Vehicle.** Built in V8 (22 Oct): the ride set `swec_ride`, 16×24 a frame like the walk set and the same anchor (`idle_d`, `idle_u`, `idle_r` of one frame and `roll_d`, `roll_u`, `roll_r` of two, west by flip), and the bag icon `key_turbostol` (16×16); no run button. It is drawn by hand in `tools/forge_art/ride.py` on the Swec's painted idle frames, with a lime RGB strip as its one accent (seven colours, ink counted, `TALL_BUDGETS` in `forge.py`), not in Leonardo.
- **Names.** `spr_player_swec_ov_<anim>.png` stays; only the height of the file changes. The `data/assets.csv` row `swec_ov` says 16x24.

### 12.3 The house kit

Every town has one front design (section 9: a forum page, a bazaar stall, a shop with price tags, a beige case, a graphics card, a radiator and a cardboard tent). The kit makes three sizes of it without drawing new fronts: a front is 4 columns by 3 rows today, columns 0 (left end), 1 (the door), 2 (a plain wall piece) and 3 (right end), and the sizes are assembled from them in code by the map loader. *As drawn (A4):* the seven fronts are redrawn in `tools/forge_art/fronts.py` so the three sizes meet without a cut motif: columns 0 and 3 are the ends, 1 the door piece and 2 a plain piece that repeats, and a motif that spans the front (a canopy, a roof line, a rack) is drawn on columns that fit side by side whatever the size. `tools/shoot_map.gd` (under `xvfb-run`, `--out=<png>`) draws the whole map as the engine draws it, which is the way to judge them.

| Size | Outside | Columns | Inside |
|---|---|---|---|
| Small | 3 x 3 tiles | 0, 1, 3 | 9 x 6 |
| Medium | 4 x 3 | 0, 1, 2, 3 | 14 x 8 |
| Large | 6 x 3 | 0, 2, 1, 2, 2, 3 | 20 x 11 |

- **One door**, on the bottom row of the door column; the door tile is `ov_door_building`. No other tile of a front is a way in.
- **Landmarks** have their own front: Beigetornet's hall in Stationära datorer (a large front with a tall sign, the biggest in town) and Stortrollet's hall in Övriga ämnen (a large front of its own). Two new fronts, drawn in the forge. *Drawn (A4):* each is a 6 x 3 block of tiles of its own (`ts_ov_map.png` slots 160 and 166, six columns by three rows) with the door in the third column; `hall_d` is a beige case seen from the front, lower at the wings, with a tall navy diskette sign over its two middle columns that stands above the roof; `hall_o` is the cardboard-tent front scaled up to six tiles with a gold crown banner over the door.
- **Locked houses** use the town's front with the door tile replaced by a boarded door and a small board that says Under uppbyggnad. One new tile and one new prop per town set (the board), drawn once. *Drawn (A4):* one boarded door (slot 172, laid over the door tile instead of `ov_door_building`; it replaces the padlock, which stays for gated doors) and one closed sign of two frames (slots 173 and 174, the `ov_sign_closed` that `sign_<id>` shows beside a locked house), common to every town, so the town's own front stays untouched.
- **Open plots** are a fenced lot with a sign and a bit of scenery (two props), so a plot reads as a lot and not as a hole. Two props in the map set. *Drawn (A4):* a lot kit of ten tiles in the map set (slots 208 to 210 the back fence, left, middle and right; 224 to 227 the middle row, the left fence, the ground with the sign, the ground with a tuft or a rock and the right fence; 240 to 242 the front fence), which `tools/build_world.py` lays in `props.csv` over each plot's footprint, three or four tiles wide (a four-wide row repeats the middle piece), so a plot reads as a fenced lot. A stub road's gate (`locked_road`) is the stub barrier (slot 175), a trestle with a notice, not the boss barrier.
- **Stairs** inside a house are two tiles, up and down, in each of the three interior sets that have a second floor (Stationära, Grafikkort, Kylning). *Drawn (A4):* `ov_stairs_up` and `ov_stairs_down` are slots 64 and 65 of the three interior sets, which are now 256 x 80 (the first four rows are the room tiles, the props and the decor as before): a railed flight on an ink well with a big gold arrow, flipped for down. *Redrawn (23 Oct, section 12.9):* a flight of broad steps in wood or metal against the north wall with its top on the wall above, and a stairwell going down; no arrow.
- **Door signs**: the existing `ov_sign_door` stands beside every house; its text is the thread title (`docs/WORLD-1.0.md` section 9).
- The accent colours and rim of each front follow the area's accent row (section 1).

### 12.4 Town ground and signage (option C, reduced)

Each town gets its own ground so the player can tell where they are before reading the name: the road and yard tiles of the map set carry the town's accent (Startsidan dusk paving with a navy square, Marknad brown cobbles, Fyndtrådar dusk with lime kerbs, Stationära datorer beige paving, Grafikkort ink with orange vents, Kylning ink with sky pipe-covers, Övriga ämnen ink with violet litter). Signage is a street sign or banner per town, drawn once as a prop of 2 x 1 tiles, plus the door signs. Animation is at most one detail per town (a flag, a fan, a LED), two frames at 2 fps, in the tileset, with no scripted motion. All of it is calm: no more than a handful of props per screen. *Note for A5:* Swec's jacket is `dusk` (`#2b2d4a`), so a town whose ground is ink or dusk (Grafikkort, Kylning, Övriga ämnen and their interiors) needs a floor a step lighter than the jacket, or the outline, the sand head and the paper collar carry him alone (section 11 rule 3); the A4 fronts leave the ground tiles alone.

*Drawn (A5):* the ground is eight tiles for each town in `ts_ov_map.png` slots 256 to 311 (`tools/forge_art/town_ground.py`; six plain variants and two with a feature, so one tile in four carries a vent, a price tag, a pipe cover, a navy square or a bit of litter): Startsidan dusk slabs with navy joints in dashes, Marknad brown cobbles in running bond with ink mortar, Fyndtrådar dusk slabs with forest joints and a lime corner, Stationära datorer brown slabs with dashed ink joints and sand rivets, Grafikkort dark bricks (dusk with ink mortar) with a vent of five orange dots, Kylning dusk plates with ink grooves and sky bolts and a navy pipe cover, Övriga ämnen dusk with violet litter. The road and the fields stay as they were. The signage is one sign for each town (`town_signs.py`, slots 312 to 339, 2x1 tiles and two frames, hung on the north hedge above the town's yard by `data/town_signs.csv`), and it carries the one animated detail of the town, at 2 fps with the other animated props: Startsidan's unread dot blinks, Marknad's pennants sway, Fyndtrådar's price tag swings, Stationära's LED blinks, Grafikkort's two fans turn, Kylning's bubbles run along a pipe and Övriga ämnen's question mark bobs. None has words; the door signs stand as they were. The paving of Grafikkort, Kylning and Övriga ämnen and their interiors is dusk, the colour of Swec's jacket (the plain interior floors there were ink): he is carried by his ink outline, his light collar and the oval under his feet (looked at in the first frame of G1, K1 and O1), and the floor a step lighter than the jacket that this note asks for (steel) was not tried: it would be the brightest ground in the game. If the walk finds him lost on them, that floor is the next thing to try, and `SKIN_SIZES` 0 brings the plain ink floors back.

### 12.5 Interiors that match their houses (option B) and shadows (option A, reduced)

- **Repeat the front.** An interior's wall face, floor and rug repeat the materials of the front of the same town: Marknad's brown planks and awning, Stationära's beige case, Fyndtrådar's price banner, and so on for the other four, following the recipe of the mock-ups. A large front is a large room: the roof, wall and door repeat, and the door of the interior is the one door.
- **Calm.** No worn paths, stains or cracks, no extra clutter beyond the props that the room's content needs (the mock-ups' known weakness: option B's first draft was heavier than today's, so the final is lighter).
- **Shadows and wall shade** (code, no new tiles): a 3 px skirting shade under the top wall and 2 px beside the left wall in the floor's shade, a silhouette shadow 1 px right and 2 px down under every prop, and an oval under each character's feet (drawn once into a cached `ImageTexture`, as `GroundShadow.oval` does, never as many `draw_rect` calls). Light comes from the top left.
- **Door mats** are not drawn: the interior has one door and the player arrives on the tile in front of it.

*Drawn (A5):* the shadows are `scripts/ui/cast_shadow.gd`: the shade a wall leaves is `SHADE_TOP_PX` 3 rows and `SHADE_SIDE_PX` 2 columns in the shade of the floor it falls on (the ramp of section 1: ink and dusk shade to ink, steel to dusk, brown to maroon), a prop's silhouette lies `SHADE_PROP_DX` 1 px right and `SHADE_PROP_DY` 2 px below it, and the oval under each character is `SHADE_OVAL_HALF_W` 6 by `SHADE_OVAL_HALF_H` 2 (13 by 5 px); each is a palette colour, never blended, drawn once into a cached texture. The interiors' skin is `tools/forge_art/interiors.py` (slots 80 to 99 of the seven interior sets): the north wall's FACE repeats the front (Marknad's orange and paper awning over a plank shelf with a crate and a tagged box; Stationära's two drive bays and a lime light on beige, over a row of vent dots; the hub's notice wall, navy header and paper cards, sky for Startsidan and lime for Fyndtrådar; Grafikkort's steel fins over a red board with an orange trace; Kylning's pipe with clamps over a radiator; Övriga ämnen's violet tent over cardboard with two notes), the side and bottom walls are the town's material (planks, panels, board, fins, cardboard) with an ink contour and a lit lip, and the floors are the town's ground indoors. The runner of option B and the door mats are not drawn (calm). The houses that wear it are the ones `SKIN_SIZES` allows, large first.

### 12.6 Pipeline for 16x24 and the boss art

1. **Prompts** are written by Claude in the art thread and logged in `docs/ASSETS.md`. A character prompt is the battle prompt of section 10 with the grid line changed to `on a 16 by 24 pixel grid, tall chibi proportions, front view standing` (or back, or side), the character described by its traits, and the style block unchanged.
2. **Generation** by Dennis in the Leonardo web app (Nano Banana 2.1, Style None, private mode on the paid plan), 4 to 8 images per prompt, the best one or two uploaded.
3. **Key poses.** Three per character: front, back and side. They go through `tools/leonardo_clean.py` (grid, snap, budget, outline) at the size above.
4. **Boss battle sprites** are enemy prompts of section 10 (the 64 by 64 grid, the boss's look from its asset row, facing left, the style block unchanged), one prompt for the idle pose and one for the wind-up or state pose of each boss.
5. **Frames** are built by hand in the forge from the key poses (`tools/forge_art/mascot.py` and the NPC modules), with the contact and passing rules of section 3. A walk cycle is never generated.
6. **Check.** `python3 tools/forge.py --check` checks palette, budget and size; the first frame of every new asset is looked at in the engine on a dusk floor.
7. **Trial and fallback.** Batch 1 (the Swec key poses) is the trial of Leonardo at this size. If the grid will not hold at 24 rows, the 16x24 Swec is drawn by hand in the forge, as the 16x16 one was, and Dennis picks between the two; that keeps A1 in `main` by G1. **Result (21 Oct):** the grid did not hold at 24 rows (round 1 came out 20 x 30 squares and shrinking lost the face), but a second round whose prompt asked for a small figure and gave our own forge redraw as the image reference came out on a clean 32 px grid at 18 x 26, 18 x 26 and 16 x 26 squares for the front, back and side. The cells are kept as drawn and one repeated torso row, one repeated leg row and the outer rim of the tufts are dropped to make 16 x 24 (`docs/ASSETS.md`); the walk is built by hand. **NPCs (22 Oct):** the same reference worked only for the Swec himself. Given as the image reference for a different person, the pick came out on the app's own finer grid (about 22 to 28 x 35 to 41 cells), and a mechanical reduction to 16 x 24 broke the outlines and the faces. Each NPC is therefore a hand-written 16 x 24 grid on the Swec's skeleton that keeps the pick's hair, hat, clothes, colours and prop, with a second idle frame one pixel lower in the head. For the new NPCs (A6) the better test is a stand-in of each character drawn in the forge as the image reference, with the wording "the same character as the reference" and "on a 16 by 24 pixel grid". **Batch 5 does this (22 Oct):** each of the eight prompts has its own forge drawing as the reference, laid out like the Swec's (a 16x24 figure of 32 px squares on flat magenta, `refs-batch-5/`); if the grid still comes out finer than 32 px the forge drawings stay.

| Batch | Asks for | Prompts | Needed by |
|---|---|---|---|
| 1 | Swec-gubben key poses (front, back, side), overworld | 3 | Mon 26 Oct |
| 2 | The eight existing NPCs at 16x24 | 8 | Fri 30 Oct |
| 3 | The four bosses at 64x64: idle pose and wind-up or state pose each | 8 | Fri 30 Oct |
| 4 | Only if the page phases land (a Should): one backdrop variant per boss, made with the connector by Claude, each cost shown to Dennis | up to 4 | Sun 8 Nov |
| 5 | The vehicle (if go) and the new NPCs (8 to 10). The eight NPC prompts are written (`batch-5-npcs-16x24.md`, optional: the forge drawings ship without it); the vehicle was built by hand in the forge on 22 Oct, so it has no Leonardo prompts | up to 12 | Wed 11 Nov |

### 12.7 Boss battle sprites (the four bosses)

The bosses are fought in the turn-based battle in 1.0.0 (Dennis, 21 Oct), so they need what every enemy has there and no stage art. Four 64x64 battle sprites in the pipeline of section 8: Beigetornet (a beige tower case with an angry floppy-drive face), GrillForce Ugn 9000 (a triple-fan card glowing red), Glödvolt 850 (a scorched supply with swollen capacitors) and Stortrollet (the troll on his gaming-chair throne), drawn from the looks of their stage rows in `data/assets.csv`, facing left, with a budget of 10 and the enemy height (`--max-height 60`).

- **Frames.** idle (2, 2 fps) and hurt (1) as for any enemy (section 8), plus `telegraph` (1), the wind-up shown under the red "!", and one state frame where the boss's signature rule needs one: Beigetornet `dazed`, GrillForce `throttle` (blue), Glödvolt `core` (the capacitors gone). Stortrollet needs none: his gold and red bait are the Likes icon and the Undvik award, which exist.
- **Glödvolt's capacitors** are three small targets beside him, drawn in the forge at 16x16 (the stage's `st_capacitor` look, idle and popped), not part of his 64x64 cell.
- **Gauges** (an extra) reuse the stage's `heat_meter` and `boss_pips` cells in the battle's plate; no new art.
- **Page phases** (an extra) change the backdrop and the music: a backdrop variant per boss from the connector (batch 4), cleaned as in section 10, only if that extra lands.
- **Minion waves** (an extra) use the trolls' and bots' existing 64x64 battle sprites.
- **Not drawn.** The stage tilesets, the 32x32 and 48x48 stage bosses, the 16x16 stage enemies, the stage hazards and `StageArt.draw_backdrop` stay as they are, dormant with the stage code, for a later minigame.

### 12.8 Changes to the rules and the asset list

- **Rule 3** ("carry sprites on light fills over dark floors") applies at 16x24 with the six-colour budget of 12.2.
- **Section 2**: the sizes line gains 16x24 for overworld characters; the colour budget line gains "16x24 six".
- **Rule 6** gains "the Leonardo web app is used for 16x24 characters and the boss battle sprites".
- **`data/assets.csv`** (149 rows, 153 with the four `boss_*_battle` rows A2 added, 161 with the eight small-house NPC rows A6 added): `swec_ov` becomes 16x24; the eight NPC rows (not `ov_moderator`) become 16x24; four new 64x64 boss battle rows (`boss_*_battle`: idle, telegraph, hurt and the state frame of 12.7) and one 16x16 row for Glödvolt's battle capacitors; the stage rows (`swec_side`, the `*_st` enemies, the `st_*` tiles, the four stage bosses) stay as they are and are marked dormant; new rows for the two landmark fronts, the locked front and its board, the lot, the stairs, the town signs and the town grounds, and for the new NPCs and the vehicle (`swec_ride` and `key_turbostol`, which V8 added). Each Leonardo asset is logged in `docs/ASSETS.md` with tool, model, prompt and cleanup step, and the Leonardo spend beside `docs/TOKENS.md`.

### 12.9 The physical forum (23 Oct)

Dennis's review of A5 (23 Oct): the world did not match the characters, it was too cluttered, and it had no physical objects: the rooms were floors covered in icons (ribbon cables, sticky notes, coffee rings) round 2x2 blocks that were pictures of things lying flat. The answer, from his interview the same day: up to 32 colours if everything is coherent (section 1), the interiors first and the map after, the forum carried by walls, screens and boards with physical things such as computers and fans instead of floor icons, the interactables unchanged in what they do, about a week and a half. His reference pictures (a paid pixel-art pack) are a mood board only and are never traced, sampled or shipped. Stationära datorer is the first area done; the mock he approved is `/mnt/project-files/world-look/D1-before-after.png`, and his note on it was that the stairs must look like stairs.

- **Things, not icons.** A room is furnished with pieces at the characters' scale in the same 3/4 view (the shared parts in `tools/forge_art/furniture.py`, an area's pieces, skin and stairs in its look module `look_<area>.py`; each area's pieces are listed in its own paragraph after this list). A piece stands on a block of `#` tiles of the grid, which is how the rooms always had furniture, so no path changes; it never reaches into the tile north of its block, and its feet are on the block's last rows.
- **Hangings.** The forum is carried on the north wall: screens, a board of pinned threads in two halves, a clock, a framed post, a shelf, and the top of a flight of stairs. A hanging is one tile drawn over the face of the wall (the wall tile with floor south of it). In a 20-wide room the HUD band covers the wall's columns 0 to 9 until a head is under it, so most of what hangs there is right of the band.
- **The floor is quiet.** No decor on it but, at most, one sheet of printouts beside a bench. Each kit has a rug (slot 148), but no room lays one for now: Dennis found a rug in the middle of every house too much and places them himself after a playthrough (23 Oct). Each area's floor, wall top and the face of its north wall are its look module's (its paragraph below). The face's ends carry no lit lip (`face_lit`), which keeps a face cell at five colours.
- **Stairs** are a flight against the north wall, of broad treads (2 rows), a lit nosing and a thin riser in shade under it, four steps to the tile; the hanging above (`stairs_top`) carries the flight on up through an opening in the wall under a slate lintel, each step a tone darker. Down is a stairwell in the floor whose treads go darker as they go down. A look module names the material: wood, metal, or a ramp of six colours of its own (`interiors.ramp_of`); Stationära's steps are beige, Grafikkort's and Kylning's metal. Broad treads and thin risers are what make it stairs from above; thin treads between dark gaps read as a ladder (the first try). D2's and D3's stairs moved from row 2 to row 1, against the wall, like G2's and K2's.
- **The doors** are drawn from the skin in a set in the new look (its look module's `NEW_LOOK`): the exit is the floor running through a gap in the bottom wall with a doormat in it, the boss link a heavy dusk double door in an ink frame with a red lamp over it, lit for two frames and dim for two.
- **The interactables** stand among the furniture as things too (`tools/forge_art/tiles.py`, the crumb sign in `tilesets_map.py`). Since the sci-fi towns (23 Oct) they are a neutral sci-fi that stands in every town, the family of the map's door sign: slate housings lit pewter, an azure frame round a navy screen, sky and ice light. The Kaffemaskin is a steel coffee pod with an azure strip, a lime ready light and a paper mug of coffee in an ink niche, its curl of steam (no outline) swaying between the frames; the news board is a holo screen on a slate stand with a red masthead and its title, a picture and the lines of two articles, and a gold new-post dot that blinks; the help post is a holo speech bubble on a slate post with a big paper question mark that nudges up a pixel; the breadcrumb sign is the door sign's board on its pole with a gold chevron that steps a pixel towards the way out. They are drawn in fixed colours, not slot letters, so they look the same in every area; a used board still turns to the five greys (`Art.USED_GREY`). The first, wooden versions (a coffee corner on an oak cabinet, a notice board on legs, a flip chart, an oak signboard) lasted an afternoon. The pickup base, the padlock and the item icons stay as they were.
- **Budgets.** A tile cell keeps five colours. A kit cell (slot 112 on) and an interactable, as a tile and in slots 31 to 36 of every set, hold eight, ink counted (`forge.py`, `KIT_BUDGET`, `OBJECT_BUDGET`): a piece is several materials of three tones each.
- **Rules**: light from the top left, a 1 px ink outline round every piece and interactable (a hanging that lies flat on the wall and a rug have none; the floppy shelf, which stands out from it, has one), at most three tones a material and one highlight, and the shadow is the engine's (section 12.5), never drawn.

The slots of the kit rows and the `props.csv` rows that place them are in `tools/forge_art/README.md` ("Overworld tilesets") and `docs/GDD-tech.md` section 34.

#### Marknad

The second-hand market as the neon night market (`look_m.py`, 23 Oct), the inside of the town's brick hall at night (`fronts.front_m`), drawn from the map's own pieces so the inside and the outside stay one drawing. A wooden hall came first the same afternoon (pewter slabs, rust brick, bunting); Dennis's call that each area's interiors take their town's sci-fi look redrew it before it shipped. The floor is the square's herringbone brought in (`town_ground.HERRING`): brown bricks of 8 by 4, lying and standing, with walnut joints on each brick's right and foot, quieter than the square's (no glints, no puddles); the four variants keep their edges and lay one brick inside the tile as two halves, a different one each. The wall top is the hall's roof at night, walnut shingles with ink joints, with a brown lit lip; the face of the north wall is the hall's brick at night as on its front (`fronts._bricks`, maroon with walnut mortar) with a thin sky neon strip low on it and a walnut skirting. The furniture keeps the wooden hall's places and is lit for the night: a market stall (the hall's orange and mist awning on two posts, a string of gold lights under its hem, a trestle table with a used graphics card whose stripe glows, a boxed part and a red neon price tag), crates of used hardware (an old monitor still on, azure, and a cable sticking out of the big one), a glass case of used CPUs and RAM on navy cloth with an ice glint and a sky strip along its front, and a pegboard of four used graphics cards with red, lime, sky and orange stripes, each 2x2; the two ends of the sell counter, 1x1, a cash register with a lit lime display and paper bags. The counter is brown on walnut with a sky strip under its lip. On the wall: a string of gold lights that sags from tile to tile, a window on the night (navy glass, the street's neon azure at its foot), and the three neon signs of the hall's roof on ink boards (`fronts.neon`, `thumb`, `bubble`, `arrow`): the like in red (M1, M3), the quote in sky (M1) and the reply arrow in lime (M2). Its rug, navy with a sky border, is drawn but laid in no room, like every area's for now. The annonstavla is a cork board on walnut legs in a brown frame with a sky neon strip along its top over three paper ads and two swinging orange tags, and the sell spot is the middle of the night counter with a brass scale and a gold coin that glints, so the counter reads as one across its three tiles. The doormat is ochre, lit like the hall's windows, with walnut stripes, the floor's joint colour, so the exit keeps five colours. The shadow on the brick is maroon, as on the square.

#### Grafikkort

An overheating GPU lab in the town's dark industrial station (`look_g.py`; Dennis, 23 Oct: each area's interiors take their town's sci-fi look, so this skin and kit follow Grafikkort on the map, `map_looks.py` and `fronts.works`). The floor is the town's diamond plate one step lighter, steel with a pewter ridge and a slate shade every 4 px, so Swec's dusk jacket reads on it: plain, with a plate seam, with a drain grate or with a weld line (three colours, so the exit keeps five; the doormat is dusk rubber with slate ribs). The wall top is the town's iron hull, slate plates 8 square with ink seams and a steel rivet each, without the map's pipe across it; the north wall's face is slate panels 8 wide with ink seams, a hot pipe the length of the room (orange on top, rust, an ink underside, a slate clamp a tile), the town's gold and ink hazard stripe and an ink foot. The stairs are steel with a gold hazard nosing (`STAIRS` as a ramp). Hazard stripes are gold and ink everywhere, as on the town's fronts; orange, red and maroon are only on what is hot or lit: the cards, the graphs on the screens, the pipe, the warning signs, the vent, the burn-in cabinet and the lamps. The pieces stand on gunmetal console benches with a gold and ink kick plate and orange status lights: a workstation with a glass tower, a monitor graphing its temperature and a small fan on the floor aimed at it (2x3), a test bench with a card standing in a bare board under the monitor, heat rising off it, an open rack of three cards on their edges with status lights, a burn-in cabinet with cards glowing red behind its glass door and a hazard foot, and a stack of card boxes, each with its maker's stripe and no letters (2x2 each). The hangings are an extinguisher, a heat warning (a gold triangle with a flame), a pressure gauge on a riser off the hot pipe, a temperature screen in two halves, a vent glowing behind its louvres, the town's orange work light in an ink cage and a station clock; a temperature log lies beside a bench. The kit's rug, a maroon anti-static mat with orange heat dashes at its ends, is placed in no room for now: Dennis (23 Oct) wants a rug in some houses, not in all, and will pick where on a playthrough. A hanging never sits over a piece that stands against the north wall (`check_props.gd`), so in G1 the rack and the cabinet stand in the corners and the screen hangs between them.

#### Kylning

Kylning och överklockning is the ice moon colony inside (`look_k.py`). It was first drawn as a cold lab in the look of the physical forum (white tiles, glazed aqua floor; `/mnt/project-files/world-look/kylning/K1-before-after.png`) and redrawn the same evening when Dennis chose that each section's interiors follow its town's sci-fi look (see "The outdoor map"); the furniture's places, the paths and the rules did not move. The engine shot of K1 beside the town, with K2 to K4 under it, is `docs/screenshots/scifi-interiors/kylning.png`.

- **Skin.** The wall's top is the frosted crater rock of the map's walls round the colony (`map_looks.ice_rock_top`) in the interior's five colours: steel with two slate craters, a dusk floor and a glint of ice in each, specks of ice, and an ice lip, so the edge reads as frost. The face of the north wall is the habitat's white hull as its front has it (`fronts.habitat`): cloud panels 8 wide with mist seams under a mist band, the colony's teal band and a mist kick plate. The floor is the habitat's deck, one pewter plate a cell (the moon dust's colour) with a mist lip, steel seams and a steel rivet in each corner; three variants have specks of moon dust tracked in. Pewter's shade is steel, the shadow the map gives Kylning's dust. The exit's mat is teal with mist stripes, the floor's three colours and the steel of the rock making up the rest of the cell's five.
- **Kit**, 2x2 each, in the habitat's own colours (white hull, the teal band, slate fittings, navy screens with aqua light) and not with `furniture.py`'s wooden office parts: the record bench (a lab console with a navy board open on it, a pot of liquid nitrogen on the CPU with frost at its foot and vapour over it, and a flat screen with a climbing aqua graph), the coolant station (a white cabinet with two glass reservoirs and a pump joined by an azure tube), a cryo chest (a white lid with the habitat's frosted window in it, frost along its seam, the teal band and a snowflake decal), an external radiator (four fans in a white housing with the teal band, an azure tube down its side), a white rack of cooling parts (coolant canisters, a coil of tubing, a fan, a radiator lying down, a case of fittings) and Pastamannen's console in K4 (a tower cooler, a CPU and a tube of paste).
- **Hangings**: the habitat's round frosted window as the map's fronts have it, a wall screen of overclocking records in two halves (bars on navy that climb from aqua to red and a gold star: the section's records thread), a round thermometer with its needle in the cold, the colony's badge (a snowflake in a teal frame), an extract fan in a mist housing, a digital clock, and beside the boss's door in K3 a gold high-voltage sign, because the boss is the burnt PSU.
- **Floor.** Nothing lies on it but a few drifts of moon dust in K2 and K3 (mist with a glint of ice), on the hidden zone and off it alike, so the zone tiles carry the decor `check_props` asks for and nothing outlines the lane. A rubber mat of 4x2 (slate with dusk studs, slot 144) is drawn but placed in no room: Dennis took the rugs out of every house on 23 Oct and will place them where they feel right after a playthrough.
- **The hazards** are things in that deck (`area_tiles.vent`, `area_tiles.pool`, eight colours a frame like an interactable). The vent is a steel grate in a frame of gold and ink hazard stripes, as round the colony's hatches on the map, with an icy glow under its slats and freezing vapour that rises higher over three frames. The pool is a spill of azure coolant that runs out to its cell's edges in places (`POOL_*`), so the four cells of K3's `~` block join into one spill with a ragged rim; streaks of light shift on it, a drop rings out and a spark jumps, because the coolant is live.
- The stairs stay metal (cloud, pewter, steel, slate), which is already the colony's grey. The shared interactables (the coffee machine, the news board, the help post, the signs) are redrawn for every town by the Marknad thread.
- Kylning's old slots 41 to 63 (the radiator and reservoir blocks, the tubes, puddles and frost) are placed by no room now and stay drawn.

#### Startsidan and Fyndtrådar

Since the sci-fi towns (Dennis's call of 23 Oct, "The outdoor map" below) each section's interiors take their town's look, so the hub tileset carries one sheet an area: `look_s.py` for Startsidan and `look_f.py` for Fyndtrådar, drawn in palette digits, the same slot for a piece both use (`tilesets.py` gives `ov_hub` the animations `S` and `F`, and `forge.py` bakes each area from its own). **Startsidan is the white hologram city.** The wall's top is the town's white block (`map_looks.white_top`: cloud lit paper, a mist joint, an aqua light seam), the face a white paper panel with a cloud joint every 16 px over a light seam of aqua on teal and a cloud base, the floor white slabs: paper a tile tall with cloud joints in a broken bond, two variants of four with an aqua light node in the joint. On paper the cast shadows and the oval under a character are mist. The kit: white reading desks with an aqua lip and a holo screen showing a post as the town's post cards do (a teal title bar and avatar, pewter lines on an ice page) beside white binders with teal spine lights or a plant in a white pot, a white archive shelf of thread binders on a pewter back with an aqua light under each shelf, a white lounge sofa with teal cushions and an aqua glow under it, a holo news stand (a floating ice page on a white post) and the plant (1x1). Hangings: a window on white towers, a white clock in an aqua ring, the forum index as a big post card in two halves (a bar in each section's colour and a pewter line of threads on ice under a teal bar, no words) and a holo Like panel (a gold thumb on teal in aqua). The exit's mat is teal striped aqua. **Fyndtrådar is the space station port.** The wall's top is the town's hull (`map_looks.hull_top`: pewter plates with slate joints, cloud lit edges, steel rivets), the face a cabin wall as the town's fronts are, cloud panels with a pewter joint over a lime band and a pewter skirt, the floor mist deck plates with pewter joints and a cloud rivet each side of the end joint (the shade on mist stays steel), and the exit a hazard plate of gold and ink, the airlock hatch's stripes. The kit: a 6x2 display counter (a cloud top over a steel skirt with a lime light strip) of boxed hardware with gold price tags, two pewter shelving units (graphics cards and monitors, headsets and fans) with a lime light strip and gold tags on each shelf, cargo crates (pewter with a slate band and a lime label) going out, a checkout console (a pewter desk with a lime lip and a till with a navy screen, its receipt running down to the deck) and, in F3, a station desk with a navy screen showing a post in lime and a plant in a steel pot. Hangings: a porthole on the stars (navy glass, three stars, a pewter ring), a station clock showing 12:0 in lime segments and a deal screen (a gold price tag on navy). The one small thing on the deck is a lime shopping basket. The Dagens fynd board is a deal screen on a steel stand, a lime header over three cloud deal cards with gold tags that glint in turn; the five deal posts are kiosks on the deck with a pewter top lit cloud and a slate kick plate, the front in their retailer's colours with no logo and no words (Unet paper and orange with a parcel, Webhallon red with a gold megaphone that shouts, Eljätten forest and lime with a screen showing a gold warranty seal, Inkomplett orange with a till and a loose cable, NetOffNet navy and sky with a headset whose light blinks), a clerk behind each (since 24 Oct the posts stand a row into the room, so no clerk hides under the HUD, and Unet's and Webhallon's clerks stand there too). Each sheet keeps a rug in its kit (teal and ice in S, slate, steel and lime in F) that lies in no room for now: Dennis found a rug in every house too much and will place them himself after a playthrough (23 Oct). The furniture stands where the physical forum's did; S4 gained a 2x2 block for its desk then, and no other grid changed.

#### Övriga ämnen

Övriga ämnen (O1 to O3, `look_o.py`) is the off-topic den, a lounge where people talk about anything, and its last room is Stortrollet's hall. It was first drawn as a physical lounge (an ochre carpet, plum wallpaper over a walnut wainscot, wooden furniture); after the sci-fi map Dennis chose on 23 Oct that each section's threads wear their town's look, so the den is the town's neon grid inside as well as out, with every piece kept at its slot, size and place. The walls are the town's black blocks with violet light: the top seen from above is ink with a dusk square in each quarter and two plum glints (`map_looks.grid_top`), the lit lip of an open side is violet (`LIT`), and the north wall's face is ink with a violet light along its top, two plum light rods with lilac cores and a plum and violet strip at its foot (`map_looks.grid_face`, five colours). The floor is the town's grid with the light on, plum panels a tile each between ink seams with a violet node where they cross, and a variant lights a stretch of seam (no specks). It is not black like the town's ground: on ink, Swec's dusk jacket and ink outline and the cast shadows were lost (engine shots of O1 side by side), so the floor's shade is ink and the shadows read. The exit's doormat is violet with plum stripes. The pieces are black and dusk with violet neon, lit slate along their tops: a three-seat sofa, a moulded dusk shell with violet cushions, a lilac light on each arm, a neon strip under the seat and an azure pillow (3x2), a dusk media bench with a flat screen showing a game, a console with a violet light, its pad and game boxes on the shelf (3x2), a low dusk table with a neon front, the area's one stack of pizza boxes and a can (3x1), two beanbags, lilac and red (2x1), a black arcade cabinet with violet edges, a gold marquee and no words (2x2) and a dusk chess table with a lilac and plum board and two violet stools (2x2). Stortrollet's hall has his throne, a red racing-style gaming chair on a dusk dais with a violet neon edge and a gold trim, his gold crown left on the headrest (2x2), the battlestation he posts from, three monitors full of red lines over a keyboard lit violet (2x2), a black tower with three RGB fans beside it (1x2), the arcade cabinet and a drinks cooler with a lit glass door (2x2). The hangings are a window onto the grid at night (a gold sun setting over a plum plain with violet lines), a cat photo, a dartboard and a rocket poster in violet light frames, a clock in a ring of violet light and, either side of the boss door, Stortrollet's banner, plum with a violet hem and a gold crown as on his big top in the town. Two rugs are drawn, ink with a violet edge (slot 144) and maroon with gold lines for the throne room (148), but no room lays one: Dennis asked on 23 Oct for no rug in any house for now, and will place them himself after a playthrough. O1's and O3's grids changed for the pieces (the sofa and the TV bench are three wide, the tower stands beside the battlestation, the old crossed-out doors and bins are gone); the tiles the checks name (O1 2,2, 6,6 and 10,9, O2 5,5) stay floor. Övriga's slots 41 to 63 are no longer placed by any room and stay drawn.

#### The outdoor map

The map was first redrawn as the forum's town in the threads' light and outline (the outdoor map thread, 23 Oct: hedges, setts and houses). Dennis's note on it, the same evening: it did not feel like being inside a representation of an internet forum, so the map went sci-fi. Of seven mock takes (`docs/screenshots/scifi-map/takes-1.png` and `takes-2.png`) he liked them all and asked for one a section, so every town is a section of the forum in a look of its own and what lies between them is the network. The light, the outline and the rules stay those of the threads: light from the top left, an ink contour, three tones a material. It is drawn in `map_looks.py` (the looks, the walls and the lamps), `fronts.py`, `tilesets_map.py`, `town_ground.py` and `town_signs.py`; the whole map is `docs/screenshots/scifi-map/map.png` and one engine shot a town, S M F D G K O, `towns.png`.

| Town | Look | Walls | Houses | Ground | Lamp |
|---|---|---|---|---|---|
| S Startsidan | the white hologram city | white blocks with a teal and aqua light seam | forum posts: a white card under a teal title bar, a teal avatar, an aqua light strip | paper tiles with aqua light nodes, a holo pad | a white post under a ring of aqua light |
| M Marknad | the neon night market | the box hedge at night | the brick market hall at night, its windows lit, a neon quote, like and reply on the roof | brick herringbone at night with puddles | the lantern of the physical town |
| F Fyndtrådar | the space station port | pewter hull plates over a bulkhead with a strip of stars and hazard stripes | cabins with portholes on space, a lime band, an airlock hatch | a mist deck of riveted plates with lime guides | a light panel on a steel post |
| D Stationära | the data city | a wall of beige PC towers, their bays and LEDs on the face | forum posts: a cloud card under an ochre title bar, roof units, a navy avatar; Beigetornet's tower between two of them | a motherboard: traces, pads and chips | a holo orb |
| G Grafikkort | the dark industrial station | gunmetal with a hot pipe, orange lights and hazard stripes | works with a hot pipe on the roof, heat windows, hazard stripes, a hatch with a red light | slate diamond plate with warning lights | an orange work light in a cage |
| K Kylning | the ice moon colony | frosted crater ridges | white habitats with a vaulted roof, a solar panel, icicles, frosted windows, a teal band | pewter moon dust with ice and small craters | a lattice mast with a red beacon |
| O Övriga ämnen | the violet neon grid | black blocks with violet light | forum posts in violet neon on dusk; Stortrollet's big top in plum and dusk with violet tubes | black with a plum grid of light and violet nodes | a rod of violet light |

- **Between the towns.** The walls are dark server racks (slate tops in rows, dusk fronts of drive slots with green and blue LEDs), the road one data lane through every town (dusk plates with a navy joint and bits of data going by, azure with a sky head), the cable tangle, the map's zone, a snarl of sky, lime and red cables on ink, and the plain floor a dark grid. A wall tile wears a town's walls within two tiles of the town's rectangle (`map_looks.WALL_REACH`, `RoomData.wall_town_at`), so each town has a ring of its own wall and the racks run between them.
- **Shared pieces** are in a neutral sci-fi so they fit every town: the door step a line of sky light, the door sign a holo terminal (an azure frame round a navy screen), a locked door three red light bars between two emitters with a no-entry sign, the closed sign a red holo panel with hazard stripes, the barriers striped bars on metal legs, and an open lot a building slot of dark deck behind a fence of light, a holo board with a plus (a new thread to start) and two cargo boxes. The town signs sit on a plate in the town's family: a holo screen on slim emitters (S, D, O), a steel panel with bolts (F, G, K) or the market's board with a red neon tube (M).
- **Shadows.** The shadow on each ground is one step down its main colour (`check_shadows.gd`): mist on Startsidan's paper, maroon on Marknad's brick, steel on Fyndtrådar's deck and Kylning's dust, ink on Stationära's board, the road and Övriga ämnen's black, dusk on Grafikkort's slate.
- **Budgets.** The ground cells (the floor, the road, the tangle, the pavings) keep five colours; every other cell of the map (the walls, fronts, halls, lots, signs, barriers, lamps) holds eight, ink counted, like a kit cell (`forge.py`, `MAP_GROUND_SLOTS`).
- **Interiors.** Dennis chose (23 Oct) that each section's interiors follow its town's look; the interior threads take that up from these palettes and pieces.

#### Stationära

Stationära datorer is the data city inside (the Stationära thread, 23 Oct, from the town's look): the walls round a thread are the town's beige towers seen from above (`map_looks.towers_top`, with a cream lit lip), the floor is a quieter board of the town's motherboard (forest with pine traces that run on from tile to tile, a via, an ochre pad with a gold corner or a branch on three of the four variants, no specks; the shade on it is ink), and the north wall is the inside of the post the house is (`fronts.BEIGE`): its slate roof and an ink line, an ochre title bar with a line of cloud print, the cloud card where the hangings go, an azure light strip and a slate foot. The slate roof is also the top of the shared boss door and of the stairs' lintel, so they meet the face without a seam. The furniture is beige computers on slate consoles: a workstation (a console with a beige CRT whose screen is navy with sky print, a tower, a keyboard, the pod chair pulled in and a floor cooler or a bin beside it, 2x3 tiles), a workstation with a plant in a beige pot, the repair bench with a beige case open on it showing its board, a rack of spare parts, a console without a chair and a stack of beige computer boxes (2x2 each). On the wall: holo screens (the door sign's azure frame and navy screen), the board of pinned threads (small post cards with an ochre title bar on slate), a digital clock that shows 9:41 in sky, a framed post (the house's front in small) and a shelf of floppies. The stairs are beige steps; the exit has an azure mat. The places of the furniture, the paths and the rules are those of the wooden Stationära; only the art changed (`docs/screenshots/physical-forum/stationara-before-after.png`).

ASSUMED (section 12):

- The six-colour budget for 16x24 is a proposal; the first cleaned Swec frame may move it by one.
- The kit's column trick (3 and 6 wide from the 4-wide front) needs the front's column 2 to be a plain wall piece; D's column 3 and G's and K's column 0 keep their back-door gaps today, and with no back doors those gaps become plain wall.
- Light comes from the top left, as in section 2, for the new shadows.
- The vehicle's frames and colours are decided: nine frames and the lime accent (see 12.2).
- The four boss battle sprites take the enemy height (60 rows in the 64x64 cell) like the other foes; a bigger cell for Stortrollet, the last boss, would need a second battle layout and is not planned. Stortrollet was cleaned again on 25 Oct at 62 rows for the idle (the hurt fills the 64; the crown of the idle starts on row 3, the first row on screen), because at 0.606 his face and hoodie were lost; at this size a face does not survive any automatic shrink, so his faces are drawn by hand and the hoodie is shaded by hand in dusk (the violet ramp has no lighter step among the 16), with mist drawstrings.
- `boss_*_battle` is a working id for the new rows; the build thread may name them otherwise.
