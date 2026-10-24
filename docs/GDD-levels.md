# GDD level breakdown (P-03)

Draft for M2 · 2026-10-17 · Revised 2026-10-20 for the world map (S15) · Inputs: `docs/CONCEPT.md` (approved M1), `docs/CULTURE.md` v0.3, `docs/GDD-systems.md`, `data/constants.csv`, Core Block v0.6, and the world-map brief of 2026-10-20 (Dennis chose one scrolling map of the site in place of separate rooms). Numbers are copies of `data/constants.csv`; this chapter adds one row, `OW_HAZARD_PCT`. Working names are English, and Swedish text is P-08's job. Sections 1, 2, 4, 5, 6 and 7 are revised for the map; section 3 (the stages) is unchanged. Revised again 2026-10-20 to the built game: Grindvakten's step aside (G) and the derail doors (O).

## 1. Frame and legend

Sajten is the forum itself (Core Block v0.6). Startsidan is the forum index with the news board, and every other area is a forum section except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware (annons). The parody retailers post their deals in Dagens fynd threads, which live in the forum subsection Fyndtrådar, and Webhallon and Unet also keep a small subsection of their own with an official store rep. Each area's first thread is its safe pinned thread (klistrad tråd) with the Kaffemaskin.

**The map.** The world is one scrolling map, Forumöversikten (`MAP`, 60×44 tiles): the site seen from above, the way the overworld of a Pokémon game is. A section is a town, a thread is a building, and roads run between the towns. The player walks in through a building's door and is inside the thread, on the 20×11 screens of section 2. Startsidan lies in the south with Marknad to its west and Fyndtrådar to its east. North of Startsidan a road climbs through the cable tangles to Stationära datorer, east of that town the road goes on to Grafikkort, north of Grafikkort to Kylning och överklockning, and west of Kylning to Övriga ämnen. *Room* is the technical term for one map the player walks on: the 20×11 screen of a thread (a pinned thread, or one page of a thread) or `MAP` itself. In-game Swedish says tråd, sida and inlägg, never "rum". The old index S2 is gone: its help post, its pickup and its wild-fight table moved onto the map.

**Exits.** A *front door* is a link from the map into a thread: the pinned thread of a section, or the first page of its main thread, which is the second building of the town. The way out is the *breadcrumb link*, the door in the wall the player came in by (S1's east wall, a pinned thread's south wall, the west wall of the first page of a main thread), which puts the player on the road in front of the building. A pinned thread also has a *breadcrumb sign* (an `A` tile on the floor): A on it jumps to the square of Startsidan. A *page turn* is an E or W door between the pages of one thread. A *back door* is the east door of the last page of a thread (D3, G3, K3), which opens onto the road beside its building; Övriga ämnen has none because its last page ends in the boss link. A *barrier* is a closed road on the map with a gate. In Fyndtrådar the pinned thread has two south doors into the store subsections. A *boss link* (`B`) enters a stage and returns to the same tile. *Derail links* (Ö only) are crossed doors between O1 and O2, of the door kind `derail`; the first one works as a link, a later one starts the Moderator's chase (section O). Coordinates are (column, row) from the top left, zero-based.

Door pairs, thread side – map side: S1(19,5)–MAP(26,37) · M1(10,10)–MAP(7,37) · F1(0,5)–MAP(49,37) · D1(10,10)–MAP(23,19) · D2(0,5)–MAP(30,19) · G1(4,10)–MAP(56,19) · G2(0,5)–MAP(51,19) · K1(10,10)–MAP(36,3) · K2(0,5)–MAP(30,3) · O1(4,10)–MAP(4,3) · O2(0,5)–MAP(9,3). Back doors: D3(19,5)–MAP(32,18) · G3(19,5)–MAP(50,18) · K3(19,5)–MAP(29,2). Page turns: M1(19,5)–M2(0,5) · D2(19,5)–D3(0,5) · G2(19,5)–G3(0,5) · K2(19,5)–K3(0,5) · O2(19,5)–O3(0,5). Inside a thread: F1(5,10)–F2(10,0) · F1(14,10)–F3(10,0) · O1(10,0)–O2(10,10) · O1(10,10)–O2(10,0). Breadcrumb signs, all to the square MAP(29,40): M1(8,9) · F1(1,7) · D1(8,9) · G1(6,9) · K1(8,9) · O1(6,9).

**Overworld legend** (1 character = one 16×16 tile): `#` wall, `.` floor, `R` road (the map only: floor drawn as road), `D` door (on the map also the two tiles of a barrier), `N` NPC, `Z` encounter zone (floor; hidden in a thread, drawn as cable tangles, kabelhärvor, on the map), `I` one-time pickup, `A` community action or sign (a news board, a help post, the Dagens fynd board; on the map the door signs; in a pinned thread the breadcrumb sign), `S` shop point (an annonstavla or the sell spot in Marknad, a deal post in Fyndtrådar), `B` boss link, `K` Kaffemaskin, `~` hazard, `P` new-game start (on the map, the square of Startsidan, where a breadcrumb arrives and an old save of S2 loads). Every tile is reachable without stepping on a `~` tile, and every tile of the map is reachable from the square once the barriers are open (section 5). Help posts, the M2 boards and the boss links sit inside or behind zones on purpose, and K2 makes you pick between vents and lanes. Props and decor are not glyphs; `data/props.csv` places them over `#` and `.`/`Z` tiles, and every free-standing 2x2 `##` block in the room diagrams is a prop. On the map a building is a 4×3 rectangle of `#` with its `D` in the bottom row, and a row of `props.csv` with `w` and `h` draws the front of it.

**Stage legend:** `#` solid, `=` one-way platform, `^` spike, `F` fire, `o` Like coin, `b` troll or bot spawn, `C` checkpoint, `P` start, `X` exit, `.` air, plus `B` boss spawn, `s` steam jet (solid emitter in the floor), `~` heat shimmer (air), `m` moving platform (home position) and `u` Undvik bait coin (hurts like contact, `ST_CONTACT_PCT`). The arena locks at its `C` while the boss lives, and `X` opens when it is beaten.

## 2. Overworld (A)

> **Replaced on `world-1.0`.** The map, the 19 rooms and the pager pages below are the layout of the game that runs on `main`. On the `world-1.0` branch (V3) they are replaced by `docs/WORLD-1.0.md` and `docs/GDD-tech.md` sections 25 to 28: a 90×64 map, 28 houses with 26 interior rooms, zones by region. This section stays as the record of the old layout until `world-1.0` merges.

