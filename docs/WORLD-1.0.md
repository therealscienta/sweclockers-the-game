# World 1.0: the expanded map

Planned, nothing here is built. Draft of 21 Oct 2026 from Dennis's interview in the Art and world overhaul thread; the roadmap that schedules it is `docs/ROADMAP-1.0.md` and the engine contract is `docs/GDD-tech.md` sections 25 to 33. This chapter replaces the layout of `docs/GDD-levels.md` section 2 once the new world is merged (until then that chapter describes the game that runs). The picture is a schematic, not tile grids: the exact house tiles are drawn while building (V3 in the roadmap), inside the numbers below.

![The 1.0.0 world, schematic](world/world-sketch.png)

`docs/world/sketch.py` draws the picture from the same layout as the tables (`python3 -I docs/world/sketch.py`, needs Pillow, prints the route lengths quoted here). Change the script and this chapter together.

## 1. Rules

1. **One door per house.** A house has one front door on the map and no other way in. There are no back doors and no page turns.
2. **Every room is a house.** A thread that used to be two pages is one house with stairs inside (a second floor). Every other room is a house of its own, on its own plot.
3. **Houses differ in size, outside and inside.** Three sizes, in the same town style: small (3 tiles wide, 9×6 inside), medium (4 wide, 14×8) and large (6 wide, 20×11). A bigger front is a bigger room, and the roof, wall and door of the front repeat inside (`docs/ART-BIBLE.md` section 12).
4. **Not every house holds something.** Of the 28, 12 hold what the run needs and 4 a help post or a story NPC, 7 only a joke or a small pickup, and 5 are locked with a board that says Under uppbyggnad (section 3). Walking into a house to find little is part of the exploring.
5. **Every house is a forum thread and its title is its address.** Titles are unique across the whole world. The sign beside the door shows the title and its counts, the in-game map labels the house with it, and quest steps send the player to a boss house by naming it (section 9).
6. **Enemies are hidden, the places they live are not always.** Outdoors, the main routes cross visible fields of cable tangles. Yards inside some towns are hidden zones. Nothing spawns inside a house except the one dungeon-like house (K2) and Övriga ämnen, where enemies can spawn everywhere (section 7).
7. **Routes are journeys.** The four routes up the chain of forum sections are 24 to 29 tiles with a field to cross (Marknad and Fyndtrådar stay a short street from the hub), and each of the first three bosses opens a shortcut back (section 5). A shut barrier shows its gate, as now.
8. **Towns keep open plots.** Every town has fenced, empty plots (13 in all, about a third of all plots) so later versions add a house by filling a plot, not by moving walls. They are dressed with scenery, so they read as lots and not as holes (section 10).
9. **The hub stays the hub.** Startsidan is the forum index and the only town with the start square; Marknad is the separate marketplace; Fyndtrådar holds the Dagens fynd threads (`docs/CONCEPT.md`, unchanged).
10. **The budget holds.** The world must not feel empty or oversized: 28 houses, 12 of them with something the run needs (the A houses of section 3) and 5 locked, on 90×64 tiles.

## 2. The map

`MAP` grows from 60×44 to **90×64** tiles. Same chain of seven towns and the same compass as now (hub in the south, Marknad west of it, Fyndtrådar east, the chain going north), scaled up with routes between the towns. Rectangles are (column, row) of the top left, then width × height; every town has a solid edge, a gate where a route meets it, and two terraces of houses with a street under each.

| Town | Rectangle | Houses | Open plots | Spawning |
|---|---|---|---|---|
| Startsidan (hub) | (34,50) 22×12 | 5 | 1 | none; the square (start) is in the middle |
| Marknad | (3,50) 19×12 | 4 | 2 | a hidden yard behind the stalls |
| Fyndtrådar | (66,50) 20×12 | 4 | 2 | none |
| Stationära datorer | (22,26) 20×13 | 4 | 2 | a hidden yard |
| Grafikkort | (64,26) 22×13 | 4 | 2 | a hidden yard |
| Kylning och överklockning | (40,3) 20×12 | 4 | 2 | a hidden yard, and the K2 house |
| Övriga ämnen | (3,3) 17×12 | 3 | 2 | everywhere, houses included except O1 |

The two stubs are roads that end in a closed gate with a board, for the Could areas of the plan: **Processorer, moderkort och minnen** west of Stationära datorer (16 tiles) and **Modifikationer och egna konstruktioner** north-east of the road from Grafikkort to Kylning (18 tiles). Both are "Under uppbyggnad" in 1.0.0 and open in a later version.

The towns stay named by `data/map_regions.csv` (`room,col,row,w,h,area`), which gets the rectangles above.

