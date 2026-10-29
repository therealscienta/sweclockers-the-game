# Concept Pack v1 (P-01)

Approved at M1 (PR #1) · 2026-10-17 · Inputs: Culture sheet v0.1, Plan v0.4 · Amended with Culture sheet v0.2

## 1. Pitch and pillars

Swec-gubben, a bald hero with round glasses and a tie, must save the pixel-realm Sajten from trolls, bots and chip fanboys. Explore the forum as a top-down map, win arguments in turn-based debates, then outrun overheating hardware in side-scrolling boss stages. Earn Likes, hunt Daily finds and never trust a listing marked Undvik.

1. **Forum culture first.** Every area, item and joke comes from the culture sheet. Where it is silent, mark [CHECK].
2. **Argue, explore, run.** Three modes in one 15 to 20 minute run, and each area teaches one new idea.
3. **Likes are loot.** Good-faith replies, smart purchases and clean stomps earn Likes.

## 2. Lore

**Sajten** is the forum itself as a pixel-realm: the forum index, four sections and Marknad, the second-hand market. Rooms are threads or pages. Likes once kept it warm. Now trolls bait every thread, bots flood Marknad with scams and chip fanboys turn each section into a trench war, so Likes drain away. Swec-gubben, a veteran member, sets out to restore Sajten one good reply at a time.

**Tone:** dry, affectionate, forum-literate. We laugh with the community, never at real people. Gags are text only and every brand is a parody.

1. **Startsidan:** The forum index is buried in bait. Stammisen assigns a first thread to calm, and the first Like revives the news board.
2. **Marknad:** The second-hand section is half scam. Member sellers list what the road needs, and an Undvik listing teaches the Awards.
3. **Stationära datorer:** Intal and AMDÖ fanboys brawl over a dead PC until Beigetornet, the oldest machine, finishes its self-test and rampages.
4. **Grafikkort:** Behind the gate, Nvidja and AMDÖ camps fight over frame rates while the GrillForce Ugn 9000 runs so hot the thread sweats.
5. **Kylning och överklockning:** The fans are off. Överklockaren pushes volts for science, and the Glödvolt 850 vents a smell nobody can name.
6. **Övriga ämnen:** The off-topic lair where every thread drifts. Stortrollet feeds the others from here, and beating the troll means winning without taking the bait.

## 3. Core loop and feel

1. **Explore:** walk Sajten, a pixel map of the forum itself. Enemies are hidden: encounter zones can trigger "A wild Intal-fanboy appears!"
2. **Contribute:** dialogue-choice actions (news comment, Daily find, forum help) pay Likes and Points.
3. **Argue:** every wild encounter starts a turn-based debate.
4. **Spend:** buy gear from Marknad members. Award grades show quality, and Undvik is a trap.
5. **Run:** each forum region ends in a side-scrolling boss stage that unlocks the next.

- **Likes vs Points:** Likes are spendable and losable (shops, theft, defeat). Points only rise and set rank.
- **What hurts:** HP loss, Like theft (Gnällspiken, Skalpbotten) and scam purchases. At 0 HP you lose a share of Likes and restart at a checkpoint, never a hard game over (numbers: P-02).
- **Rank:** Nybörjare, Medlem, Veteran, Hedersmedlem, Entusiast, Legend. Two arrive in the first five minutes, then slower, each with a jingle, HUD title and small perk.
- **Mascot:** silent, no voice. Every dialogue offers three tones (Saklig, Syrlig, Snäll) that change replies and Points.

## 4. Archetypes

| id | English | Swedish | Role | Personality | Signature behaviour | Visual hook | Sample line |
|---|---|---|---|---|---|---|---|
| player_swec | Swec-gubben | Swec-gubben | player | deadpan, decent | picks a tone in every dialogue | bald, round glasses, dark tie, wide smile | Låt oss hålla oss till ämnet. (Saklig option) |
| npc_stammisen | The Regular | Stammisen | hub guide | weary, wise | hints, never answers | grey beard, faded forum tee, cold coffee | Läs tråden innan du svarar. |
| npc_unet | Unet Clerk | Unet-expediten | deals | precise | counts stock aloud | apron, clipboard, tower of parcels | Lagersaldo: tre. Jag räknade själv. |
| npc_webhallon | Webhallon Clerk | Webhallon-säljaren | deals | loud, upbeat | shouts an hourly flash deal | cap, megaphone, flashing price tags | Hallå! Dagens deal, bara idag! |
| npc_eljatten | Eljätten Clerk | Eljätten-säljaren | deals | smooth | upsells warranties | oversized vest, huge smile, brochure | Förlängd garanti? Klart du vill. |
| npc_inkomplett | Inkomplett Clerk | Inkomplett-kassören | deals | cheerful, vague | sells the part, withholds the cable | cash register, loose cable in pocket | Kablarna? Säljs separat. Alltid. |
| npc_netoffnet | NetOffNet Clerk | NetOffNet-expediten | deals | tired, flat | fixes everything by restarting it | headset, tangled cable, tired eyes | Har du provat att starta om? |
| npc_gatekeeper | Gatekeeper | Grindvakten | gate | stern | blocks until you own a Crysis-class card | helmet, tiny gate, huge monitor | Kan den köra Crysis? Nej? Vänd om. |
| npc_overclocker | The Overclocker | Överklockaren | quest giver | manic, cheerful | sells volt gear that backfires | frosted goggles, thermos, singed eyebrows | Mer volt! Vad kan gå fel? |
| troll_bait | Bait Troll | Betestrollet | troll | smug | springs from threads, ambushes | small green troll, fishing rod, speech-bubble lure | Bevisa att jag har fel då! |
| troll_pedant | Pedant Troll | Besserwissern | troll | prim | interrupts to correct you | tall troll, monocle, ruler | Det heter faktiskt gibibyte. |
| troll_whiner | Whiner Troll | Gnällspiken | troll | bitter | complains before it attacks | hunched troll under a rain cloud | Det här forumet har gått åt skogen. |
| bot_spam | Spam Bot | Spambotten | bot | frantic | arrives in packs | boxy robot, envelope body, red banner | KLICKA HÄR!!! GRATIS GRAFIKKORT!!! |
| bot_scalper | Scalper Bot | Skalpbotten | bot | cold, quick | snatches, then bolts | slim robot, price-tag head, sack of parts | Slutsålt överallt. Utom hos mig. |
| fan_intal | Intal Fanboy | Intal-fanboy | blue camp | proud | marches in formation | blue cap and scarf, tiny blue flag | Blått är snabbast. Punkt slut. |
| fan_amdo | AMDÖ Fanboy | AMDÖ-fanboy | red camp | thrifty | haggles, hoards coupons | red cap and scarf, tiny red flag | Fler kärnor, lägre pris. Bevisat. |
| fan_nvidja | Nvidja Fanboy | Nvidja-fanboy | green camp | smug | flaunts premium gear | green cap and scarf, tiny green flag | Dyrt? Det kallas premium. |
| boss_beige | Beige Tower | Beigetornet | boss 1 | stubborn | lumbers and rams | giant beige tower case, angry floppy-drive eyes | Piip! Självtest misslyckat: du. |
| boss_gpu | GrillForce Ugn 9000 | GrillForce Ugn 9000 | boss 2 | in denial | glows redder as it fights | triple-fan graphics card, red glow, steam | Jag är inte varm. Det är tråden. |
| boss_psu | Glödvolt 850 | Glödvolt 850 | boss 3 | oily, calm | vents smoke, sparks | boxy power supply, swollen capacitors, cable tentacles | Ingen rök. Det är bara doft. |
| boss_troll | The Big Troll | Stortrollet | boss 4 | polite, vile | feigns innocence | huge troll on gaming-chair throne, cracked crown | Jag är bara här för diskussionen. |

## 5. Encounter matrix

Areas: S Startsidan, M Marknad, D Stationära datorer, G Grafikkort, K Kylning och överklockning, Ö Övriga ämnen.

**Regular enemies (turn-based)**

| id | Areas | Battle trick | Counter |
|---|---|---|---|
| troll_bait | S D Ö | Taunts, then punishes a plain Attack on its "!" turn | Defend on "!", strike next turn |
| troll_pedant | D K Ö | Nitpick blocks the action you used last turn | Rotate actions |
| troll_whiner | G Ö | Each hit steals 1 Like | Finish fast, or Defend |
| bot_spam | M D Ö | Adds a 1-HP spam copy each turn | Special hits all copies |
| bot_scalper | M G K | Steals an item, flees after 2 turns | Strike first, or win to recover it |
| fan_intal | S D K Ö | Klockfrekvens: damage rises each turn | Defend resets it |
| fan_amdo | M D G Ö | Värde för pengarna: heals when you use an item | Fight without items |
| fan_nvidja | G K Ö | Exklusiv funktion: reflects your next Special | Attack, save the Special |

Optional faction triangle: Intal > AMDÖ > Nvidja > Intal (numbers: P-02).

**Bosses (side-scroll, 60 to 90 s)**

| id | Signature mechanic | Hazard | Stage trolls and bots |
|---|---|---|---|
| boss_beige | Rams a wall, is dazed, stomp its top fan three times | Rolling floppy disks | troll_bait, bot_spam |
| boss_gpu | Heat meter: glows red, vents steam, then throttles (blue) and can be stomped | Heat-shimmer zones, steam jets | troll_whiner, bot_scalper |
| boss_psu | Floor lanes electrify in a sparking sequence. Stomp three swollen capacitors to open it | Fire tiles, moving platforms, smoke puffs | troll_pedant, bot_spam, bot_scalper |
| boss_troll | Throws bait coins: Undvik-marked coins hurt, three real Likes charge your stomp | Bot spam walls, off-topic pits | all trolls and bots |

## 6. Gags

- **Kan den köra Crysis?** Grindvakten asks it at the Grafikkort gate, and only a Toppklass GPU item opens it.
- **Overheating GPU:** boss 2, with fan-whirr SFX and steam. No real product named.
- **Burnt PSU:** boss 3 puffs "doft" clouds. Smell only, no real fire claimed.
- **Vitvaror:** Eljätten links to the old thread where appliances are hardware: overclock the oven, benchmark the fridge. Theme only (2007 April Fools). Dropped on 29 Oct: the theme is the forum's own and no retailer mentions it (Dennis); it lives on in the Doom quest's fridge, `docs/GDD-tech.md` section 21.
- **Konami code:** ↑↑↓↓←→←→BA works in all three modes (+99 Likes, full HP, invincibility toggle, joke message). Stammisen drops a hint.

## 7. Scope (MoSCoW)

| Tier | Scope |
|---|---|
| Must | 19 rooms in 7 areas. Overworld, `EncounterManager`, turn-based battle (8 enemy types, 4 actions). 4 boss stages. Likes, Points, 6 ranks, save. 3 community actions. Marketplace with Award grades, 24 items, 40 listings. Konami cheat. 5 music tracks and core SFX. Swedish text pass. Web and Windows builds. About screen with code slot. Dev log and write-up |
| Should | Faction triangle. 4 more tracks (9 total) and about 20 SFX. Juice (shake, particles). Haggling |
| Could | Processorer, moderkort och minnen region. Modifikationer och egna konstruktioner region. Controller. Combined-mode boss. Trailer. VPS mirror. Vitvaror thread |
| Won't | Voice acting, multiplayer, extra locales, shipping original SweClockers images, real staff or member names, a fifth boss |

A fifth boss moved out of Won't on 29 Oct 2026: Dennis asked for the hack act of 1.4.0 (twist E), whose last fight is Grindvakten,
on a feature branch (`docs/STORY.md` section 5, `docs/GDD-bosses.md` section 3.5). The rest of the row stands.

Cuts follow the plan's cut order; the mini-boss is the first Must cut.

## 8. Titles

1. SweClockers: The Game (working title, plan section 10)
2. Kan den köra SweClockers?
3. Swec-gubben mot Trollen
4. Toppklass: Ett SweClockers-äventyr
5. Trollen i tråden

ASSUMED:
- Mascot: silent, three tone choices.
- "Sajten", the 8 NPCs and "Stortrollet" are original names.
- Boss brands, picked by Dennis 2026-10-17: GrillForce Ugn 9000 (GPU), Glödvolt 850 (PSU).
- Swedish terms, decided by Dennis 2026-10-17: "Gilla" for the button, "upp-tummar" for the currency, "Dagens fynd" for the Daily finds threads.
- Startsidan holds two easy encounters so every Must area has a camp.
- Clerk gags are generic retail clichés on parody names, not claims about the real retailers.
