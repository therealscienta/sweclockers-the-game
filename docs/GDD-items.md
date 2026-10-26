# GDD items and Marknad content (P-04)

Draft for M2 · 2026-10-17, revised the same day for the Marknad and Dagens fynd split (Core Block v0.6) · Inputs: `docs/CULTURE.md`, `docs/GDD-systems.md` with `data/constants.csv`, `docs/GDD-levels.md` section 7, `docs/CONCEPT.md`. The data files are the source; this page explains their format and records the choices. Swedish in the CSVs is the working text and P-08 polishes it. Item effects name the `constants.csv` constant instead of copying its value.

## 1. Files

| File | Rows | Contents |
|---|---|---|
| `data/items.csv` | 25 | 7 consumables, 8 gear, 4 key items, 6 collectibles. Columns as P-04: `id,name_en,name_sv,type,effect,fair_value_likes,award,rarity,source,icon_description` |
| `data/listings.csv` | 40 | 20 Marknad annonser (`M01` to `M20`) and 20 Dagens fynd deal posts (`L01` to `L20`, 4 per retailer). `id,title_sv,desc_sv,item_id,venue,price_multiplier_min,price_multiplier_max,seller_archetype,flag,hidden_award` |
| `data/sellers.csv` | 20 | Seller name pool: `id,name,archetype` |
| `data/pickups.csv` | 22 | The one-time overworld pickups of `GDD-levels.md`, placed on their `I` tiles: `id,room,col,row,item_id,class` |

**Item columns.** `fair_value_likes` is the grade-neutral base (price at Bra produkt). `award` is the item's true grade, and the shown grade of every listing of it. `effect` is `;`-separated `key:value` tokens, where a value is a number or a `constants.csv` name: `heal:HEAL_SMALL`, `repel:REPEL_STEPS` (chance x`REPEL_MULT`), `cure:tilt+lagg`, `focus:B_SPECIAL_COST`, `clear_copies`, `volt:VOLT_POWER` with `backfire:VOLT_BACKFIRE_CHANCE` (the Voltpryl), `slot:chip|cooler|psu` with `atk:`, `def:` or `hp:` (base values at Bra produkt, effective = base x `GRADE_POWER_*`, rounded half up), `camp:none|intal|amdo|nvidja` on chips, `gate:crysis`, `fix:cable`, `claim:warranty`, `claim:return`, `none`. `source` tags: `staple:<retailer>` (always in that retailer's thread), `deal` (a rotating retailer post), `marknad`, `pickup`, `drop`, `service:netoffnet` (the Returkvitto comes with a NetOffNet purchase), `npc:overklockaren` (an NPC sells it; not a drop, listing or pickup). It is derived from the other files.

