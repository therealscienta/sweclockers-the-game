# GDD level breakdown (P-03)

Draft for M2 · 2026-10-17 · Inputs: `docs/CONCEPT.md` (approved M1), `docs/CULTURE.md` v0.3, `docs/GDD-systems.md`, `data/constants.csv`, Core Block v0.6. Numbers are copies of `data/constants.csv`; this chapter adds one row, `OW_HAZARD_PCT`. Working names are English, and Swedish text is P-08's job.

## 1. Frame and legend

Sajten is the forum itself (Core Block v0.6). Startsidan is the forum index with the news board, and every other area is a forum section except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware (annons). The parody retailers post their deals in Dagens fynd threads, which live in the forum subsection Fyndtrådar, and Webhallon and Unet also keep a small subsection of their own with an official store rep. Each area's first room is its safe pinned thread (klistrad tråd) with the Kaffemaskin. *Room* is the technical term for one 20×11 screen: the index, a pinned thread or one page of a thread. In-game Swedish says tråd, sida and inlägg, never "rum".

**Exits.** A *page turn* is an E or W door inside a thread. A *section link* is a door from the index into a section (in Fyndtrådar, from the pinned thread into a store subsection), or from a thread's last page into the next section, and walking back through it is the *breadcrumb link*. A *boss link* (`B`) enters a stage and returns to the same tile. *Derail links* (Ö only) are crossed doors that loop. Coordinates are (column, row) from the top left, zero-based. Door pairs: S1(19,5)–S2(0,5) · S2(2,0)–M1(10,10) · S2(6,0)–D1(10,10) · S2(10,0)–G1(4,10) · S2(14,0)–K1(10,10) · S2(18,0)–O1(4,10) · M1(19,5)–M2(0,5) · S2(19,5)–F1(0,5) · F1(5,10)–F2(10,0) · F1(14,10)–F3(10,0) · D1(19,5)–D2(0,5) · D2(19,5)–D3(0,5) · D3(19,5)–G1(0,5) · G1(19,5)–G2(0,5) · G2(19,5)–G3(0,5) · G3(19,5)–K1(0,5) · K1(19,5)–K2(0,5) · K2(19,5)–K3(0,5) · K3(19,5)–O1(0,5) · O1(19,5)–O2(0,5) · O1(10,0)–O2(10,10) · O1(10,10)–O2(10,0) · O2(19,5)–O3(0,5).

**Overworld legend** (1 character = one 16×16 tile): `#` wall, `.` floor, `D` door, `N` NPC, `Z` encounter zone (floor; nothing is drawn), `I` one-time pickup, `A` community action, `S` shop point (an annonstavla or the sell spot in Marknad, a deal post in Fyndtrådar), `B` boss link, `K` Kaffemaskin, `~` hazard, `P` new-game start. Every tile is reachable without stepping on a `~` tile. Help posts, the M2 boards and the boss links sit inside or behind zones on purpose, and K2 makes you pick between vents and lanes. Props and decor are not glyphs; `data/props.csv` places them over `#` and `.`/`Z` tiles, and every free-standing 2x2 `##` block in the room diagrams is a prop.

**Stage legend:** `#` solid, `=` one-way platform, `^` spike, `F` fire, `o` Like coin, `b` troll or bot spawn, `C` checkpoint, `P` start, `X` exit, `.` air, plus `B` boss spawn, `s` steam jet (solid emitter in the floor), `~` heat shimmer (air), `m` moving platform (home position) and `u` Undvik bait coin (hurts like contact, `ST_CONTACT_PCT`). The arena locks at its `C` while the boss lives, and `X` opens when it is beaten.

## 2. Overworld (A)

The areas sum to 19:20 on the P-02 route. Typical route: 10.0 wild fights and about 3:20 of walking (P-02 expects about 10 and 3 min); see section 6. A pickup in a safe room is a collectible and in any other room a consumable (P-04 picks the ids). Page names are working English and the thread titles are Swedish proposals.

### S. Startsidan (forum index)

