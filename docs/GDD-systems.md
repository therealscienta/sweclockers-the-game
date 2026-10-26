# GDD systems chapter (P-02)

Draft for M2 · 2026-10-17 · Inputs: `docs/CONCEPT.md` (approved M1), `docs/CULTURE.md` v0.2, `docs/PLAN.md` v0.8. Every number lives in `data/constants.csv`, the only source. `CODE_NAMES` are its rows; the bracketed value is a copy. Working names are English; Swedish text is P-08's job. Revised 2026-10-17 for the Marknad and Dagens fynd split (Core Block v0.6): sections 6 and 7 and the market constants. Revised 2026-10-20 to the built game (S9): sections 7 and 10.

## 1. Core loop and timing

Loop: Explore, Contribute, Argue, Spend, Run. One area, a forum section, takes about 3 minutes.

| Step | Mode | Time |
|---|---|---|
| Explore | Overworld | 30s walking; a room crosses in 5s (`OW_SPEED` (64px/s)) |
| Contribute | Overworld | `ACTION_SEC_AVG` (17s) per news comment, forum help or Dagens fynd |
| Argue | Battle | `BATTLE_SEC_AVG` (26s) per wild encounter, about 2 per area |
| Spend | Overworld | 15 to 40s in Marknad and the Dagens fynd threads |
| Run | Stage | 60 to 90s clean plus about 15s of retries |

A typical first playthrough takes 19 min (15 fast).

| Mode | Share | Per minute in this mode |
|---|---|---|
| Overworld | 44% (8.6 min) | 22s walking, 5s talk, 9s shop, 24s actions; 32 Likes, 93 Points |
| Battle | 25% (4.8 min) | 2.3 fights; 37 Likes, 67 Points |
| Stage | 31% (6.0 min) | 32 Likes, 154 Points |

| Area | Ends | Likes earned | Points | Rank |
|---|---|---|---|---|
| Startsidan | 2:06 | 66 | 174 | Medlem |
| Marknad and Fyndtrådar | 3:59 | 96 | 236 | Medlem |
| Stationära datorer | 7:10 | 198 | 645 | Veteran |
| Grafikkort | 11:33 | 339 | 1,131 | Entusiast |
| Kylning och överklockning | 15:24 | 478 | 1,542 | Hedersmedlem |
| Övriga ämnen | 19:20 | 644 | 2,041 | Hedersmedlem |

Marknad ends at 3:19 and Fyndtrådar at 3:59; Likes and Points cover both. Rank-ups land at 1:12 (Medlem), 4:28 (Veteran), 8:33 (Entusiast), 14:04 (Hedersmedlem). Legend needs about 160 Points of optional content on top.