The areas sum to 19:20 on the P-02 route. The roads of the map add about one minute of walking (section 6), so the typical run is about 20 minutes, and it meets 8.7 wild fights by the route model of section 6 (the old index met 8.4 by the same model). A pickup in a safe room is a collectible and in any other room a consumable (P-04 picks the ids). Page names are working English and the thread titles are Swedish proposals.

### The map (MAP)

**Purpose** The whole site in one walk, from the start in S1 to the final troll. A road always leads to the next town, and a shut barrier says which town it is. **Chain** The towns are a chain, Startsidan, Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen, with Marknad and Fyndtrådar as side towns off Startsidan. Roads between towns are 8 to 14 tiles, so the map adds about a minute to the run. **Zones** The 35 `Z` tiles of the old S2 are now the visible cable tangles on the road north of the square, south of the Medlem barrier: 7 wide and 5 tall, 3.9% of the map's floor, zone scale ×1.0, the old S2 enemy table (section 4). The player can grind rank there before the first barrier. Inside threads the zones stay hidden. **Gating** Four barriers, each a pair of tiles in a gap of a hedge on a road. **Teaching beat** Roads. A shut barrier shows its gate before the player pushes on it: "Låst: Stationära datorer", then "Krävs: rangen Medlem."

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| MAP | Forumöversikt, the site map | Forumöversikt | 35 Z, 3.9%, ×1.0 (tangles) | P square (29,40) · A help post (32,41) · I consumable (34,42) · N Grindvakten (51,21) · A 11 door signs · 8 barrier tiles | 11 front doors, 3 back doors, 6 breadcrumb targets (the square) |

| Town | Block (col,row · w×h) | Front doors (map) | Back door (map) | Notes |
|---|---|---|---|---|
| Startsidan | (24,35) · 12×8 | S1 (26,37) | – | The square P (29,40) with the help post A (32,41) and a consumable I (34,42). |
| Marknad | (4,35) · 10×8 | M1 (7,37) | – | M2 is the second page of M1. |
| Fyndtrådar | (46,35) · 10×8 | F1 (49,37) | – | F2 and F3 hang off F1's south doors. |
| Stationära datorer | (20,17) · 14×9 | D1 (23,19), D2 (30,19) | D3 → (32,18) | |
| Grafikkort | (44,17) · 15×9 | G1 (56,19), G2 (51,19) | G3 → (50,18), shut until the Crysis gate opens | Grindvakten (51,21) stands in the street below G2's doorstep between two posts. |
| Kylning och överklockning | (28,1) · 14×9 | K1 (36,3), K2 (30,3) | K3 → (29,2) | |
| Övriga ämnen | (2,1) · 12×9 | O1 (4,3), O2 (9,3) | – | O3 ends in the boss link. |

| Road | Tiles | Barrier (tiles) | Gate |
|---|---|---|---|
| Marknad – Startsidan | 10, east–west | – | – |
| Startsidan – Fyndtrådar | 10, east–west | – | – |
| Startsidan – Stationära datorer | 9, north–south, the tangle field on rows 28 to 32 | (31,26) (32,26) | `rank:GATE_RANK_STATIONARA` (Medlem) |
| Stationära datorer – Grafikkort | 10, east–west | (39,21) (39,22) | `boss:1` |
| Grafikkort – Kylning och överklockning | 9 north–south, then 8 west | (47,12) (48,12) | `boss:2+rank:GATE_RANK_KYLNING` |
| Kylning och överklockning – Övriga ämnen | 14, east–west | (21,5) (21,6) | `boss:3` |

Each building has a sign beside its front door (an `A` tile) that reads the thread's title with its counts, forum style (`thread_sign_*`). Hedges (`#` runs) narrow every barrier road to its two tiles.

`MAP` Forumöversikt · 60 × 44
```
############################################################
##.####.####..##############.####..####...##################
##.####.####..##############.D###..####...##################
##.#D##.#D##..##############.#D##..#D##...##################
##..R.A..R.A.........#........R.A...R.A...........##########
##RRRRRRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRRRRRRRRRRR##########
##RRRRRRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRRRRRRRRRRR##########
##...................#............................##########
##............##############..............####.RR.##########
##............##############..............####.RR.##########
##############################################.RR.##########
##############################################.RR.##########
###############################################DD###########
##############################################.RR.##########
##############################################.RR.##########
##############################################.RR.##########
##############################################.RR.##########
####################..####...####.##########......####.#####
####################..####...###D.##########......D###.#####
####################..#D##...#D##.##########......#D##.#D###
####################...R.A....R.A......#..........#R#A..R.A#
####################RRRRRRRRRRRRRRRRRRRDRRRRRRRRRRRNRRRRRRR#
####################RRRRRRRRRRRRRRRRRRRDRRRRRRRRRRRRRRRRRRR#
####################...........RR......#...................#
####################...........RR.##########...............#
####################...........RR.##########...............#
###############################DD###########################
###########################....RR.##########################
###########################ZZZZZZZ##########################
###########################ZZZZZZZ##########################
###########################ZZZZZZZ##########################
###########################ZZZZZZZ##########################
###########################ZZZZZZZ##########################
###########################....RR.##########################
###########################....RR.##########################
####..####....##########.####..RR...##########..####....####
####..####....##########.####..RR...##########..####....####
####..#D##....##########.#D##..RR...##########..#D##....####
####...R.A................R.A..RR................R.A....####
####RRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRR####
####RRRRRRRRRRRRRRRRRRRRRRRRRPRRRRRRRRRRRRRRRRRRRRRRRRRR####
####............................A.......................####
####..........##########..........I.##########..........####
############################################################
```

### S. Startsidan (forum index)

**Purpose** Start hub. Stammisen points out of the door, and the tangles north of the square hide the first wild debate. **Chain** Stammisen, news comment (S1), help post on the square, then the roads to Marknad, Fyndtrådar and, past the Medlem barrier, Stationära datorer. **Gating** none. **Time** 2:06 on the P-02 route. **Teaching beat** Zones. Cable tangles on the road mark where debates live, and Stammisen says so; inside the threads the zones stay hidden.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| S1 | Front page, pinned welcome thread | Klistrad: Välkommen till Sajten | safe | P start (3,9) · K (2,1) · N Stammisen (9,4) · A news board (15,1) · I collectible (18,8) | (19,5)→MAP (26,37) |