## 3. The houses

28 houses in four classes. **A (anchor)** holds a rest stop, a shop or a boss entrance: 12 houses. **B (content)** holds a help post, a store rep or a story NPC: 4. **C (flavour)** holds a joke NPC and maybe a pickup: 7. **L (locked)** is a front with a boarded door and a board that says Under uppbyggnad, no interior: 5. A locked house is still a thread, so it has a unique title like every other house (rule 5); the hooks below are suggestions. The carried-over rooms already fill 15 of the 28 houses (the 12 A houses and F2, F3 and O2), which is why the joke and locked houses are the new ones. Sizes: 9 large, 5 medium, 14 small. Interior rooms: 26 (23 houses with an interior, and 3 second floors), plus `MAP`.

Addresses: a carried-over house keeps the Swedish title it has today (`thread_<id>_title`, `locale/sections/thread_titles.csv`). A new house gets a working English name here and its Swedish title from the text thread, unique across the world (rule 5). A title that two rooms share today (the two pages of one thread) becomes one title, one house. Hooks for new houses are suggestions for P-03 and P-08, not text.

### Startsidan (hub)

| House | Title (address) | Size | Class | Holds |
|---|---|---|---|---|
| S1 | Klistrad: Välkommen till Sajten | L 20×11 | A | Kaffemaskin, Stammisen, the news board, the first-Gilla pickup (p01). Safe. |
| S2 | new: the rules and guidelines | S 9×6 | C | A joke NPC who recites the forum rules; a foreshadow of the Moderator. |
| S3 | new: new members introduce themselves | M 14×8 | B | A story NPC with the first errand beyond S1. The first of the "more NPCs" that carry story. |
| S4 | new: suggestions and bug reports | S 9×6 | C | A joke NPC who files bugs about the game itself, and a consumable pickup. |
| S5 | new, locked: coming forum features | S | L | Locked. |

Outdoors, on the square: the player's start, the help post (`help_s2`) and the Kopp kaffe pickup (p02), moved over from today's map. One open plot.

### Marknad

| House | Title | Size | Class | Holds |
|---|---|---|---|---|
| M1 | Klistrad: Handla säkert på Marknad | L | A | Kaffemaskin, two annonstavlor, the sell spot. |
| M2 | Säljes: diverse prylar | M 14×8 | A | Two annonstavlor, the pickups p03 and p04. |
| M3 | new: wanted ads (Köpes) | S | C | A joke NPC who wants junk, one consumable. |
| M4 | new, locked: an auction that has not opened | S | L | Locked. |

Two open plots. Marknad is a house street plus a hidden yard where the bots and scammers of the old M2 table roam.

### Fyndtrådar

| House | Title | Size | Class | Holds |
|---|---|---|---|---|
| F1 | Klistrad: Dagens fynd | L | A | Kaffemaskin, the Dagens fynd board, the five deal posts and their clerks. |
| F2 | Webhallon: frågor till butiken | S | B | The Webhallon rep, hints. |
| F3 | Unet: frågor till butiken | S | B | The Unet rep, hints. |
| F4 | new: the receipt archive | S | C | A joke NPC and a pickup. |

Two open plots. Safe: nothing spawns here.

### Stationära datorer

| House | Title | Size | Class | Holds |
|---|---|---|---|---|
| D1 | Klistrad: Läs innan du bygger | L | A | Kaffemaskin, Stammisen, the news board, the diskett (p05). |
| D2 | Intal eller AMDÖ? | L, two floors | A | **Beigetornet's house, the prominent one:** the biggest front in town with a landmark sign. Ground floor (old D2): the help post, p06. Upstairs (old D3): p07, p08 and the boss link to B1 (since Dennis's decision of 21 Oct the bosses are fought as turn-based battles, `docs/GDD-tech.md` section 33; the links and houses are the same). The tutorial boss house teaches the shape. |
| D4 | new: which case should I buy? | S | C | A joke NPC and a pickup. |
| D5 | new, locked: a build log not started yet | S | L | Locked. |

Two open plots and the west stub gate (Processorer, moderkort och minnen).

### Grafikkort

| House | Title | Size | Class | Holds |
|---|---|---|---|---|
| G1 | Klistrad: Grafikkort, läs först | L | A | Kaffemaskin, the news board, the flakt (p09). |
| G2 | Nvidja eller AMDÖ? | M, two floors | A | **GrillForce's boss door is inside this ordinary house.** Ground floor (old G2): the help post, p10, p11, and Grindvakten at the foot of the stairs. The stairs are gated by `flag:crysis_open` (a Toppklass card shown to him), so he cannot be walked round. Upstairs (old G3): p12, p13 and the boss link to B2. A quest step names the house. |
| G4 | new: my card runs hot | S | C | A joke NPC and a pickup. |
| G5 | new, locked: a review under embargo | S | L | Locked. |

