# GDD items and Marketplace content (P-04)

Draft for M2 · 2026-10-17 · Inputs: `docs/CULTURE.md` v0.2, `docs/GDD-systems.md` with `data/constants.csv`, `docs/GDD-levels.md` section 7, `docs/CONCEPT.md`. The data files are the source; this page explains their format and records the choices. Swedish in the CSVs is the working text and P-08 polishes it. Item effects name the `constants.csv` constant instead of copying its value.

## 1. Files

| File | Rows | Contents |
|---|---|---|
| `data/items.csv` | 24 | 6 consumables, 8 gear, 4 key items, 6 collectibles. Columns as P-04: `id,name_en,name_sv,type,effect,fair_value_likes,award,rarity,source,icon_description` |
| `data/listings.csv` | 40 | Marketplace templates, 8 per stall. `id,title_sv,desc_sv,item_id,stall,price_multiplier_min,price_multiplier_max,seller_archetype,flag,hidden_award` |
| `data/sellers.csv` | 20 | Seller name pool: `id,name,archetype` |
| `data/pickups.csv` | 22 | The one-time overworld pickups of `GDD-levels.md`, placed on their `I` tiles: `id,room,col,row,item_id,class` |

**Item columns.** `fair_value_likes` is the grade-neutral base (price at Bra produkt). `award` is the item's true grade, and the shown grade of every listing of it. `effect` is `;`-separated `key:value` tokens, where a value is a number or a `constants.csv` name: `heal:HEAL_SMALL`, `repel:REPEL_STEPS` (chance x`REPEL_MULT`), `cure:tilt+lagg`, `focus:B_SPECIAL_COST`, `clear_copies`, `slot:chip|cooler|psu` with `atk:`, `def:` or `hp:` (base values at Bra produkt, effective = base x `GRADE_POWER_*`, rounded half up), `camp:none|intal|amdo|nvidja` on chips, `gate:crysis`, `fix:cable`, `claim:warranty`, `claim:return`, `none`. `source` tags: `staple:<stall>`, `market`, `pickup`, `drop`, `service:<stall>`. It is derived from the other files.

**Listing columns.** The ask is the fair value at the shown grade x a draw in `price_multiplier_min` to `max`, and every range sits inside its flag's band in `constants.csv`. `hidden_award` is the grade that arrives: the item's grade for `legit` and `bargain`, `undvik` for `scam`, `none` for `bot`. A legit template with min = max = 1.0 is a staple: always on sale at its stall, outside the 8 per cycle.

| Seller archetype | Stars and history | Flags |
|---|---|---|
| house | the stall's own stock, 3 stars or more | legit, bargain |
| veteran | 3 stars or more, many sales | legit |
| lowstar | 1 to 2 stars | scam |
| fakefive | 5 stars, 2 sales or fewer | scam |
| botacct | 0 sales; one bot name appears on up to 3 listings in a cycle | bot |

## 2. Items

| Group | Items (grade) |
|---|---|
| Consumables | Kopp kaffe (heal 15), LAN-pizza (heal 30), Ignoreringslista (repel), Omstartsknapp (cures Tilt and Lagg), Energidryck (+3 FOCUS), Spamfilter (clears copies); all Bra produkt |
| Chips (3 neutral, 3 camp) | Överklockad dualcore (Missar målet, ATK 3), Hyfsad quadcore (Bra, 4), Kärnkraft 8 (Utmärkt, 6); Intal Kärna 9 (Bra, 4), AMDÖ Trådrivaren (Bra, 4), GrillForce Spis 60 (Bra, 5) |
| Cooler, PSU | Luftkylare Orkan (Bra, DEF 2), Nätagg Stabil 750 (Bra, HP 12) |
| Key | Monsterkortet (Toppklass, the Crysis GPU), Strömkabel (the Kabel), Garantibevis, Returkvitto |
| Collectibles | Första upp-tummen (Toppklass), Bannhammaren (Utmärkt), Diskett 1,44 MB (Bra), Trasig fläkt (Missar målet), Tom tub kylpasta (Undvik), Guldkabeln Järv 3000 (Missar målet, the SweCable joke) |