**Purpose** Start hub. Stammisen points at the news board, and the reply lane hides the first wild debate. **Chain** Stammisen, news comment (S1), help post (S2), section links to Marknad and Fyndtrådar. **Gating** none. **Time** 2:06 on the P-02 route. **Teaching beat** Zones. A lane of `Z` tiles hides debates, and nothing on screen shows it.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| S1 | Front page, pinned welcome thread | Klistrad: Välkommen till Sajten | safe | P start (3,9) · K (2,1) · N Stammisen (9,4) · A news board (15,1) · I collectible (18,8) | (19,5)→S2 |
| S2 | Forum index, section list | Forumöversikt | 35 Z, 24.5%, ×1.0 | A help post (12,8) · I consumable (18,2) | (2,0)→M1, (6,0)→D1, (10,0)→G1, (14,0)→K1, (18,0)→O1, (0,5)→S1, (19,5)→F1 |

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

`S2` Forum index, section list
```
##D###D###D###D###D#
#..................#
#.................I#
#...##........##...#
#..................#
D..................D
#..###########.....#
#ZZZZZZZZZZZZ#.....#
#ZZZZZZZZZZZA#.....#
#ZZZZZZZZZZZZ#.....#
####################
```

### M. Marknad

**Purpose** The second-hand marketplace, its own site section off the hub. Members list used hardware as annonser on four boards, and a sell spot takes yours. Teaches reading Award grades. **Chain** Read the annonser (M1, M2) and sell spare items at the sell spot (M1). After boss 1, return for the Toppklass GPU annons; its Undvik decoy is on sale in the same cycle. **Gating** none. **Time** 1:13 on the P-02 route. **Teaching beat** Grades. Price and Award tell the truth, and cycle 1 holds one Undvik scam.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| M1 | Pinned: Safe trading | Klistrad: Handla säkert på Marknad | safe | K (1,1) · S annonstavla (4,1), sell spot (9,1), annonstavla (14,1) | (19,5)→M2, (10,10)→S2 |
| M2 | Thread: for sale, odds and ends | Säljes: diverse prylar | 38 Z, 24.4%, ×1.0 | S annonstavla (4,1), (15,1) · I consumable (2,8), (17,8) | (0,5)→M1 |

`M1` Pinned: Safe trading · safe
```
####################
#K.#S#..#S#..#S#...#
#..................#
#..................#
#..................#
#..................D
#..................#
#....##......##....#
#..................#
#..................#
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
| F1 | Pinned: Dagens fynd | Klistrad: Dagens fynd | safe | K (1,1) · A Dagens fynd board (1,3) · S deal posts Unet (4,1), Webhallon (7,1), Eljätten (10,1), Inkomplett (13,1), NetOffNet (16,1) | (0,5)→S2, (5,10)→F2, (14,10)→F3 |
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
#..................#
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

**Purpose** CPU war. Intal holds the west half of page 1, AMDÖ the east. Beigetornet waits at the boss link. **Chain** Stammisen's hint, news comment (D1), help post (D2), boss link (D3), Stage 1. **Gating** Medlem at the section link (6,0) in S2 (`GATE_RANK_STATIONARA`). **Time** 3:11 on the P-02 route. **Teaching beat** The platformer. Stage 1 teaches run, jump, spike and stomp, then returns you to D3.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| D1 | Pinned: Stationära datorer | Klistrad: Läs innan du bygger | safe | K (2,1) · N Stammisen (10,3) · A news board (17,1) · I collectible (17,9) | (19,5)→D2, (10,10)→S2 |
| D2 | Thread "Intal or AMDÖ?", p1 | Intal eller AMDÖ? (sida 1) | 37 Z (w 18 · e 19), 23.9%, ×1.5 | A help post (10,5) · I consumable (18,9) | (0,5)→D1, (19,5)→D3 |
| D3 | Same thread, p2 | Intal eller AMDÖ? (sida 2) | 39 Z, 26.7%, ×1.5 | B boss link to B1 (16,0) · I consumable (18,8), (1,9) | (0,5)→D2, (19,5)→G1 |

`D1` Pinned: Stationära datorer · safe
```
####################
#.K..............A.#
#..................#
#...##....N...##...#
#...##........##...#
#...##........##...D
#..................#
#...##........##...#
#...##........##...#
#................I.#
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

