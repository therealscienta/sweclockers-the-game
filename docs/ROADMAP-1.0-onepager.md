# 1.0.0 on one page

Draft of 21 Oct 2026. The full roadmap is `docs/ROADMAP-1.0.md`; this page is the short read. Nothing here is built yet.

**Update 25 Oct:** releases are rolling. `1.0.0` goes out as soon as it is ready, and what is not ready follows as `1.1.0`; the dates below only order the work (`docs/GIT-STRATEGY.md`, "Versions").

**What 1.0.0 is:** the first public release, and the build we submit on **Fri 27 Nov** unless a newer one is out, with a new Swec-gubben, the four bosses fought as turn-based battles (the side-scroll stages leave, so it is one game), bosses that teach new moves, and a bigger, less cramped world, that plays in 30 to 40 minutes on web and Windows.

## What is in

| Must | Should | Later (not in 1.0.0) |
|---|---|---|
| The 16×24 Swec-gubben | The boss battles' extras (gauges, page phases, minion waves) | Minigames, the old boss stages among them |
| The four bosses as turn-based battles, with 64×64 sprites | Rank perks felt in battle | The signature slot |
| A new Special for each boss cleared | The vehicle (instead of a run button) | Story expansion |
| The new world: every room a house, routes, shortcuts, Övriga ämnen spawning everywhere | More NPCs | The Could areas (two road stubs wait for them) |
| | Shadows, town ground and signage | Fog on the map |
| | Interiors that match their houses | Fast travel |
| | The map screen (player and house addresses) | |

## The new world in numbers

90×64 tiles, seven towns, **28 houses** (12 hold a rest stop, a shop or a boss, 4 a help post or a story NPC, 7 a joke or a pickup, 5 are locked "Under uppbyggnad"), 13 open plots for later versions, four routes of 24 to 29 tiles with a field to cross, three shortcuts that the first three bosses open, and two closed road stubs. One door per house, houses in three sizes, stairs for two-page threads. The picture is `docs/world/world-sketch.png`.

## Dates

| When | What |
|---|---|
| Fri 23 Oct | Roadmap approved. `v0.4.0` tagged (the fallback; done 21 Oct). First Leonardo batch with you. |
| Sun 1 Nov | The 16×24 Swec is in the game, and Beigetornet is a boss battle. The house engine is on a side branch. |
| **Sun 8 Nov** | **The new world is playable end to end.** All four boss battles and the new Specials are in. Vehicle go or no-go (Dennis chose go on 22 Oct; it holds if the world is end to end here). |
| Wed 11 Nov | You have walked it. Carry on or fall back. (Done early, 22 Oct: you walked it and the world merged, #190.) |
| Sun 15 Nov | Boss sprites, the boss extras that made it, rank perks, world polish and the map screen are in. |
| **Wed 18 Nov** | **Feature freeze.** Everything is merged or cut. |
| Wed 25 Nov | Release candidate. Three external playtests done. |
| **Fri 27 Nov** | **Submission.** (Sat 28 to Mon 30 Nov: buffer.) |

## What I need from you (about 31 hours in all, ≈)

1. Approve the roadmap (this PR).
2. **By Mon 26 Oct:** Leonardo batch 1, the Swec key poses (about 1.5 hours). I write the prompts.
3. By Fri 30 Oct: batches 2 and 3, the eight NPCs and the four bosses as battle sprites (about 4.5 hours).
4. By Sun 8 Nov: play the four boss battles (about 1.5 hours), and a first walk of the new world.
5. By Wed 11 Nov: batch 5, the new NPCs, and a look at the vehicle (the Turbostolen is built, 22 Oct, in a PR: about 30 minutes to look at its frames, ride a route and play one chase), and your walk of the world that decides carry on or fall back (the walk is done: 22 Oct, #190).
6. Proofread the new Swedish text on Wed 18 Nov and again on Tue 24 Nov; line up three external playtesters for the freeze.

## If time slips

The Must tier is the fallback: if the new world is not playable by the freeze, we ship today's map with the new Swec and the boss battles. The Should tier is cut in this order: animations and signage, town ground, the vehicle, the boss extras, the redraw of existing NPCs, the rank perks, the new NPCs (their houses become locked, up to a quarter of all houses), the map screen's extras, then interiors for the small houses.