Two open plots.

### Kylning och överklockning

| House | Title | Size | Class | Holds |
|---|---|---|---|---|
| K1 | Klistrad: Kylning och säkra volt | L | A | Kaffemaskin, Överklockaren, the news board, the kylpasta (p14). |
| K2 | Mer volt? | M, two floors | A | **Glödvolt's boss door is inside this house, and it is the one dungeon-like house:** ground floor (old K2) with vents, the help post, p15, p16; upstairs (old K3) with the pool, p17 and the boss link to B3. Both floors keep their hidden zones. A quest step names the house. |
| K4 | new: the thermal paste thread | S | C | A joke NPC and a pickup. |
| K5 | new, locked: a cooling test, results soon | S | L | Locked. |

Two open plots.

### Övriga ämnen

| House | Title | Size | Class | Holds |
|---|---|---|---|---|
| O1 | Klistrad: Vi håller oss till ämnet | L | A | Kaffemaskin, Stammisen, the news board, the bannhammare (p18). The one safe house here. A derail door (section 8). |
| O2 | Helt random | M | B | The help post, p19, p20. A derail door (section 8). |
| O3 | new title for Stortrollet's hall | L, landmark | A | **The prominent house at the end:** the far west of the town, a large front of its own. p21, p22 and the boss link to B4. |

Two open plots.

## 4. Where the old rooms go

Nothing is deleted: every room, object, pickup and quest step of today's 19 rooms has a place. The old ids stay as room ids where they can, so the data and the Swedish keys keep their names.

| Old room | New | Note |
|---|---|---|
| S1 | S1 (L) | |
| MAP | MAP 90×64 | The square keeps the start, the help post and p02. Grindvakten moves into G2. The eleven door signs become one sign per house (28). |
| M1, M2 | M1 (L), M2 (M) | The pager between them goes: two houses. |
| F1, F2, F3 | F1 (L), F2 (S), F3 (S) | The south doors of F1 go: three houses. |
| D1 | D1 (L) | |
| D2, D3 | D2, ground and upstairs (L) | One house, stairs. |
| G1 | G1 (L) | |
| G2, G3 | G2, ground and upstairs (M) | One house, stairs. |
| K1 | K1 (L) | |
| K2, K3 | K2, ground and upstairs (M) | One house, stairs. |
| O1 | O1 (L) | |
| O2 | O2 (M) | The derail doors move to the front doors of O1 and O2. |
| O3 | O3, the hall (L) | A house of its own, with its own title. |

Rooms 20×11 stay 20×11 only where the house is large; the medium and small ones are re-laid at 14×8 and 9×6. `data/room_moves.csv` is not extended: old saves are not kept (`docs/GDD-tech.md` section 30).

## 5. Routes, shortcuts and stubs

Lengths are path tiles from gate to gate as drawn in the sketch script. At 0.25 s a tile, 24 tiles take 6 s: the "minute or two" of a route is the walk plus the fight or two in its field.

| Route | From to | Tiles | Field | Gate | Notes |
|---|---|---|---|---|---|
| R1 | Marknad to Startsidan | 13 | none | none | A street. |
| R2 | Startsidan to Fyndtrådar | 11 | none | none | A street. |
| R3 | Startsidan to Stationära datorer | 24 | A, 40 tiles | `rank:GATE_RANK_STATIONARA` (Medlem), at the Stationära end | The old S2 field moved here; rank can be ground here on purpose, as now. |
| R4 | Stationära datorer to Grafikkort | 29 | B, 32 tiles | `boss:1`, at the Stationära end | Crosses SC3 at a junction west of field B; SC3's two gates keep the junction from being a way round. |
| R5 | Grafikkort to Kylning | 24 | C, 40 tiles | `boss:2` and `rank:GATE_RANK_KYLNING` (Hedersmedlem) | A side road branches east to the Modifikationer stub. |
| R6 | Kylning to Övriga ämnen | 27 | D, 30 tiles | `boss:3` | |
| SC1 | Stationära datorer to Marknad | 22 | none | `boss:1` | Marknad is where the Toppklass card is bought, so this saves the trip through field A for the Crysis gate. |
| SC2 | Grafikkort to Fyndtrådar | 18 | none | `boss:2` | |
| SC3 | Kylning to Startsidan | 38 | none | `boss:3`, two gates | The long straight road down the middle, back to the hub and its Kaffemaskin. It crosses R4, so it has a gate on each side of the junction: with only the north one, the hub could walk up SC3 and along R4 to Grafikkort before rank Medlem and boss 1. |
| Stub W | Stationära datorer, west | 16 | none | closed | "Under uppbyggnad: Processorer, moderkort och minnen". |
| Stub NE | R5, north-east | 18 | none | closed | "Under uppbyggnad: Modifikationer och egna konstruktioner". |