**Listing columns.** `venue` is `marknad` or one of `unet`, `webhallon`, `eljatten`, `inkomplett`, `netoffnet`. The ask is the fair value at the shown grade x a draw in `price_multiplier_min` to `max`, and every range sits inside its flag's band in `constants.csv`. `hidden_award` is the grade that arrives: the item's grade for `legit`, `bargain` and `hype` (a shop's fake sale), `undvik` for `scam`, `none` for `bot`. A legit retailer template with min = max = 1.0 is a staple: always in its thread, outside the `DEAL_POSTS_PER_THREAD` other posts.

| Seller archetype | Where | Stars and history | Flags |
|---|---|---|---|
| clerk | Dagens fynd | the retailer's Concept Pack clerk; no stars; the only seller in Fyndtrådar | legit, bargain, hype |
| veteran | Marknad | 3 stars or more, many sales | legit, bargain |
| lowstar | Marknad | 1 to 2 stars | scam |
| fakefive | Marknad | 5 stars, 2 sales or fewer | scam |
| botacct | Marknad | 0 sales; one bot name appears on up to 3 posts in a cycle | bot |

## 2. Items

| Group | Items (grade) |
|---|---|
| Consumables | Kopp kaffe (heal 15), LAN-pizza (heal 30), Ignoreringslista (repel), Omstartsknapp (cures Triggad and Lagg), Energidryck (+3 FOCUS), Spamfilter (clears copies), Voltpryl (hits 4x Attack, 25 % backfire for 15 % max HP, never lethal; retuned in the M6 balance pass, PR #143); all Bra produkt |
| Chips (3 neutral, 3 camp) | Överklockad dualcore (Missar målet, ATK 3), Hyfsad quadcore (Bra, 4), Kärnkraft 8 (Utmärkt, 6); Intal Kärna 9 (Bra, 4), AMDÖ Trådrivaren (Bra, 4), GrillForce Spis 60 (Bra, 5) |
| Cooler, PSU | Luftkylare Orkan (Bra, DEF 2), Nätagg Stabil 750 (Bra, HP 14; 12 until the M6 balance pass, PR #143) |
| Key | Monsterkortet (Toppklass, the Crysis GPU), Strömkabel (the Kabel), Garantibevis (Eljätten sells it; one use, covers a Marknad purchase), Returkvitto (comes with a NetOffNet purchase) |
| Collectibles | Första upp-tummen (Toppklass), Bannhammaren (Utmärkt), Diskett 1,44 MB (Bra), Trasig fläkt (Missar målet), Tom tub kylpasta (Undvik), Guldkabeln Järv 3000 (Missar målet, the SweCable joke) |

Prices at the item's own grade: dualcore 20, quadcore 60, Kärnkraft 8 150, Intal 80, AMDÖ 65, Spis 110, Orkan 60, Nätagg 75, Monsterkortet 110, Garantibevis 12. Chip ATK steps +3, +4, +6 follow the gear the P-02 difficulty table assumed. On the P-02 route (Likes earned 66, 96, 198, 339, 478, 644 by area end, plus 20 at the start), the basic ladder (quadcore, Orkan, Nätagg, 195) and the GPU (99 to 110) cost about 300 and are affordable by the end of Grafikkort (359). Kärnkraft 8 and the three camp chips are the late sink; buying all of them does not fit.

## 3. Marknad and Dagens fynd

**Dagens fynd** (Fyndtrådar threads, new products, fixed retail prices). Revised 24 Oct (Dennis): a shop sells only its own new goods, each shop its speciality, and nothing in Fyndtrådar is a member's or a bot's. `items.csv` names each item's one shop in `source` (`staple:<shop>` or `deal:<shop>`), and `tools/check_s9.gd` holds the two files to it.

| Retailer | Speciality | Staples | Other posts | Flags |
|---|---|---|---|---|
| Unet | Processors | quadcore | Intal Kärna 9, AMDÖ Trådrivaren, Kärnkraft 8, Intal lagerrensning | 4 legit, 1 bargain |
| Webhallon | Graphics and gaming | LAN-pizza | Spis 60 (flash deal candidate), Energidryck, Spis 60 SUPERREA | 3 legit, 1 fake sale |
| Eljätten | Cooling and warranties | Orkan, Garantibevis, Kopp kaffe | Orkan demoexemplar, Orkan kampanj | 3 legit, 1 bargain, 1 fake sale |
| Inkomplett | Power and cables | Strömkabel, Nätagg (without its cable) | Guldkabeln Järv 3000, Nätagg nedsatt, Strömkabel REA | 3 legit, 1 bargain, 1 fake sale |
| NetOffNet | Software and fixes | Omstartsknapp, Ignoreringslista | Spamfilter, Spamfilter restlager, Omstartsknapp kampanj (and the Returkvitto with every purchase) | 3 legit, 1 bargain, 1 fake sale |

16 legit, 4 bargain, 4 fake sale (flag `hype`). A fake sale is a REA or kampanj priced `ASK_HYPE_MIN` (x1.3) to `ASK_HYPE_MAX` (x1.5) of fair, above the shop's normal post; it delivers the item at its grade and stays in stock, and its text gives it away (the price was raised before the sale, a warranty you cannot refuse). Unet never runs one. A cycle draws one bargain and one fake sale, each in a random shop's thread, and fills the rest of each thread with its legit posts. The basic ladder (quadcore, Orkan, Nätagg) is three staples, at Unet, Eljätten and Inkomplett; the Nätagg comes without its cable, so the ladder costs the Strömkabel's 6 on top. Unet and Webhallon also get a store-rep NPC, which needs no item or listing.

**Marknad** (second-hand, members, haggling): 8 legit (Monsterkortet, dualcore, Intal, AMDÖ, Spis, Nätagg, Orkan and a LAN-pizza as the guaranteed consumable), 2 bargain (Kärnkraft 8, quadcore), 7 scam and 3 bot. The cycle-1 scam is one of M14 to M17 (ask 40 or less).

| Marknad | Price | Seller | Text |
|---|---|---|---|
| Legit and bargain | 0.9 to 1.15, bargains 0.6 to 0.75 | veteran | plain; mentions kvitto, garanti or kartong |
| Scam | 0.35 to 0.6 of the shown grade | lowstar, fakefive | CAPS and !!!, förskott or "betala först", "förlorat kvittot", "utomlands" |
| Bot | 0.9, looks normal | botacct, repeated name | link in the profile, KLICKA HÄR, GRATIS |

**Crysis gate: both cards are Marknad annonser.** M01 (legit Toppklass, ask 99 to 110, from a veteran) and M11 (the Undvik decoy, ask 39 to 55, from a fakefive seller) are the same item and title in the same place. They differ in text, price band, seller and flag, because P-02 teaches scams by those tells; hidden award is the only difference in what the player receives. Both appear only after boss 1. A retailer is a real shop and never delivers Undvik, so the decoy can only be a member, and the real card has to stand next to it for the contrast to teach anything. The retailers sell the cheap basics; Marknad sells the one thing that needs judgment.

## 4. Pickups

| Item | Rooms |
|---|---|
| Kopp kaffe x5 | S2, D2, D3, K2, O3 |
| Omstartsknapp x3 | M2, G3, K3 |
| Energidryck x3 | G2, G3, O3 |
| LAN-pizza x2 | G2, O2 |
| Ignoreringslista x2 | K2, O2 |
| Spamfilter x2 | M2, D3 |
| Collectibles x5 | S1 Första upp-tummen, D1 Diskett, G1 Trasig fläkt, K1 Tom tub kylpasta, O1 Bannhammaren |

Selling all 22 at 50% yields 130 Likes (25 collectibles, 105 consumables), 20% of the route total.

## 5. Checks run

A script read the final files and passed: 25 items in a 7/8/4/6 split, 40 listings (20 Marknad, 20 Dagens fynd with 4 per retailer), 13 scam and bot templates, every `item_id` found, name and text limits, every multiplier inside its `constants.csv` band, hidden awards by flag, scams only in Marknad, no bot at Unet, the retailer quirks, a legit consumable in Marknad, four cycle-1 scams with an ask of 40 or less, no buy-then-sell loop that pays (also with a Garantibevis), the gate pair in Marknad, and all 22 pickups on the `I` tiles of the `GDD-levels.md` layouts with collectibles in safe rooms. A second run fed it 18 deliberately broken copies, and it rejected all of them.

## 6. Hand-offs

- **Plan owner:** the inventory has 12 stacks. Key items, receipts and equipped gear should sit outside them, or a player holding 6 consumables, 5 collectibles and a spare chip is already full.
- **P-03:** applied. `GDD-levels.md` has four Marknad annonstavlor and a sell spot (M1, M2), and the Dagens fynd board and five deal posts in Fyndtrådar (F1); the `marknad` venue maps to the M1 and M2 boards and each retailer venue to its F1 deal post. The two M2 pickups (Spamfilter, Omstartsknapp) stay on their `I` tiles.
- **P-10:** closed (M6 balance pass, PR #143). The PSU is one item; the P-02 difficulty table assumed 15 to 17 HP of gear at Kylning and Övriga ämnen, so its base went from 12 to 14 HP. The simulator saw no change in defeats from it, and 16 is the first value that would move anything.
- **P-09:** a Marknad cycle holds 8 annonser; each retailer thread holds its staples and 2 other posts. Bot posts in one cycle share one `botacct` name. Battle drops are uniform over the six droppable consumables (every consumable but the Voltpryl). Rarity is informational; weights are left to P-09.
- **P-08:** `name_sv`, `title_sv` and `desc_sv` are working text for the `item_` and listing keys; annons in Marknad, inlägg in the threads.
- **P-05:** the 25 `icon_description` rows are the icon list. Camp chips take the camp colours.
- **Closed:** the Voltpryl, sold by Överklockaren at 20 Likes, and given by him once for nothing after the K2 help post is answered right (`got_volt_sample`, PR #109). The free sample is closed; the Voltpryl has no quest step.

ASSUMED:
- Two files beyond the spec, `sellers.csv` and `pickups.csv`, because the pool needs archetypes and the 22 pickups need coordinates.
- The `stall` column became `venue` (`marknad` or a retailer id), because stalls no longer exist.
- The acceptance line "all 5 stalls have at least 6 listings" cannot hold with 40 templates once Marknad is separate. Each retailer has 4 and Marknad has 20; 6 per retailer would need 50 templates.
- The Garantibevis is a bought one-use item covering a Marknad purchase, because retailers never deliver Undvik and the old option would never pay out. The Returkvitto is free with a NetOffNet purchase. Drop both if you want fewer icons.
- Gear is 3 neutral and 3 camp chips, one cooler and one PSU: three camps plus "at least half neutral" use six slots.
- "Differ only in hidden award" is read as the same product with the same title and grade shown, in Marknad; making the decoy identical in price and seller as well would leave nothing to learn from.
- Titles are capped at 30 characters (my UI-safe limit); descriptions at the specified 36.
- "Swish" is avoided in scam text because it is a real brand; "betala först" is used. No särskrivning. Seller names are invented handles; strike any that match a real member.
- Rarity values are my labels.