**Purpose** GPU war. Nvidja holds the west half of page 1, AMDÖ the east. The Crysis gate splits the pinned thread. **Chain** Grindvakten refuses. Buy the legit Toppklass GPU in Marknad (the Undvik decoy fails), pass the gate, help post (G2), boss link (G3), Stage 2. **Gating** Boss 1 cleared opens both section links. Grindvakten (11,5) needs a Toppklass GPU (`GATE_CRYSIS_GRADE`). **Time** 4:23 on the P-02 route. **Teaching beat** Keys. An item of the right grade opens a gate.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| G1 | Pinned: Grafikkort | Klistrad: Grafikkort, läs först | safe | K (2,1) · N Grindvakten (11,5) · A news board (7,1) · I collectible (17,8) | (0,5)→D3, (19,5)→G2, (4,10)→S2 |
| G2 | Thread "Nvidja or AMDÖ?", p1 | Nvidja eller AMDÖ? (sida 1) | 35 Z (w 17 · e 18), 22.9%, ×1.5 | A help post (9,5) · I consumable (18,1), (1,9) | (0,5)→G1, (19,5)→G3 |
| G3 | Same thread, p2 | Nvidja eller AMDÖ? (sida 2) | 39 Z, 26.7%, ×1.5 | B boss link to B2 (10,0) · I consumable (1,1), (18,9) | (0,5)→G2, (19,5)→K1 |

`G1` Pinned: Grafikkort · safe
```
####################
#.K....A...#.......#
#..........#.......#
#..........#.......#
#..........#.......#
D..........N.......D
#..........#.......#
#..........#.......#
#..........#.....I.#
#..........#.......#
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

**Purpose** Cooling and volts. Överklockaren sells volt gear that backfires: the Voltpryl, a consumable at 20 Likes. **Chain** News comment (K1), help post (K2) past three baffles, boss link (K3), Stage 3. **Gating** Boss 2 cleared and Hedersmedlem (`GATE_RANK_KYLNING`). **Time** 3:51 on the P-02 route. **Teaching beat** Hazard tiles. Each K2 baffle has a one-tile vent `~`: the short way costs `OW_HAZARD_PCT` of max HP, the lanes cost encounters.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| K1 | Pinned: Kylning och överklockning | Klistrad: Kylning och säkra volt | safe | K (2,1) · N Överklockaren (9,3), sells the Voltpryl · A news board (17,1) · I collectible (1,9) | (0,5)→G3, (19,5)→K2, (10,10)→S2 |
| K2 | Thread "More volts?", p1 | Mer volt? (sida 1) | 33 Z, 23.6%, ×0.6 | A help post (8,9) · I consumable (18,2), (1,9) · 3 vents `~` | (0,5)→K1, (19,5)→K3 |
| K3 | Same thread, p2 | Mer volt? (sida 2) | 39 Z, 26.7%, ×1.5 | B boss link to B3 (16,0) · I consumable (18,9) · 8 pool tiles `~` | (0,5)→K2, (19,5)→O1 |

`K1` Pinned: Kylning och överklockning · safe
```
####################
#.K..............A.#
#..................#
#...##...N....##...#
#...##........##...#
D..................D
#..................#
#...##........##...#
#...##........##...#
#I.................#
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

**Purpose** The off-topic lair. Stortrollet feeds on bait. **Chain** Stammisen's hint, news comment (O1), help post (O2), boss link (O3), Stage 4. **Gating** Boss 3 cleared. **Time** 3:56 on the P-02 route. **Teaching beat** Bait. Pickups sit beside derail links that loop you between O1 and O2. The way on is the E page turn.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| O1 | Pinned: Övriga ämnen | Klistrad: Vi håller oss till ämnet | safe | K (2,1) · N Stammisen (7,4) · A news board (17,1) · I collectible (18,9) | (10,0)→O2, (0,5)→K3, (19,5)→O2, (4,10)→S2, (10,10)→O2 |
| O2 | Thread "random", p1 | Helt random (sida 1) | 43 Z, 26.7%, ×1.5 | A help post (14,2) · I consumable (10,1), (10,9) beside the derail links | (10,0)→O1, (0,5)→O1, (19,5)→O3, (10,10)→O1 |
| O3 | Same thread, p2 | Helt random (sida 2) | 39 Z, 26.7%, ×1.5 | B boss link to B4 (16,0) · I consumable (18,8), (1,9) | (0,5)→O2 |

