# GDD bosses: the boss battles, Specials and rank perks (V12 to V14)

Written 21 Oct 2026 for gate G0 of `docs/ROADMAP-1.0.md`. It is the design note that `docs/GDD-tech.md` section 33 asks for: the rules, numbers, phases, lines and frames of the four boss battles, which Special each of bosses 1 to 3 teaches, and the rank perks. The engine contract stays in section 33; this chapter decides what goes in it. Source of the decision: Dennis, 21 Oct (`/mnt/project-files/ideas/boss-and-progression-decisions.md`): the side-scroll boss stages leave 1.0.0 and the bosses are fought in the turn-based battle of `GDD-systems.md` section 4, "RPG lite".

Every number below is a **starting value**. It is a row of `data/constants.csv`, set by the first build of that boss and tuned with the real rules (`tools/check_boss.gd`, `tools/balance_sim.gd`); the build changes this chapter in the same PR when it moves one.

## 1. What a boss battle is

A boss is an enemy that has **phases** and **one signature rule**, fought in the same `battle` mode with the same menu (Argumentera, Håll god ton, Källhänvisning, Prylar), the same FOCUS, statuses, items and Konami invincibility. The rule is built from what the battle already has: the red "!" over the enemy's head, Defend, FOCUS, a status, a block, copies. A player who has learned the wild enemies' tricks already reads a boss; what is new is that the boss's rule is the whole fight and that it ends with a lesson, a clear and a Special.

| | Beigetornet | GrillForce Ugn 9000 | Glödvolt 850 | Stortrollet |
|---|---|---|---|---|
| Boss | 1, from D3 | 2, from G3 | 3, from K3 | 4, from O3 |
| Id | `boss_beige` | `boss_gpu` | `boss_psu` | `boss_troll` |
| Signature rule | A two-turn ram. A Defend on the ram turn dazes it: a double-damage window. Floppy disks chip FOCUS. | A Heat gauge. Past 50 the steam lowers your aim. At 100 it boils over, then throttles and loses a turn. | Three capacitors are targets before the core. One action of the menu is electrified each round. | Posts a gold Like or a red Undvik bait each round. Gold charges the Special, red punishes an Attack. The last page replays old tricks. |
| Phases (pages) | 2 | 2 | 2 (capacitors, then core) | 3 |
| The "!" turn | The ram | The boil-over | Överspänning, every 4th round | A red bait |
| Frames (Art Bible 12.7) | idle, hurt, telegraph, `dazed` | idle, hurt, telegraph, `throttle` (cold) | idle, hurt, telegraph, `core` | idle, hurt, telegraph |
| Teaches | Faktakoll | Citera | Kylpasta | none, he ends the game |

The player's numbers at each boss, from `GDD-systems.md` section 9 (gear included, full HP from the pinned thread's Kaffemaskin): boss 1 HP 40, ATK 12, DEF 3; boss 2 51, 14, 4; boss 3 60, 17, 5; boss 4 67, 18, 6.

## 2. The frame every boss shares

**The encounter.** The four rows of `data/encounters.csv` become `B1,boss,boss_beige,1,1,battle` (and `B2 ... boss_gpu`, `B3 ... boss_psu`, `B4 ... boss_troll`). The boss link, its confirm box, `fact:stage:BN` and the music (`data/stages.csv` still names `boss_stage` and `final_boss` by stage id) are unchanged. The transition line gets a battle wording, a new key `boss_intro_battle` ("Boss {n} av 4") over the thread title; `boss_intro_stage` ("Bana {n}") stays for the dormant stage.

**The mode.** `scenes/modes/battle.tscn`, `Battle` and `BattleRules`; `ctx.kind` is `boss` and `ctx.stage_id` is `B1` to `B4`. The boss's stats are the rows `E_BOSS_<ID>_HP`, `_ATK`, `_DEF`, `_SPD` at level 1 (no level scaling). `BattleRules` builds a `BossRules` for an id that starts with `boss_` (section 8) and asks it at each step. The Level tag in the enemy plate shows the page instead: "Sida 1/2".

**What differs from a wild fight.**

