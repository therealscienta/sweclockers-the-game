# 1.0.0 on one page

Draft of 21 Oct 2026. The full roadmap is `docs/ROADMAP-1.0.md`; this page is the short read. Nothing here is built yet.

**What 1.0.0 is:** the build we submit on **Fri 27 Nov**, with a new Swec-gubben, four redone boss stages and a bigger, less cramped world, that plays in 30 to 40 minutes on web and Windows.

## What is in

| Must | Should | Later (not in 1.0.0) |
|---|---|---|
| The 16×24 Swec-gubben | The vehicle (instead of a run button) | Minigames |
| The boss stage art | More NPCs | Story expansion |
| The new world: every room a house, routes, shortcuts, Övriga ämnen spawning everywhere | Shadows, town ground and signage | The Could areas (two road stubs wait for them) |
| | Interiors that match their houses | Fog on the map |
| | The map screen (player and house addresses) | Fast travel |

## The new world in numbers

90×64 tiles, seven towns, **28 houses** (12 hold a rest stop, a shop or a boss, 4 a help post or a story NPC, 7 a joke or a pickup, 5 are locked "Under uppbyggnad"), 13 open plots for later versions, four routes of 24 to 29 tiles with a field to cross, three shortcuts that the first three bosses open, and two closed road stubs. One door per house, houses in three sizes, stairs for two-page threads. The picture is `docs/world/world-sketch.png`.

## Dates

| When | What |
|---|---|
| Fri 23 Oct | Roadmap approved. `v0.4.0` tagged (the fallback). First Leonardo batch with you. |
| Sun 1 Nov | The 16×24 Swec is in the game. The house engine is on a side branch. |
| **Sun 8 Nov** | **The new world is playable end to end.** Vehicle go or no-go. |
| Wed 11 Nov | You have walked it. Carry on or fall back. |
| Sun 15 Nov | Boss art, world polish and the map screen are in. |
| **Wed 18 Nov** | **Feature freeze.** Everything is merged or cut. |
| Wed 25 Nov | Release candidate. Three external playtests done. |
| **Fri 27 Nov** | **Submission.** (Sat 28 to Mon 30 Nov: buffer.) |

## What I need from you (about 33 hours in all, ≈)

1. Approve the roadmap (this PR).
2. **By Mon 26 Oct:** Leonardo batch 1, the Swec key poses (about 1.5 hours). I write the prompts.
3. By Fri 30 Oct: batches 2 and 3, the NPCs and the stage enemies (about 4 hours).
4. By Sun 8 Nov: the boss art batch (about 4 hours), and a first walk of the new world.
5. By Wed 11 Nov: batch 5, the new NPCs and the vehicle if it is go (about 1.5 hours), and your walk of the world that decides carry on or fall back.
6. Proofread the new Swedish text on Wed 18 Nov and again on Tue 24 Nov; line up three external playtesters for the freeze.

## If time slips

The Must tier is the fallback: if the new world is not playable by the freeze, we ship today's map with the new Swec and boss art. The Should tier is cut in this order: animations and signage, town ground, the vehicle, the redraw of existing NPCs, the new NPCs (their houses become locked, up to a quarter of all houses), the map screen's extras, then interiors for the small houses.
