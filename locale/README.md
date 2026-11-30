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
| Inlägg | Points (the score that sets the rank; a count of the posts the player has written). One form for one and many: 1 inlägg, 60 inlägg. Code and saves keep the English name `points` |
| Rank | Nybörjare, Medlem, Veteran, Entusiast, Hedersmedlem, Legend |
| Tonval | Saklig, Snäll, Syrlig |
| Betyg | Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik |
| Sajten | the whole world; Startsidan is the hub |
| tråd, sida, inlägg, svar | forum words for a map screen, a page turn and a post; never "rum" |
| klistrad tråd | the safe first room of each area; title prefix "Klistrad:" |
| Marknad, annons | the second-hand section and its member listings |
| Dagens fynd, Fyndtrådar | the retailer deal threads and their forum subsection |
| Kaffemaskinen | the free rest point |
| Intal, AMDÖ, Nvidja, GrillForce | parody chip brands and camps |
| Regelvakten, Nya medlemmen, Buggjägaren, Köpesökaren, Kvittomannen, Chassifrågaren, Kortägaren, Pastamannen | the eight people of the small houses (S2, S3, S4, M3, F4, D4, G4, K4); the definite form is the name, as for Besserwissern and Fisketrollet |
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
| community | `community_` |
| trade | `trade_`, `ride_` (the Turbostolen's PM) |
| controller | `pad_` |
| minigame_doom | `mini_doom_` (fridge Doom, docs/GDD-tech.md section 36) |
| minigame_pw_s1, minigame_pw_s2 | `mini_pw_` (the password mini-game, docs/GDD-tech.md section 38: step 1 and the shell, step 2, the report and the raid) |

## Reading the text in code (S3)

Code never builds Swedish. Use `Loc.text(key, {vars})` for a text with placeholders and `Loc.plural(prefix, n)` for a `_one`/`_other` pair (1 is singular, 0 and every other count plural). A run numbered `_1`, `_2`, ... with no gaps is either boxes read in order (`Dialogue.start(prefix)`) or variants of which one is picked (`Dialogue.bark(prefix)`); say which in `_context` ("box 2 of 5" or "variant 2 of 3"), because the key cannot. The details are in `docs/GDD-tech.md` section 10.

`locale/strings.csv` is generated and git-ignored. After a fresh clone, run `python3 tools/check_strings.py --assemble` and let Godot import once (`tools/build.sh` does both), or `tr()` returns raw keys.

