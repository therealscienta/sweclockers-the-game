# Visual profile

The look of SweClockers the Game 1.0 on one page (24 Oct 2026). The picture, [`VISUAL-PROFILE.png`](VISUAL-PROFILE.png), is drawn from the game's own PNGs and engine shots by `tools/visual_profile.sh`; this page is the same rules in words. [`ART-BIBLE.md`](ART-BIBLE.md) is the source of truth and holds the detail: when the two differ, the Art Bible wins and the profile is redrawn.

![The visual profile: the frame, the palette, the seven towns, the people, the game in play, type and UI, do and don't](VISUAL-PROFILE.png)

**The idea.** The forum as a sci-fi pixel world. Each section of the forum is a town with a look of its own, each thread a room inside it that wears the same look, and one cast of people walks all of them. Coherence comes first: the 8-bit look is a style, not a technical limit (Dennis, 23 Oct).

## 1. The frame (Art Bible sections 2, 12.5 and 12.9)

- 320x180 at a whole-number scale with no filtering, 16x16 tiles, and houses of 9x6, 14x8 or 20x11 tiles inside.
- A 3/4 view from the south, light from the top left, and a 1 px ink outline round every sprite, piece of furniture and interactable.
- At most three tones a material and one highlight. No anti-aliasing, blending, alpha fades or dither in a sprite or a tile.
- The forum hangs on the north wall: screens, the pinned threads, clocks and framed posts. Furniture stands at the people's scale on a block of wall tiles, and the interactables (the news board, the coffee pod, the help post, the signs) are things in the room too.
- Shadows are the engine's and never drawn: the wall's shade on the floor, a silhouette 1 px right and 2 px down, an oval under each character.
- The floor is quiet: no icons, litter or worn paths, and no rugs for now (Dennis, 23 Oct; each area's rug stays drawn for later).

## 2. The palette (section 1)

- 32 colours. The first 16 are for everything. The 16 mid-tones, slate to lilac, are for the world only: tiles, furniture, interactables and the map. `forge.py` holds that.
- Ramps, shade to light: neutral ink, dusk, slate, steel, pewter, mist, cloud, paper; wood walnut, brown, oak, sand, cream; brick maroon, rust, orange; brass brown, ochre, gold; green pine, forest, leaf, lime; teal pine, teal, aqua, ice; blue navy, azure, sky, ice; violet plum, violet, lilac.
- Colour speaks: hazard is orange, red and maroon, reward gold and lime, info sky and navy, text paper with mist for the second voice. A camp is a colour and a shape, never a hue alone: Intal navy with a square flag, AMDÖ red with a pennant, Nvidja lime with a swallowtail.
- Budgets, ink counted: a tile 5; a piece of furniture, an interactable or a map cell 8; a 16x16 sprite 4; a 16x24 person 6; a 64x64 battle sprite 8 to 10; a backdrop 8.

## 3. Seven towns, outside and in (section 12.9, "The outdoor map")

| Town | Look |
|---|---|
| Startsidan | the white hologram city |
| Marknad | the neon night market |
| Fyndtrådar | the space station port |
| Stationära datorer | the data city of beige towers on a motherboard |
| Grafikkort | the dark industrial station |
| Kylning och överklockning | the ice moon colony |
| Övriga ämnen | the violet neon grid |

Between the towns run walls of server racks, one data lane for the road and cable tangles where the foes wait. Each thread wears its town's look inside (Dennis, 23 Oct). The shared pieces, the door sign, the Kaffemaskin, the news board and the help post, are a neutral sci-fi that stands in every town.

## 4. People (sections 3, 8 and 12.2)

- On the overworld everyone is 16x24: the feet on the tile's bottom row, the head over the tile above, and collision one tile. Six colours with ink, from the first 16. A tall chibi: the head 9 to 10 rows, the body 8, the legs 6.
- One strong hue on the hair or hat and the top, never the trousers (steel or brown, with ink shoes). The eyes are two 1x2 ink dots, and the brows and mouth carry the mood. No shade tone on NPC clothes.
- Swec-gubben is our own redraw: a bald dome with tufts, round glasses, a wide smile, a dusk jacket, a paper shirt and an ink tie. The original mascot is never committed or shown.
- In battle the sprites are 64x64: Leonardo art snapped to the first 16 with a hand pass, 8 to 10 colours, flat cartoon shading. Swec-gubben stands lower left in three-quarter view facing right, the foes upper right facing left, and the ink oval under the feet is drawn in code.
- Open: a shaded battle Swec and sprite batch 6 (Besserwissern, Gnällspiken, Skalpbotten) wait for Dennis's call.

## 5. Type and UI (sections 6 and 7)

- The font is the game's own: 8x8 cells, 5 px glyphs, monospace, a 10 px line, white glyphs tinted to a palette colour, with å, ä and ö and their capitals drawn as full glyphs.
- Text is paper on dusk, the second voice mist, a highlight gold. The dialogue box holds 36 columns and 3 lines and waits for A.
- Frames are the game's nine-slice: ink, a steel rim, a mist edge and dusk inside, in steps of 8.
- Everything the player reads is Swedish and comes from `locale/`. No words in a sprite but the title logo.

## 6. Do and don't (section 11)

- Do draw our own shapes, and show real brands only as parody names (Intal, AMDÖ, Nvidja, GrillForce; Unet, Webhallon, Eljätten, Inkomplett, NetOffNet).
- Don't trace, sample or ship the paid reference pack: it is a mood board only.
- Don't show the SweClockers mascot, Likes icon or Awards, or a real logo.
- Don't put a mid-tone on a person, an item, a battle sprite or the UI.

## Redrawing the profile

Run `GODOT=/path/to/godot tools/visual_profile.sh` after an art change that the page shows, and commit the new PNG. It needs the pinned Godot, `xvfb-run` and Pillow, and takes about two minutes. It assembles the text, imports, takes the engine shots into `build/visual-profile/` (the map with `shoot_map.gd`, the seven first threads with `shoot_room.gd`, and the title, a talk in D1 and the battle menus with `shoot_profile.gd`), then `tools/visual_profile.py` draws the page. The page is 960 game pixels wide, scaled 2x, in the game's font and frames, and the script fails if a colour outside the palette reaches it. The words on the picture are in `tools/visual_profile.py`; change them there and here together.
