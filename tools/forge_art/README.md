# forge_art

Sprite sources for P-06. Every sprite is a text grid, one character per pixel, built by the Python modules here and rendered to PNG by `tools/forge.py` (Pillow only). The PNGs under `assets/` are output: change the grids and re-run, never edit the PNGs.

```
python3 tools/forge.py                 # render everything defined, write tools/forge_review/contact_sheet.png
python3 tools/forge.py --run 1         # rows 1-12 of data/assets.csv (12 rows per run), writes contact_run1.png
python3 tools/forge.py --only swec_ov  # named asset ids only
python3 tools/forge.py --check         # write nothing, fail if a PNG on disk differs from a fresh render
```

`--check` compares decoded pixels, not PNG bytes, because zlib output differs between versions.

## What `forge.py` checks

Against `docs/ART-BIBLE.md` and `data/assets.csv`: the palette table in `pix.py` equals the Art Bible table, frame counts and frame sizes match the CSV row, only legal characters appear, and the colour budget holds (ink counted: 16x16 = 4, 32x32 = 6, 48x48 = 8, tiles = 5 per cell). A silhouette pixel without a 1 px ink outline is printed as a `note`, not an error: thin details such as antennas and flag poles are drawn that way on purpose.

## Characters

`.` is transparent. `0`-`9` and `a`-`f` are the palette index (ink 0, dusk 1, steel 2, mist 3, paper 4, brown 5, sand 6, maroon 7, red 8, orange 9, gold a, forest b, lime c, navy d, sky e, violet f). Light comes from the top left, one ink outline outside the silhouette, at most three tones per material.

Tile masters also use slot letters `F S W R A H` (floor, speck, wall, rim, accent, accent shade). `forge.py` bakes them per area from the accent shift table in `pix.py` (`AREAS`, `slot_map`). `tile_<id>.png` is the Startsidan bake. The digits `0` and `4` stay literal in tiles.

## Wall autotile mask

Index = N*1 + E*2 + S*4 + W*8. A bit is set when that neighbour is solid, and a door or the outside of the room counts as solid. The 16 variants sit in one strip, `tile_ov_wall.png`, in mask order (0 = open on all four sides, 15 = fully enclosed). Tileset slots for the later `ts_*` bake: 0-15 wall, 16-19 floor, 20-27 doors.

## Files

| File | Holds |
|---|---|
| `pix.py` | Palette, `Asset`, grid helpers (`flip_h`, `patch`, `paste`, `shift`, `sub`, `mirror_pairs`) and `Canvas` (ellipse, poly, line, rect, stamp, outline) |
| `mascot.py` | `swec_ov` (15 frames) and `swec_battle` |
| `npcs.py` | `stammisen` |
| `foes.py` | `troll_bait`, `troll_pedant`, `bot_spam`, `fan_intal`, `fan_amdo` |
| `tiles.py` | `ov_wall`, `ov_floor`, `ov_door_pager`, `ov_door_link` |

Each module ends with an `ASSETS` list that `forge.py` imports.

## Adding a sprite

1. Find the row in `data/assets.csv` (id, size, animations and frame counts).
2. Write a function returning the frames as lists of equal-length strings. `Canvas` is faster than typing rows by hand, and the final lists are still plain strings. Hand-typed rows are easy to miscount: `forge.py` fails on any row of the wrong width.
3. Add `Asset("<id>", {"<anim>": [frames...]})` to the module's `ASSETS`, and add a new module to the `from forge_art import ...` line in `load_assets` in `forge.py` if you made one.
4. Run `python3 tools/forge.py --only <id>`, open the contact sheet in `tools/forge_review/`, fix, repeat.
5. Run Godot once (`godot --headless --import`) so the `.png.import` file exists, and commit it next to the PNG.
