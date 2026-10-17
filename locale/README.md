# In-game text (P-08)

All player-facing text is Swedish and lives here. Code only calls `tr("key")`.

## Layout

One CSV per section in `locale/sections/`, so section PRs never touch the same file. `python tools/check_strings.py --assemble` checks every section and writes `locale/strings.csv`, the single file the game imports. Run `python tools/check_strings.py` alone to check without writing.

Columns: `key,sv,_context,_max_chars`. Godot imports every column after the first as a locale, so the dev columns start with an underscore. Keys are English `snake_case` with a section prefix. `_context` is English dev text: where the string appears, the speaker, the tone hint. `locale/sections/` holds a `.gdignore`, so Godot never imports the section sources, only the assembled `locale/strings.csv`.

## Rules the checker enforces

- At most 36 characters per line, 3 lines per box, 120 rows per section. A line break is the two characters `\n`.
- `_max_chars` is the slot size in visible characters, line breaks excluded, at most 108. Single-line labels use the slot of their widget.
- Placeholders are `{name}` and count at their worst-case width (`PLACEHOLDER_WIDTH` in the script). Use `str.format` with a dictionary.
- Plurals are separate `_one` and `_other` keys.
- Characters: printable ASCII plus å ä ö Å Ä Ö. No typographic quotes, dashes or ellipsis. The font test at M0 only covers åäöÅÄÖ.
- No real brands, retailers or staff, and the word "rum" never appears. A row may split a compound on purpose only if its `_context` contains `[gag]`.

## Glossary

| Term | Use |
|---|---|
| Gilla | the button; interact verb on boards |
| upp-tummar | the currency (one: upp-tumme); Likes in the dev docs |
| Poäng | Points |
| Rank | Nybörjare, Medlem, Veteran, Hedersmedlem, Entusiast, Legend |
| Tonval | Saklig, Snäll, Syrlig |
| Betyg | Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik |
| Sajten | the whole world; Startsidan is the hub |
| tråd, sida, inlägg, svar | forum words for a map screen, a page turn and a post; never "rum" |
| klistrad tråd | the safe first room of each area; title prefix "Klistrad:" |
| Marknad, annons | the second-hand section and its member listings |
| Dagens fynd, Fyndtrådar | the retailer deal threads and their forum subsection |
| Kaffemaskinen | the free rest point |
| Intal, AMDÖ, Nvidja, GrillForce | parody chip brands and camps |
| Unet, Webhallon, Eljätten, Inkomplett, NetOffNet | parody retailers |

## Sections and key prefixes

| Section | Prefix |
|---|---|
| thread_titles | `thread_` |
| npc_hub | `npc_hub_` |
| npc_marknad | `npc_marknad_` |
| npc_fyndtradar | `npc_fynd_` |
| npc_stationara, npc_grafikkort, npc_kylning, npc_ovriga | `npc_stationara_`, `npc_grafikkort_`, `npc_kylning_`, `npc_ovriga_` |
| items, listings | `item_`, `listing_` |
| battle, boss_stage | `battle_`, `boss_` |
| ui, enemy_barks, quest_log, ending | `ui_`, `enemy_`, `quest_`, `ending_` |