**Measured on the build (V10, the 1.0.0 world, 21 Oct).** The tables above are P-02's design model for the old world. `tools/balance_sim.gd` plays the real battle rules, the four boss battles and the rewards over the typical run of `tools/route_model.py` (2,000 careers; 1,640 steps, 12.3 expected wild fights, Nya medlemmen's errand included), and the numbers below replace the M6 pass (PR #143: 1,021 steps, 8.7 fights, boss stages). Three players: **competent** (careful: Defend on the bait's "!", heal items, a Special when FOCUS allows; the best news tone and the right help answer), **average** (the same fighting, but Saklig and the first help answer) and **masher** (Attack-only, Saklig, the first help answer). A boss is tried again after a defeat; after three lost tries the simulated player fights three wild fights in the boss's thread and shops before the next try. Points are the mean at the door of each boss (10th to 90th percentile).

| At the door of | Competent: Points | Rank | Average: Points | Rank | Masher: Points | Rank |
|---|---|---|---|---|---|---|
| Boss 1, Stationära datorer | 478 (448 to 499) | Veteran | 376 (346 to 396) | Veteran | 372 (346 to 389) | Veteran |
| Boss 2, Grafikkort | 1,056 (992 to 1,108) | Entusiast | 920 (881 to 982) | Entusiast | 819 (727 to 897) | Veteran (2.7) |
| Boss 3, Kylning och överklockning | 1,691 (1,582 to 1,793) | Hedersmedlem | 1,485 (1,369 to 1,598) | Hedersmedlem (3.8) | 1,267 (1,151 to 1,385) | Entusiast |
| Boss 4, Övriga ämnen | 2,406 (2,276 to 2,535) | Legend | 2,069 (1,932 to 2,208) | Hedersmedlem (4.1) | 1,807 (1,623 to 1,985) | Hedersmedlem |
| After boss 4 | 2,748 | Legend | 2,390 | Legend (4.9) | 2,148 | Hedersmedlem (4.3) |

What the table says. A competent player meets every boss at the rank it was tuned for (`docs/GDD-bosses.md` section 5) and reaches Legend before the last boss, with 76 Points to spare at the 10th percentile; without the errand's 100 Points the mean is 2,304 at the last door and 83% of competent runs are Legend there (the rest Hedersmedlem), which is why the pay was not set lower. An average player is at the tuned rank for bosses 1 and 2, mostly at it for boss 3 (83%) and one rank below for the last. The competent and average players win every boss on the first try (average: 1.05 tries at boss 3, 1.24 at boss 4). The masher clears boss 1 in 1.6 tries and boss 2 in 4.2, and stops at boss 3 (73% never clear it, 26 tries with the grind) and boss 4 (all of them, as designed: Stortrollet cannot be argued down by hitting). Rewards that got there: `BB_CLEAR_POINTS` 300 (it was 250 and left a competent player a rank short at bosses 3 and 4), `START_LIKES` 30 (20 left the average player 9 Likes short of the Decent Quad-Core at the first Unet shop, and an Attack-only player then needed 8.8 tries for boss 1; with the chip it needs 1.6), and the errand's 30 Likes and 100 Points. `RANK_POINTS_LEGEND` stays 2,200 (Dennis, 21 Oct), `RANK_POINTS_HEDERSMEDLEM` 1,400.

| Per run | Competent | Average | Masher |
|---|---|---|---|
| Wild fights | 11.4 | 11.5 | 11.6 |
| Lost, of the wild fights | 0.6% | 1.1% | 25.8% |
| Runs short of Likes for the Toppklass GPU | 0% | 1.8% (by 2 Likes) | 30.8% (by 25 Likes) |
| Likes earned over the run (gross) | 632 | 532 | not comparable (it grinds at the bosses it cannot clear) |

The masher's wild-fight losses are the one number that moved the wrong way (12.7% in the old world): the roads are longer and a rest is only in the first thread of a town, so an Attack-only player with no heal items meets two or three fights on 60% HP; a defeat costs 25% of Likes (at most 60) and wakes the player at the last Kaffemaskin, never progress. `LVL_HP_STEP` and `LVL_ATK_STEP` stay 0.2 (Dennis, 21 Oct); 0.17 would give 19% and 0.15 16%, and moves nothing at the bosses. `tools/check_playthrough.gd` finishes with the careful policy (6 of 6 seeds, 6 to 10 wild fights because the bot avoids zone tiles, 1,426 to 1,480 steps, no boss lost, Legend with 2,380 to 2,772 Points); with `--policy=attack` it stops at boss 3 like the masher above, which is expected.

## 2. Likes, Points, ranks, health

**Likes** are spendable. *Earned:* battle wins, community actions, stage coins (paid at stage exit on the first clear only), one-time overworld pickups, selling items. *Spent:* Marknad annonser, Dagens fynd posts, Garantibevis. *Lost:* Gnällspiken (1 per undefended hit, returned on a win), Skalpbotten (an item, or `TRICK_SCALPER_LIKES_PCT` (8%) of Likes if you hold none; returned on a win), scam and bot purchases, battle defeat (`DEFEAT_LIKES_PCT` (25%), capped at `DEFEAT_LIKES_CAP` (60)), and the Moderator's ban (S16: `MOD_BAN_LIKES_PCT` (40%), capped at `MOD_BAN_LIKES_CAP` (120); never Points or rank). A new save has `START_LIKES` (30). "Gilla" is the interact verb on boards: you Gilla the post you back.

**Points** only rise and come from the same sources as Likes.

| Rank | Points | Max HP | ATK | DEF | Perk |
|---|---|---|---|---|---|
| Nybörjare | 0 | 30 | 8 | 2 | none |
| Medlem | 100 | 35 | 9 | 2 | haggling |
| Veteran | 300 | 40 | 10 | 3 | +1 bargain annons per Marknad cycle; +1 starting FOCUS in a battle |
| Entusiast | 800 | 45 | 11 | 3 | +5% sell rate; Snabbsvar: the first Item of a battle does not take the turn |
| Hedersmedlem | 1,400 | 50 | 12 | 4 | encounter chance x0.8; Andra chansen: the first missed Attack or Special of a battle is rolled again |
| Legend | 2,200 | 55 | 13 | 4 | Sista ordet: the first hit that would end a battle leaves 1 HP (the stage life of the dormant stages is no longer a perk) |

Max HP = `HP_BASE` (30) + `HP_PER_RANK` (5) x rank; ATK uses `ATK_BASE` (8) and `ATK_PER_RANK` (1); DEF = `DEF_BASE` (2) + floor(rank / `DEF_RANK_STEP` (2)). Gear adds on top. A rank-up heals fully. The perks stack (a rank has its own and those of the ranks below it); the four battle perks are in `docs/GDD-bosses.md` section 5 and the rank-up banner names them.

**Health** is one HP bar in all three modes. Full heals: rank-up, the Kaffemaskin (a free rest point, unlimited, in each area's pinned thread; also cures statuses), the stage door and stage checkpoints. Otherwise only Defend and items heal. At 0 HP in a battle you lose Likes as above and wake at the last Kaffemaskin with full HP. There is no hard game over.

## 3. Encounter flow

1. **Trigger.** Each step onto a zone tile rolls `ENC_CHANCE_STEP` (14%); a zone may scale it 0.4 to 1.5, Hedersmedlem x0.8, a Repel item `REPEL_MULT` (x0.3). No roll for `ENC_COOLDOWN_STEPS` (10) steps after a fight, `ENC_ROOM_GRACE_STEPS` (5) after entering a room, in dialogue, or in safe rooms (flagged `safe`, no zone tiles). After `ENC_PITY_STEPS` (40) zone steps without a fight one is forced. The 1.0.0 map's zones (`docs/WORLD-1.0.md` section 7) give about 12 fights on the typical run. Enemies are never drawn on the overworld.
2. **Transition.** Input lock, flash and "A wild {enemy} appears!" (`ENC_TRANSITION_SEC` (1.2s)). Enemy and level come from the zone's weighted table.
3. **Mode.** `EncounterManager` loads the scene named in the encounter data and passes `{hp, max_hp, likes, points, rank, inventory, equipment, flags}` plus `{mode, enemy_id, level, area}`.
4. **Result.** The mode returns `{outcome, hp, likes_delta, points_delta, items_gained, items_lost, tier}`. Outcomes: win, lose, flee, timeout (battle); clear, fail (stage).
5. **Rewards and return.** Rewards apply once (order: result tier, repeat decay, area multiplier), then autosave, rank-up check, fade back to the same tile and start the cooldown.
6. **Game over.** Battle defeat: Section 2. Stage fail (out of lives): back to the stage door, no Like loss, free retry. Boss stages are entered at fixed doors and never roll.

## 4. Turn-based battle

**Round:** the enemy shows its intent ("!" for special moves), you choose, then both act in speed order. Higher SPD acts first; ties go to you (`SPD_PLAYER` (5)). Enemies hit at `B_ACC_ENEMY` (90%).

| Action | Effect |
|---|---|
| Attack | power 1, hit `B_ACC_ATTACK` (95%), targets the enemy |
| Defend | incoming `B_DEFEND_REDUCTION` (x0.5), heal `B_DEFEND_HEAL_PCT` (10%) of max HP (min 2), FOCUS +`B_FOCUS_GAIN_DEFEND` (2) |
| Special | costs `B_SPECIAL_COST` (3) FOCUS, power `B_SPECIAL_POWER` (x2), hit `B_ACC_SPECIAL` (85%), also removes all spam copies |
| Item | use one consumable; takes the turn. The Voltpryl hits for `VOLT_POWER` (x4) of an Attack, cannot miss or crit, and with `VOLT_BACKFIRE_CHANCE` (25%) backfires instead for `VOLT_BACKFIRE_PCT` (15%) of max HP, never below 1 HP. It is not an Attack or a Special, so Betestrollet's counter and Nvidja's reflect ignore it; AMDÖ's Item heal comes before its hit, so a Voltpryl that kills is a win |

FOCUS starts at `B_FOCUS_START` (3), gains `B_FOCUS_GAIN` (1) per round, caps at `B_FOCUS_MAX` (6). Hold B for `B_FLEE_HOLD_SEC` (1s) to flee (`B_FLEE_CHANCE` (60%), costs the turn, no reward). After `B_TURN_LIMIT` (12) rounds the enemy logs off: no reward, no penalty.

**Damage** = floor(ATK x power x variance x crit x faction x k / (k + DEF)), at least 1, with k = `B_DEF_K` (15) and variance `B_VAR_MIN` (x0.9) to `B_VAR_MAX` (x1.1). A crit (`B_CRIT_CHANCE` (10%), `B_CRIT_MULT` (x1.5)) shows the Toppklass popup; a miss shows Missar målet. Enemy stats at level L: HP x(1 + `LVL_HP_STEP` (20%) x (L-1)), ATK likewise with `LVL_ATK_STEP` (20%), DEF + floor((L-1) / `LVL_DEF_STEP` (3)).

| Enemy | HP | ATK | DEF | SPD | AI (one pattern each) |
|---|---|---|---|---|---|
| Betestrollet | 20 | 5 | 1 | 4 | Two weak hits, then "!". A plain Attack on "!" is countered (`TRICK_BAIT_COUNTER_MULT` (x1.5)). Defend on "!" staggers it: your next Attack `TRICK_BAIT_STAGGER_MULT` (x1.5) |
| Besserwissern | 24 | 5 | 2 | 3 | Hits every turn; from round 2 it blocks the action you used last turn |
| Gnällspiken | 22 | 4 | 2 | 3 | Hits and steals `TRICK_WHINER_STEAL` (1) Like; Gnäll every `TRICK_WHINER_PERIOD` (3) actions: Triggad, no damage |
| Spambotten | 12 | 4 | 0 | 7 | Adds a copy each round (max `TRICK_SPAM_COPY_MAX` (3), 1 HP, ATK `TRICK_SPAM_COPY_ATK` (3)); Attack hits only the original; 3 copies apply Lagg |
| Skalpbotten | 15 | 5 | 1 | 8 | Rounds 1 and 2 it lines up, round `TRICK_SCALPER_STEAL_ROUND` (3) it snatches, then flees. Kill it in three actions to keep or recover the item |
| Intal-fanboy | 26 | 5 | 2 | 4 | Klockfrekvens: +1 stack per action, +`TRICK_INTAL_STACK_DMG` (15%) damage each, max `TRICK_INTAL_STACK_MAX` (5); Defend resets |
| AMDÖ-fanboy | 30 | 4 | 3 | 4 | Heals `TRICK_AMDO_HEAL_PCT` (20%) of its max HP whenever you use an Item |
| Nvidja-fanboy | 26 | 6 | 2 | 5 | Every `TRICK_NVIDJA_PERIOD` (3) actions a "!" raises Exklusiv funktion for `TRICK_NVIDJA_REFLECT_ROUNDS` (2) rounds; a Special then bounces back at full damage |

The player meets Betestrollet as **Fisketrollet** (26 Oct: "bete" alone reads as grazing in Swedish, so the troll fishes with klickbete and the player nappar). The design docs, the checks and the code keep the name Betestrollet and the id `troll_bait`.

**Statuses:** Triggad (id `tilt`, called Tilt until 26 Oct; your hit chance -`TILT_ACC_PENALTY` (30%) for `TILT_ROUNDS` (2) rounds), Lagg (your damage -`LAGG_DAMAGE_PENALTY` (25%) for `LAGG_ROUNDS` (2) rounds), Överklockad (Intal stacks), Studs (Nvidja), Spärrad (Besserwissern's block). All clear when the battle ends.

**Faction triangle** (Should; `TRI_ENABLED` (1)): the Chip slot (CPU or GPU gear) can carry a camp. Intal beats AMDÖ, AMDÖ beats Nvidja, Nvidja beats Intal. Damage in both directions uses `TRI_ADV` (x1.25) when your camp beats theirs and `TRI_DIS` (x0.8) when it loses; same camp or a neutral chip is x1. At Övriga ämnen HP lost per fight is about 30% with the right chip, 45% neutral, 75% with the wrong one. P-04: at least half the chips are neutral.

**Awards in battle:**
- Gear and consumable effect is multiplied by the grade's `GRADE_POWER_*`, from x1.5 (Toppklass) to x0.2 (Undvik: junk, not cursed).
- Result tier from the finishing HP share and rounds: Toppklass (`B_TIER_TOPPKLASS_HP` (80%) HP, at most `B_TIER_TOPPKLASS_ROUNDS` (5) rounds), Utmärkt (`B_TIER_UTMARKT_HP` (60%)), Bra produkt (`B_TIER_BRA_HP` (30%)), else Missar målet. Likes and Points get `RESULT_MULT_*`: x1.5, x1.25, x1, x0.7. Defeat, flee and timeout are Undvik: x0.
- Careful play averages x1.25. Attack-only play wins too, but loses 36 to 56% HP per fight against 23 to 39%.

**Rewards (regular encounters only):** Likes = `E_*_LIKES` x area multiplier x tier x repeat; Points use `E_*_POINTS`. The nth win over one enemy type in one area scales by `REPEAT_DECAY` (x0.8) to the power n-1. Likes never drop below `REPEAT_FLOOR_LIKES` (10%); Points drop to 0 below `REPEAT_POINTS_CUTOFF` (x0.2). Area multipliers are the `AREA_MULT_*` rows (1.0 up to 1.75). Wins also drop a consumable at `DROP_CHANCE` (15%) x repeat.

## 5. Side-scrolling boss stages

Movement: run `ST_RUN_SPEED` (80px/s), accel `ST_ACCEL` (800px/s²), friction `ST_FRICTION` (1000px/s²), air control `ST_AIR_CONTROL` (80%), gravity `ST_GRAVITY` (900px/s²), jump `ST_JUMP_VEL` (320px/s) (3.5 tiles high, 0.71s airtime), early release multiplies upward speed by `ST_JUMP_CUT` (x0.5), fall cap `ST_MAX_FALL` (400px/s), coyote `ST_COYOTE_SEC` (0.08s), jump buffer `ST_JUMP_BUFFER_SEC` (0.1s). Layouts keep gaps at most `ST_MAX_GAP_TILES` (3) tiles and ledges at most `ST_MAX_STEP_TILES` (3).

**Stomp:** landing on an enemy while falling kills it (every stage troll and bot has 1 HP) and bounces you (`ST_STOMP_BOUNCE` (240px/s), or `ST_JUMP_VEL` with jump held).

**Damage** is a share of max HP: contact `ST_CONTACT_PCT` (20%), spike `ST_SPIKE_PCT` (25%), fire `ST_FIRE_PCT` (25%) plus burn (`ST_BURN_PCT_PER_SEC` (4%) per second for `ST_BURN_SEC` (3s)), heat zone `ST_HEAT_ZONE_PCT_PER_SEC` (5%) per second after 1s inside, steam jet `ST_STEAM_PCT` (15%) (1s on, 2s off), boss hit `ST_BOSS_HIT_PCT` (30%). A hit gives `ST_INVULN_SEC` (1.2s) of invulnerability and knockback. Pits cost a life.

**Lives and checkpoints:** `ST_LIVES` (3) lives (Legend +1). Losing one respawns you at the last checkpoint with full HP and drops unbanked coins. Checkpoints bank coins and heal; the boss arena entrance is the last one. Out of lives is a stage fail.

**Like coins:** `ST_COIN_LIKES` (1) Like each, paid at exit on the first clear only; replays pay nothing. First clear also pays `ST*_CLEAR_LIKES`, `ST_CLEAR_POINTS` (180) Points and `ST_TIME_POINTS_PER_SEC` (2) Points per second under par (`ST*_PAR_SEC`, max `ST_TIME_POINTS_MAX` (100)), plus `ST_COIN_POINTS` (1) Point per coin. The battle tier ladder multiplies the clear rewards by hits taken (0, 1, up to 3, more).

| Stage | Tiles | Clean | Par | Coins | Clear Likes | Checkpoints |
|---|---|---|---|---|---|---|
| 1 Beigetornet | 70 | 60s | 75s | 24 | 15 | 1 |
| 2 GrillForce Ugn 9000 | 80 | 70s | 85s | 28 | 20 | 2 |
| 3 Glödvolt 850 | 90 | 80s | 95s | 32 | 25 | 2 |
| 4 Stortrollet | 100 | 90s | 105s | 36 | 35 | 2 |

**Stage enemies** (one stomp each, each telegraphs before acting): Betestrollet pops out within 5 tiles and lunges (`SE_BAIT_LUNGE_SPEED` (60px/s)); Besserwissern walks and throws rulers every `SE_PEDANT_SHOT_SEC` (2.5s); Gnällspiken crawls and its contact drops `SE_WHINER_COIN_LOSS` (3) unbanked coins; Spambotten flies in packs of 3; Skalpbotten darts along the floor and steals `SE_SCALPER_COIN_STEAL` (5) coins, returned if stomped. Each stage's mix follows the Concept Pack.

| Boss | Pattern | Hits |
|---|---|---|
| Beigetornet | Telegraphs, rams the wall, is dazed for `BOSS_BEIGE_DAZE_SEC` (3s); floppy disks fall every `BOSS_BEIGE_DISK_SEC` (2s). Stomp the top fan. | `BOSS_BEIGE_HITS` (3) |
| GrillForce Ugn 9000 | Heat climbs 0 to 100 in `BOSS_GPU_HEAT_RISE_SEC` (6s). Past `BOSS_GPU_VENT_AT` (50) steam jets fire and a shimmer zone covers the centre. At 100 it throttles (blue) for `BOSS_GPU_THROTTLE_SEC` (4s): one stomp resets heat. | `BOSS_GPU_HITS` (3) |
| Glödvolt 850 | Floor lanes spark for `BOSS_PSU_LANE_WARN_SEC` (0.8s), then burn for `BOSS_PSU_LANE_ON_SEC` (1.2s). Stomp `BOSS_PSU_CAPS` (3) capacitors from moving platforms, then the core. | 3 + 1 |
| Stortrollet | Throws a bait coin every `BOSS_TROLL_THROW_SEC` (1.6s); `BOSS_TROLL_UNDVIK_SHARE` (40%) of them are red Undvik coins that hurt. Catch `BOSS_TROLL_CHARGE_LIKES` (3) gold coins to charge one stomp. A bot spam wall sweeps every `BOSS_TROLL_WALL_SEC` (8s). | `BOSS_TROLL_HITS` (3) charged |

## 6. Community actions

Each takes 15 to 30s. Payouts are capped per save.

| | News comment | Dagens fynd | Forum help |
|---|---|---|---|
| Trigger | A news board with one article, in Startsidan and each forum region (`NEWS_MAX_PAYOUTS` (5)) | A Dagens fynd thread in Fyndtrådar; one Gilla per Market cycle, whatever it was on (B and the skip row spend nothing); `DAILY_MAX_PAYOUTS` (6) counts the Gillas that paid Likes, per save | A help thread: one per forum region plus one in Startsidan (`HELP_MAX_REQUESTS` (5)) |
| Choices | A tone: Saklig, Snäll or Syrlig. Each article has one best tone, hinted by its headline | Gilla one of `BOARD_LISTINGS` (4) of the cycle's deal posts, all the shops' own (1 bargain, 1 fake sale, 2 legit), or skip | One of 3 answers; hints come from NPCs and the room |
| Success | Best tone x1 (Syrlig x1.4); other tone: Saklig x0.7, Snäll x0.5 | Gilla the bargain; it is held for you at its price in its thread until you buy it or the next Gilla replaces it | The correct answer |
| Fail | Syrlig on the wrong article: x0 and lose `NEWS_FAIL_LIKES` (4) | Gilla the fake sale (a REA above the normal price): lose `DAILY_FAIL_LIKES` (6). A legit post pays nothing | Wrong: one more try at `HELP_SECOND_TRY_MULT` (x0.5), offering the two tones not yet answered. A tone answered wrong stays tried (it is saved) |
| Reward | `NEWS_LIKES_BASE` (16) Likes and `NEWS_POINTS_BASE` (60) Points x tone | `DAILY_LIKES_BASE` (20) Likes x (1 + `DAILY_RANK_BONUS` (10%) x rank); `DAILY_POINTS_BASE` (60) Points | `HELP_LIKES_BASE` (18) Likes and `HELP_POINTS_BASE` (70) Points x area multiplier; `HELP_TONE_MATCH_MULT` (x1.2) if your tone fits the asker |

A news board pays once, whatever the tone, so the wrong tone's penalty is final (S8). Likes and Points are rounded to whole numbers (16 x 1.4 = 22, 60 x 1.4 = 84, x0.7 = 11 and 42, x0.5 = 8 and 30). In three of the five help threads (S2, D2, O2) the right tone is the asker's, so the x1.2 is paid there; in G2 (asker Syrlig, right Saklig) and K2 (asker Snäll, right Syrlig) it is not, and the answer in the asker's own tone is a wrong one (S8).

## 7. Marknad and Dagens fynd

**Marknad** is the site's second-hand marketplace, an area off the hub: members list used hardware as *annonser*, with seller stars, scams, bots and haggling. **Dagens fynd** are threads in the forum subsection Fyndtrådar, one per parody retailer, where the retailer's clerk posts new-product deals at fixed prices. A retailer sells only its own new goods, each its speciality (Dennis, 24 Oct: processors at Unet, graphics and gaming at Webhallon, cooling and warranties at Eljätten, power and cables at Inkomplett, software and fixes at NetOffNet), never scams and has no bots or members in its thread; no retailer sells in Marknad. Both use `listings.csv`; its `venue` is `marknad` or a retailer id.

**Fair value** of an item instance = the item's base value x `GRADE_PRICE_*` of its true grade: Toppklass x2, Utmärkt x1.5, Bra produkt x1, Missar målet x0.5, Undvik x0.2. `fair_value_likes` in `items.csv` is the grade-neutral base (the price at Bra produkt); its `award` column is the item's grade.

**Listing** (an instance of a `listings.csv` template): `id, template_id, item_id, venue, seller_id, shown_award, true_award, flag, ask, cycle, state`. Ask = fair value x a random draw in the flag's band, rounded. The seller is a `sellers.csv` name in Marknad, otherwise the retailer's clerk.

| Flag | Ask band | Truth | Where |
|---|---|---|---|
| legit | `ASK_LEGIT_MIN` (x0.9) to `ASK_LEGIT_MAX` (x1.15) of fair | as shown | both |
| bargain | `ASK_BARGAIN_MIN` (x0.6) to `ASK_BARGAIN_MAX` (x0.75) | as shown; fixed price | both |
| scam | `ASK_SCAM_MIN` (x0.35) to `ASK_SCAM_MAX` (x0.6) of the shown grade's fair | arrives as Undvik | Marknad |
| bot | `ASK_BOT_RATIO` (x0.9) of the shown grade's fair | nothing ever arrives | Marknad |
| hype (fake sale) | `ASK_HYPE_MIN` (x1.3) to `ASK_HYPE_MAX` (x1.5) of fair | as shown; stays in stock | Dagens fynd |

**Tells:** in Marknad, a price far under the shown grade; a seller with 1 to 2 stars, or 5 stars and 2 sales or fewer; a bot seller with 0 sales and the same name on 3 annonser; text tells in `desc_sv` (P-04). Stars rise `REP_GAIN_PURCHASE` (1) after a delivered purchase; at 5 stars the seller asks `REP_DISCOUNT_5STAR` (5%) less. In Dagens fynd every post is the clerk's and delivers; the trap is the fake sale, a REA or kampanj that costs more than the shop's normal post of the same item, and its text gives it away.

| Retailer | Quirk (staples at 1.0 x fair, plus `DEAL_POSTS_PER_THREAD` (2) other posts per cycle) |
|---|---|
| Unet | Legit posts at 1.0 to 1.15 x fair and the lagerrensning bargain; never a fake sale |
| Webhallon | One legit post per cycle is a flash deal at `FLASH_DEAL_MULT` (x0.75) of its ask. It is drawn among all the thread's legit posts, staples included, so a staple can cost less than its fair value for one cycle |
| Eljätten | Sells the Garantibevis (`WARRANTY_FAIR_VALUE` (12)), a key item. While one is held, every Marknad purchase asks whether to use it; a yes uses it up whatever arrives, and if the item arrives Undvik or never arrives it refunds `WARRANTY_REFUND` (80%) of the price |
| Inkomplett | Every gear piece bought here, bargains included, arrives without its cable and runs at `CABLE_PENALTY` (x0.8) until a Strömkabel is held (fair `CABLE_FAIR_VALUE` (6)); the cashier offers one after the purchase |
| NetOffNet | A purchase brings a Returkvitto: one return per cycle at `RETURN_RATE` (80%) of the price |

**Store reps:** Unet and Webhallon each have a small subsection with a friendly rep NPC (hints on Awards, tells and the Kabel; no shop, no fights), as their real counterparts have official accounts. The other three retailers appear through deal posts only.

**Cycle** (one counter): starts after each boss and after `MARKET_REFRESH_SEC` (300s) of play when you enter Marknad or Fyndtrådar. Marknad shows `MARKET_LISTINGS_PER_CYCLE` (8) annonser, at most 2 per item; cycle 1 always has `MARKET_FIRST_CYCLE_SCAM` (1) Undvik scam; every cycle has a legit consumable; after boss 1 it adds the legit Toppklass GPU and the Undvik decoy for the Crysis gate, both annonser because only members scam. Each retailer thread shows its staples and `DEAL_POSTS_PER_THREAD` other posts: one bargain and one fake sale a cycle, each in a random shop's thread, and the shop's legit posts for the rest. The daily action picks from them.

**Haggle** (Medlem and up, Marknad only): ask for 5%, 10% or 15% off. Chances `HAGGLE_P_5` (80%), `HAGGLE_P_10` (55%), `HAGGLE_P_15` (30%), plus `HAGGLE_TONE_SNALL` (10%) for Snäll or `HAGGLE_TONE_SYRLIG` (-10%) for Syrlig. `HAGGLE_MAX_TRIES` (1) try, spent once a tone is chosen. A haggle that succeeds keeps the annons at the new price, and the player can still walk away from it; a refused one withdraws the annons. Bargains and all Dagens fynd posts cannot be haggled.

**Sell** (at the sell spot in Marknad): the list shows the bag per stack, and a sale takes one unit at a time at `SELL_RATE` (50%) of its fair value at the true grade (a scam's Undvik sells as Undvik), plus `PERK_ENTUSIAST_SELL_BONUS` from Entusiast. Key items are shown dimmed and cannot be sold. The Voltpryl, which Överklockaren sells at its fair value of 20, sells back at 10.

## 8. Konami cheat

Input ↑↑↓↓←→←→ then B, A. A rolling buffer of `KONAMI_BUFFER_LEN` (10) inputs counts directions, `btn_b` and `btn_a`, and clears after `KONAMI_TIMEOUT_SEC` (1s) without input. On a match the final A is swallowed so it cannot select a menu item. It works in the overworld, battle menus and stages, not on title, settings, or while a Marketplace screen or dialogue is open. Effect: `KONAMI_LIKES` (99) Likes (first activation per save), full HP, invincibility toggled (damage becomes 0), a joke message, `flags.cheat_konami = true`. Later activations only toggle invincibility and heal.

## 9. Difficulty curve and gates

Monte Carlo, 1,500 fights per enemy and level, with affordable gear.

| Area | Enemy level | Rank on entry | HP / ATK / DEF | Careful HP lost per fight | Attack-only |
|---|---|---|---|---|---|
| Startsidan | 1 to 2 | Nybörjare | 30 / 8 / 2 | 27% | 48% |
| Marknad | 2 to 3 | Medlem | 35 / 9 / 2 | 29% | 41% |
| Stationära datorer | 3 to 4 | Medlem | 40 / 12 / 3 | 23% | 39% |
| Grafikkort | 5 to 6 | Veteran | 51 / 14 / 4 | 27% | 36% |
| Kylning och överklockning | 7 to 8 | Entusiast | 60 / 17 / 5 | 39% | 56% |
| Övriga ämnen | 9 to 10 | Hedersmedlem | 67 / 18 / 6 | 36% | 55% |

Design target for stage hits per attempt: 2 in stage 1 rising to 5 in stage 4.

**Balance pass (M6, PR #143).** Four numbers and one level pair moved, each for a measured problem: the map's wild fights are level 2 (they were the easiest Toppklass in the game at level 1), Skalpbotten steals in round 3 (at 2 a masher lost about 10% of its fights to it getting away), the Nätagg Stabil 750 gives 14 HP (12 was 3 to 5 HP under the gear this table assumed late on; the simulator sees no change from it, so it is safe), and the Voltpryl hits x4 with a 25% backfire for 15% (at x3, 30% and 20% a backfire cost more than the hit gave; its net Likes stay negative after its 20 Likes price, so it is no farm). The level slope `LVL_HP_STEP` and `LVL_ATK_STEP` stays at 0.2 (Dennis, 21 Oct): a careful player loses almost no fights (0.02 defeats a run), while Attack-only play loses about 27% of the fights in Kylning och överklockning and Övriga ämnen, which a defeat's 25% of Likes pays for, never progress. 0.17 is the first step if real players are stuck. The eight S5 battle rules (GDD-tech section 15) stay as built. Övriga ämnen's level 10 cells are the hardest: Spambotten beats a careful player in about 10% of fights and the Intal-fanboy runs out the round limit in about 18% (no reward, no penalty); they are rare and wait for the M7 play test.

**Gates:** Stationära datorer needs Medlem (`GATE_RANK_STATIONARA`). Grafikkort needs boss 1 cleared and, at Grindvakten, a GPU item whose true grade is Toppklass (`GATE_CRYSIS_GRADE`); the Undvik decoy fails. Kylning och överklockning needs boss 2 cleared and Entusiast (`GATE_RANK_KYLNING`). Övriga ämnen needs boss 3 cleared. Each boss door opens once its area's last room is reached.

## 10. Save data

One slot, `user://save.json`, autosaved after room changes, battles, stage clears and purchases.

| Key | Contents |
|---|---|
| version, playtime_sec | `SAVE_VERSION` (2 since the 1.0.0 world; a save of another version is not kept, GDD-tech section 30); seconds of play |
| likes, points, hp | ints; rank is derived from Points |
| flags | bosses cleared (`boss_<n>`), gates (`crysis_open`), community payouts (`<board id>_done`, `<id>_solved`, `<id>_tried_<tone>`), the Moderator (`mod_warned`, `mod_escaped`), `cheat_konami`, `invincible` |
| rest | the last Kaffemaskin: room, tile and facing |
| position | room id, tile, facing and the ids of the pickups collected |
| inventory | `{stacks, keys}`: at most `INV_SLOTS` (12) stacks `{item_id, grade, qty}` of up to `STACK_MAX` (9), with `nocable` on Inkomplett gear; `keys` is the key items outside the stacks (the Monsterkort, Strömkabel, Garantibevis, and the Returkvitto with `covers`, the purchase it takes back) |
| equipment | `{chip, cooler, psu}`, each `{item_id, grade}` plus `nocable` when it came from Inkomplett |
| market | the cycle and the play seconds and bosses it started at, the cycle of the last return, the cycle's annonser and deal posts, the Dagens fynd ids (`daily`), the sellers' stars and sales, Marknad's bot account, `held` (the Dagens fynd bargain held for you) and `stale` (an old save's deal posts were dropped, so the next visit draws a new cycle) |
| payouts | `{daily, daily_cycle}`: the Dagens fynd Gillas that paid and the cycle of the last Gilla (S8) |
| encounters | the win counter per `area:enemy` (`repeat`) and the Repel steps left |
| quests | the quest log: steps started, done and ticked, the facts and the wins |

`inventory`, `equipment` and `market` are S9's sections. A hand-edited save is read defensively: unknown items, bad grades, empty or oversize stacks and a thirteenth stack are dropped. A stage clear is the flag `boss_<n>`; a chase with the Moderator is never saved.

## 11. Constants and repeat-action audit

`data/constants.csv` has the columns `name,value,unit,notes`; GitHub renders it as a table.

| Repeated action | Result |
|---|---|
| Farm one zone | Likes floor at 10%, about 5 per minute against 33 on the route; Points stop after 8 wins per enemy and area |
| Redo news, help or Dagens fynd | One payout per board or thread; `NEWS_MAX_PAYOUTS` (5), `HELP_MAX_REQUESTS` (5) and `DAILY_MAX_PAYOUTS` (6) per save |
| Buy then sell | Cheapest buy is `MIN_BUY_RATIO` (57%) of fair, best sell `SELL_RATE` (50%) plus the 5% perk, so every loop loses |
| Garantibevis, return, haggle | Always end below the price paid, with the Garantibevis cost counted; a failed haggle withdraws the annons |
| Replay a stage, stall with Defend | Pays nothing |
| Konami | Likes once per save |

ASSUMED:
- Files: `docs/GDD-systems.md` and `data/constants.csv`; `docs/GDD.md` is assembled at M2 from the P-02, P-03, P-04 and P-09 chapters.
- Battle hits and stage hits are a share of max HP. A battle spends the forum HP. A boss stage runs on its own HP, which a checkpoint refills, and returns the forum HP it was handed on a clear and on a fail (S7, settled in the Master plan).
- Gear has three slots (Chip, Cooler, PSU); consumables heal `HEAL_SMALL` (15) or `HEAL_BIG` (30). Both guide P-04.
- The Kaffemaskin is a free rest point in each area's pinned thread (its first room).
- Rank perks, thresholds and the Legend gap are mine, tuned to the Section 1 route.
- The faction triangle works through the Chip slot.
- Words are counted as in P-01: tokens with a letter or digit, whole file.
- Garantibevis: the Eljätten warranty option became a one-use item covering Marknad purchases, since retailers never deliver Undvik and the old option could not pay out. Room placement of Fyndtrådar and the rep subsections is P-03's.
