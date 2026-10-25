# Roadmap to 1.0.0: the Art and World overhaul

Draft of 21 Oct 2026, for Dennis's approval. Planned work, none of it built. It adds to `docs/PLAN.md` (which stays the master plan and owns the milestone table) and is read with `docs/WORLD-1.0.md` (the expanded map), `docs/ART-BIBLE.md` section 12 (the art spec) and `docs/GDD-tech.md` sections 25 to 33 (the engine contract). A one-page version is `docs/ROADMAP-1.0-onepager.md`.

1.0.0 is the submitted build: internal submission **Fri 27 Nov 2026**, the contest closes Mon 30 Nov, and the entry has to work and say what went wrong (`docs/LOG.md`).

**Update 25 Oct: releases are rolling.** Dennis wants the game out and talked about before the public vote opens on 1 Dec, so `1.0.0` is the first public release, as soon as it is ready (possibly within days), and later minors (`1.1.0`) and patches follow until the contest closes. The submitted build is then the newest release on 27 Nov. The dates below (freeze 18 Nov, candidate 25 Nov) were made for a single release on 27 Nov and now only order the work: whatever is not ready for `1.0.0` ships as `1.1.0`. The rules are in `docs/GIT-STRATEGY.md`, "Versions".

## 1. Goals

1. **Art.** A new Swec-gubben at 16×24 pixels in the overworld, drawn to match the battle sprite; the four bosses as 64×64 battle sprites; a refreshed world and interiors that match their houses.
2. **One game.** The bosses are fought in the turn-based battle, so the game is one RPG and not different ideas mashed together; the side-scroll stages leave 1.0.0 and their code stays dormant for a later minigame.
3. **World.** A map without the inconsistencies of today: every room is a house with one door, houses differ in size, routes have fields to cross and shortcuts that bosses open, and the towns are no longer cramped.
4. **Scalability.** The world grows by data: an empty plot, a data row and an interior grid add a house without moving a wall or a route.
5. **Feature.** An in-game map that is generated from the real map data.
6. **Progression.** A run that does not turn monotonous: each boss teaches a new Special and the ranks give perks felt in battle.
7. **Readiness.** A first playthrough of 30 to 40 minutes that does not feel empty or oversized, on web and Windows from one project, with every check green.

## 2. What the interview decided

Source: Dennis's answers in the Art and world overhaul thread, 21 Oct 2026, and his boss and progression decision in the Ideas discussion thread the same evening (`/mnt/project-files/ideas/boss-and-progression-decisions.md`). The numbers and tables they led to are in the chapters named above.