1. **No fleeing.** B and "Lämna tråden" are refused with a line and cost nothing (`battle_boss_no_flee`: the thread is pinned). A defeat is a free retry, so there is nothing to flee from.
2. **No turn limit of 12.** A boss has `BB_TURN_LIMIT` (40) rounds, a safety against a stalemate. Past it the thread is locked: a `fail`, no penalty.
3. **The intent is shown every round**, not only on a "!" (the boss's rule is the information the player plays on). `intent()` gains `show` and `pose`.
4. **Hits are routed.** A player's hit goes through `BossRules.take_hit`, so Glödvolt's capacitors and Stortrollet's resistance sit in one place; the Voltpryl and the Special use the same path.
5. **The status line is the gauge.** The enemy plate's one status line shows the boss's state (section 3 gives the words). The extras of section 6 draw the same state as a gauge; without them the line stays.

**Pages (phases).** A boss changes at fixed shares of its HP, checked after every hit. The change is one event with a line, a blink and `view.page`; the plate's tag becomes "Sida 2/2". The extras (section 6) hang a backdrop and a music change on that same event, so the core already has the seam.

**Result.** `outcome` is `clear` on a win and `fail` on a defeat, so `Session` (the `boss_N` flag), `Ending` (B4), the quests and `Overworld.refresh_gates` read it exactly as they read a stage today.
- A **defeat costs nothing**: no Likes, no wake at the Kaffemaskin. The result reports full HP (the stage door also healed), the manager returns the player to the boss link, and **the consumables used in the failed try are given back** (`items_lost` is empty on a `fail`; the player is learning the rule, not paying for it).
- A **clear** keeps the HP the player has left and the items used. It reports the rewards itself, **on the first clear only** (`flags.boss_N` unset), times the tier: `likes_delta = round_half_up(BB<N>_CLEAR_LIKES x tier)`, `points_delta = round_half_up(BB_CLEAR_POINTS x tier)`. A replay pays nothing and says so (`boss_clear_replay`, kept). Coins and time Points are gone with the stage.
- The **tier** comes from the HP share left at the clear alone, because a boss fight has no round budget to be quick in: Toppklass at `BB_TIER_TOPPKLASS_HP` (0.70), Utmärkt at `BB_TIER_UTMARKT_HP` (0.45), Bra produkt at `BB_TIER_BRA_HP` (0.20), else Missar målet. The multipliers are `RESULT_MULT_*`, as today.
- Rewards (V10, 21 Oct): `BB_CLEAR_POINTS` 300 (Toppklass 450, Utmärkt 375, Bra produkt 300, Missar målet 210; the stages paid 360 to 390 and the first starting value was 250) and `BB1_CLEAR_LIKES` 28, `BB2` 34, `BB3` 42, `BB4` 50 (Toppklass 42, 51, 63, 75, against the stages' 42 to 75). 300 is the value at which a competent player (careful, the best news tones and help answers) is Hedersmedlem at the door of boss 3 and Legend at the door of boss 4, with or without the optional Nya medlemmen errand (about 100 Points), and an average player (careful, Saklig and the first help answer) arrives one rank below at the last boss. At 250 the competent player was a rank short at both.
- The result screen reuses the battle's: header "Tråden är avklarad!" (`boss_clear_header`), grade, flavour, Likes and Points, and on a defeat `boss_fail_header` and `boss_fail_note` ("Inga upp-tummar förlorade. Du får försöka igen."), both kept from the stage.

**Intro, barks, outro.** The lines the stage already has are reused, so nothing is thrown away: `boss_<x>_intro` opens the fight (a `speaker` event), `boss_<x>_hit_1/2` are the barks after a hit on it, `boss_<x>_defeat` its last words, `boss_<x>_outro` the narration after the result screen. The telegraph and state lines are each boss's own (section 3). New text goes in `locale/sections/boss_battle.csv` (the frame) and one file per boss (`boss_beige.csv`, `boss_gpu.csv`, `boss_psu.csv`, `boss_troll.csv`), so the four builds never touch one file; the 120-row limit of a section is why.

**Not changed.** `Profile`, `Save` and `Session` (a boss clear already sets `boss_N`), the boss link and its confirm box, the gates, the Konami code, the Moderator.

## 3. The four bosses (and the fifth of 1.4.0)

Terms: a **round** is the player's choice and then both acting (SPD below the player's 5 means the player first; all four bosses act after the player). **Hit** is a plain enemy hit, `ATK x 15 / (15 + DEF)` as for every enemy, halved by a Defend; the multipliers below are on top.

### 3.1 Beigetornet (boss 1, Stationära datorer)

*Lesson: the red "!" means Defend, and a Defend at the right moment pays.* It is the first boss, so its cycle is fixed and readable and nothing in it is random.

**Stats.** HP 100, ATK 7, DEF 4, SPD 3 (110 at first; 100 is what puts the Attack-only bot, with two coffees, inside the target).

**The cycle (the "Självtest").** Four rounds, then a daze round if the player earned it:

| Round | Boss does | Intent shown | Pose | Marker |
|---|---|---|---|---|
| 1 | A hit | "Beigetornet förbereder ett svar." | idle | |
| 2 | Throws a floppy disk: a hit x `BB_BEIGE_DISK_MULT` (0.6) and the player loses `BB_BEIGE_DISK_FOCUS` (1) FOCUS | "Beigetornet slungar disketter!" (new) | idle | |
| 3 | The wind-up: no attack | "Piiip... Piiip... PIIIIP!" (`boss_beige_telegraph_1`) | telegraph | |
| 4 | The ram: a hit x `BB_BEIGE_RAM_MULT` (2.2) | "Beigetornet rusar mot dig!" | telegraph | "!" |
| daze | If the player **Defended on round 4**, the boss rams into the wall: it is dazed and does nothing next round | "Piip... Fel: väggen." (`boss_beige_dazed`) | `dazed` | |

During the daze round the player's Attack, Special and Voltpryl deal x`BB_BEIGE_DAZE_MULT` (2.0), so a Special with FOCUS in hand deals x4. A ram that is not answered with a Defend lands in full, does not daze, and the cycle starts again. A Defend on round 3 (the wrong turn) is only a Defend. The plate's status line reads `Laddar` in round 3, `Rusar` in round 4 and `Yr` in the daze round.

**Page 2 (HP at or below 50%).** The boss "restarts" (`boss_beige_phase2`): the ram is x`BB_BEIGE_P2_RAM_MULT` (2.6) and the disks come in a volley that costs `BB_BEIGE_P2_DISK_FOCUS` (2) FOCUS, so the FOCUS for the daze Special is harder to keep. The cycle, the daze and the "!" are the same.

**Why it works.** Defend heals 10% and gives +2 FOCUS, which is exactly what the player needs before the daze Special; the disks are what make skipping Defends on the safe rounds costly. A player who never Defends takes the full ram every cycle and never sees the window.

**Targets (checked in `check_boss`).** The careful policy (Defend on the "!") wins 95% or more and ends with 35% to 65% of its HP in about 10 rounds (measured: 100% won, 50% left, 10.4 rounds); Attack-only (it eats a coffee in a crisis, two in the bag) wins 35% to 60% of tries (measured 39%), so about 75% of masher careers clear it within three tries.

### 3.2 GrillForce Ugn 9000 (boss 2, Grafikkort)

*Lesson: a number you can watch and shape.* The state is the Heat gauge; nothing is hidden.

**Stats.** HP 125, ATK 8, DEF 5, SPD 4 (150 and 7 at first: that made the careful fight 18 rounds long, and the masher's win rate swung from 20% to 86% over 40 HP; 115 and 8 kept both inside the targets until the rank perks of section 5 gave the masher a free coffee at Entusiast, 53%; 125 puts it back).

**Heat.** Starts at 0. At the end of every round it rises by `BB_GPU_HEAT_RISE` (14). A Defend cools it by `BB_GPU_DEFEND_COOL` (6) at once, so it slows the climb and never stops it. The status line reads `Värme {n}`.
- **Steam, from `BB_GPU_VENT_AT` (50).** The player's hit chance for Attack and Special falls by `BB_GPU_STEAM_ACC` (0.25), as Triggad does (the two add), and the boss's hits are x(1 + `BB_GPU_HEAT_ATK` (0.6) x heat / 100). The line reads `Värme {n} Ånga`. A Cooler in the Cooler slot (any grade) raises the steam line by `BB_GPU_COOLER_SHIFT` (10): the gear that already gives DEF also keeps the air clear. (The decision said the Cooler "could slow the climb"; with a sawtooth gauge a slower climb only stretches the same cycle, a later steam line is what the player feels.)
- **The boil-over, the "!" round.** The round in which the heat will reach 100 by its end is shown in advance: telegraph pose, the red "!", "Se upp! GrillForce kokar över!". In it the boss's attack is the **Kokning**, a hit x`BB_GPU_BLAST_MULT` (1.8), which a Defend halves.
- **The throttle.** At 100 the heat resets to 0 and the boss is throttled for the next round: pose `throttle` (cold), the line "Strypt!", the status `Strypt`; it **loses that turn** and the player's Attack, Special and Voltpryl deal x`BB_GPU_THROTTLE_MULT` (2.0), so a Special in it is x4.

The cycle is about nine rounds: four clear, four in steam, the boil-over, the throttle round.

**Page 2 (HP at or below 50%): "Överklockat".** The rise is x`BB_GPU_P2_RISE_MULT` (1.5) and the Kokning x`BB_GPU_P2_BLAST_MULT` (2.0): the cycle is about six rounds and the player gets to the throttle sooner and also to the blast.

**Why it works.** Attacking through the steam is cheaper than it looks only if the player times the Special for the throttle round; a Defend before the boil-over is worth its cooling and its halving, and costs the extra round of steam. The Cooler gives the careful player something to have bought.

**Targets.** Careful wins 95% or more with 40% to 65% HP left in 11 to 13 rounds (measured with the perks of an Entusiast: 100% won, 44% left, 13.5 rounds); Attack-only wins 25% to 50% (measured 35%).

### 3.3 Glödvolt 850 (boss 3, Kylning och överklockning)

*Lesson: targets and lanes.* The menu itself is the hazard.

**Stats.** Three capacitors of `BB_PSU_CAP_HP` (24) each, then the core: `E_BOSS_PSU_HP` (62). ATK 6, DEF 5, SPD 4 (8 and 60 at first: the careful player then won 75% of its tries and a masher none, because the three zaps and the shocks stack in the capacitor rounds; the core was 50 until the perks of section 5 gave the masher a second chance and a free coffee, 58%). The plate's HP bar shows the sum (134) so the fight reads as one bar going down; the status line reads `Kondensatorer` after the pips and then `Naken trafo` (30 Oct, Dennis: "kärnan är blottad" ran 28 px past the plate and a supply has no kärna; the player-facing name of the core is the transformer, the trafo, and the dormant stage says "Trafon ligger bar! Stampa!"; the row after three pips holds 13 characters, which `tools/check_boss.gd` checks on the real plate).

**Targets.** While a capacitor lives, every hit the player deals (Attack, Special, Voltpryl) lands on the front one and the core takes nothing; damage past a capacitor's HP is lost. A capacitor popped is a line ("Pop! En kondensator mindre.", `boss_psu_cap`), not a reward. Each live capacitor adds a zap to the boss's turn of `BB_PSU_CAP_ATK` (2) ATK with the normal 90% to hit, summed into the one hit line as Spambotten's copies are, so popping them is also the way to take less damage.

**The lane.** At the start of every round the boss electrifies one of the actions the player can take now (an Argumentera, a Håll god ton, a Källhänvisning with enough FOCUS, a Prylar with something to use), picked by the dice and shown in the intent ("Strömmen ligger på Argumentera!"); its menu row turns gold and gets a `*`. The intent line is gone as soon as the cursor moves, so a narration after the intro (`boss_psu_tip`: "Det som lyser gult har ström ...") spells the rule out before round 1, as Stortrollet's tip does for his bait; the battle gives no help line on the row itself (Dennis, 26 Oct: "we do not want to give away too much inside the battles"). Taking that action still works, and costs `BB_PSU_SHOCK_PCT` (0.10) of max HP (at least 3) as a shock that ignores Defend. The shock is information the player had, not luck.

**Överspänning, the "!" round, every `BB_PSU_SURGE_PERIOD` (4) rounds.** Two lanes are electrified, the boss's zaps are x`BB_PSU_SURGE_MULT` (1.5), pose telegraph, the red "!".

**Page 2: the core (all capacitors popped).** Pose `core` for the rest of the fight, "Nu börjar det lukta på riktigt." (`boss_psu_core`). The boss's ATK x`BB_PSU_P2_ATK_MULT` (1.25), two lanes every round and three on an Överspänning, so a single action is safe. This is the push: the core has no capacitors left to take a hit for it, so the fight is short.

**Targets.** Careful wins 95% or more with 35% to 60% HP left in 12 to 14 rounds (measured with the perks of a Hedersmedlem: 100% won, 44% left, 12.4 rounds); Attack-only wins 25% to 45% (measured 30%). The careful policy stays off the electrified row; the lanes are tested by setting them, the dice only choose them.

### 3.4 Stortrollet (boss 4, Övriga ämnen)

*Lesson: what you reach for is what he is offering.* The troll cannot be argued down by hitting; he has to be answered with a charged Källhänvisning, and the bait decides when.

**Stats.** HP 160, ATK 10, DEF 6, SPD 5 (a tie, so the player first). ATK was 8 at first: the careful player then won every try with 62% of its HP left in 14 rounds, and the Defends on the red baits healed more than he hit.

**The bait.** At the start of every round he posts bait, shown in the intent (telegraph pose, his arms out), picked by the dice with `BB_TROLL_RED_SHARE` (0.4) red and never more than `BB_TROLL_MAX_REDS` (2) reds in a row. The status line reads `Guldtummar {n}/2`. Nothing in the frame says which bait is which before the intent does, so the narration after his intro line (`boss_troll_tip`) spells the rule out once; the existing stage lines (`boss_troll_throw_*`) stay with the dormant stage. The icons above his hands (the Likes icon, the Undvik award) wait for the art (V12 extras).
- **Gold** ("Guldtumme! Argumentera fångar den."): an **Argumentera catches it**: the hit lands as usual and the player gains one gold Like (two at most; a third says "Fullt med guldtummar. Använd dem!"). Any other action leaves it hanging.
- **Red** (the red "!", "Trollmat! Argumentera inte!"): an **Argumentera bites**: after the player's hit the troll hits back x`BB_TROLL_BITE_MULT` (1.5), a hit nothing softens (not Defend, not DEF), the player loses one gold Like ("Du matade trollet!") and he says "Mums. Tack för maten." Any other action ignores the bait ("Du låter trollet svälta."), so a Håll god ton on a red bait is free healing and FOCUS. The first one ignored in a battle also gets his line "Bra. Du läser tråden först." (1.3.0, a clue of twist A: sarcasm, or a mentor's pride; `docs/STORY.md`). The Konami code's invincibility skips the bite.

**He does not listen.** An Argumentera, an uncharged Källhänvisning and a Voltpryl deal only x`BB_TROLL_PLAIN_MULT` (0.5) to him. **A Källhänvisning with `BB_TROLL_CHARGE_NEED` (2) gold Likes is charged**: it never rolls to hit, deals `BB_TROLL_CHARGED_PCT` (0.28) of his max HP (45) whatever his DEF and the dice, spends the Likes and costs FOCUS as usual. Its menu row is shown in gold with a star while the charge and the FOCUS are there, the same marking as Glödvolt's lanes with the opposite meaning (this one is the move to take). A Källhänvisning on a red bait is ignored, not bitten. Three charged hits and the chip damage in between finish him.

**Pages.**
- *Page 1 (above 66% HP).* Bait and a hit each round.
- *Page 2 (66% to 33%): "Alla är emot mig".* `BB_TROLL_P2_RED_SHARE` (0.55) red, his hits x`BB_TROLL_P2_ATK_MULT` (1.35).
- *Page 3 (under 33%): "Det här är ju en gammal fråga".* His hit is replaced by a **borrowed trick** from a wild enemy, one per round in turn, shown under the bait in the intent ("Knep: Intals klockfrekvens"): Intal-fanboy's Klockfrekvens (the stack and its +15%, the clock icon on the plate), Spambotten's copy (and its Lagg at the third), Gnällspiken's Gnäll (a Triggad round) and Besserwissern's block of the action used last turn (the menu row reads Spärrad). They run the same code as the wild fights (`BattleRules.trick_intal`, `trick_spam`, `trick_gnall`, `trick_block`, which the wild enemies' turns call too), so every answer the player learned still works: Defend resets the stack, a Special wipes the copies, an Omstartsknapp cures Triggad. On this page the bait shows in a word ("Guldtumme!", "Trollmat!") so the trick fits the box.

A blow that crosses both lines moves two pages and he says both lines.

**Targets.** Careful wins 90% or more with 30% to 55% HP left in 15 to 18 rounds (measured with the perks of a Legend: 100% won, 49% left, 16.1 rounds). Attack-only wins 0%: it takes about 11 rounds before he downs it (measured 0% over 400 tries), which was the plan's own conclusion ("he cannot be argued down by hitting") and is a change from the 15% to 35% first written down; the free retry and the gold star on the menu row are the cushion, and the policy that wins is the one a player who has read the star plays. The careful policy spends a charged Källhänvisning first, ignores a red bait with a Håll god ton and does not spend a full FOCUS bar on an uncharged one (`BossRules.saves_focus`).

### 3.5 Grindvakten (boss 5, the hack act, 1.4.0)

*Lesson: refuse what no one should ask for.* Built on a feature branch on 29 Oct for the act after the credits (`docs/STORY.md`
section 5, `docs/GDD-tech.md` section 37); Dennis's ask for the act is his go for a fifth boss (the Concept Pack lists one under
Won't). He is fought in S5, Nya funktioner, by the link "Adminpanelen: endast behöriga" (`B5`, `scripts/modes/boss_gate.gd`). The
title card reads "Boss 5 av 4" on purpose.

**Stats.** HP 240, ATK 16, DEF 6, SPD 4 (after the player). The first numbers (HP 180, ATK 10, Faktakoll x1.5) gave the careful
player 100% won with 90% of its HP left in 9 rounds and Attack-only 99%: the refused CAPTCHA and the logout round after it leave
him one hitting round in three, so each hit has to be hard.

**Behörighet.** From round 2 he locks the menu row the player used last (Besserwissern's block, `BattleRules.trick_block`, the row
reads Spärrad and the intent "Grindvakten spärrar {first}."). **Faktakoll** (boss 1's Special) is never locked, breaks the lock for
the next round and deals x`BB_GATE_FAKTA_MULT` (1.2).

**The CAPTCHA** (the red "!", telegraph pose, a red "?" on his monitor) every `BB_GATE_CAPTCHA_PERIOD` (3) rounds: "Kan den köra
Crysis?". A **Håll god ton or a Faktakoll refuses** it ("Du svarar inte. Grindvakten väntar på svar... och loggas ut."): the next round he is logged out
(dazed pose, the plate says Utloggad), skips his turn, locks nothing and takes x`BB_GATE_LOGOUT_MULT` (2.0), the window for a
Källhänvisning. **Anything else answers wrongly**: a sure hit x`BB_GATE_CAPTCHA_MULT` (1.8) that takes `BB_GATE_CAPTCHA_FOCUS` (2)
FOCUS. The lock and the CAPTCHA pull against each other: a Håll god ton the round before the CAPTCHA leaves the Defend locked when
it comes, and then Faktakoll is the way out. The gauge is the countdown to the next CAPTCHA in pips.

**Pages.** *Page 1.* As above. *Page 2 (under `BB_GATE_P2_AT`, 50%): "Adminläge".* The CAPTCHA every
`BB_GATE_P2_CAPTCHA_PERIOD` (2) rounds and his hits x`BB_GATE_P2_ATK_MULT` (1.3). The tunes are the `page` rows `boss_gate:1`
(`boss_stage`) and `boss_gate:2` (`final_boss`). No fleeing; a defeat costs nothing, as for every boss.

**Clear.** `BB5_CLEAR_LIKES` (60) and `BB_CLEAR_POINTS` times the tier; it teaches nothing new (the act is after the rank race).
The clear starts the finale (`Ending.play_finale`).

**Targets and measures** (`tools/check_hack.gd -- band`, 400 fights each, the player at boss 5 with 70 HP, ATK 19, DEF 6, rank 5
and the three Specials): careful 100% won, 52% HP left, 11.6 rounds (band: at least 90%, 30% to 60%); Attack-only 0% won (band 0%
to 10%), since it alternates Attack and Håll god ton under the lock and answers half the CAPTCHAs wrongly. The playthrough bot beat
him on four seeds with 8 to 27 HP left, once on its second try. The careful policy (`fight_policy.gd`, `_gate_choice`) refuses
the CAPTCHA with a Håll god ton or a Faktakoll, spends the logout round on its biggest Special, breaks a locked Argumentera with a
Faktakoll and never defends the round before a CAPTCHA (`BossGate.captcha_next`). With the three side quests' gear of 1.3.0 worn (Guldexemplaret, the
VapoKyl and Nätagg Platina 1000: 76 HP, ATK 23, DEF 9, what `balance_sim.gd -- --gifts=all` adds to the typical run) careful play
wins 100% with 77% HP left and Attack-only wins 10% (3 Nov); the numbers stay, as 1.3.0 left Stortrollet's (47% to 55% HP left with
the same gear): the gear is the reward, and the rule still has to be played (`GATE_GIFT_BAND`).

**The Falsk moderator** (Fejkmodden, `mod_fake`, the wild enemy of the act at level 10): HP 26, ATK 6, DEF 2, SPD 4 at level 1.
Every `TRICK_FAKE_PERIOD` (3) turns "Ange lösenord": a Håll god ton refuses it and exposes him (the player's hits deal
x`TRICK_FAKE_EXPOSED_MULT`, 1.5, for the rest of the fight); anything else gives the password away, every FOCUS point and a hit
x`TRICK_FAKE_PHISH_MULT` (1.3). Measured: careful 98% won with 66% HP left in 5.3 rounds, Attack-only 100% with 27% left. He is a
road fight that teaches the boss's rule, not a wall.

**The leak (30 Nov, `docs/GDD-tech.md` section 38).** The password mini-game before him leaves a leak tier on the save (`hack_leak_0` to `_3`:
Tät, Liten läcka, Stor läcka, Totalläcka). `BossGate.setup` multiplies his HP by `BB_GATE_LEAK_HP_<tier>` (0.85, 1.0, 1.12, 1.25) and his hits
by `BB_GATE_LEAK_ATK_<tier>` (0.9, 1.0, 1.1, 1.2), and his opening gets the line `boss_gate_leak_<tier>`. Tier 1 and no flag at all are the
numbers above, so every band of this section holds for a player who played badly enough or not at all; the other tiers move the careful
player's HP left by a few points either way and were not re-tuned.

## 4. Specials taught by the bosses (V13, Must)

The menu's third row stops being one move. With one Special known (as today) it is "Källhänvisning"; with more it is **Knep** and opens a list like the item list (the Specials with their FOCUS cost, `Tillbaka` last, B closes it), and the help line of the row under the cursor types into the message box. **The existing Special keeps its name, Källhänvisning**, x2 damage, 3 FOCUS, which removes all Spambotten copies. The decision note used the same name for "breaks Besserwissern's block"; the shipped Special already has it, so that move is **Faktakoll**.

| Special | Taught by | Cost | Effect | Answers |
|---|---|---|---|---|
| Källhänvisning | the start | 3 | x2 damage, 85% to hit, wipes the copies (today) | everything |
| Faktakoll | boss 1 | 2 | x1.5 damage, 90% to hit; it is not refused when the Special is blocked, it breaks Besserwissern's block for the next round and goes through Nvidja-fanboy's Studs, which it ends | Besserwissern, the Nvidja-fanboy |
| Citera | boss 2 | 3 | Throws back the damage the player took since his previous action (after any Defend, a copy's hit included), at least 1, never rolls, ignores DEF; refused before round `SPECIAL_CITERA_MIN_ROUND` (2) ("Det finns inget att citera.") | Intal-fanboy's stack, Betestrollet's counter, any big hit |
| Kylpasta | boss 3 | 2 | x1.0 damage, 95% to hit; it cools first, so it clears Intal-fanboy's Klockfrekvens stacks and the player's Triggad and Lagg even on a miss, and the Triggad it cures does not count against its own roll | Intal-fanboy, Gnällspiken, Spambotten's Lagg |

Built as `data/specials.csv` (id, the `boss_N` flag that unlocks it, and the names of the cost, power and accuracy constants; Citera has no power or accuracy), the `SPECIAL_*` rows of `data/constants.csv` and `locale/sections/battle_specials.csv`. `BattleRules.specials` is what the player knows, read from `ctx.flags` in `setup`; `play_round("special", n)` takes the Special's place in that list in the slot the item index has for an item (no index, or -1, is Källhänvisning, so every caller that knew one Special still works). Besserwissern blocks the *Special row* when he blocks "special": Källhänvisning, Citera and Kylpasta are closed (red in the list) and Faktakoll is not, so the Knep row is blocked only when nothing in it is open.

Citera quotes what the enemy did since the player last acted. An enemy faster than the player (Spambotten) acts first in a round, so Citera then quotes this round's hit; a slower one, the previous round's. A boss's bite or shock counts too.

They work in boss battles with the boss's own factors: Beigetornet's daze and GrillForce's throttle double them, Glödvolt's capacitors take them, and against Stortrollet they are all uncharged (x0.5, and they do not spend gold Likes; only Källhänvisning at place 0 is the charged one). A Källhänvisning of any kind is a "Special" action for Glödvolt's lanes and Stortrollet's red bait.

The result screen of a boss's first clear adds "Du lärde dig Faktakoll!" (`result.learned`: the Special whose flag the boss's `boss_N` is, nothing for boss 4, a replay or a defeat). It is usable from the next fight on, because the flag is set when the clear is paid.

`tools/check_specials.gd` plays each against the enemy it answers and checks the refusals, the bosses, the clear that teaches and the Knep list on the real scene. The balance bots learn them in `tools/fight_policy.gd` (`careful`: Faktakoll against the Studs and on a round Besserwissern has blocked, Kylpasta at three Klockfrekvens stacks, Citera after a hit of a tenth of the enemy's max HP or more; a boss fight keeps to Källhänvisning).

## 5. Rank perks felt in battle (V14, Should)

Medlem keeps haggling and Nybörjare has none. Where the table has a perk the battle never feels, the battle gets one more (`ctx.rank`), and Legend's "+1 stage life" is replaced because no stage is left:

| Rank | Perk today | Battle perk (new) |
|---|---|---|
| Nybörjare | none | none |
| Medlem | haggling | none |
| Veteran | +1 bargain annons | **+1 starting FOCUS** (4 instead of 3) |
| Entusiast | +5% sell rate | **Snabbsvar**: the first Item of a fight does not take the turn |
| Hedersmedlem | encounter chance x0.8 | **Andra chansen**: the first missed Attack or Special of a fight is rolled again |
| Legend | +1 stage life (dropped) | **Sista ordet**: the first hit that would end a fight leaves 1 HP |

The battle log says when a perk fires. The rank table in `GDD-systems.md` section 2 is updated by the PR that builds them; cut, the ranks keep their stats and today's perks and Legend's is dropped.

**Built (V14).** The perks stack: a rank has its own and every one below it (like haggling and the sell bonus), read from `ctx.rank` by `BattleRules` and spent once a battle. The ranks are the rows `FOCUS_PERK_MIN_RANK` (2), `QUICK_PERK_MIN_RANK` (3), `RETRY_PERK_MIN_RANK` (4) and `LAST_STAND_PERK_MIN_RANK` (5) of `data/constants.csv`, and `PERK_VETERAN_FOCUS` (1).

- **Fokus** (Veteran): `focus` starts at `B_FOCUS_START + 1`, capped at `B_FOCUS_MAX`. It is a state, not an event, so it has no line (it would be one more box at the start of every fight); the pips show it and the rank-up banner says it.
- **Snabbsvar** (Entusiast): `play_round` takes the first Item through `_quick_item` and returns before the enemy acts. The Item's own line comes first, then "Snabbsvar! Prylen tog ingen tur." The round, the statuses (Triggad, Lagg, Studs do not count down), the last action (so Besserwissern's block stays), the damage Citera would throw back and the Fokus of the round stay as they were; what the Item does to the boss (a Voltpryl's hit, the page turning, a win) still counts, and a boss's `after_player` runs as for any Item. The scene opens the menu again for the same round, and the Prylar row's help reads "Första prylen i diskussionen tar ingen tur" until it is spent. Nothing is spent by an Item that is refused.
- **Andra chansen** (Hedersmedlem): the first Attack or Special whose accuracy roll misses is rolled once more (`_second_chance`), and it tells the first miss in full before it (its own miss line and the "Missar målet" popup), then "Andra chansen! Du försöker igen.", then the hit or the miss of the second roll, so the player sees the try that failed before the new one (until 26 Oct the first miss was silent and the line stood alone). Citera never rolls and a Defend is not an Attack, so neither spends it. The test hook is `forced.retry`.
- **Sista ordet** (Legend): in `_hurt_player`, the first hit that would take the HP to 0 takes it to 1 instead, and "Sista ordet! Du står kvar på 1 HP." is told after the hit's line (`_tell_last_stand`, called at the end of the player's action and of the enemy's turn). A boss's shock is a hit too; the Voltpryl's backfire never kills, so it does not spend it; Konami's invincibility never reaches it. The stage's `PERK_LEGEND_LIVES` stays in the dormant stage code and its test, but no rank text promises it any more.

The rank-up banner (`ui_perk_3` to `ui_perk_6`) names the battle perk on a second line. **The bosses were retuned with the perks in** (`check_boss.gd` plays the player at each boss's rank, which now has them): without the retune Attack-only won 53% against GrillForce and 58% against Glödvolt, because the masher's coffee became free; GrillForce's HP went from 115 to 125 and Glödvolt's core from 50 to 62. `tools/check_perks.gd` has 83 checks: the data and banner, each perk's rule and what it leaves alone, a count of the first Attack's misses over 1,500 real fights per rank, and the Prylar help and a Snabbsvar round on the real scene.

## 6. The extras (Should, in the order they are added and the reverse of how they are cut)

1. **A gauge per boss** in the enemy plate: Beigetornet two pips for the wind-up, GrillForce the stage's `heat_meter`, Glödvolt three capacitor cells, Stortrollet the gold Likes as `boss_pips`. No new art: the cells are in the repo. **Built.** `BossRules.gauge()` returns `{kind: "pips", full, total}` or, for GrillForce, `{kind: "heat", full, total, hot_at, throttle}`, and `BossRules.view()` carries it as `boss.gauge`. `Battle._show_gauge` draws it in the status row in front of the words (the words, and Stortrollet's overclocked icon, move right by its width and a gap of `GAUGE_GAP`), from `BattleArt.gauge_cell` (the 8x8 cells of `spr_ui_boss_pips_*` and `spr_ui_heat_meter_*`; with a cell not drawn the row keeps its words alone). Beigetornet lights the first pip in the wind-up round and both in the ram's, none in a daze. GrillForce's meter is the cap and `BossGpu.HEAT_CELLS` (8) cells for 100 Heat, the cells from the steam line on hot (dotted red), all eight blue in the throttle round; ten cells made the throttle word run into the plate's edge. Glödvolt's pips are its live capacitors and Stortrollet's the gold Likes held, of two. The words shrank to fit: the heat number alone (the steam is the hot cells and the round's intent line, so "Ånga" went), "Kondensatorer" without the count, "Guldlikes" without n/need.
2. **Page phases with a new backdrop and music.** The page event of section 2 swaps the backdrop (Leonardo batch 4, only if it lands, one per boss) and the music tune (`boss_stage`, `final_boss` and the area's, from `data/audio_routes.csv`); Stortrollet's pages are the clearest use (Sida 1/3 to 3/3). **Built, with a stand-in for the backdrop.** The Leonardo backdrops do not exist, so each page after the first dims the area's backdrop with a dither: `BattleArt.page_dim(page, step)` is a 4x4 Bayer tile of INK pixels that `Battle._show_page` repeats over the screen (a `TextureRect` in tile mode right above the backdrop and under the sprites, the plates and the boxes), `step` (`BB_PAGE_DIM`, 4, passed in by `Battle` because `BattleArt` is loaded by `--script` checks before the autoloads exist) sixteenths of the pixels for each page after the first and half at most: page 2 a quarter dark, page 3 half. A page with its own picture, `assets/backdrops/bg_battle_<boss>_p<page>.png` (`bg_battle_troll_p2.png`; `BattleArt.page_backdrop` finds it), swaps the backdrop and takes no dither, so the PNG replaces the stand-in with no code change. The change shows when the page event's view is applied, with the tag "Sida 2/3". The music is data: `page` rows of `data/audio_routes.csv` with the key `boss_id:page`. `AudioDirector` reads the rows of a boss battle (never a stage) at the start, so page 1's row replaces the stage's tune, and from the event that carries a new page; a page with no row keeps the tune before it. The two rows now are `boss_troll:1` to `boss_stage` and `boss_troll:2` to `final_boss`, so Stortrollet opens on the calmer tune and the last tune comes in with Alla är emot mig, page 3 staying on it; the other three bosses have no row and keep the stage tune throughout. These rows are a guess made without listening (the game has three fight tunes and the last one is kept for the last boss): retarget them in the CSV. `tools/check_pages.gd` plays Beigetornet and Stortrollet on the real scene (the dither and its order under the sprites, the tag, the tunes).
3. **Minion waves** from the old stage enemies, trolls and bots only: at a page change one of them joins as a one-hit add at the copy spots with a small hit of its own and its battle sprite. Not designed further until the four cores have been played; it is the first to be cut. **Cut, not built:** the design waits for the four cores to be played (the roadmap's cut order and the date of G4); the page event is the seam where a wave would hang, and the copy spots Spambotten's copies use are the places it would stand.

## 7. Art and frames

The frame list of the Leonardo prompts (batch 3, `/mnt/project-files/leonardo-prompts/batch-3-bosses-64x64.md`) is what this design needs and nothing more: **idle** (two frames), **hurt**, **telegraph** and one state frame per boss (`dazed`, `throttle`, `core`). Stortrollet needs no state frame. The files are named like every foe's: `assets/foes/spr_enemy_boss_beige_idle.png` (128x64), `..._hurt.png`, `..._telegraph.png`, `..._dazed.png`, and `boss_gpu` (`throttle`), `boss_psu` (`core`), `boss_troll`. `BattleArt` takes a pose by name (`BattleArt.boss_pose(id, "telegraph")`) and, until the 64x64 PNGs land, **scales the stage bosses' 32x32 frames x2** (`spr_boss_boss_beige_*`: idle, telegraph, dazed, hurt; GrillForce's `gpu_hot`, `gpu_throttle`; Glödvolt's `psu_core`; Stortrollet's 48x48 x1), so the game is playable with stand-ins and the PNG replaces them with no code change. Glödvolt's capacitors are three 16x16 cells at the copy spots (drawn in the forge; code-drawn rectangles until then). The eight-colour palettes of the prompts are fine for this design.

## 8. Code plan

- `scripts/modes/boss_rules.gd` (`BossRules`, a `RefCounted` base class with no-op hooks) and `boss_beige.gd`, `boss_gpu.gd`, `boss_psu.gd`, `boss_troll.gd`, one file per boss so the builds do not collide. The hooks: `setup(ctx)`, `intro_events()`, `begin_round()`, `intent()`, `refuse(action)`, `player_mult(action)`, `acc_penalty()`, `take_hit(dmg, source, events)`, `after_player(action, events)`, `enemy_turn(events)`, `end_round(events)`, `status()`, `pose()`, `view()`, and three that mark the menu and the policy: `lanes()` (Glödvolt's electrified rows, which the careful policy avoids), `marks()` (the rows shown in gold with a star: the lanes, or Stortrollet's charged Källhänvisning) and `special_ready()` / `saves_focus()` (the policy spends a charge, and keeps FOCUS for it).
- `BattleRules` (`battle_rules.gd`) makes the boss in `setup`, calls the hooks at the seams that exist (`begin_round`, `intent`, `check`, the three places that write `e_hp`, `_enemy_turn`, `_end_round`, `view`, `result`), and gains `trick_intal`, `trick_spam`, `trick_gnall` and `trick_block` (the wild enemies' turns split out, which their own `match enemy_id` now calls, so Stortrollet's page 3 borrows the same code). Nothing for a wild enemy changes.
- `Battle` (`battle.gd`) shows `view.boss`: the page tag, the status line, the pose, the lane marks on the menu rows, the bait icon, the capacitor cells, the "no fleeing" refusal and the result screen of a `clear` and a `fail`.
- `EncounterManager`: `enemy_name_key` maps `boss_x` to `boss_name_x`; the transition line; nothing else, since the `clear` and `fail` outcomes are already read.
- Data: `data/encounters.csv` (four rows), `data/constants.csv` (the `E_BOSS_*` and `BB_*` rows; the prefix is `BB_` because `BOSS_*` is taken by the dormant stage's rows), `locale/sections/boss_*.csv`, `data/assets.csv` (the battle rows).
- Tools: `tools/check_boss.gd` (new, one part per boss and one for the frame), `check_s4`, `check_s5`, `check_s7`, `check_s10`, `check_playthrough`, `balance_sim` and `shoot_battle` follow the rows (the stage checks start the stage with `mode: "stage"` in the plan, so the dormant stage stays tested). The playthrough bot fights a boss with `tools/fight_policy.gd`, whose `careful` Defends on the boss's "!"; V10 retunes the typical run.

## 9. Verify

`check_boss.gd` plays each boss with forced dice: the cycle and the daze, the heat and the throttle, a lane and a forced shock, the bait and a charged hit, the pages, a clear (first and a replay) and a defeat (the refunded items, full HP, no Like cost), the no-flee refusal, the 40-round lock; `balance_sim.gd` and the playthrough bot fight every boss with both policies and report the win rates against the targets of section 3; `smoke_s7_web.cjs` plays one boss battle in the web build; a first-frame screenshot of every boss in the battle (`shoot_battle`) is looked at, with each pose; `check_pages.gd` plays the page changes of two bosses (the dither, the tag, the tunes), and a screenshot of a page change is looked at as well.

## 10. ASSUMED

- A boss defeat is a free retry that also **returns the consumables used in it**. The decision did not say; paying for items in a try where the player is learning the rule would punish learning.
- A boss cannot be fled. The thread is pinned; a defeat costs nothing, so the exit would only add a second way to fail.
- The tier of a boss clear is the HP share left alone, with no round count, because the fights are 11 to 18 rounds long.
- The reward numbers are the stages' (without coins and time); V10 raised the Points to 300 (section 2) after measuring the rank pace with `tools/balance_sim.gd`.
- The existing Special is named Källhänvisning, so the decision's "Källhänvisning breaks Besserwissern's block" becomes **Faktakoll**; Citera and Kylpasta keep their names. The assignment to bosses 1, 2 and 3 follows what each next area throws at the player: Besserwissern and Nvidja's Studs in Grafikkort, the big hits in Kylning, the Intal stacks of Övriga ämnen.
- The Cooler raises GrillForce's steam line instead of slowing the climb (section 3.2); a slower climb changes the length of the cycle, not how much of it is in steam.
- The Special row opens a list only once a second Special is known, so the first hours play as today.
- The consts of the boss rules are `BB_*` rows, not the `BOSS_*` of `GDD-tech.md` section 33, because the dormant stage still reads `BOSS_*`.
- The boss rows keep `level` 1 and the Level tag is the page; the encounter table's `level` column is then unused for bosses.