A shortcut gate is a barrier that opens when the boss flag is set and stays open, and the player sees the road open: the barrier tile turns to road (the existing `barrier` behaviour). Shortcuts are open roads without fields, so a return trip is quick and safe, which is the point of them.

**Item-gated shortcuts** are reserved: up to two barriers with an item gate for the vehicle if it lands (the roadmap's V8). The design (`docs/GDD-tech.md` section 31; Dennis chose go on 22 Oct) is two cuts, gaps of 1 to 3 wall tiles beside the roads to Marknad (SC1) and Fyndtrådar (SC2) that each save 8 to 10 path tiles, skip no field and change no step of the unlock graph. Without the vehicle they are simply not on the map. Shortcuts that depend on a key item the game already has are not planned.

## 6. The unlock graph

```
start: Startsidan square
  Startsidan, Marknad, Fyndtrådar: open from the start (R1, R2)
  R3 ........ rank Medlem ....................... opens Stationära datorer
  D2 upstairs: boss 1 Beigetornet (prominent house)
       sets boss_1 -> opens R4 (to Grafikkort) and shortcut SC1 (D to Marknad)
  Marknad: the Toppklass card (fact:card_toppklass)
  G2 stairs: Grindvakten, flag crysis_open (needs the card)
       G2 upstairs: boss 2 GrillForce Ugn 9000
       sets boss_2 -> opens R5 (with rank Hedersmedlem) and SC2 (G to Fyndtrådar)
  K2 upstairs: boss 3 Glödvolt 850
       sets boss_3 -> opens R6 (to Övriga ämnen) and SC3 (K to Startsidan)
  O3 hall: boss 4 Stortrollet -> the ending
  reserved: item gates for the vehicle (Should)
```

Every gate on a route and a shortcut is checked against this graph on the real data: with only the gates open that a step has opened, the player reaches exactly that step's towns and houses, so no gate can be walked round (GDD-tech section 25, rule 7; the SC3 and R4 junction of section 5 is the case it catches).

Quest steps keep the facts they have (`boss:N`, `rank:...`, `fact:region:X`, `fact:stage:BN`, `fact:card_toppklass`, `flag:crysis_open`); the one fact that names a room (`fact:room:O3`, the Övriga step "Ignorera sidospåren, bläddra vidare.") becomes `fact:house:O3`, and its text, which tells the player to page on, is rewritten for a house. The boss-link steps of Grafikkort and Kylning (`quest_step_link_boss`, which today name only the boss) get a text that names the boss house by its address, as Dennis asked (a quest line points to the house); their conditions stay.

## 7. Spawning and fights

The zone modes: **visible** (a field drawn as cable tangles), **hidden** (a zone that is not drawn) and **all** (every walkable tile of the region). Interiors have none, except where listed. The scales are starting values; the balance simulator sets the final ones (V10).

| Zone | Where | Mode | Tiles | Scale | Enemy table (levels as today) |
|---|---|---|---|---|---|
| FIELD_A | R3 | visible | 40 | ×1.0 | the old `MAP` rows, level 2 |
| YARD_M | Marknad, behind the stalls | hidden | about 20 | ×0.8 | the old `M2` rows, level 2 (bots and scammers) |
| YARD_D | Stationära datorer | hidden | about 25 | ×0.8 | the old `D2w` and `D2e` rows, level 3 (the Intal and AMDÖ camps, split in the middle) |
| FIELD_B | R4 | visible | 32 | ×1.0 | the old `D3` rows, level 4 |
| YARD_G | Grafikkort | hidden | about 25 | ×0.8 | the old `G2w` and `G2e` rows, level 5 |
| FIELD_C | R5 | visible | 40 | ×1.2 | the old `G3` rows, level 6 |
| YARD_K and K2 (ground) | Kylning, and the house | hidden | about 25 | ×0.8 and ×0.6 | the old `K2` rows, level 7 |
| FIELD_D and K2 (upstairs) | R6, and the house's second floor | visible, hidden | 30 | ×1.2 and ×1.5 | the old `K3` rows, level 8 |
| OVR | Övriga ämnen, outdoors and inside O2 and O3 | all | all walkable | ×0.4 | the old `O2` rows, level 9; the hall (O3) uses the old `O3` rows, level 10 |

Notes. Övriga ämnen rolls on every walkable tile outdoors and in O2 and O3, but not in the pinned thread O1, which stays the safe rest stop (an assumption, flagged in section 11). At the old rate the town would hold six or seven fights; the starting scale of ×0.4 targets three or four on the typical run. The fanboy camps that lived in D2/D3 and G2/G3 now live in the yards and fields, and the camps never appear in a boss battle's minion waves (the trolls and bots only, as in the stages).

**Run length.** Today's typical run is 1,021 steps (4.3 min of walking), 8.7 wild fights and about 20 min in all (`docs/GDD-levels.md` section 6). The target for the new world, to be measured by `tools/route_model.py` on the real data and then by playtests, is about 1,500 steps, 12 to 15 wild fights and **24 to 27 min for the typical run**, which is **30 to 40 min for a first playthrough**; the factor of about 1.4 between the two is an assumption to calibrate with the first external playtests (approximate, marked ≈ until then). The four boss stages are part of today's 20 minutes (60 to 90 s each when clean, more with retries); the four boss battles that replace them are planned to take about as long (≈), and V10 measures them.

## 8. The Moderator and the derail doors

Today four crossed doors inside O1 and O2 are the `derail` doors. In the new world the **front doors of O1 and O2 are derail doors**: the first time, the door works and the Moderator warns inside; afterwards the player is not let in but thrown out at a **landing tile** elsewhere in town, the house they tried is locked, and the Moderator spawns 8 path tiles from the landing and gives chase. Escape is walking into any unlocked Övriga front door (during a chase that ends it before the derail rule applies) or leaving the town by the road; a catch is a ban, as now (`docs/GDD-tech.md` section 23).

The fairness rule is a layout constraint, kept by `check_s16`'s `fair` part on the real data: from every landing tile, the shortest straight run to an escape beats the Moderator by `MOD_ESCAPE_MARGIN` (2 tiles), and standing still is caught in about 3 s. The landings are chosen far enough from an escape that the chase means something and near enough that it is fair; they are data (`data/derail_landings.csv`, one row per derail house, GDD-tech section 28). The vehicle, if it lands, must not break this (GDD-tech section 31).

## 9. Addresses, signs and the map screen

Each house has one sign beside its door (an `A` tile, the existing `sign` object) that shows the title and its counts, forum style, as the eleven signs do today. The title is the **address**:

- Titles are unique, compared case-insensitively over the 28 houses' `thread_<id>_title` values, locked houses included (a second floor shows its house's title); a new check holds it (GDD-tech section 25).
- The status bar and the sign read the same text key as now.
- The map screen (a Should, V7) marks the player and each house with its address and nothing about what is inside; no icons for shops, Kaffemaskin or bosses.
- A quest step that has to point at a boss house (G2, K2) names it by address, which the map shows, so reading the addresses on the map finds the house. How the current step is marked on the map is an open detail for when V7 is built.
- Titles are at most 36 characters (`_max_chars`), so a label can use the whole title.