| Topic | Decision |
|---|---|
| Locks | 320×180, the 16-colour palette, 16×16 tiles. The battle art (64×64) is done and not reworked. Swec-gubben keeps the suit jacket. |
| Characters | Overworld characters move to **16×24** (Swec, then the NPCs; not the Moderator, who stays 16×16). Tiles stay 16×16. The side-scroll versions are not redrawn, since the stages leave 1.0.0. |
| Bosses | **The side-scroll boss stages leave 1.0.0.** With the bigger world the platformer felt out of place: the game should feel like one complete game. The bosses become **turn-based battles, "RPG lite"**: each a phased battle with one signature rule built on what the battle already has (the "!" telegraph, FOCUS, statuses, block, copies). Cuttable extras, in the order they are added: a gauge per boss, thread-page phases ("Sida 1/3") with backdrop and music changes, minion waves of the old stage enemies. The stage code stays in the repo, dormant, for a later minigame. The bosses get four 64×64 battle sprites instead of a stage redraw. |
| Progression | **Each boss teaches a Special** (a new move unlocked by the clear; tier Must) and **ranks give battle perks** (tier Should), so the run does not turn monotonous; Dennis confirmed both tiers on 21 Oct. A signature slot with a passive is Later. |
| Running | Not a button. A Pokémon-style **equippable vehicle** instead: the Turbostolen, built in V8 on 22 Oct (GDD-tech section 31). |
| Art pipeline | Forge for tiles and the world kit. The Leonardo web app (Nano Banana 2.1, Style "None") for the 16×24 characters and the boss battle sprites, with prompts written by Claude, images generated and uploaded by Dennis, then `tools/leonardo_clean.py` and a hand pass. Walk frames are built by hand from three key poses. The connector's models are not used for sprites. |
| Look | Interiors match their exteriors and the outside world, calmly: no clutter. Option B (interior identity) leads, option A shrinks to shadows and wall shade, option C shrinks to per-town ground and signage (`docs/screenshots/art-overhaul/`). |
| World rules | One door per house. Every room is a house. Houses differ in size. Multi-page threads become stairs inside one house. Boss doors may sit inside a house; Beigetornet's house and Stortrollet's hall are prominent. Enemies stay hidden, their fields are visible outdoors in some places, and Övriga ämnen can spawn them everywhere. |
| Content | More NPCs and more going on, with room left in every town for later versions. 1.0.0 must not feel empty or oversized. |
| Map screen | A full-screen map from the pause menu and a shortcut key; no corner minimap, no fog, no fast travel in 1.0.0. It shows the player and house locations with their addresses, not what is inside the houses. |
| Priority if time slips | Character, then bosses (now the boss battles), then world and interiors. |
| Dates | New world playable end to end Sun 8 Nov, feature freeze Wed 18 Nov, release candidate Wed 25 Nov, submission Fri 27 Nov. |
| Fallback | If the new world is not playable by the freeze, ship the current map with the new Swec and the boss battles; the call is made at G3, Wed 11 Nov (Dennis, 21 Oct; section 7). `v0.4.0` is tagged now; older saves are not kept. |
| Dennis's time | About 12 hours a week, spent on Leonardo batches, playtests, Swedish proofreading and merges. No usage cap on the AI side. |

## 3. Scope

| Tier | What |
|---|---|
| **Must** | The 16×24 Swec-gubben. The four bosses as turn-based battles (the RPG lite core: phases and one signature rule each) with their 64×64 sprites. A new Special for each boss cleared (confirmed by Dennis, 21 Oct). The new world: every room a house, routes, shortcuts, Övriga ämnen spawning everywhere. |
| **Should** | The boss battles' extras (gauges, page phases, minion waves). Rank perks felt in battle (confirmed by Dennis, 21 Oct). The vehicle. More NPCs. Shadows, town ground and signage. Interiors that match their houses. The map screen. |
| **Later** (not in 1.0.0) | Minigames, the old side-scroll stages among them (an arcade-cabinet thread, "Retrohörnan"). The signature slot. A timing press on the bosses' "!" attacks. Story expansion. The Could areas behind their stubs. Fog on the map. Fast travel. |

Three consequences. The bosses no longer need a platformer, so the stage art and the 16×24 stage frames are not made. Shortcuts are a Must but the vehicle is a Should, so 1.0.0 shortcuts open on boss flags and an item-gated shortcut exists only if the vehicle lands. Fast travel is Later, so the 1.0.0 map screen has none.

## 4. Work packages

Engine and data work is done by Claude threads; the art needs Dennis's Leonardo batches. The ids are new (V for the version 1.0 work) and sit beside the S1 to S16 of the plan. `Depends` lists what has to be merged first.

