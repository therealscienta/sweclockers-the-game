# GDD level breakdown (P-03)

Draft for M2 · 2026-10-17 · Inputs: `docs/CONCEPT.md` (approved M1), `docs/CULTURE.md` v0.2, `docs/GDD-systems.md`, `data/constants.csv`, Core Block v0.5. Numbers are copies of `data/constants.csv`; this chapter adds one row, `OW_HAZARD_PCT`. Working names are English, and Swedish text is P-08's job.

## 1. Frame and legend

Sajten is the forum itself (Core Block v0.5). Startsidan is the forum index with the news board, every other area is a forum section, and each area's first room is its safe pinned thread (klistrad tråd) with the Kaffemaskin. *Room* is the technical term for one 20×11 screen: the index, a pinned thread or one page of a thread. In-game Swedish says tråd, sida and inlägg, never "rum".

**Exits.** A *page turn* is an E or W door inside a thread. A *section link* is a door from the index into a section, or from a thread's last page into the next section, and walking back through it is the *breadcrumb link*. A *boss link* (`B`) enters a stage and returns to the same tile. *Derail links* (Ö only) are crossed doors that loop. Coordinates are (column, row) from the top left, zero-based. Door pairs: S1(19,5)–S2(0,5) · S2(2,0)–M1(10,10) · S2(6,0)–D1(10,10) · S2(10,0)–G1(4,10) · S2(14,0)–K1(10,10) · S2(18,0)–O1(4,10) · M1(19,5)–M2(0,5) · D1(19,5)–D2(0,5) · D2(19,5)–D3(0,5) · D3(19,5)–G1(0,5) · G1(19,5)–G2(0,5) · G2(19,5)–G3(0,5) · G3(19,5)–K1(0,5) · K1(19,5)–K2(0,5) · K2(19,5)–K3(0,5) · K3(19,5)–O1(0,5) · O1(19,5)–O2(0,5) · O1(10,0)–O2(10,10) · O1(10,10)–O2(10,0) · O2(19,5)–O3(0,5).

**Overworld legend** (1 character = one 16×16 tile): `#` wall, `.` floor, `D` door, `N` NPC, `Z` encounter zone (floor; nothing is drawn), `I` one-time pickup, `A` community action, `S` shop stall, `B` boss link, `K` Kaffemaskin, `~` hazard, `P` new-game start. Every tile is reachable without stepping on a `~` tile. Help posts, the M2 stalls and the boss links sit inside or behind zones on purpose, and K2 makes you pick between vents and lanes.

**Stage legend:** `#` solid, `=` one-way platform, `^` spike, `F` fire, `o` Like coin, `b` troll or bot spawn, `C` checkpoint, `P` start, `X` exit, `.` air, plus `B` boss spawn, `s` steam jet (solid emitter in the floor), `~` heat shimmer (air), `m` moving platform (home position) and `u` Undvik bait coin (hurts like contact, `ST_CONTACT_PCT`). The arena locks at its `C` while the boss lives, and `X` opens when it is beaten.

## 2. Overworld (A)

The areas sum to 19:20 on the P-02 route. Typical route: 8.5 wild fights and about 3 min of walking (P-02 expects about 10 and 3 min); see section 6. A pickup in a safe room is a collectible and in any other room a consumable (P-04 picks the ids). Page names are working English and the thread titles are Swedish proposals.

### S. Startsidan (forum index)

**Purpose** Start hub. Stammisen points at the news board, and the reply lane hides the first wild debate. **Chain** Stammisen, news comment (S1), help post (S2), section link to Marknad. **Gating** none. **Time** 2:06 on the P-02 route. **Teaching beat** Zones. A lane of `Z` tiles hides debates, and nothing on screen shows it.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| S1 | Front page, pinned welcome thread | Klistrad: Välkommen till Sajten | safe | P start (3,9) · K (2,1) · N Stammisen (9,4) · A news board (15,1) · I collectible (18,8) | (19,5)→S2 |
| S2 | Forum index, section list | Forumöversikt | 35 Z, 24.5%, ×1.0 | A help post (12,8) · I consumable (18,2) | (2,0)→M1, (6,0)→D1, (10,0)→G1, (14,0)→K1, (18,0)→O1, (0,5)→S1 |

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
D..................#
#..###########.....#
#ZZZZZZZZZZZZ#.....#
#ZZZZZZZZZZZA#.....#
#ZZZZZZZZZZZZ#.....#
####################
```

### M. Marknad

**Purpose** The Dagens fynd board and five stalls. Teaches reading Award grades. **Chain** Gilla the bargain on the Dagens fynd board (M1), shop at three stalls (M1) and two (M2). After boss 1, return for the Toppklass GPU. **Gating** none. **Time** 1:53 on the P-02 route. **Teaching beat** Grades. Price and Award tell the truth, and cycle 1 holds one Undvik scam.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| M1 | Pinned: Dagens fynd | Klistrad: Dagens fynd | safe | K (1,1) · S Unet (4,1), Webhallon (9,1), Eljätten (14,1) · A Dagens fynd board (18,1) | (19,5)→M2, (10,10)→S2 |
| M2 | Thread: for sale, odds and ends | Säljes: diverse prylar | 38 Z, 24.4%, ×1.0 | S Inkomplett (4,1), NetOffNet (15,1) · I consumable (2,8), (17,8) | (0,5)→M1 |

`M1` Pinned: Dagens fynd · safe
```
####################
#K.#S#..#S#..#S#..A#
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