`S1` Front page, pinned welcome thread · safe
```
####################
#.K............A...#
#..................#
#...##........##...#
#...##...N....##...#
#..................D
#...##........##...#
#...##........##...#
#.................I#
#..P...............#
####################
```

### M. Marknad

**Purpose** The second-hand marketplace, its own site section off the hub. Members list used hardware as annonser on four boards, and a sell spot takes yours. Teaches reading Award grades. **Chain** Read the annonser (M1, M2) and sell spare items at the sell spot (M1). After boss 1, return for the Toppklass GPU annons; its Undvik decoy is on sale in the same cycle. **Gating** none. **Time** 1:13 on the P-02 route. **Teaching beat** Grades. Price and Award tell the truth, and cycle 1 holds one Undvik scam.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| M1 | Pinned: Safe trading | Klistrad: Handla säkert på Marknad | safe | K (1,1) · S annonstavla (4,1), sell spot (9,1), annonstavla (14,1) · A breadcrumb sign (8,9) · the market stall (5,7) and crate stack (13,7), 2×2 props on wall | (19,5)→M2, (10,10)→MAP (7,37), sign→square |
| M2 | Thread: for sale, odds and ends | Säljes: diverse prylar | 38 Z, 24.4%, ×1.0 | S annonstavla (4,1), (15,1) · I consumable (2,8), (17,8) | (0,5)→M1 |

`M1` Pinned: Safe trading · safe
```
####################
#K..S...#S#...S....#
#..................#
#..................#
#..................#
#..................D
#..................#
#....##......##....#
#....##......##....#
#.......A..........#
##########D#########
```

`M2` Thread: for sale, odds and ends
```
####################
#..#S#........#S#..#
#.ZZZZZZZZZZZZZZZZ.#
#.ZZZZZZZZZZZZZZZZ.#
#..................#
D..................#
#..................#
#..................#
#.I.....ZZZ......I.#
#.......ZZZ........#
####################
```

### F. Fyndtrådar

**Purpose** The forum subsection for Dagens fynd threads. The five parody retailers post new-product deals at retail prices, and Webhallon and Unet also keep a small subsection with an official store rep. No wild encounters. **Chain** Gilla the real bargain on the Dagens fynd board (F1), buy the basic gear at the five deal posts (F1). Optional: a hint from the Webhallon or Unet rep (F2, F3). **Gating** none. **Time** 0:40 on the P-02 route. **Teaching beat** Deals. A clerk's post is always real, retail prices are fair, and spotting the bargain pays.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| F1 | Pinned: Dagens fynd | Klistrad: Dagens fynd | safe | K (1,1) · A Dagens fynd board (1,3) · S deal posts Unet (4,1), Webhallon (7,1), Eljätten (10,1), Inkomplett (13,1), NetOffNet (16,1) · A breadcrumb sign (1,7) · the Eljätten, Inkomplett and NetOffNet clerks drawn over the wall behind their posts at (10,0), (13,0), (16,0), scenery | (0,5)→MAP (49,37), (5,10)→F2, (14,10)→F3, sign→square |
| F2 | Webhallon subsection | Webhallon: frågor till butiken | safe | N Webhallon rep (10,4) | (10,0)→F1 |
| F3 | Unet subsection | Unet: frågor till butiken | safe | N Unet rep (10,3) | (10,0)→F1 |

`F1` Pinned: Dagens fynd · safe
```
####################
#K..S..S..S..S..S..#
#..................#
#A.................#
#......######......#
D......######......#
#..................#
#A.................#
#..................#
#..................#
#####D########D#####
```

`F2` Webhallon subsection · safe
```
##########D#########
#####..........#####
#####.##....##.#####
#####.##....##.#####
#####.....N....#####
#####..........#####
#####..........#####
####################
####################
####################
####################
```

`F3` Unet subsection · safe
```
##########D#########
#####..........#####
#####..........#####
#####.....N....#####
#####.##....##.#####
#####.##....##.#####
#####..........#####
####################
####################
####################
####################
```

### D. Stationära datorer

**Purpose** CPU war. Intal holds the west half of page 1, AMDÖ the east. Beigetornet waits at the boss link. **Chain** Stammisen's hint, news comment (D1), help post (D2), boss link (D3), Stage 1. **Gating** Medlem at the barrier (31,26) (32,26) on the road north of Startsidan (`GATE_RANK_STATIONARA`). **Time** 3:11 on the P-02 route. **Teaching beat** The platformer. Stage 1 teaches run, jump, spike and stomp, then returns you to D3.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| D1 | Pinned: Stationära datorer | Klistrad: Läs innan du bygger | safe | K (2,1) · N Stammisen (10,3) · A news board (17,1) · A breadcrumb sign (8,9) · I collectible (17,9) | (10,10)→MAP (23,19), sign→square |
| D2 | Thread "Intal or AMDÖ?", p1 | Intal eller AMDÖ? (sida 1) | 37 Z (w 18 · e 19), 23.9%, ×1.5 | A help post (10,5) · I consumable (18,9) | (0,5)→MAP (30,19), (19,5)→D3 |
| D3 | Same thread, p2 | Intal eller AMDÖ? (sida 2) | 39 Z, 26.7%, ×1.5 | B boss link to B1 (16,0) · I consumable (18,8), (1,9) | (0,5)→D2, (19,5)→MAP (32,18), the back door |

`D1` Pinned: Stationära datorer · safe
```
####################
#.K..............A.#
#..................#
#...##....N...##...#
#...##........##...#
#...##........##...#
#..................#
#...##........##...#
#...##........##...#
#.......A........I.#
##########D#########
```

`D2` Thread "Intal or AMDÖ?", p1
```
####################
#............#.....#
#............#.....#
#............#.....#
#......ZZZZZZ#ZZZZ.#
D......ZZZAZZ#ZZZZ.D
#......ZZZZZZ#ZZZZ.#
#...........ZZZ....#
#...............ZZZ#
#...............ZZI#
####################
```

`D3` Same thread, p2
```
################B###
#..............ZZZ.#
#..##...##.....ZZZ.#
#..##...##.....ZZZ.#
#.......ZZZZZZZZZZ.#
D.......ZZZZZZZZZZ.D
#.......ZZZZZZZZZZ.#
#..##.......##.....#
#..##.......##....I#
#I.................#
####################
```