`O1` Pinned: Övriga ämnen · safe
```
##########D#########
#.K..............A.#
#..................#
#.............##...#
#......N......##...#
D..................D
#.............##...#
#.............##...#
#..................#
#.................I#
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
| B3 Glödvolt 850 | Burnt PSU. New: fire strips `F` (6, all one tile wide) and moving platforms `m`. m1 slides right 4 tiles (x19–25), m2 lifts 3 tiles (rows 6–9), the arena platforms bob 1 tile in phase. | 9: Pedanten 3, Spambotten 3, Skalpbotten 3 | Floor lanes spark then burn. Stomp 3 capacitors from the platforms, then the core. Fight: 4 stomps × 11 s (two lane cycles, one ride) + 9 s. | C ×2: (44,8), (70,8) · B (86,8) · X (88,8) | 68 tiles ≈ 27 s + boss 53 s = 80 s |
| B4 Stortrollet | Final troll. New: Undvik bait coins `u` (6, one above each bridge) and bot spam walls. The 6 bridges over the pits are optional. | 10: Betestrollet 2, Spambotten 2, Gnällspiken 2, Pedanten 2, Skalpbotten 2 | Throws bait coins, 40% red. Catch 3 gold to charge a stomp. A spam wall sweeps every 8 s. Fight: 3 charged stomps × 17 s (catch 3, stomp, dodge a wall) + 8 s. | C ×2: (40,8), (80,8) · B (95,6) · X (98,8) | 78 tiles ≈ 31 s + boss 59 s = 90 s |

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
`b` left to right: Pedanten, Spambotten, Skalpbotten, Skalpbotten, Spambotten, Pedanten, Pedanten, Skalpbotten, Spambotten.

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
`b` left to right: Betestrollet, Spambotten, Gnällspiken, Pedanten, Skalpbotten, Spambotten, Gnällspiken, Pedanten, Skalpbotten, Betestrollet.

## 4. Wild encounter table (C)

Enemies are never drawn. Each zone tile rolls `ENC_CHANCE_STEP` (8%) times the zone scale; Entusiast takes ×0.8 (typically from K3 on) and a Repel ×0.3. The level is fixed per zone: page 1 uses the low end of the area range and page 2 the high end. Weights are relative. Zone ids are room ids; D2 and G2 split into west and east halves at x 12/13 and x 11/12.

| Zone | Z tiles | Chance per step | Level | Enemy (weight) |
|---|---|---|---|---|
| S2 | 35 | 8% | 1–2 | Betestrollet 6, Intal-fanboy 4 |
| M2 | 38 | 8% | 2–3 | Spambotten 4, Skalpbotten 3, AMDÖ-fanboy 3 |
| D2w | 18 | 12% | 3 | Intal-fanboy 5, Betestrollet 3, Pedanten 2 |
| D2e | 19 | 12% | 3 | AMDÖ-fanboy 5, Spambotten 3, Pedanten 2 |
| D3 | 39 | 12% | 4 | Intal-fanboy 3, AMDÖ-fanboy 3, Pedanten 2, Betestrollet 1, Spambotten 1 |
| G2w | 17 | 12% | 5 | Nvidja-fanboy 5, Skalpbotten 3, Gnällspiken 2 |
| G2e | 18 | 12% | 5 | AMDÖ-fanboy 5, Gnällspiken 3, Skalpbotten 2 |
| G3 | 39 | 12% | 6 | Nvidja-fanboy 3, AMDÖ-fanboy 3, Gnällspiken 2, Skalpbotten 2 |
| K2 | 33 | 4.8% | 7 | Pedanten 4, Skalpbotten 3, Intal-fanboy 3 |
| K3 | 39 | 12% | 8 | Nvidja-fanboy 4, Pedanten 3, Intal-fanboy 2, Skalpbotten 1 |
| O2 | 43 | 12% | 9 | Betestrollet 3, Pedanten 2, Gnällspiken 2, Spambotten 2, Intal-fanboy 1, AMDÖ-fanboy 1, Nvidja-fanboy 1 |
| O3 | 39 | 12% | 10 | Betestrollet 2, Pedanten 2, Gnällspiken 2, Spambotten 1, Intal-fanboy 2, AMDÖ-fanboy 2, Nvidja-fanboy 2 |

Reward at Bra produkt on a first win, Likes/Points, from `E_*_LIKES` and `E_*_POINTS` times `AREA_MULT_*`, rounded half up. Other tiers multiply by `RESULT_MULT_*`, repeats decay (`REPEAT_DECAY`), and a win drops a consumable at `DROP_CHANCE` (15%).

| Enemy | S | M | D | G | K | Ö |
|---|---|---|---|---|---|---|
| Betestrollet | 8/14 | – | 8/14 | – | – | 14/25 |
| Pedanten | – | – | 10/18 | – | 15/27 | 18/32 |
| Gnällspiken | – | – | – | 11/20 | – | 16/28 |
| Spambotten | – | 7/12 | 7/12 | – | – | 12/21 |
| Skalpbotten | – | 12/20 | – | 15/25 | 18/30 | – |
| Intal-fanboy | 11/20 | – | 11/20 | – | 17/30 | 19/35 |
| AMDÖ-fanboy | – | 11/20 | 11/20 | 14/25 | – | 19/35 |
| Nvidja-fanboy | – | – | – | 15/28 | 18/33 | 21/39 |

## 5. Rule check (D)

Safe rooms hold no `Z`, and the first room of every area holds the `K`. Zone share in the ten other rooms sits near `ENC_ZONE_SHARE` (25%), from 22.9% to 26.7%.

| Room | Flag | Floor | Z | Share | K |
|---|---|---|---|---|---|
| S1 | safe | 142 | 0 | 0.0% | K |
| S2 | zone | 143 | 35 | 24.5% |  |
| M1 | safe | 148 | 0 | 0.0% | K |
| M2 | zone | 156 | 38 | 24.4% |  |
| F1 | safe | 143 | 0 | 0.0% | K |
| F2 | safe | 51 | 0 | 0.0% |  |
| F3 | safe | 51 | 0 | 0.0% |  |
| D1 | safe | 139 | 0 | 0.0% | K |
| D2 | zone | 155 | 37 | 23.9% |  |
| D3 | zone | 146 | 39 | 26.7% |  |
| G1 | safe | 151 | 0 | 0.0% | K |
| G2 | zone | 153 | 35 | 22.9% |  |
| G3 | zone | 146 | 39 | 26.7% |  |
| K1 | safe | 143 | 0 | 0.0% | K |
| K2 | zone | 140 | 33 | 23.6% |  |
| K3 | zone | 146 | 39 | 26.7% |  |
| O1 | safe | 151 | 0 | 0.0% | K |
| O2 | zone | 161 | 43 | 26.7% |  |
| O3 | zone | 146 | 39 | 26.7% |  |

Gates follow `GDD-systems.md` section 9: Medlem for Stationära datorer, boss 1 plus a Toppklass GPU at Grindvakten for Grafikkort, boss 2 plus Hedersmedlem for Kylning och överklockning, boss 3 for Övriga ämnen. Each boss link is in its area's last room. Every stage passes a jump simulation at full capability and at 93% jump speed and 90% run speed (a margin so a pixel of slop still clears), with a path that touches no `^`, `F` or `u`. Moving platforms are checked over their whole travel.

| Stage | Tiles | Widest pit | Forced rise | Optional rise | Coins | Checkpoints |
|---|---|---|---|---|---|---|
| B1 | 70 | 3 | 2 | 3 | 24 | 1 |
| B2 | 80 | 3 | 2 | 3 | 28 | 2 |
| B3 | 90 | 3, plus two 9-wide pits crossed by m1 and m2 | 2 | 3 | 32 | 2 |
| B4 | 100 | 3 | 2 | 3 | 36 | 2 |

## 6. Playtime and encounter model

A route model walks the typical first run: grace of `ENC_ROOM_GRACE_STEPS`, cooldown, pity, shortest paths that avoid `~`, pickups within 13 steps; Fyndtrådar costs one visit to F1. Per area, S/M/F/D/G/K/Ö: walking 27/26/3/33/30/48/32 s, fights 0.86/1.06/0/1.87/1.81/2.41/1.97. The run takes 793 steps, 166 of them on zones (21%), so 8% gives about 13 rolls, but `ENC_COOLDOWN_STEPS` (12) eats some of them and the model ends at 10.0 fights. The grace costs only 0.3 fights, and with no cooldown the model gives 14.9. A chance of 6% gives 8.5 and 10% gives 11.3. K walks longest because the route skips the vent shortcut.

## 7. Hand-offs

- **P-04:** Marknad has four annonstavlor (M1 (4,1), (14,1); M2 (4,1), (15,1)) and a sell spot (M1 (9,1)); the legit Toppklass GPU annons and its Undvik decoy sit in Marknad after boss 1 and Grindvakten checks the true grade. Fyndtrådar has five deal posts in F1, one per retailer thread, in the order Unet (4,1), Webhallon (7,1), Eljätten (10,1), Inkomplett (13,1), NetOffNet (16,1), and the Webhallon and Unet reps in F2 and F3 (hint NPCs, no items). The 22 pickups are unchanged: no `I` tile moved, and F1 to F3 hold none.
- **P-05:** `Z` uses the floor tile and has no sprite. New tiles: wall, floor, door, shop point (annonstavla, sell spot and deal post), Kaffemaskin, news board, help post, Dagens fynd board, boss link, hazard vent and pool for the overworld; steam jet, moving platform, heat shimmer, Undvik coin, floppy disk and spam wall for stages. The two rep NPCs reuse the Webhallon and Unet clerk sprites.
- **P-08:** the Swedish thread titles in section 2 are proposals to polish, including the three Fyndtrådar titles and the Marknad pinned thread; board headlines, help-post questions, link labels and the rep hints still need writing, with annons in Marknad and inlägg in the threads.

ASSUMED:
- File `docs/GDD-levels.md`; one new constant, `OW_HAZARD_PCT` (10% of max HP per step onto a `~` tile, never below 1 HP).
- Zone scales (0.6 to 1.5), enemy weights and the level-per-page rule are mine; K2 is 0.6 because its lanes are the detour.
- Stammisen also stands in D1 and O1 as the hint NPC, since the Concept Pack has only eight NPCs.
- Pickups give items, not free Likes: 5 collectibles and 17 consumables in total, for P-04 to spread over its ids.
- Boss fight lengths are design targets built from the pattern rows in `GDD-systems.md`; tune them in the build.
- Section links from the index lock until their gate is met, and the thread-end links in D3, G3 and K3 lock until the boss is cleared. A stage returns you to its boss link tile.
- Marknad and Fyndtrådar follow Core Block v0.6. Fyndtrådar is a small area of its own with three safe rooms, reached by a new east door (19,5) in S2, and its rep rooms hang off F1's south doors. This takes the overworld from 16 to 19 rooms in 7 areas; the Marknad rooms keep their size and both M2 pickups.
- The two reps are the Webhallon and Unet clerks speaking from their store's own subsection, so the NPC count stays at 8. They give hints, never fight and have no gate.
- The P-02 time for Marknad (1:53) is split 1:13 Marknad and 0:40 Fyndtrådar, keeping 19:20; wild fights stay in Marknad and the hub.
- Refreshed to 8%: section 4 and section 6 still carried the old 6% chance after the plan raised `ENC_CHANCE_STEP`.
- Words are counted as in P-01: tokens with a letter or digit, whole file.