**Purpose** Cooling and volts. Överklockaren sells volt gear that backfires. **Chain** News comment (K1), help post (K2) past three baffles, boss link (K3), Stage 3. **Gating** Boss 2 cleared and Hedersmedlem (`GATE_RANK_KYLNING`). **Time** 3:51 on the P-02 route. **Teaching beat** Hazard tiles. Each K2 baffle has a one-tile vent `~`: the short way costs `OW_HAZARD_PCT` of max HP, the lanes cost encounters.

| Room | Page | Thread title (sv) | Zones | Placed | Exits |
|---|---|---|---|---|---|
| K1 | Pinned: Kylning och överklockning | Klistrad: Kylning och säkra volt | safe | K (2,1) · N Överklockaren (9,3) · A news board (17,1) · I collectible (1,9) | (0,5)→G3, (19,5)→K2, (10,10)→S2 |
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

Enemies are never drawn. Each zone tile rolls `ENC_CHANCE_STEP` (6%) times the zone scale; Entusiast takes ×0.8 (typically from K3 on) and a Repel ×0.3. The level is fixed per zone: page 1 uses the low end of the area range and page 2 the high end. Weights are relative. Zone ids are room ids; D2 and G2 split into west and east halves at x 12/13 and x 11/12.

| Zone | Z tiles | Chance per step | Level | Enemy (weight) |
|---|---|---|---|---|
| S2 | 35 | 6% | 1–2 | Betestrollet 6, Intal-fanboy 4 |
| M2 | 38 | 6% | 2–3 | Spambotten 4, Skalpbotten 3, AMDÖ-fanboy 3 |
| D2w | 18 | 9% | 3 | Intal-fanboy 5, Betestrollet 3, Pedanten 2 |
| D2e | 19 | 9% | 3 | AMDÖ-fanboy 5, Spambotten 3, Pedanten 2 |
| D3 | 39 | 9% | 4 | Intal-fanboy 3, AMDÖ-fanboy 3, Pedanten 2, Betestrollet 1, Spambotten 1 |
| G2w | 17 | 9% | 5 | Nvidja-fanboy 5, Skalpbotten 3, Gnällspiken 2 |
| G2e | 18 | 9% | 5 | AMDÖ-fanboy 5, Gnällspiken 3, Skalpbotten 2 |
| G3 | 39 | 9% | 6 | Nvidja-fanboy 3, AMDÖ-fanboy 3, Gnällspiken 2, Skalpbotten 2 |
| K2 | 33 | 3.6% | 7 | Pedanten 4, Skalpbotten 3, Intal-fanboy 3 |
| K3 | 39 | 9% | 8 | Nvidja-fanboy 4, Pedanten 3, Intal-fanboy 2, Skalpbotten 1 |
| O2 | 43 | 9% | 9 | Betestrollet 3, Pedanten 2, Gnällspiken 2, Spambotten 2, Intal-fanboy 1, AMDÖ-fanboy 1, Nvidja-fanboy 1 |
| O3 | 39 | 9% | 10 | Betestrollet 2, Pedanten 2, Gnällspiken 2, Spambotten 1, Intal-fanboy 2, AMDÖ-fanboy 2, Nvidja-fanboy 2 |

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
| M1 | safe | 147 | 0 | 0.0% | K |
| M2 | zone | 156 | 38 | 24.4% |  |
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

A route model walks the typical first run: grace of `ENC_ROOM_GRACE_STEPS`, cooldown, pity, shortest paths that avoid `~`, pickups within 13 steps. Per area, S/M/D/G/K/Ö: walking 19/27/33/30/48/32 s, fights 0.7/0.9/1.6/1.5/2.1/1.7. The run takes 751 steps, 166 of them on zones (22%), so 6% gives about 10 rolls, but `ENC_COOLDOWN_STEPS` (12) eats some of them and the model ends at 8.5 fights. The grace costs only 0.2 fights, and with no cooldown the model gives 11.8. A chance of 7.5% gives 9.6 and 8% gives 9.9. K walks longest because the route skips the vent shortcut.

## 7. Hand-offs

- **P-04:** five stalls (Unet, Webhallon, Eljätten in M1; Inkomplett, NetOffNet in M2); 22 pickups, 5 collectibles and 17 consumables; a legit Toppklass GPU and an Undvik decoy sold in Marknad after boss 1; Grindvakten checks the true grade.
- **P-05:** `Z` uses the floor tile and has no sprite. New tiles: wall, floor, door, stall, Kaffemaskin, news board, help post, boss link, hazard vent and pool for the overworld; steam jet, moving platform, heat shimmer, Undvik coin, floppy disk and spam wall for stages.
- **P-08:** the Swedish thread titles in section 2 are proposals to polish; board headlines, help-post questions and link labels still need writing.

ASSUMED:
- File `docs/GDD-levels.md`; one new constant, `OW_HAZARD_PCT` (10% of max HP per step onto a `~` tile, never below 1 HP).
- Zone scales (0.6 to 1.5), enemy weights and the level-per-page rule are mine; K2 is 0.6 because its lanes are the detour.
- Stammisen also stands in D1 and O1 as the hint NPC, since the Concept Pack has only eight NPCs. Stall order: Unet, Webhallon, Eljätten in M1; Inkomplett, NetOffNet in M2.
- Pickups give items, not free Likes: 5 collectibles and 17 consumables in total, for P-04 to spread over its ids.
- Boss fight lengths are design targets built from the pattern rows in `GDD-systems.md`; tune them in the build.
- Section links from the index lock until their gate is met, and the thread-end links in D3, G3 and K3 lock until the boss is cleared. A stage returns you to its boss link tile.
- Words are counted as in P-01: tokens with a letter or digit, whole file.