### G. Grafikkort

**Purpose** GPU war. Nvidja holds the west half of page 1, AMDÖ the east. The Crysis gate guards the main thread. **Chain** Grindvakten refuses. Buy the legit Toppklass GPU in Marknad (the Undvik decoy fails), pass the gate, help post (G2), boss link (G3), Stage 2. **Gating** Boss 1 cleared opens the barrier (39,21) (39,22) on the road from Stationära datorer. Grindvakten (51,21) stands in the street below the doorstep of G2 and needs a Toppklass GPU (`GATE_CRYSIS_GRADE`); the back door of G2's building opens with his gate, so the thread cannot be entered from behind. Once the gate is open (flag `crysis_open`) he steps one tile east onto the road, MAP (52,21), and leaves the doorstep free; if the player stands there he takes the first free road or floor tile of (50,21), (52,22) and (50,22) instead. Showing him the card does not use it up. G1 is open to anyone who has the road. **Time** 4:23 on the P-02 route. **Teaching beat** Keys. An item of the right grade opens a gate.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| G1 | Pinned: Grafikkort | Klistrad: Grafikkort, läs först | safe | K (2,1) · A news board (7,1) · A breadcrumb sign (6,9) · I collectible (17,8) | (4,10)→MAP (56,19), sign→square |
| G2 | Thread "Nvidja or AMDÖ?", p1 | Nvidja eller AMDÖ? (sida 1) | 35 Z (w 17 · e 18), 22.9%, ×1.5 | A help post (9,5) · I consumable (18,1), (1,9) | (0,5)→MAP (51,19), (19,5)→G3 |
| G3 | Same thread, p2 | Nvidja eller AMDÖ? (sida 2) | 39 Z, 26.7%, ×1.5 | B boss link to B2 (10,0) · I consumable (1,1), (18,9) | (0,5)→G2, (19,5)→MAP (50,18), the back door |

`G1` Pinned: Grafikkort · safe
```
####################
#.K....A...#.......#
#..........#.......#
#..........#.......#
#..........#.......#
#..................#
#..........#.......#
#..........#.......#
#..........#.....I.#
#.....A....#.......#
####D###############
```

`G2` Thread "Nvidja or AMDÖ?", p1
```
####################
#.................I#
#........##........#
#........##........#
#.....ZZZZZZZZZZZZ.#
D.....ZZZAZZZZZZZZ.D
#.....ZZZZZZZZZZZZ.#
#........##........#
#........##........#
#I.................#
####################
```

`G3` Same thread, p2
```
##########B#########
#I.......ZZZ.......#
#...##...ZZZ..##...#
#...##...ZZZ..##...#
#.......ZZZZZZZZZZ.#
D.......ZZZZZZZZZZ.D
#.......ZZZZZZZZZZ.#
#...##........##...#
#...##........##...#
#.................I#
####################
```

### K. Kylning och överklockning

**Purpose** Cooling and volts. Överklockaren sells volt gear that backfires: the Voltpryl, a consumable at 20 Likes. **Chain** News comment (K1), help post (K2) past three baffles, boss link (K3), Stage 3. **Gating** Boss 2 cleared and Hedersmedlem (`GATE_RANK_KYLNING`) at the barrier (47,12) (48,12) on the road north of Grafikkort. **Time** 3:51 on the P-02 route. **Teaching beat** Hazard tiles. Each K2 baffle has a one-tile vent `~`: the short way costs `OW_HAZARD_PCT` of max HP, the lanes cost encounters.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| K1 | Pinned: Kylning och överklockning | Klistrad: Kylning och säkra volt | safe | K (2,1) · N Överklockaren (9,3), sells the Voltpryl · A news board (17,1) · A breadcrumb sign (8,9) · I collectible (1,9) | (10,10)→MAP (36,3), sign→square |
| K2 | Thread "More volts?", p1 | Mer volt? (sida 1) | 33 Z, 23.6%, ×0.6 | A help post (8,9) · I consumable (18,2), (1,9) · 3 vents `~` | (0,5)→MAP (30,3), (19,5)→K3 |
| K3 | Same thread, p2 | Mer volt? (sida 2) | 39 Z, 26.7%, ×1.5 | B boss link to B3 (16,0) · I consumable (18,9) · 8 pool tiles `~` | (0,5)→K2, (19,5)→MAP (29,2), the back door |

`K1` Pinned: Kylning och överklockning · safe
```
####################
#.K..............A.#
#..................#
#...##...N....##...#
#...##........##...#
#..................#
#..................#
#...##........##...#
#...##........##...#
#I......A..........#
##########D#########
```

`K2` Thread "More volts?", p1
```
####################
#....#.........#...#
#....#ZZZZZ.ZZZ#ZZI#
#....#.....#...#ZZ.#
#....#.....#...#...#
D....~.....~...~...D
#....#.....#...#...#
#....#.....#...#...#
#.....ZZZZZ#ZZZ.ZZZ#
#I....ZZAZZ#ZZZ.ZZZ#
####################
```

`K3` Same thread, p2
```
################B###
#..............ZZZ.#
#....##..##....ZZZ.#
#....##..##....ZZZ.#
#.......ZZZZZZZZZZ.#
D.......ZZZZZZZZZZ.D
#.......ZZZZZZZZZZ.#
#..................#
#............~~~~..#
#............~~~~.I#
####################
```

### O. Övriga ämnen

**Purpose** The off-topic lair. Stortrollet feeds on bait. **Chain** Stammisen's hint, news comment (O1), help post (O2), boss link (O3), Stage 4. **Gating** Boss 3 cleared, at the barrier (21,5) (21,6) on the road west of Kylning och överklockning. **Time** 3:56 on the P-02 route. **Teaching beat** Bait. Pickups sit beside derail links that loop you between O1 and O2. The way on is O2's east page turn; the main thread has its own door on the map.