## 10. Growing the world later

- **Open plots** (13): a fenced plot with a sign and a bit of scenery, on a footprint that is already `#` in `MAP.txt`. A later version adds a house by adding one row in `data/houses.csv`, one interior grid, one address text and its door pair, turning one footprint tile into the door `D` and swapping the plot's props for the front; no wall or route moves. That is the scalability requirement.
- **Stubs** (2): a later version replaces a closed gate with a gate that opens, and builds the Could area behind it on the empty space of the map (west of Stationära datorer, north-east of Grafikkort).
- **Beyond 1.0.0** (not scheduled): minigames, a bigger story with recurring characters, side quests, fog on the map, fast travel from the map.

## 11. Assumptions to confirm

- Övriga ämnen's "everywhere" includes the inside of O2 and O3 but not O1 (the rest stop).
- Marknad gets a hidden yard so its bots and scammers still exist now that no house spawns; Fyndtrådar and Startsidan stay fully safe.
- Grindvakten moves indoors, to the foot of G2's stairs, and the stairs take the `crysis_open` gate that G2's back door takes today.
- The six pinned threads keep their breadcrumb sign (a jump to the square); nothing in the interview changed it.
- The shortcuts open on boss flags and are not item-gated; item gates exist only if the vehicle lands.
- The 5 locked houses have no interior in 1.0.0, only a front, a sign with their own title and a line when the door is pushed.
- The zone scales and the 12 to 15 fights are starting values for V10, not decisions.