Prices at the item's own grade: dualcore 20, quadcore 60, Kärnkraft 8 150, Intal 80, AMDÖ 65, Spis 110, Orkan 60, Nätagg 75, Monsterkortet 110. Chip ATK steps +3, +4, +6 follow the gear the P-02 difficulty table assumed. On the P-02 route (Likes earned 66, 96, 198, 339, 478, 644 by area end, plus 20 at the start), the basic ladder (quadcore, Orkan, Nätagg, 195) and the GPU (105 to 121) cost about 310 and are affordable by the end of Grafikkort (359). Kärnkraft 8 and the three camp chips are the late sink; buying all of them does not fit.

## 3. Marketplace

| Stall | Legit | Bargain | Scam | Bot |
|---|---|---|---|---|
| Unet | 5 | 3 | 0 | 0 |
| Webhallon | 3 | 1 | 2 | 2 |
| Eljätten | 4 | 1 | 2 | 1 |
| Inkomplett | 3 | 1 | 2 | 2 |
| NetOffNet | 4 | 1 | 2 | 1 |

14 scam and bot templates. Eight staples: Kopp kaffe, Hyfsad quadcore and Nätagg (Unet), Ignoreringslista (Webhallon), LAN-pizza and Orkan (Eljätten), Strömkabel (Inkomplett), Omstartsknapp (NetOffNet).

| | Price | Seller | Text |
|---|---|---|---|
| Legit and bargain | 0.9 to 1.15, bargains 0.6 to 0.75 | house, veteran | plain; mentions kvitto, garanti or kartong |
| Scam | 0.35 to 0.6 of the shown grade | lowstar, fakefive | CAPS and !!!, förskott or "betala först", "förlorat kvittot", "utomlands" |
| Bot | 0.9, looks normal | botacct, repeated name | link in the profile, KLICKA HÄR, GRATIS |

**Crysis gate.** L11 (legit Toppklass, ask 105 to 121, 83 as the Webhallon flash deal) and L13 (the Undvik decoy, ask 39 to 55) are the same item, title and stall. They differ in text, price band, seller and flag, because P-02 teaches scams by those tells; hidden award is the only difference in what the player receives. Both appear only after boss 1.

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

A script read the final files and passed: 24 items in a 6/8/4/6 split, 40 listings with 8 per stall, 14 scam and bot templates, every `item_id` found, name and text limits, every multiplier inside its constants band, hidden awards by flag, no scam or bot at Unet, no buy-then-sell loop that pays (best bargain buy 0.57 of fair, best sell 0.55), the gate pair, and all 22 pickups on the `I` tiles of the `GDD-levels.md` layouts with collectibles in safe rooms. It also ran against deliberately broken copies, which it rejected.

## 6. Hand-offs

- **Plan owner, P-02:** the inventory has 12 stacks. Key items, receipts and equipped gear should sit outside them, or a player holding 6 consumables, 5 collectibles and a spare chip is already full.
- **P-10:** the PSU is one item (HP 12). The P-02 difficulty table assumed 15 to 17 HP of gear at Kylning and Övriga ämnen, so those fights run 3 to 5 HP lighter. Retune on the build, or raise the PSU base to 14.
- **P-09:** a cycle holds 8 rotating listings (at most 2 per stall) plus the staples. The cycle-1 scam is one of L23, L30, L38 or L39 (ask 40 or less). Bot listings in one cycle share one `botacct` name. Battle drops are uniform over the six consumables. Rarity is informational; weights are left to P-09.
- **P-08:** `name_sv`, `title_sv` and `desc_sv` are working text for the `item_` and Marketplace keys.
- **P-05:** the 24 `icon_description` rows are the icon list. Camp chips take the camp colours.
- **Open:** Överklockaren sells "volt gear that backfires" in the Concept Pack, but no item or stall carries it.

ASSUMED:
- Two files beyond the spec, `sellers.csv` and `pickups.csv`, because the pool needs archetypes and the 22 pickups need coordinates.
- Gear is 3 neutral and 3 camp chips, one cooler and one PSU: three camps plus "at least half neutral" use six slots.
- Garantibevis and Returkvitto are my additions as tokens for the Eljätten warranty and the NetOffNet return; the Kabel is a one-time global fix for Inkomplett gear. Drop the two receipts if you want fewer icons.
- "Differ only in hidden award" is read as the same product at the same stall with the same grade shown; making the decoy identical in price and seller as well would leave nothing to learn from.
- Titles are capped at 30 characters (my UI-safe limit); descriptions at the specified 36.
- "Swish" is avoided in scam text because it is a real brand; "betala först" is used. No särskrivning. Seller names are invented handles; strike any that match a real member.
- Rarity values are my labels.