**Derail doors.** The four crossed doors O1 (10,0), O1 (10,10), O2 (10,0) and O2 (10,10) have the kind `derail` in `data/doors.csv`. The first one the player takes works as a link and the Moderator warns them off-topic (flag `mod_warned`). Any later one does not take them through: the post is moved, the player is thrown out onto the map in front of their building, that building's door is locked, and the Moderator chases them through Övriga ämnen's town until they reach the other building or the road out, or he catches them and the ban costs Likes. The O2 pickups by the derail doors stay reachable from the room. Mechanics, numbers and signals are in `docs/GDD-tech.md` section 23.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| O1 | Pinned: Övriga ämnen | Klistrad: Vi håller oss till ämnet | safe | K (2,1) · N Stammisen (7,4) · A news board (17,1) · A breadcrumb sign (6,9) · I collectible (18,9) | (10,0)→O2, (4,10)→MAP (4,3), (10,10)→O2, sign→square |
| O2 | Thread "random", p1 | Helt random (sida 1) | 43 Z, 26.7%, ×1.5 | A help post (14,2) · I consumable (10,1), (10,9) beside the derail links | (10,0)→O1, (0,5)→MAP (9,3), (19,5)→O3, (10,10)→O1 |
| O3 | Same thread, p2 | Helt random (sida 2) | 39 Z, 26.7%, ×1.5 | B boss link to B4 (16,0) · I consumable (18,8), (1,9) | (0,5)→O2 |

`O1` Pinned: Övriga ämnen · safe
```
##########D#########
#.K..............A.#
#..................#
#.............##...#
#......N......##...#
#..................#
#.............##...#
#.............##...#
#..................#
#.....A...........I#
####D#####D#########
```

`O2` Thread "random", p1
```
##########D#########
#.........I........#
#...........ZZAZZ..#
#...........ZZZZZ..#
#......ZZZZZZZZZZ..#
D......ZZZZZZZZZZ..D
#......ZZZZZZZZZZ..#
#..................#
#..........ZZZZ....#
#.........I........#
##########D#########
```

`O3` Same thread, p2
```
################B###
#.............ZZZ..#
#...##......##ZZZ..#
#...##......##ZZZ..#
#.......ZZZZZZZZZZ.#
D.......ZZZZZZZZZZ.#
#.......ZZZZZZZZZZ.#
#...##........##...#
#...##........##..I#
#I.................#
####################
```

## 3. Boss stages (B)

Stage numbers, coins, par and boss hits come from `GDD-systems.md` section 5 and the `ST1` to `ST4` rows. Time model: the approach (spawn to arena checkpoint) at 40 px/s, half of `ST_RUN_SPEED`, because a first run stops for telegraphs, stomps and coins; the boss fight fills the rest of the clean time. Enemies are 1-HP stomp kills, and each type follows the Concept Pack mix.

| Stage | Theme and new hazard | Trolls and bots | Boss pattern | Arena and checkpoints | Time budget |
|---|---|---|---|---|---|
| B1 Beigetornet | Tutorial: pit, ledge, platform, stomp. New: spikes `^` (2) and, in the arena, rolling floppy disks. | 5: Betestrollet 3, Spambotten 2 | Rams the wall, dazed 3 s, stomp the top fan 3 times. Fight: 3 hits × 10 s (telegraph 2, ram 2, dazed 3, reset 3) + 11 s. | C ×1: (50,8) · B (66,8) · X (68,8) | 48 tiles ≈ 19 s + boss 41 s = 60 s |
| B2 GrillForce Ugn 9000 | Hot case. New: steam jets `s` (5) and heat shimmer `~` (zones at x12–21, x48–56, arena x66–73). | 7: Skalpbotten 4, Gnällspiken 3 | Heat climbs to 100, then it throttles and one stomp resets it. Past heat 50 the arena jets and shimmer switch on. Fight: 3 hits × 13 s (rise 6, throttle 4, reset 3) + 8 s. | C ×2: (37,7), (60,8) · B (75,8) · X (77,8) | 58 tiles ≈ 23 s + boss 47 s = 70 s |
| B3 Glödvolt 850 | Burnt PSU. New: fire strips `F` (6, all one tile wide) and moving platforms `m`. m1 slides right 4 tiles (x19–25), m2 lifts 3 tiles (rows 6–9), the arena platforms bob 1 tile in phase. | 9: Besserwissern 3, Spambotten 3, Skalpbotten 3 | Floor lanes spark then burn. Stomp 3 capacitors from the platforms, then the core. Fight: 4 stomps × 11 s (two lane cycles, one ride) + 9 s. | C ×2: (44,8), (70,8) · B (86,8) · X (88,8) | 68 tiles ≈ 27 s + boss 53 s = 80 s |
| B4 Stortrollet | Final troll. New: Undvik bait coins `u` (6, one above each bridge) and bot spam walls. The 6 bridges over the pits are optional. | 10: Betestrollet 2, Spambotten 2, Gnällspiken 2, Besserwissern 2, Skalpbotten 2 | Throws bait coins, 40% red. Catch 3 gold to charge a stomp. A spam wall sweeps every 8 s. Fight: 3 charged stomps × 17 s (catch 3, stomp, dodge a wall) + 8 s. | C ×2: (40,8), (80,8) · B (95,6) · X (98,8) | 78 tiles ≈ 31 s + boss 59 s = 90 s |

`B1` Beigetornet · 70 × 11 · entered from D3
```
.....................................................................#
.....................................................................#
.....................................................................#
.....................................................................#
..............................b..............b.......................#
...................oob............o.....................oo....o......#
..............oo..====..oo..oooo...o...................====..===.....#
............................#####....................................#
..P.oooo..b...........^...^.#####.....o.b.o.o..oo.C...............B.X#
##############..#################...##################################
##############..#################...##################################
```
`b` left to right: Betestrollet, Betestrollet, Spambotten, Betestrollet, Spambotten.

`B2` GrillForce Ugn 9000 · 80 × 11 · entered from G3
```
...............................................................................#
...............................................................................#
...................................................oooo........................#
...................................................====........................#
.................................................o.............................#
................................................===....==......o.....o.........#
..............o.o.o.o.....o.o.o.o...o.o...oo..................===...===oo......#
............~~~~~~~~~~...............Cb.......==~~~~~~~~~.........~~~~~~~~o....#
..P.oooo..b.~~~~~b~~~~...b........#######......b~~~~b~~~~booC.....~~~~~~~~.B.X.#
######################..###s###s#########...#####################s###s###s######
######################..#################...####################################
```
`b` left to right: Skalpbotten, Gnällspiken, Skalpbotten, Gnällspiken, Skalpbotten, Gnällspiken, Skalpbotten.