| Id | Package | Tier | Depends | Done when |
|---|---|---|---|---|
| V1 | **Characters at 16×24**, engine: frame height from the texture, a foot anchor, draw order by the feet, the interact prompt above the head; mixed 16×16 and 16×24 on one screen (the stage sprites are not touched) | Must | none | A 16×24 test sprite walks behind and in front of props, the Moderator is unchanged, every check is green, and a screenshot of the first frame was looked at (GDD-tech section 26). |
| V2 | **Houses, stairs and addresses**: `data/houses.csv`, door kinds `house` and `stairs`, front assembly by size, interiors at 9×6, 14×8 and 20×11, the one-door and unique-address checks | Must | none | A fixture with three houses and a stairs pair loads, plays and passes the new checks (GDD-tech section 25). |
| V3 | **The world data**: `MAP` at 90×64, the 26 interior rooms, routes, barriers, shortcuts, stubs, objects, pickups, props, regions and derail landings, the quests re-pointed, 28 door signs | Must | V2, V4 | `check_playthrough.gd` plays the new data from Nytt spel to the ending, and the map and room data checks are green (`docs/WORLD-1.0.md`). |
| V4 | **Spawn zones by region**: the modes visible, hidden and all, the encounter table re-keyed from room ids to zone ids, interiors without zones except K2's two floors and Övriga's O2 and O3 | Must | none | The nine rows of the zone table in `docs/WORLD-1.0.md` section 7 roll as written, and the route model counts them (GDD-tech section 27). |
| V5 | **Derail houses**: the Moderator's trigger on the front doors of O1 and O2, landing tiles, fairness on the new Övriga | Must | V2, V3 | `check_s16` passes its three parts on the new data (GDD-tech section 28). |
| V6 | **Saves**: a new `SAVE_VERSION`, an older save is told so in Swedish and replaced by a new game | Must | none | A 0.4.x save loads to the notice and a new game, and a new save round-trips (GDD-tech section 30). |
| V7 | **The map screen** | Should | V3 | The screen opens from the pause menu and a key, shows the player and every house with its address and no contents, draws from the real grid, and passes a first-frame screenshot (GDD-tech section 29). |
| V8 | **The vehicle** | Should | V1, V3 | **Built 22 Oct** (Dennis moved it up from 9 Nov; G2 and G3 were already met). Equipped from the bag, faster outdoors on the map, off in houses and in a Moderator chase, with two optional cuts (GDD-tech section 31, "As built"; `tools/check_ride.gd`, `tools/smoke_ride_web.cjs`). What is left of it is Dennis's look at the first frames and a ride and a chase by hand. |
| V9 | **New NPCs and the Swedish text** for the 8 new content houses, 14 new titles and 17 new signs (28 unique titles in all, the 5 locked houses included), the locked-door line, the re-pointed quest steps | Should (titles, signs and quest steps are Must) | V3 | Every key exists, `check_strings.py` passes, Dennis has proofread the new rows. A flavour house whose NPC is not ready turns into a locked house (class C to L, one data row) while locked houses stay at most a quarter of all (7 of 28); past that, it keeps its pickup and loses only the NPC. |
| V10 | **Balance, route model and playthrough** on the new world and the boss battles | Must | V3, V4, V12 | `route_model.py`, `balance_sim.gd` and the playthrough bot are re-run; the typical run lands in the targets of `docs/WORLD-1.0.md` section 7; the rank pace is retuned now that the stage coins and time Points are gone; the tuned numbers are in `data/constants.csv` and `data/encounters.csv`. |
| V11 | **Checks and tools that hard-code the old map or the boss stages** are rewritten (GDD-tech section 32) | Must | V3, V12 | `tools/check_all.sh` and the 13 per-section web smokes pass on the new data. |
| V12 | **Boss battles, RPG lite**: the four boss rows of `data/encounters.csv` run the `battle` mode; one boss pattern each with phases and its signature rule (Beigetornet's two-turn ram that a timed Defend dazes, GrillForce's heat that throttles it, Glödvolt's three capacitors before the core and one electrified action a round, Stortrollet's gold and red bait that charges Special); a boss defeat costs no Likes and is a free retry, as a stage fail is today; the stage mode stays in the repo, unreferenced | Must (core); Should (extras) | none | Each boss is beaten by the playthrough bot and by hand, the boss clear sets `boss_N` and B4 still starts the ending, and every check is green (GDD-tech section 33). The extras, in this order and each cuttable: a gauge per boss, page phases with backdrop and music changes, minion waves. |
| V13 | **Specials taught by bosses**: the battle's Special row opens a short list; bosses 1 to 3 each unlock one new Special (Faktakoll breaks Besserwissern's block, Citera throws the enemy's last hit back, Kylpasta clears Intal's Klockfrekvens stacks; named in `docs/GDD-bosses.md` section 4, where the idea's "Källhänvisning" became Faktakoll because the shipped Special has that name) | Must | V12 | The new Specials are unlocked by the boss flags, cost FOCUS like today's, and `check_s5` plays each against the enemy it answers (GDD-tech section 33). |
| V14 | **Rank perks felt in battle**: the perks of the rank table become battle perks where they are not already felt (ideas: Veteran +1 starting FOCUS, Entusiast a free retry on a miss), and Legend's "+1 stage life" is replaced | Should | V12 | Each perk shows in `check_s5` and in the battle's log; the rank table in `docs/GDD-systems.md` section 2 is updated. |
| A1 | **Swec-gubben 16×24**: key poses (front, back, side) from Leonardo, hand-built walk and idle frames for the overworld | Must | none | The overworld player sprites in `assets/characters/` are 16×24, within the colour budget, and read on every floor colour (`docs/ART-BIBLE.md` section 12). |
| A2 | **Boss battle sprites**: Beigetornet, GrillForce Ugn 9000, Glödvolt 850 and Stortrollet at 64×64, in the pipeline of the battle sprites (idle, the "!" wind-up, hurt, and one state frame where the signature rule needs one, such as dazed or throttled) | Must | none | The four boss battles show their own sprites, within budget, and `forge.py --check` passes (`docs/ART-BIBLE.md` section 12.7). |
| A3 | **The eight existing NPCs at 16×24** (Stammisen, Grindvakten, Överklockaren and the five store reps and clerks; not the Moderator) | Should | A1 | Redrawn and in place. If cut, they stay 16×16 beside a 16×24 Swec, which V1 supports. |
| A4 | **World art, base**: the fronts in three sizes from the existing 4-wide fronts, two landmarks (the Stationära hall and Stortrollet's hall), the locked front and board, the open-plot lot, stairs tiles, the stub boards | Must | V2 | Every house of `docs/WORLD-1.0.md` reads as the right size and kind on the map. |
| A5 | **World art, polish**: cast shadows and wall shade (code), town ground and signage, interiors that repeat their fronts, the small animations | Should | A4 | The mock-ups of `docs/screenshots/art-overhaul/` are matched in the game, calmly. |
| A6 | **New NPC sprites** (8 to 10) and the vehicle sprite | Should | A1 | The eight NPCs are in place and logged; the vehicle's nine frames and its bag icon are in the forge (V8, 22 Oct). |

## 5. Schedule

Dates are 2026. The gates add to the plan's table: **M5 moves from Fri 20 Nov to Wed 18 Nov** (feature freeze), M6 (Wed 25 Nov) and M7 (Fri 27 Nov) stay. The world is built on an integration branch, `world-1.0`, which merges to `main` only after Dennis has walked it (G3); the Swec, the boss battles and their art go to `main` directly. That makes the fallback the default: `main` stays playable with the old map until the new one is proven.

| Gate | Date | What has to be true |
|---|---|---|
| G0 | Fri 23 Oct | This roadmap approved and merged. `v0.4.0` tagged on b52c5a1, the build in `s13-release/` (done 21 Oct by Dennis: a cloud session cannot push tags). `world-1.0` opened. Leonardo batch 1 (Swec key poses) handed to Dennis. The boss battle design (V12) written. |
| G1 | Sun 1 Nov | The 16×24 Swec is in `main` (V1, A1). Beigetornet is a boss battle in `main` (V12, with a stand-in sprite). Houses, stairs, zones and the save version are on `world-1.0` with fixtures (V2, V4, V6). Batches 2 and 3 (the NPCs and the four bosses) are back from Dennis. |
| G2 | **Sun 8 Nov** | **The new world is playable end to end on `world-1.0`** with the base art (V3, V5, V11, A4), and the playthrough bot finishes it. V10's first pass is run. All four boss battles' cores and the Specials are in `main` (V12, V13). The vehicle's go (chosen 22 Oct) stands only if this gate passes. |
| G3 | Wed 11 Nov | Dennis has walked the new world. If it is not good enough to carry on, this is the cheap moment to fall back (section 7). If it is, `world-1.0` merges to `main`. **Done early, 22 Oct:** Dennis walked it and `world-1.0` merged to `main` (#190). |
| G4 | Sun 15 Nov | The boss sprites are in (A2), the boss battles' extras that made it and the rank perks (V12, V14), the world polish (A5), the map screen (V7), the new NPCs and text (A3, A6, V9), and the vehicle if it was go (V8). |
| G5 | **Wed 18 Nov** | **Feature freeze (M5).** Everything of the Must and Should tiers is merged or cut by the order in section 7. V10 is done. After this only fixes. The Contest submission pack restarts. |
| G6 | Wed 25 Nov | **Release candidate (M6).** Zero blockers, Swedish proofread, at least three external playtests (web and Windows), `config/version` is 1.0.0, `tools/release.sh` passes on a clean commit. |
| G7 | Fri 27 Nov | **Submission (M7).** Sat 28 to Mon 30 Nov is buffer for fixes and entry edits only. |

Week by week, with who carries it:

| Week | Claude threads | Dennis |
|---|---|---|
| Wed 21 to Sun 25 Oct | Roadmap and docs; the boss battle design; V1 starts; V2 and V4 start on `world-1.0`; prompts for batch 1 | Approve the roadmap; generate batch 1 (about 1.5 h) |
| Mon 26 Oct to Sun 1 Nov | V1 and A1 merge; V12 starts with Beigetornet; V2, V4, V6 finish; V3 starts; prompts for batches 2 and 3 | Batch 1 back by Mon 26 Oct; look at the Swec frames (0.5 h); batches 2 and 3 (about 4.5 h) |
| Mon 2 to Sun 8 Nov | V3, V5, V11, A4, V10 first pass; V12's other three bosses and V13; the vehicle design | Play the four boss battles (1.5 h); first walk of the world on Sun 8 Nov (1 h); proof the new titles and signs (1 h) |
| Mon 9 to Sun 15 Nov | World merges (G3; done early, 22 Oct, #190); A2, V12's extras, V14, A3, A5, A6, V7, V9, V8 if go | Walk and decide at G3 (2 h); proofread the new text (2 h); batch 5, the new NPCs and the vehicle if go (1.5 h) |
| Mon 16 to Sun 22 Nov | The freeze; V10 done; fixes; the contest pack restarts | Freeze playtest (3 h); line up three external playtesters (1 h) |
| Mon 23 to Fri 27 Nov | RC, 1.0.0 cut, playtest fixes, submission | Collect the playtest notes (2 h); last proofread (1.5 h); the entry (2 h) |

Dennis's total is about 31 hours (≈, including about an hour a week of merges and review) over the five and a half weeks against about 64 available: the margin is for the batches that need a second try.

## 6. Technical requirements for 1.0.0

The contract is `docs/GDD-tech.md` sections 25 to 33. In short:

- **Engine.** Variable-height sprites (V1); houses with one door, stairs and addresses (V2); zones by region (V4); derail on front doors (V5); a save version and its notice (V6); a map screen (V7); optionally the vehicle (V8); boss battles in the battle mode with Specials taught by bosses and rank perks (V12 to V14), while the stage mode stays in the repo, dormant. Nothing is added that the web export cannot run: no threads, no native extensions, the Compatibility renderer, saves through `user://` only.
- **Data.** New `data/houses.csv`; `data/doors.csv` gains the kinds `house` and `stairs` and loses `pager`; `data/map_regions.csv` gains the zone mode and scale; `data/encounters.csv` is re-keyed by zone id and its four boss rows run `battle`; the boss and Special numbers are new rows in `data/constants.csv`; one grid per interior in `data/rooms/` plus the 90×64 `MAP.txt`. A CSV under `data/` needs its `importer="keep"` stub, and a file read at run time without an import goes into `include_filter` of both export presets (`tools/check_s13.gd` fails otherwise).
- **Performance.** `RoomView` already draws only the tiles on screen (at most 252) and the camera and the HUD work for any size, so 90×64 (5,760 tiles) costs memory for the grid and nothing per frame. The target is what `tools/perf_web.cjs` measures today in Chromium with software GL at 320×180: 60 fps on every screen (the battle was at 45 until PR #144 cached its shadows and is at 59.8 since). The bigger map, the taller sprites and the map screen must not lower it, and a shape of many pixels drawn in code goes into a cached `ImageTexture`, as the shadows did.
- **Checks.** 19 check files and 17 other tools and smokes name rooms by id, walk the old map or enter a boss stage; they follow the data (V11). The playthrough bot and the route model are the largest. The stage checks keep testing the dormant stage on its own, so it still works when a minigame wants it.
- **Build.** Both exports from one project, versioned `0.<milestone>.<n>` and `1.0.0` for the submitted build, cut from a clean commit by `tools/release.sh`.

## 7. Fallback, cuts and risks

**Fallback (Dennis's rule).** If the new world is not playable by the freeze, ship the current map with the new Swec and the boss battles. Because the world lives on `world-1.0` until G3 and the Swec and the boss battles go to `main`, that costs nothing at G3 (do not merge) and a revert of one merge after it. The decision is made at the earlier look (Dennis, 21 Oct): if the world is not end to end on Wed 11 Nov (G3), the decision to fall back is made then, not on 18 Nov, so the art work is not planned around a map that will not ship.

**Cut order for the Should tier** (first cut first). The Must tier is not cut; it is the fallback.

1. The small animations and the signage of A5.
2. Town ground (the rest of A5), keeping shadows and wall shade.
3. The vehicle (V8) and the item-gated shortcuts that wait for it.
4. The boss battles' extras (V12), last added first cut: the minion waves, then the page phases with their backdrop and music changes, then the gauges (a boss's state then shows on its status line).
5. The redraw of the existing NPCs (A3): they stay 16×16 beside a 16×24 Swec.
6. The rank perks (V14): the ranks keep their stats and today's perks, and Legend's "+1 stage life", which has no stage left, is dropped.
7. The new NPCs (A6, V9): a flavour house without its NPC becomes a locked house, up to a quarter of all houses (7 of 28); past that it keeps only its pickup.
8. The map screen's extras (V7): the quest-step marker goes first, then the labels shrink to town names.
9. Interiors that repeat their fronts (A5) for the small houses, then the medium ones; the large houses keep it.

| Risk | Mitigation |
|---|---|
| The world rewrite and the boss battles touch 19 check files and 17 other tools and smokes, the playthrough bot and the route model among them. This is the largest hidden cost. | V11 is a package of its own and a done-when of V3; the bot is extended first, so the world is developed against it. |
| Leonardo's 16×24 characters come out inconsistent at this size. | Batch 1 is the test, with the key-pose method and a hand pass; by Tue 27 Oct the method is confirmed or the fallback is used: the 16×24 Swec drawn by hand in the forge, as the 16×16 one was, and Dennis picks between the two. |
| Dennis's 12 hours a week is on the critical path for the art. | Four batches by Dennis, about 7.5 hours in three weeks, scheduled early (the phase backdrops, if they land, come from the connector); every asset has a forge fallback; the NPC redraw is the first art to cut. |
| The boss battles are new design two weeks before the world must be whole, and a phased boss is easy to make long or flat. | Beigetornet first, by G1, played by hand and by the bot before the other three; the core is one signature rule on mechanics the battle already has; every extra is cuttable; `balance_sim.gd` and the playthrough bot fight each boss with both policies. |
| The rank pace leaned on the stages' coins and time Points (a clean run reached Legend at the last boss). | V10 retunes the boss clear rewards and the rank thresholds on the new run, and the route model counts the boss battles' rounds instead of stage seconds. |
| Run length and fight count move with the new routes and Övriga's everywhere zone. | V10 re-runs the model and the simulator; the zone scales are knobs, and Övriga starts at ×0.4. |
| The Moderator chase becomes unfair on the new layout or with the vehicle. | The landing tiles are data and `check_s16`'s fairness part is the gate; the vehicle is off or the chase scaled if it breaks it. |
| New Swedish text volume (14 new titles, 17 new signs, about 8 NPCs, quest steps). | One text thread, Dennis proofreads twice (Wed 18 and Tue 24 Nov); a house with no text is locked, not empty. |
| Late merge pain on a long-lived branch. | `main` is merged into `world-1.0` at the start of each working day; the art goes to `main`; the world touches mostly data files. |
| Old saves. | Not kept, by decision: the notice says so (V6). |
| The contest pack is on hold. | It restarts at G5, after the new art exists to photograph. |

## 8. Definition of done for 1.0.0

- Title to ending plays on the web build and the Windows exe, and three external playtesters finished it; a first playthrough takes 30 to 40 minutes (≈, from the playtests).
- Every Must item is in, and each Should item is in or cut by the order above, with the cut written in `docs/LOG.md`. Each boss is beaten by hand at least once by Dennis and by the playthrough bot with both policies.
- `tools/check_all.sh` passes, the per-section web smokes pass, `tools/release.sh` cuts a clean 1.0.0 with `BUILD.txt` naming the commit.
- No Swedish text outside `locale/sections/*.csv`; every house title is unique; Dennis has proofread what is new.
- Records are current: `docs/PLAN.md`, `README.md` (refreshed at M5 and M7), the GDD chapters merged into `docs/GDD.md`, `docs/ART-BIBLE.md`, `docs/ASSETS.md` (every Leonardo asset with tool, model, prompt and cleanup step), `docs/LOG.md` (what went wrong, one row per session) and `docs/TOKENS.md`.

## 9. Open for later

- **The boss battles in detail**: each boss's numbers, phases and lines, which Special each of bosses 1 to 3 teaches (Stortrollet ends the game, so it teaches none), and the Specials' costs. Written as the V12 design note, `docs/GDD-bosses.md` (21 Oct, for G0), and played by hand at G1. The tiers of the Specials (Must) and the rank perks (Should) were the Ideas thread's proposal, and Dennis kept them on 21 Oct.
- **The vehicle**: designed on 22 Oct in `docs/GDD-tech.md` section 31 (the Turbostolen: a key item from boss 2, switched on in the bag, twice the step speed on the map outdoors, off in houses and in a Moderator chase, two optional cuts beside the roads to Marknad and Fyndtrådar, about 5 to 6 sessions). Dennis chose go on 22 Oct and then moved the build up the same day: it is in a PR into `main` (the cuts, VS1 and VS2, are the first thing to go if the week slips, and now cost nothing to keep).
- **The map screen's details**: the pad button (the key is M, a proposal), whether the current quest step is marked. Discussed when V7 starts.
- **Besserwissern's battle sprite**: low priority, after everything above if there is time. The Skalperare change stays on hold.
- **The breadcrumb signs** in the pinned threads are unchanged for now; fast travel is Later and may replace them.