`B3` Glödvolt 850 · 90 × 11 · entered from K3
```
.........................................................................................#
.........................................................................................#
.........................................................................................#
................................................................................o........#
...................................b.....................o.o......b......................#
....oooo..............b................ooo.........oo.....b................o...mmm.oo....#
.....b......o..o...............o.o.o....b........o......####.oo.o..oo....................#
....####............o.o.o.............#####.............####.b............mmm......mmm...#
..P.####....F..F.............b.F..bF..#####.C...........#######.FooF..C.......o.......B.X#
##################.mmm.....####################...mmm...##################################
##################.........####################.........##################################
```
`b` left to right: Besserwissern, Spambotten, Skalpbotten, Skalpbotten, Spambotten, Besserwissern, Besserwissern, Skalpbotten, Spambotten.

`B4` Stortrollet · 100 × 11 · entered from O3
```
...................................................................................................#
...................................................................................................#
.....................................................................................oo............#
....................................................................................===............#
..................................................................o.....................o.o........#
...........u...obo.....u......o....u...........u....obo....u....o.b....u.............o...===.......#
......o...o.o.====....o.o...o.bo..o.o......o..o.o...====..o.o...====..o.o...........====....o..B...#
..........===.........===...####..===.........===.........===.........===....................#####.#
..P.oob............ob.......####........Co.b...........b............b......obo..C.o..........#####X#
##########...#########...#########...#########...#########...#########...###########################
##########...#########...#########...#########...#########...#########...###########################
```
`b` left to right: Betestrollet, Spambotten, Gnällspiken, Besserwissern, Skalpbotten, Spambotten, Gnällspiken, Besserwissern, Skalpbotten, Betestrollet.

## 4. Wild encounter table (C)

Enemies are never drawn. Each zone tile rolls `ENC_CHANCE_STEP` (8%) times the zone scale; Entusiast takes ×0.8 (typically from K3 on) and a Repel ×0.3. The level is fixed per zone: page 1 uses the low end of the area range and page 2 the high end. Weights are relative. The map's rows are level 2, the level of Marknad's M2: the M6 balance pass (PR #143) raised them from 1 because the first road fights were the easiest Toppklass in the game. Zone ids are the names of the zones in `data/map_regions.csv` and `data/rooms.csv` (docs/GDD-tech.md section 27): D2 and G2 split into a west and an east zone (`YARD_D_W` and `YARD_D_E` at x 12/13, `YARD_G_W` and `YARD_G_E` at x 11/12), the map's field of 35 tiles is `FIELD_A`, and every other thread is one zone named for its yard or field (the old room ids `MAP`, `M2`, `D3`, `G3`, `K2`, `K3`, `O2` and `O3` became `FIELD_A`, `YARD_M`, `FIELD_B`, `FIELD_C`, `YARD_K`, `FIELD_D`, `OVR` and `HALL_O`). On the map the tiles are drawn as cable tangles; in a thread they stay hidden.

| Zone | Z tiles | Chance per step | Level | Enemy (weight) |
|---|---|---|---|---|
| FIELD_A | 35 | 8% | 2 | Betestrollet 6, Intal-fanboy 4 |
| YARD_M | 38 | 8% | 2–3 | Spambotten 4, Skalpbotten 3, AMDÖ-fanboy 3 |
| YARD_D_W | 18 | 12% | 3 | Intal-fanboy 5, Betestrollet 3, Besserwissern 2 |
| YARD_D_E | 19 | 12% | 3 | AMDÖ-fanboy 5, Spambotten 3, Besserwissern 2 |
| FIELD_B | 39 | 12% | 4 | Intal-fanboy 3, AMDÖ-fanboy 3, Besserwissern 2, Betestrollet 1, Spambotten 1 |
| YARD_G_W | 17 | 12% | 5 | Nvidja-fanboy 5, Skalpbotten 3, Gnällspiken 2 |
| YARD_G_E | 18 | 12% | 5 | AMDÖ-fanboy 5, Gnällspiken 3, Skalpbotten 2 |
| FIELD_C | 39 | 12% | 6 | Nvidja-fanboy 3, AMDÖ-fanboy 3, Gnällspiken 2, Skalpbotten 2 |
| YARD_K | 33 | 4.8% | 7 | Besserwissern 4, Skalpbotten 3, Intal-fanboy 3 |
| FIELD_D | 39 | 12% | 8 | Nvidja-fanboy 4, Besserwissern 3, Intal-fanboy 2, Skalpbotten 1 |
| OVR | 43 | 12% | 9 | Betestrollet 3, Besserwissern 2, Gnällspiken 2, Spambotten 2, Intal-fanboy 1, AMDÖ-fanboy 1, Nvidja-fanboy 1 |
| HALL_O | 39 | 12% | 10 | Betestrollet 2, Besserwissern 2, Gnällspiken 2, Spambotten 1, Intal-fanboy 2, AMDÖ-fanboy 2, Nvidja-fanboy 2 |

Reward at Bra produkt on a first win, Likes/Points, from `E_*_LIKES` and `E_*_POINTS` times `AREA_MULT_*`, rounded half up. Other tiers multiply by `RESULT_MULT_*`, repeats decay (`REPEAT_DECAY`), and a win drops a consumable at `DROP_CHANCE` (15%).

| Enemy | S | M | D | G | K | Ö |
|---|---|---|---|---|---|---|
| Betestrollet | 8/14 | – | 8/14 | – | – | 14/25 |
| Besserwissern | – | – | 10/18 | – | 15/27 | 18/32 |
| Gnällspiken | – | – | – | 11/20 | – | 16/28 |
| Spambotten | – | 7/12 | 7/12 | – | – | 12/21 |
| Skalpbotten | – | 12/20 | – | 15/25 | 18/30 | – |
| Intal-fanboy | 11/20 | – | 11/20 | – | 17/30 | 19/35 |
| AMDÖ-fanboy | – | 11/20 | 11/20 | 14/25 | – | 19/35 |
| Nvidja-fanboy | – | – | – | 15/28 | 18/33 | 21/39 |

## 5. Rule check (D)

Safe rooms hold no `Z`, and the first room of every area holds the `K`. Zone share in the nine thread pages that have zones sits near `ENC_ZONE_SHARE` (25%), from 22.9% to 26.7%. The map is the exception on purpose: its zone is the 35-tile field of the old S2, 3.9% of the map's floor (the floor counts `.`, `Z`, `I` and `R`), because the roads are what the player walks most and the run's fights are set by the route model of section 6, not by a share.

| Room | Flag | Floor | Z | Share | K |
|---|---|---|---|---|---|
| S1 | safe | 142 | 0 | 0.0% | K |
| MAP | zone | 891 | 35 | 3.9% |  |
| M1 | safe | 147 | 0 | 0.0% | K |
| M2 | zone | 156 | 38 | 24.4% |  |
| F1 | safe | 142 | 0 | 0.0% | K |
| F2 | safe | 51 | 0 | 0.0% |  |
| F3 | safe | 51 | 0 | 0.0% |  |
| D1 | safe | 138 | 0 | 0.0% | K |
| D2 | zone | 155 | 37 | 23.9% |  |
| D3 | zone | 146 | 39 | 26.7% |  |
| G1 | safe | 151 | 0 | 0.0% | K |
| G2 | zone | 153 | 35 | 22.9% |  |
| G3 | zone | 146 | 39 | 26.7% |  |
| K1 | safe | 142 | 0 | 0.0% | K |
| K2 | zone | 140 | 33 | 23.6% |  |
| K3 | zone | 146 | 39 | 26.7% |  |
| O1 | safe | 150 | 0 | 0.0% | K |
| O2 | zone | 161 | 43 | 26.7% |  |
| O3 | zone | 146 | 39 | 26.7% |  |

Rules the layout of the map holds (the engine's `check_s15` holds the first four to the real data):
- The grid is rectangular and its outer ring is wall, a door that takes the player away, or a boss link, so the camera never puts a standable tile under the HUD.
- Every door has a row, every `pager` and `link` row has a partner that points back, and the tile the player arrives on is open floor (`.`, `Z`, `I`, `P` or `R`).
- Every standable tile is reachable from the square with the barriers open, and no tile of a thread is reachable except through its doors.
- A barrier is two tiles wide in a gap of a hedge, so a road cannot be walked round.
- With every barrier shut the player reaches Startsidan, Marknad, Fyndtrådar and the tangle field; each barrier opens exactly one more town, in the order of the chain (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen).
- Grindvakten at his post cuts the doorstep of G2 off from the street; everything else is reachable around him, and the back door of G2's building is shut by his gate so the thread cannot be entered from behind.
- A breadcrumb arrives on the `P` tile; a building's door leads to the thread's door and out again in front of the building.

Gates follow `GDD-systems.md` section 9: Medlem for Stationära datorer, boss 1 plus a Toppklass GPU at Grindvakten for Grafikkort, boss 2 plus Hedersmedlem for Kylning och överklockning, boss 3 for Övriga ämnen. On the map the first, second, third and fourth are the four barriers on the roads; the Crysis gate is Grindvakten's, at G2. Each boss link is in its area's last room. Every stage passes a jump simulation at full capability and at 93% jump speed and 90% run speed (a margin so a pixel of slop still clears), with a path that touches no `^`, `F` or `u`. Moving platforms are checked over their whole travel.

| Stage | Tiles | Widest pit | Forced rise | Optional rise | Coins | Checkpoints |
|---|---|---|---|---|---|---|
| B1 | 70 | 3 | 2 | 3 | 24 | 1 |
| B2 | 80 | 3 | 2 | 3 | 28 | 2 |
| B3 | 90 | 3, plus two 9-wide pits crossed by m1 and m2 | 2 | 3 | 32 | 2 |
| B4 | 100 | 3 | 2 | 3 | 36 | 2 |

## 6. Playtime and encounter model

`tools/route_model.py` walks the typical first run through the real data and prints the table below. The run: S1 (Stammisen, the news comment), the help post on the square, Marknad (M1 boards and the sell spot, M2 boards), Fyndtrådar (the Dagens fynd board and one deal post), Stationära datorer (D1 Stammisen and news, D2 help post, D3 boss link, Stage 1), back through the back door to Marknad for the Toppklass GPU annons, Grafikkort (G1 news, Grindvakten, G2 help post, G3 boss link, Stage 2), Kylning och överklockning (K1 news and Överklockaren, K2 help post, K3 boss link, Stage 3) and Övriga ämnen (O1 Stammisen and news, O2 help post, O3 boss link, Stage 4). The walker takes shortest paths that avoid `~`, picks up every pickup within 13 steps, meets every gate already open and never uses the breadcrumb sign (it saves steps only when the next stop is Startsidan's square). The fight count is exact, not a simulation: it carries the distribution of (grace steps left, cooldown steps left, zone steps since the last fight) through every step with the counters of `encounter_roller.gd`. Where two shortest paths tie, a walk picks one at random, and the table is the mean of 200 walks. A step on the map is booked to the town it is in, and to the roads when it is in none; the tangle field is on a road.

| Area | Steps | Walking | Zone steps | Wild fights |
|---|---|---|---|---|
| Startsidan | 111 | 28 s | 0 | 0.00 |
| Marknad | 164 | 41 s | 28 | 1.41 |
| Fyndtrådar | 22 | 5 s | 0 | 0.00 |
| Stationära datorer | 169 | 42 s | 33 | 2.10 |
| Grafikkort | 121 | 30 s | 25 | 1.25 |
| Kylning och överklockning | 156 | 39 s | 29 | 1.53 |
| Övriga ämnen | 144 | 36 s | 16 | 1.26 |
| Vägarna mellan sektionerna | 134 | 34 s | 17 | 1.13 |
| Total | 1021 | 4.3 min | 149 | 8.67 |

The run takes 1021 steps (4.3 minutes at 4 tiles a second), 149 of them on `Z` tiles (15%). The map adds about a minute of walking: the old index took 771 steps (3.2 minutes) under the same model, and the 250 extra steps are the roads (Marknad's 164 steps are a re-run after the level pass of PR #135, whose M1 row 1 lost the posts beside the annonstavlor so the walker takes a different tile there; the fights of that re-run are the same within the model's noise of about 0.03, so the fight column is kept). Fights go from 8.4 to 8.7. The wild-fight count is held by design: the zone is the old S2 field with its enemy table, and the run crosses it three times (north to Stationära datorer, back south to Marknad for the GPU annons, and north again towards Grafikkort), so the roads hold 1.13 fights where S2 held 0.85, and Startsidan itself now holds none because its zone moved onto the road.

How this relates to the figure of version 0.2 of this chapter (10.0 fights, 793 steps, about 3:20 of walking): by the present model the old index scores 8.4 fights and 771 steps, so the earlier hand-scripted route crossed more zone tiles in Marknad, Grafikkort, Kylning och Övriga ämnen (it gave 1.06, 1.81, 2.41 and 1.97 fights where the present model gives 1.45, 1.21, 1.54 and 1.28 for the same rooms). Startsidan agrees (0.86 against 0.85) and Stationära datorer is close (1.87 against 2.08). Compare the two models by ratio only: new over old is 8.67 / 8.42 = 1.03, so on the earlier scale the map run meets about 10.3 wild fights and runs about 20:20 in all.

Sensitivity, by the present model: with no `ENC_COOLDOWN_STEPS` it gives 15.4 fights; the grace costs nothing now, because every zone starts more than 5 steps from where the player enters it, and with no pity step the count is 8.62; a chance of 6% gives 7.2 and 10% gives 9.9. The map adds one risk: the field is on the main road, so a player who grinds rank there before the Medlem barrier meets as many fights as they like, which is allowed on purpose.

## 7. Hand-offs

- **P-04:** Marknad has four annonstavlor (M1 (4,1), (14,1); M2 (4,1), (15,1)) and a sell spot (M1 (9,1)); the legit Toppklass GPU annons and its Undvik decoy sit in Marknad after boss 1 and Grindvakten checks the true grade. Fyndtrådar has five deal posts in F1, one per retailer thread, in the order Unet (4,1), Webhallon (7,1), Eljätten (10,1), Inkomplett (13,1), NetOffNet (16,1), and the Webhallon and Unet reps in F2 and F3 (hint NPCs, no items). The 22 pickups are unchanged: no `I` tile was added, and one moved, p02 (the Kopp kaffe) from S2 (18,2) to the south-east of Startsidan's square, MAP (34,42).
- **P-05 and P-06 (the map tileset):** the map is drawn from `ts_ov_map.png` (16 slots wide), which keeps the slot contract of the other overworld sets (slots 0 to 63: the wall autotile redrawn as a hedge, the floor, the help post and pickup, and a copy of the Startsidan props and decor) and adds seven building fronts of 4×3 tiles (S 64, M 68, F 72, D 76 in rows 4 to 6, G 112, K 116, O 120 in rows 7 to 9) and the single tiles `ov_road` (124–127), `ov_tangle` (140–141), `ov_barrier` (142), `ov_door_building` (143) and `ov_sign_door` (156–157). `ov_sign_crumb` stays a file because it stands in the pinned threads. Until the sheet exists the engine draws stand-ins, and the art is on hold until Dennis has connected Leonardo (2026-10-20). The full list is in `/mnt/project-files/world-map/tile-list.md`. New tiles for the stages are unchanged. The two rep NPCs reuse the Webhallon and Unet clerk sprites.
- **P-08:** the Swedish thread titles in section 2 are proposals to polish. Written for the map: the town names on the band, `Låst: …` for a barrier, `Startsidan >` for the breadcrumb sign, eleven door signs (`thread_sign_*`), and the new Stammisen lines (S1 after the news, the tangles hint, O1's greeting). Board headlines, help-post questions and the rep hints are unchanged.
- **Map engine (S15):** the formats are in `docs/GDD-tech.md` section 22. This chapter relies on `way` for the arrivals, the `barrier` and `crumb` kinds, the `sign` object kind, `map_regions.csv`, rectangular props, zone rectangles (since V4, instead of `zone_sprite`) and the `fact:region:X` quest facts.

ASSUMED:
- File `docs/GDD-levels.md`; one new constant, `OW_HAZARD_PCT` (10% of max HP per step onto a `~` tile, never below 1 HP).
- Zone scales (0.6 to 1.5), enemy weights and the level-per-page rule are mine; K2 is 0.6 because its lanes are the detour.
- Stammisen also stands in D1 and O1 as the hint NPC, since the Concept Pack has only eight NPCs.
- Pickups give items, not free Likes: 5 collectibles and 17 consumables in total, for P-04 to spread over its ids.
- Boss fight lengths are design targets built from the pattern rows in `GDD-systems.md`; tune them in the build.
- Gates sit on the roads as barriers; a stage returns you to its boss link tile. The thread-end links in D3, G3 and K3 are back doors onto the road and are not gated, except the one of G2's building, which opens with Grindvakten's gate so the Crysis gate cannot be walked round.
- Marknad and Fyndtrådar follow Core Block v0.6. Fyndtrådar is a town of its own east of Startsidan with three safe rooms, and its rep rooms hang off F1's south doors. The overworld is 19 rooms in 7 areas: 18 thread rooms and the map; the Marknad rooms keep their size and both M2 pickups.
- The two reps are the Webhallon and Unet clerks speaking from their store's own subsection, so the NPC count stays at 8. They give hints, never fight and have no gate. The other three clerk sprites stand behind their deal posts in F1 (`data/clerks.csv`, PR #135) as scenery: no `N` tile, and the deal post is still what the player talks to. Since 24 Oct the five posts stand a row in from the north wall (row 2) with a clerk behind each on row 1, the Unet and Webhallon clerks too (scenery there, reps in their own subsections), so no one hides under the HUD; F1 has 137 floor tiles.
- The P-02 time for Marknad (1:53) is split 1:13 Marknad and 0:40 Fyndtrådar, keeping 19:20; wild fights stay in Marknad and on the map.
- Refreshed to 8%: section 4 and section 6 carried the old 6% chance after the plan raised `ENC_CHANCE_STEP`.
- The world map (2026-10-20), by the brief's seven defaults and my layout choices: sections are towns and threads are buildings; the 18 kept rooms stay 20×11; the map has one zone, the old S2 field, drawn as cable tangles; the pinned thread and the main thread of a section are two buildings with a door each, and the X1–X2 page turns are gone; gates are barriers on the roads (which also closes the review's gap that G3 was gated by boss 1 only: the one barrier north of Grafikkort asks for boss 2 and Hedersmedlem); the towns are a chain with Marknad and Fyndtrådar as side towns, so a trip back to Marknad for the GPU annons costs one walk through the field; roads are 8 to 14 tiles; a quest starts on the first step into its town (`fact:region:X`); the Konami cheat and the debug keys need no change.
- The tangle field is 7 wide and 5 tall (35 tiles). A taller field (5 wide, 7 tall) was tried and gave Startsidan 1.49 fights; this shape keeps it at 1.13.
- Door signs read a title and its counts in the voice of the forum (replies and views), as a joke the player can skip; they are not quest text.
- Words are counted as in P-01: tokens with a letter or digit, whole file.
