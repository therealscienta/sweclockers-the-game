# Sweclockers the Game: Master Project Plan

Version 0.25 · 2026-10-19 · Owner: Dennis · PM and Lead Designer: Claude

Changes since v0.24: Dennis's idea of a forum Moderator who chases the player is recorded as a parked design idea, to be refined in a later session. S10 (audio), S11 (title, settings and About), the rest of S8 (Dagens fynd and forum help) and a next P-06 run started on 19 Oct, and Dennis confirmed the bag and Marknad in the Windows build. Earlier, v0.24: S9 (Marknad and the inventory, PR #66) is merged and synced from its hand-over note, checked against main. With it every M3 system is merged, the battle drops are on (`B_DROPS_ENABLED` 1), and S8's Dagens fynd gets `Market.daily_posts()` as its hand-off. S9 also fixed the overworld bag key, which swallowed the Konami code's B. GDD-tech section 18 is S9's. Two open items are added. Earlier, v0.23: S12 (the Konami cheat and debug keys, PR #62) and S13 (build and release, PRs #61 and #64) are merged and synced from their hand-over notes, checked against main, and so is P-06 run 5 (PR #60): all 52 first-priority sprite rows are done. Dennis is not sure the game will use itch.io and asked to go ahead without it for now (19 Oct), so the itch.io page is on hold, not removed: the release pipeline builds and checks a web zip and a Windows zip, and where they are hosted is open (GitHub Pages, a VPS mirror or itch.io all play the web zip). The contest needs no link or hosting (section 1, finding 11). The M3 row, the platform default and decision, the S13 row, the SmartScreen risk and the store page record say so. The version scheme `0.<milestone>.<n>` is settled. GDD-tech gains sections 16 (S13) and 17 (S12). Dennis ran the v0.3.0 Windows zip on his PC (19 Oct), which closes the Windows-run item; the SmartScreen wording is checked too. Four open items are added, one updated and one closed. Earlier, v0.22: S5 (the turn-based battle, PR #58), S7 (the four boss stages, PR #57) and S8's news comment (PR #56) are merged and synced from their hand-over notes, checked against main, together with P-06 run 4 (PR #55): 48 of the 52 first-priority sprite rows are done (rows 37 to 48: the interact prompt, the HUD band pieces and Likes icon, the HP bar, FOCUS pips, the battle menu and plate nine-slices, the intent marker and four effects). All three game modes now run through the `EncounterManager`: the 47 wild rows of `data/encounters.csv` say `battle` and the four boss rows say `stage`. The battle chapter is `docs/GDD-tech.md` section 15, because S8 took 13 and S7 took 14. S5 laid the battle screen out as a list of five menu rows and a message box of 17 columns by 4 lines, so Art Bible section 7 is amended to match. A stage returning the forum HP it was handed is now a settled decision, and `docs/GDD-systems.md` gets three small fixes for it and for S8 (the HP sentence, the `payouts` row and the news payout rule). The hand-offs to S9, S10, S11 and S12 are rewritten, four open items are added and four are updated. S9, S12, S13 and P-06 run 5 started on 19 Oct. Earlier, v0.21: S4 (the `EncounterManager`, PR #52) and S6 (Likes, Points, rank, HP, HUD, save and load, PR #53) are merged and synced from their hand-over notes, checked against main. The manager owns the encounter flow, the perks, the repeat decay and the defeat cost and emits `resolved`; `Session` applies the rewards once through `Profile`; the hand-offs to S5, S7, S8, S9, S11 and S12 are rewritten as the working contract. P-06 runs 2 and 3 (PRs #46 and #51) are merged too: 36 of the 52 first-priority sprite rows are done (rows 13 to 24: the shared tiles, the `ov_hub` and `ov_stationara` tilesets, two battle backdrops and three badges; rows 25 to 36: two more badges, the Likes coin, four item icons, the real bitmap font and four dialogue UI parts). Three open items are added, two are updated, and the Windows run now covers S4 and S6. Earlier: v0.20 synced the S2 overworld (PR #47) and the S3 dialogue and text import (PR #48) from their hand-over notes and checked them against the merged code. S2 owns the wild-encounter roll and the `Main` scene tree, S3 owns the dialogue box on its own CanvasLayer 11, the hand-offs to S4, S6, S8, S9, S10 and S12 are listed under the Phase 4 table, the generated and git-ignored `locale/strings.csv` is documented, and three open items are added. Dennis picked steel for the mascot's overworld tie and trousers (applied in P-06 run 2, PR #46; the portrait keeps dusk), which closes the trousers open item and changes Art Bible section 3. The v0.18 note named the wrong floors: the dusk floors are Startsidan and Fyndtrådar. v0.19 made `README.md` a project record (refreshes at M3, M5 and M7, and the missing licence file is an open item), v0.18 synced the merged P-06 run 1 of 5: 26 PNGs for rows 1 to 12 of `data/assets.csv` (the mascot, Stammisen, five foes, wall, floor and doors), made by `tools/forge.py` (Pillow) from the grids and shape code in `tools/forge_art/`. Runs 2 to 5 finish the 52 P0 rows. Known limit, now an open item: the mascot's dusk trousers vanish on dusk floors in Startsidan and Fyndtrådar. v0.17 synced the finished P-08 text (920 rows, proofreading order by milestone) and closed M0 (the Windows exe ran on Dennis's PC), v0.16 synced the S1 skeleton (Godot 4.7.2.stable pin, keep-stub rule, locale header `key,sv,_context,_max_chars`, `docs/GDD-tech.md`) and the P-08 text layout, v0.15 synced the P-07 music and SFX (11 OGG files and 21 WAV SFX under `assets/audio/`, `loop = true` set in code for S10), v0.14 synced the P-05 Art Bible (64 tileset slots, 320×176 rooms with the HUD over the top wall row, `data/assets.csv`), v0.13 applied the P-03 Marknad split (Fyndtrådar as a seventh area, 19 rooms, reps as the Webhallon and Unet clerks, Marknad 1:13 and Fyndtrådar 0:40 on the route, 10.0 wild fights at 8%), v0.12 drafted the P-04 item and Marketplace content for the Marknad split (`docs/GDD-items.md` and four CSVs in `data/`: 24 items and 40 listing templates, 20 Marknad annonser and 20 Dagens fynd deal posts) with its hand-offs into P-05, P-08 and P-10, raised the systems-chapter cap from 3,000 to 3,300 words because one market became two, and put key items (the two receipts included) and equipped gear outside the 12 inventory stacks, v0.11 split Marknad (the second-hand marketplace) from Dagens fynd (forum threads in Fyndtrådar) with Core Block v0.6 and culture sheet v0.4, v0.10 made the Windows build co-primary and recorded a VPS mirror as a Could, v0.9 synced the P-03 level breakdown and raised the wild-encounter chance to 8%, v0.8 framed the world as the forum itself, v0.7 synced the P-02 defaults, v0.6 added hidden wild encounters and the April Fools jokes.

## 0. Understanding

- Deliver a playable 8-bit game about SweClockers, built with AI, documented, and submitted to the SweClockers × ASUS ProArt P16 contest by Mon 30 Nov 2026.
- Internal submission target: Fri 27 Nov. Today is Sat 17 Oct, so there are 6 weeks and 2 days.
- Genre: top-down overworld that is the forum itself. Trolls, bots and Intel, AMD and Nvidia fanboys met while exploring are fought turn-based. Bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss.
- Playable character is the SweClockers mascot. Likes use the site's thumbs-up icon. Product Awards become item quality grades.
- Dev communication is English. All in-game text is native-level Swedish.
- Four phases as specified. They overlap in the calendar because six weeks leaves no room for strict sequencing.
- Every module prompt in section 9 is built to produce a full result in one turn.

## 1. Competition fit (flags)

Sources: `projekt.sweclockers.com/asus/utmaningen` and `/asus/villkor`, read 2026-10-17.

| # | Finding | Impact | Action |
|---|---|---|---|
| 1 | The winner is picked by public community vote (1 to 13 Dec). The jury only removes obvious errors. | The first minute of play, the write-up, and a trailer decide the vote. | Browser-playable build as the front door, a Windows build next to it, strong hook, trailer, polished write-up. |
| 2 | The entry must be made with AI and must show "what went wrong along the way". | Process is part of the product. | Keep a dev log from day 1 (`docs/LOG.md`). |
| 3 | Report tokens: local vs cloud. Estimates are allowed with a "≈" and a method note. Top 3 must show evidence. | Tokens are reported, not scored. The page states no scoring criterion for them. | Token ledger plus weekly usage screenshots (section 8). |
| 4 | AI work must be done from 16 Oct. Earlier material is allowed if disclosed. | Clean start. | List anything that pre-dates 16 Oct in the write-up. |
| 5 | You must disclose all tools, models, libraries and open-source code, and guarantee the entry is self-made with rights to all material. | Asset provenance matters. | Asset log from day 1 (`docs/ASSETS.md`). Use only own, AI-generated or CC0 assets. |
| 6 | Top 3 get a personal code. It must be inserted in the project (source, commit or about screen) and shown. Evidence is due 15 Dec 23:59. | Small work remains after 30 Nov. | About screen with a code slot. Keep repo and builds alive until 15 Dec. |
| 7 | Entries are accepted 16 Oct to 30 Nov and are editable until voting opens on 1 Dec. The exact cut-off time on 30 Nov is not stated. | Do not rely on late-night submission. | Submit Fri 27 Nov. 28 to 30 Nov is buffer only. |
| 8 | Eligibility: resident in Sweden, aged 16 or over, one entry per person. Staff, sponsors and co-organizers are excluded. | Disqualification risk. | Assumed met per your instruction (section 10). It stays your responsibility. |
| 9 | Entrants grant SweClockers (Geeks AB) and ASUS a free global marketing license. | They may reuse any asset in the entry. | Include nothing you cannot license. |
| 10 | The terms say nothing on use of the SweClockers name or logo. | Unknown. | You decided not to ask the organizer. Use the name and pixel redraws only, never the original files. |
| 11 | No playable link, source or hosting is required. The organizer may ask for earlier versions, working files or a live demo. | The evidence trail matters. | Git history from commit 1. Keep working files. |
| 12 | Mario, Zelda and Pokémon are style references only, and the entry must be self-made. | IP risk. | No copied sprites, names or music. |
| 13 | You supplied the SweClockers mascot, the Likes icon and the Awards badges. All three are SweClockers' own marks, and the originals are low-resolution with backgrounds (mascot 142×142 portrait, Likes icon 52×45, Awards 680×381 photo with five badges). | You guarantee rights and self-made work. The originals are also unusable in a 16-colour pixel game. | Redraw all three as own pixel art (decided). Log the originals as third-party brand marks in `docs/ASSETS.md`. Keep the original files outside the repo and never ship them. You decided not to ask SweClockers, and the terms still make you responsible for rights, so redraws only. |
| 14 | Jokes about real retailers (Webhallen, Inet, Elgiganten, Komplett, NetOnNet), a real PSU brand, overheating Nvidia GPUs, and Intel, AMD and Nvidia fanboys. | Trademark and tone risk. | Parody names only (working names: Intal, AMDÖ, Nvidja, product line GrillForce). The fanboy jokes poke fun at fan tribalism, not at the companies or real people. The PSU article I read (a 2010 test republished as a Throwback Thursday) describes a "burnt electronics" smell, not flames, so treat "burst into flames" as exaggeration for the joke and never state it as fact. Keep the GPU joke generic too, with no real incidents stated as fact. |

Recommended track: "Verktyget du alltid saknat" (tool, plugin or game that didn't exist). All tracks share one vote, so the choice is cosmetic.

## 2. Defaults assumed

All earlier open questions are settled with these defaults (section 10). Override any of them at any time.

| Item | Default | Why |
|---|---|---|
| Engine | Godot, latest stable 4.x, GDScript. Pin the exact version at M0 and never upgrade mid-project. | Free, 2D-first, web export, and scenes and scripts are plain text so AI can edit them. |
| Genre | Hybrid (your decision): top-down overworld, turn-based battles for regular trolls, bots and fanboys, side-scrolling boss stages | Locked. |
| Display | 320×180 viewport in all three modes, 16×16 tiles, overworld rooms of 20×11 tiles (320×176, with the HUD over the top wall row), boss stages up to 100 tiles wide, 16-colour global palette | Integer scaling to 720p and 1080p. One resolution keeps three modes consistent. |
| Scope | 7 areas (see section 3.3), about 15 to 20 minutes first playthrough | Realistic for about 12 h/week only if modes stay data-driven (section 3.1). |
| Platform | Two co-primary builds from one Godot project: web (the front door for voters) and Windows (a zip next to it, the full PC version). Where the web build is hosted is open since 19 Oct: the itch.io page is on hold, and any static host plays the web zip. Both use the Compatibility renderer, so they look the same. The web export is the binding constraint: nothing is designed that it cannot run. A self-hosted VPS mirror or GitHub Pages under its own link is a Could (static files). | A browser link has no install step for voters or the jury. The Windows build gives a native window, fullscreen and saves on disk, at the cost of one more test pass per milestone. |
| Localization | One locale (`sv`), English keys, no Swedish in code | Clean pipeline, easy proofreading. |
| Version control | Git from day 0, private GitHub repo | Evidence trail. |

## 3. Game structure v0.2

### 3.1 Three modes, one engine of rules

| Mode | When it runs | Controls | Build cost | Scope control |
|---|---|---|---|---|
| Overworld (top-down) | Walking through the forum itself: exploration, NPC dialogue, shops, community actions. Enemies are never visible: walking in an encounter zone can trigger a wild encounter. | 4-direction move, interact | Medium | Zelda-style screens, 19 rooms (each a forum thread or page), zones marked in the room layouts |
| Debate battle (turn-based RPG) | Wild encounters with regular trolls, bots and fanboys ("A wild Intal-fanboy appears!") | Menu (Pokémon-style) | Low to medium | Data-driven: 8 enemy types, 4 player actions |
| Side-scroll run (action-platformer) | Boss stages. Forum trolls and bots appear on the way to the boss. | Run, jump, stomp | Medium to high | 4 boss stages (60 to 90 s each), layouts loaded from text files |

Wild encounters work like in Pokémon: zone tiles roll a chance per step (8%), with a 12-step cooldown after a fight and no zones in safe rooms (`docs/GDD-systems.md`). The zones and enemy tables are in `docs/GDD-levels.md`. Boss stages are entered at fixed doors, never by chance.

Architecture rule: an `EncounterManager` loads the mode scene named in the encounter data, passes in the player state and gets back a result (win, lose, rewards). Because mode is data, any encounter can be switched to another mode without code changes. That is the fallback if the platformer slips: boss stages become multi-phase turn-based battles. The wild-encounter roll itself runs in the overworld (S2), which emits `encounter_requested`; `EncounterManager` (S4) listens, runs the mode and calls `encounter_finished()`.

### 3.2 Encounter matrix (settled)

| Encounter | Mode | Why |
|---|---|---|
| Regular trolls (3 types) | Turn-based | Trolls bait you into arguments, which suits a menu duel. |
| Regular bots (2 types) | Turn-based | Same battle system, different tricks (spam, scalping, phishing). |
| Regular fanboys (3 camps: Intal, AMDÖ, Nvidja) | Turn-based | Tribal loyalty duels. Optional faction advantage triangle between the camps, Pokémon-style. |
| Boss 1: Beigetornet (Stationära datorer mini-boss) | Side-scroll | Teaches the mode. Easy. Forum trolls and bots on the way. |
| Boss 2: GrillForce Ugn 9000 (Grafikkort, overheating GPU) | Side-scroll | Heat hazards. The "Kan den köra Crysis?" gate comes right before it. |
| Boss 3: Glödvolt 850 (Kylning och överklockning, burnt PSU) | Side-scroll | Fire hazards and moving platforms. |
| Boss 4: Stortrollet (Övriga ämnen, final troll boss) | Side-scroll | Trolls and bots all the way to the end. |
| Combined-mode boss | Both | Could, only if time allows. |

### 3.3 World (settled)

The whole overworld is the forum itself (Sajten). The hub is the forum index, each area is a forum section except Marknad (the separate second-hand marketplace), and each room is a thread or page of its section. Exits are page turns ("sida 2", inside a thread), section links (from the forum index into a section, and from a thread's last page into the next; walking back is the breadcrumb link) and boss links (into a boss stage). Övriga ämnen adds derail links, crossed doors that loop. The first room of each area is its pinned thread (klistrad tråd) with the Kaffemaskin. Encounter zones sit inside threads, for example as a reply lane of hidden `Z` tiles, and hazard vents (`~`) cost 10% of max HP per step (`OW_HAZARD_PCT`), never below 1 HP. Help posts are the forum-help actions. Post counts are as you gave them.

| Area | Source | Role | Tier |
|---|---|---|---|
| Startsidan (hub) | Forum index (forumöversikt) | Spawn, news board (comment action), guide NPC. 2 rooms. | Must |
| Marknad | Second-hand marketplace, its own site section off the hub | Member listings graded by Awards: fair sellers, scammers and bots. 2 rooms. | Must |
| Fyndtrådar | Forum subsection for Dagens fynd, with the Webhallen and Inet store subsections | The five retailers' deal posts, the Dagens fynd board and friendly rep NPCs for Webhallon and Unet. 3 safe rooms, no wild encounters. | Must |
| Stationära datorer (1,748k) | Forum | Tutorial region: first troll and bot battles, boss 1. 3 rooms. | Must |
| Grafikkort (1,479k) | Forum | "Kan den köra Crysis?" gate, overheating GPU boss (boss 2). 3 rooms. | Must |
| Kylning och överklockning (804k) | Forum | Hot and cold hazards, burnt PSU boss (boss 3). 3 rooms. | Must |
| Övriga ämnen (794k) | Forum | Troll lair, final troll boss (boss 4). 3 rooms. | Must |
| Processorer, moderkort och minnen (997k) | Forum | Circuit-board maze. | Could |
| Modifikationer och egna konstruktioner (782k) | Forum | Case-mod workshop. | Could |

### 3.4 Community actions, Awards, Konami and gags (settled)

| Feature | Design |
|---|---|
| Community actions | News comment, Daily find (spot the real bargain in a Dagens fynd forum thread), forum help. Each is a 15 to 30 s overworld interaction built from dialogue choices, not a separate mini-game. Rewards Likes and Points. |
| Likes | The thumbs-up icon is the currency. In boss stages it is the coin you collect. In-game Swedish: the button is "Gilla", the currency is "upp-tummar". |
| Ranks | Six ranks, lowest to highest: Nybörjare, Medlem, Veteran, Hedersmedlem, Entusiast, Legend. |
| Mascot | Silent. Every dialogue offers three tones (Saklig, Syrlig, Snäll) that change replies and Points. |
| Awards as quality grades | Toppklass (best), Utmärkt, Bra produkt, Missar målet, Undvik (worst). They grade items and Marketplace listings. Missar målet is also the "miss" popup in battle. Undvik is the scam and curse marker. |
| Konami cheat | ↑↑↓↓←→←→BA works in all three modes. Effect: +99 Likes, full health, invincibility toggle, a joke message, and a flag in the save. It also serves as a playtest shortcut. |
| Fanboy camps | Intel, AMD and Nvidia fans as regular enemies, with parody names Intal (blue), AMDÖ (red) and Nvidja (green). Each Must area has at least one camp. Stationära datorer is the Intal vs AMDÖ CPU war, Grafikkort the Nvidja vs AMDÖ GPU war. They never appear in boss stages. |
| Running jokes | Themes only, no real titles, article text or member names: the 2007 April Fools forum section "Vitvaror" (appliances discussed like PC hardware; Could-tier Vitvaror thread per the Concept Pack) and the 2008 "SweCable Wolverine 3000" gold SATA cable (cables as the overlooked bottleneck; parody name). |
| Parody retailers | Unet (Inet), Webhallon (Webhallen), Eljätten (Elgiganten), Inkomplett (Komplett), NetOffNet (NetOnNet). Five clerk NPCs post their deals in the Dagens fynd threads (forum subsection Fyndtrådar), not in Marknad. Webhallon and Unet, the two retailers with official accounts on the real site, also get a small own subsection with a friendly store-rep NPC (help, hints or an errand, never an enemy). The other three appear only through deal posts. |
| Meme gags | "Kan den köra Crysis?" as text only (no logos or art). Overheating GPU boss with a parody brand (working names Nvidja and GrillForce). Burnt PSU boss with a parody brand name. |

## 4. Roadmap

### 4.1 Phase overlap

| Phase | 17-23 Oct | 24-30 Oct | 31 Oct-6 Nov | 7-13 Nov | 14-20 Nov | 21-27 Nov |
|---|---|---|---|---|---|---|
| P1 Pre-Production & Concept | ■ | | | | | |
| P2 GDD | | ■ | patch | | | |
| P3 Asset & Content Pipeline | art spike | Art Bible ■ | ■ | ■ | ■ | final pass |
| P4 Development & Polishing | M0 setup ■ | skeleton ■ | overworld + battle ■ | boss stage + Marknad ■ | content ■ | polish ■ |

### 4.2 Milestones

| ID | Date | Milestone | Exit criteria |
|---|---|---|---|
| M0 | Sun 18 Oct | Kickoff locked | Questions settled (section 10). Private repo cloned (done). Godot project created in the repo and starter docs moved into it. Web export smoke test passes in a browser, and the Windows export runs once. Font shows å ä ö. Mascot redraw test (one 16×16 sprite). Ledger and dev log started. |
| M1 | Fri 23 Oct | Concept Lock (P1 done) | Done 17 Oct: Concept Pack v1 approved (`docs/CONCEPT.md`): lore, core loop, archetypes, encounter matrix, MoSCoW scope. |
| M2 | Fri 30 Oct | GDD v1 + Art Bible (P2 done) | Levels, items, Marketplace, battle and stage rules and numbers done. Palette and sprite spec locked. Walking skeleton runs (move, collide, dialogue box, Swedish string). |
| M3 | Fri 6 Nov | Vertical Slice | Hub + Stationära datorer playable. `EncounterManager` works. One troll fought turn-based start to finish. Likes and Points HUD with save. News comment action. Konami cheat. Web zip and Windows zip built and checked from `main` by `tools/release.sh`, and the Windows zip run on Dennis's PC. README refreshed. ("Web build #1 online" is on hold with the itch.io page since 19 Oct; a link follows if Dennis picks a host.) |
| M4 | Fri 13 Nov | Boss stage mode + Marknad (critical week) | Side-scroll mode with boss 1 playable (trolls and bots as stage enemies). Marknad with member listings and shop, plus the Dagens fynd threads. Three music tracks. If the stage mode is late, boss stages become multi-phase battles (section 3.1). |
| M5 | Fri 20 Nov | Content Complete / Feature Freeze | All 6 Must areas, 4 boss stages, all strings, all sprites (placeholders ≤10%). Title to ending is playable. README status table refreshed. |
| M6 | Wed 25 Nov | Release Candidate | Zero blockers. Swedish proofread. Balance pass. At least 3 external playtests done. Web and Windows builds, both in the playtests. |
| M7 | Fri 27 Nov | Submission | Write-up, 1 to 10 images, optional trailer, token figures and tool list entered. Email confirmation code used. README final links and status. |
| | Sat 28 to Mon 30 Nov | Buffer | Bugfix and entry edits only. |
| | 1 to 13 Dec | Voting | Entry locked from 1 Dec. |
| | by Tue 15 Dec 23:59 | Verification evidence | Personal code inserted and shown. Token evidence delivered. |
| | Thu 17 Dec | Winner announced | |

### 4.3 Weekly cadence

- Monday: Producer check-in (P-00). Output: status, cuts, tasks for the week.
- Friday: milestone gate. If red, apply the cut list (section 6) before starting new work.
- Every session: one line in `docs/LOG.md` and one row in `docs/TOKENS.md`.
- `README.md` is refreshed at M3, M5 and M7 only. Its status table is a dated snapshot, and this plan stays the source of truth.

## 5. Phase detail

### Phase 1: Pre-Production & Concept (17 to 23 Oct)

| Deliverable | Contents | Module | Size cap |
|---|---|---|---|
| Pitch and pillars | 3-sentence pitch, 3 design pillars | P-01 | 150 words |
| Lore | The Site as a pixel-realm, central conflict (community vs trolls and bots), tone, 6 beats mapped to areas | P-01 | 500 words |
| Mechanics outline | Core loop across the three modes, Likes vs Points, health, progression | P-01 | 300 words |
| Character archetypes | Mascot, 8 NPCs (5 parody retailer clerks + 3 others), 3 trolls, 2 bots, 3 fanboy camps, 4 bosses | P-01 | Table |
| Encounter matrix | Regular enemies (trolls, bots, fanboys) turn-based with a trick each, bosses side-scroll with a signature mechanic each | P-01 | Table |
| Scope contract | MoSCoW list | P-01 | Table |
| Title options | 5 options | P-01 | List |

Exit gate: you approve the Concept Pack (M1). The Core Block moves to the next version.

### Phase 2: Game Design Document (24 to 30 Oct)

| Deliverable | Contents | Module | Size cap |
|---|---|---|---|
| Systems chapter | Core loop, Likes and Points, rank ladder, turn-based battle rules (with the optional fanboy faction triangle), boss-stage rules, encounter flow, community actions, Konami cheat, difficulty curve, tunable constants | P-02 (drafted; market rules reworked by P-04) | 3,300 words in `docs/GDD-systems.md` + `data/constants.csv` |
| Marketplace system | Listing data model, fair value vs price, Awards as quality grades, member sellers, bargain, scam and bot listings, haggling, buy and sell, refresh rules | P-02 (drafted; market rules reworked by P-04) | In systems chapter |
| Level breakdown | 19 overworld rooms (ASCII, 20×11), 4 boss stages (ASCII, up to 100×11), battle encounter tables, objectives, gating, NPC and item placement | P-03 (drafted; Marknad split applied) | 4,000 words in `docs/GDD-levels.md` |
| Items | 24 items plus 40 listing templates (20 Marknad annonser, 20 Dagens fynd deal posts), graded by Awards, with a 20-name seller pool and the 22 pickups placed on the level tiles | P-04 (drafted) | `data/items.csv`, `listings.csv`, `sellers.csv`, `pickups.csv` + `docs/GDD-items.md` |
| Technical design | Scene tree, autoloads, `EncounterManager` contract, data formats | P-09 (S1) | 1 page in `docs/GDD.md` |

`docs/GDD.md` is assembled at M2 from `docs/GDD-systems.md`, `docs/GDD-levels.md`, `docs/GDD-items.md` and the P-09 output.

Exit gate: GDD v1 approved (M2). After M2 the GDD changes only through a logged change request.

### Phase 3: Asset & Content Pipeline (art spike 17 Oct, then 24 Oct to 27 Nov)

#### 8-bit art list (145 rows in `data/assets.csv`, 510 drawn frames)

| Group | Count | Spec |
|---|---|---|
| Mascot (player) | 1 character, 3 views | Redrawn from your reference. Overworld 16×16: 4 directions × (idle, 4-frame walk). Side view 16×16: run 4 frames, jump, fall, stomp, hurt. Battle portrait 32×32: idle 2 frames, attack, hurt. The original bitmap is never shipped. |
| NPCs | 8 | 16×16, 2-frame idle. 5 parody retailer clerks, hub guide, 2 others. Eljätten, Inkomplett and NetOffNet have no room tile and double as post avatars. |
| Trolls, bots and fanboys | 8 types | Battle portrait 32×32 each (idle 2 frames, hurt). Fanboy camps are colour-coded: Intal blue, AMDÖ red, Nvidja green. Trolls and bots also get a 16×16 sprite (4-frame walk, hurt) for boss stages. No overworld sprites, since enemies are hidden there. |
| Bosses | 4 | Side-scroll sprites with 2 to 3 attack frames: Stationära mini-boss 32×32, overheating GPU 32×32, burnt PSU 32×32, final troll boss 48×48. |
| Tilesets | 6 overworld + 4 boss-stage | Overworld sets of 64 slots (shared tiles plus decor fill 50 to 59): Hub (serves Startsidan and Fyndtrådar), Marknad, Stationära, Grafikkort, Kylning och överklockning, Övriga. Boss-stage sets of 48 slots reuse region palettes. |
| Battle backdrops | 4 | 320×180, limited colours with dither. |
| Awards | 5 badges | 16×16 pixel redraws without text, plus 32×32 reward versions. |
| Likes | 1 icon + coin spin | 16×16, 4-frame spin for stage pickups. |
| Item icons | 24 | 16×16. |
| Member avatars | 6 | 16×16 generic faces assigned by seller id for Marknad annonser and deal posts. They never reveal the archetype. |
| UI | 1 set | Font with å ä ö Å Ä Ö, dialogue box, battle menu frame, health, Likes and Points HUD, Marketplace screen, menu cursor, title logo. |
| FX | 11 | Hit spark, "+1 Like" popup, pickup glint, enemy poof, door, rank-up, fire, heat shimmer, explosion, cheat-on flash, "Missar målet" popup. |
| Entry art | title screen + 3 screenshots | Used in the contest entry (1 to 10 images). |

#### Music (9 tracks in 11 files, original, 30 to 41 s loops; Victory is a 15.7 s one-shot)

| # | Track | Idea | Tempo |
|---|---|---|---|
| 1 | Title | PC BIOS POST beep as the opening motif, then a heroic pulse lead | 120 |
| 2 | Hub (Startsidan) | Cheerful loop, dial-up modem handshake hidden in the noise channel at the loop point | 110 |
| 3 | Marknad | Bouncy bazaar bass with a cash-register hit | 110 |
| 4 | Hardware regions | Adventurous overworld loop, instrument swap per region (3 files of equal length: Stationära, Grafikkort, Kylning) | 125 |
| 5 | Övriga ämnen | Sneaky minor key, troll lair | 100 |
| 6 | Battle | Driving, urgent turn-based theme | 150 |
| 7 | Boss stage | Fast, bouncy, urgent | 140 |
| 8 | Final boss | Noise-drum driven, all channels | 160 |
| 9 | Victory | 8-bar jingle, plays once | 140 |

SFX (21): Like earned, points tick, hit, hurt, enemy defeated, door, menu move, menu select, buy, sell, error beep, rank-up, dialogue blip, fan whirr, dial-up burst, overheat hiss, jump, stomp, "Missar målet" miss, "Undvik" buzz, cheat-on jingle. The cheat jingle is an original short arpeggio, never the Konami melody.

Production: the Python synth script `tools/chip.py` (P-07) renders WAV masters into `assets/audio/`; music ships as OGG (5.4 MB for 11 files, encoded with ffmpeg and libvorbis) and SFX stay WAV (0.9 MB). Sprites come from `tools/forge.py` (P-06, Pillow, with the grids and shape code in `tools/forge_art/`) or from free pixel editors (Aseprite, LibreSprite, Pixelorama) for hand polish. Both routes are logged in `docs/ASSETS.md`.

#### Swedish localization pipeline

- Single source: `locale/strings.csv`, written per section in `locale/sections/*.csv` and assembled by `python3 tools/check_strings.py --assemble`, with columns `key,sv,_context,_max_chars` (a leading underscore makes Godot skip a column). The assembled `locale/strings.csv` is generated and git-ignored, so a fresh clone must assemble it before Godot imports (`tools/build.sh` does both; on Windows set `PYTHON=python`), or `tr()` returns raw keys. Keys are English `snake_case` with a prefix (`npc_`, `ui_`, `battle_`, `item_`, `enemy_`, `quest_`).
- Godot imports the CSV as a translation. Code never builds Swedish: it reads keys through `Loc.text(key, vars)` and `Loc.plural(prefix, n)` (S3, thin layers over `tr("key")`) and shows them with the `Dialogue` autoload.
- Budget: 920 rows in 16 sections, 4,733 Swedish words (the first plan said about 570 strings). NPC dialogue 289 (hub 39, Marknad 47, Fyndtrådar 73, Stationära datorer 30, Grafikkort 40, Kylning och överklockning 32, Övriga ämnen 28), UI 99, battle 98, boss stage 94, listings 80, items 72, thread titles 63, enemy barks 56, quest log 36, ending 33.
- Fit rule: 8×8 font gives at most 36 characters per line and 3 lines per dialogue box. Characters are printable ASCII plus å ä ö Å Ä Ö, no é.
- Plurals use separate `_one` and `_other` keys. `Loc.plural` picks `_one` for 1 and `_other` for 0 and every other count.
- A run numbered `_1`, `_2`, ... is either boxes read in order (`Dialogue.start`) or variants of which one is picked (`Dialogue.bark`). The key cannot say which, so `_context` does: "box 2 of 5" or "variant 2 of 3".
- Style: du-form, dry tech-forum humour, no literal translations of English memes, no särskrivning (compounds written apart). Särskrivning can still be used on purpose as an enemy gag.
- QA: P-08 drafts. You proofread each section as the native reviewer, in the order the build needs it: `thread_titles`, `ui`, `npc_hub`, `npc_stationara` and `battle` before M3; `items`, `listings`, `npc_marknad`, `npc_fyndtradar` and `boss_stage` before M4; the other sections before M5. A final consistency pass runs at M6.
- Blocker test at M0: the chosen font renders å ä ö Å Ä Ö.

### Phase 4: Development & Polishing (18 Oct to 27 Nov)

| ID | System | Depends on | Milestone | Done when |
|---|---|---|---|---|
| S1 | Project skeleton: folders, `Game` autoload, input map (`btn_a`, `btn_b`, directions), integer-scaled 320×180 viewport, font test, web export smoke test and one Windows export | none | M0 | Empty scene runs in the browser and as a Windows exe with the Swedish test string. Done 18 Oct: the web build passed a Chromium smoke test in the cloud, and Dennis ran the Windows exe (cloud build from main 1603fae) and it works. |
| S2 | Overworld: player, camera, collision, room transitions, interact, encounter zones and the wild-encounter roll (hidden tiles that can trigger a wild encounter) | S1 | M2 | Walk between two rooms and trigger a wild encounter in a zone. Done 18 Oct (PR #47, merged): tile-stepped movement (one 16 px step in 0.25 s), the 19 rooms from `data/rooms/*.txt` with doors, gates, pickups and `~` hazards, and the roll in `EncounterRoller` (no roll for 5 steps after entering a room or 12 after a fight, a forced encounter after 40 zone steps, otherwise 8% × the room's zone scale × `chance_mult`). It emits `encounter_requested` and locks itself until `encounter_finished()`. Checked by `tools/check_s2.gd` (headless) and `tools/smoke_web.cjs` (Chromium walks S1 to S2 and waits for a wild encounter). The Windows export was not run. |
| S3 | Dialogue and localization: dialogue box with typewriter, choices, CSV import. Fill placeholders such as `{n}` and `{item}` with `tr(key).format(...)` and pick `_one` or `_other` plural keys from the count. | S1 | M2 | NPC speaks Swedish from `strings.csv`. Done 18 Oct (PR #48, merged): the `Dialogue` autoload (typewriter at 40 characters per second, choices, the tone prompt, the NPC table `data/dialogues.csv`), the `Loc` text helpers, and the text import wired (`locale/strings.csv` stays generated and git-ignored, and `tools/build.sh` assembles it first). Checked by `tools/check_s3.gd`, `tools/check_s3_overworld.gd` (the dialogue on the real overworld) and `tools/smoke_s3_web.cjs`. The Windows exe was exported but not run. |
| S4 | `EncounterManager`: consume the overworld's `encounter_requested` (the roll is S2's), transition, mode scene by data, result, rewards, return, then call `encounter_finished()` | S2 | M3 | Stub modes swap by changing data only. Done 18 Oct (PR #52, merged): the zone table is `data/encounters.csv` (51 rows: 47 wild, 4 boss), the two stub modes are `scenes/modes/stub_battle.tscn` and `stub_stage.tscn`, and changing a row's `mode` swaps them (checked). The transition is 1.2 s: the ink fades out, a line shows on the covered screen, the mode fades in. Checked by `tools/check_s4.gd` (headless) and `tools/smoke_web.cjs` (Chromium: walk to the S2 lane, the transition line, the stub battle, back on the same tile). The Windows exe builds but was not run. |
| S5 | Turn-based battle for regular trolls and bots: menu, 4 actions, enemy AI, status effects, Awards as outcome tiers, rewards | S3, S4 | M3 | One troll fought, won and lost. Done 19 Oct (PR #58, merged): `scenes/modes/battle.tscn` is the `battle` mode of the 47 wild rows of `data/encounters.csv`. `BattleRules` holds the `docs/GDD-systems.md` section 4 rules with no node in them (every number from `data/constants.csv`), and `Battle` shows them: the plates, a typed message box, a list of five menu rows (Argumentera, Håll god ton, Källhänvisning, Prylar, Lämna tråden), the item list, the flee hold and the result screen. Checked by `tools/check_s5.gd` (headless: a troll is won and lost through the real `EncounterManager`, each enemy's pattern is forced, and 150 fights per enemy and level are simulated) and `tools/smoke_s5_web.cjs` (Chromium plays the same fight with the keyboard). Drops are off until S9 (`B_DROPS_ENABLED`). The Windows exe was exported but not run. |
| S6 | Likes, Points, rank, HUD, save and load | S1 | M3 | Counters change from events and survive reload. Done 18 Oct (PR #53, merged): `Profile` (Likes, Points, rank, HP, flags, gates, perks) and `Save` (`user://save.json`, autosave on events, sections other systems register) are autoloads, `Session` starts a new game or Continues the autosave, and the HUD band shows HP, Likes and Points. Checked by `tools/check_s6.gd` (headless, including a second Godot process that loads what the first wrote) and `tools/smoke_s6_web.cjs` (Chromium reloads the page and the counters and the tile come back from the browser's storage). The Windows exe was not run. |
| S7 | Side-scroll boss stages: movement, stomp, hazards, Like coins, checkpoints, trolls and bots as stage enemies, stage loader from text layouts, 4 bosses | S4 | M4 (boss 1), M5 (bosses 2 to 4) | Boss stage playable start to finish. Done 19 Oct (PR #57, merged): the four stages play from the door to the exit in the real game, B1 Beigetornet, B2 GrillForce Ugn 9000, B3 Glödvolt 850 and B4 Stortrollet, as the `stage` mode of the four `boss` rows. Movement, stomp, hazards (spikes, fire, steam jets, heat zones, floor lanes), Like coins that checkpoints bank, lives, five stage enemies, the four boss patterns and the clear and fail cards are in, and the layouts are `data/stages/b1.txt` to `b4.txt`. Checked by `tools/check_s7.gd` (headless, six parts: a bot plays each stage from the door to the exit, and 25 deliberate rule breaks are all caught) and `tools/smoke_s7_web.cjs` (Chromium starts each stage and walks into its arena). Nothing in S7 is left for M4 or M5 except the art (code-drawn placeholder until P-06) and the audio (not connected until S10). The Windows exe was not run. |
| S8 | Community actions: news comment, Daily find, forum help | S3, S6 | M3 (news), M4, M5 | Each takes under 30 s and pays out. News comment done 18 Oct (PR #56, merged): `Community` (`scripts/community.gd`, a node `Main` adds, not an autoload) runs the five news boards (headline, article, tone, comment, reaction, payout) and pays through `Profile`. `data/news.csv` ties each board to its text and best tone, and a board pays once whatever the tone, with the flag `<board id>_done` as the record. A reader who waits for every box takes about 10 s (limit 30 s). Checked by `tools/check_s8.gd` (headless, real key presses on the real overworld) and `tools/smoke_s8_web.cjs` (Chromium: comment, reload, new game). Dagens fynd and forum help are still open for M4 and M5. The Windows exe was exported but not run. |
| S9 | Marketplace and inventory: member listings, Award grades, buy, sell, haggle | S3, S6, items | M4 | Buy and sell a listing, scam listing penalises. Done 19 Oct (PR #66, merged): the bag (`Inventory`: 12 stacks of 9, key items outside the stacks, three gear slots, the gear bonus handed to `Profile`), `Market` (the cycle, 8 annonser, the five deal threads, buy, haggle, sell, Garantibevis, Returkvitto), `Trade` (every flow on the overworld, a node like `Community`) and `TradeScreen` (list above a card) work end to end. A scam listing delivers an Undvik, the seller keeps their stars, and a Garantibevis pays 80% back. Grindvakten steps aside once the true Toppklass GPU is shown. Checked by `tools/check_s9.gd` (headless: data, bag, the cycle over 60 seeds, 2,000-try haggle rates, real key presses on the real overworld, and the Konami B) and `tools/smoke_s9_web.cjs` (Chromium plays the same flows, reloads and finds bag, market and the open gate again). The Windows exe builds but was not run. |
| S10 | Audio manager: music crossfade, SFX pool. Set `loop = true` on music streams in code (all but Victory) and swap Hardware variants at the same playback position. | S1 | M4 | Music switches cleanly between modes. |
| S11 | Title with Continue and New game, settings, About screen with contest code slot | S1 | M5 | Continue loads the autosave and puts the player back on their tile. Code constant visible in About. |
| S12 | Konami cheat and debug shortcuts | S2 | M3 | Sequence triggers in overworld, battle and stage. Done 19 Oct (PR #62, merged): `Cheat` (`scripts/cheat.gd`, a node `Main` adds before the `Session`) takes the code in the overworld when it is not locked or fading, in a battle's menus and in a running stage. The first code per save pays 99 Likes, every code fills HP and flips invincibility, and the final A is swallowed. The flash plays P-06's `spr_fx_cheat_flash_burst.png`. The debug keys F2 to F9 (`DebugKeys`, `scripts/debug_keys.gd`) exist only in a debug build or with `?debug` (desktop: `-- --debug`). Checked by `tools/check_s12.gd` (headless, six parts) and `tools/smoke_s12_web.cjs` (Chromium: the code in all three modes). The Windows exe was not run. |
| S13 | Build and release: web and Windows export presets, a web zip and a Windows zip, version stamp (the itch.io upload is on hold since 19 Oct) | S1 | M3 onward | Every milestone has a checked web zip and Windows zip. Done 19 Oct for the pipeline (PRs #61 and #64, merged): `tools/release.sh` goes from a clean commit to `build/release/` with the web zip (`index.html` at the root, 15 MB), the Windows zip (one exe, 41 MB), `SHA256.txt` and `BUILD.txt`. The version stamp (`config/version` `0.<milestone>.<n>`, now `0.3.0`; `data/build_info.cfg`; `Game.version_string()` in the Windows title bar and the first console line) is in, and `tools/itch_push.sh` is ready if itch.io is used. Checked by `tools/check_s13.gd`, `tools/pack_release.py`, `tools/smoke_release_web.cjs` (the unpacked web zip in a cross-origin 960×540 iframe) and `tools/smoke_windows_wine.sh` (the exe boots, draws, saves and shows the stamp under Wine). Dennis ran the Windows zip built from `main` a7e3a36 (v0.3.0, with S12) on his PC on 19 Oct: SmartScreen warned as expected, and wild encounters, fights, quit and continue all work. The M3 build is cut from `main` once S9 merges. |

#### Hand-offs from S2 to S13

- **Encounters (S4).** Done. `Main` calls `EncounterManager.attach(overworld, ModeHost, Fade)`, which connects `Overworld.encounter_requested({kind, zone_id | stage_id, room, area})` to `start(encounter)`. The manager picks a weighted row of `data/encounters.csv` for the zone (room ids, with D2 and G2 split into `w` and `e` at `split_x`) or the stage (`B1` to `B4`), runs the mode, and unlocks the overworld through `encounter_finished()`. The roll itself stays S2's. `Dialogue` unlocks the overworld `DIALOGUE_LOCK_SEC` (0.15 s) after its last box, and the manager waits for an open dialogue to close before it fades back.
- **Rewards and HP (S4, S6).** A mode only reports `{outcome, hp, likes_delta, points_delta, items_gained, items_lost, tier}` and never touches `Profile`. The manager adds the enemy's base Likes and Points times the tier, the repeat decay and the area, takes `DEFEAT_LIKES_PCT` (at most `DEFEAT_LIKES_CAP`) on a defeat, and emits `resolved(plan, result, rewards)` once, with the screen covered. `Session` gives it `player_state` and applies the rewards once: HP, then Likes and Points, `boss_N` when a boss plan is cleared, `wake_at_rest()` on a defeat (the last Kaffemaskin, full HP), an autosave. Handlers must not await. Items in a result are ignored until S9. Since S9, `Session._on_resolved` hands `items_gained` and `items_lost` to `Inventory.apply_result` first (before HP, because a gear heal can change the ceiling), and `Session._player_state` passes `inventory` and `equipment`. `hazard_stepped` costs HP through `Profile.hazard` (`OW_HAZARD_PCT`, at least 1, never the last HP).
- **Perks and gates (S4, S6).** Done. The manager owns `chance_mult` (Entusiast ×0.8 from rank index 4, Repel ×0.3 for `REPEL_STEPS` steps through `use_repel()`); `Session` calls `refresh_chance()` and `refresh_gates()` on every `standing_changed`. `Overworld.gate_check` is `Profile.gate_check`: atoms joined by `+` in a door's `gate` (`boss:N`, `rank:GATE_RANK_*`).
- **Save (S6).** Done. `Save` writes `user://save.json` with `position` (the overworld snapshot), `rest` (the last Kaffemaskin tile) at the top level, and the sections other systems register with `Save.register(section, collect, apply)`. `apply` gets `null` when the file has no such key and must reset. `encounters` holds the win counters and the Repel steps. `Dialogue.flags` is `Profile.flags`, one dictionary that is never replaced. Steps since the last fight are not saved, so a load starts with the room grace. Likes, Points, HP and flags change only through `Profile`, and the disk is only `Save`.
- **Battle (S5).** Done. The 47 wild rows of `data/encounters.csv` say `battle`. The scene root implements `begin(ctx)` and emits `finished(result)`. `ctx` is `{hp, max_hp, likes, points, rank, inventory, equipment, flags, kind, zone_id, room, area, mode, enemy_id, level, repeat_mult}` plus `atk` and `def`. The enemy's stats are the constants `E_<ENEMY>_*` (`troll_bait` is `E_TROLL_BAIT_HP`) and its name is `enemy_<x>_name`. `outcome` is `win`, `lose`, `flee` or `timeout` and `tier` is `toppklass`, `utmarkt`, `bra` or `missar`. The result also carries `rounds`, `drop` and `drop_full`, and `items_lost` and `items_gained` are lists of `{item_id, grade, qty}`. The battle reports only its own deltas (Gnällspiken steals and returns), owns the drop roll (`DROP_CHANCE` × `ctx.repeat_mult`) and closes its own dialogue before it emits `finished`. The rules S5 had to interpret are listed as ASSUMED in `docs/GDD-tech.md` section 15.
- **Boss stages (S7).** Done. The four `boss` rows say `stage`. `ctx` has `stage_id` instead of the zone, enemy and level. `outcome` is `clear` or `fail`, and `Session._on_resolved` sets `boss_N` on a clear. A clear pays exactly the `likes_delta` and `points_delta` the stage reports (one Like per coin on the first clear, plus the time bonus, because the manager does not track first clears), and a fail pays and costs nothing. A stage returns the forum HP it was handed, on a clear and on a fail: its own HP, which a checkpoint refills, is for the run only, and a rank-up from the clear heals fully as always. The stage works out its lives from `ctx.rank` (`ST_LIVES` plus `PERK_LEGEND_LIVES` at Legend, the same rule as `Profile.stage_lives()`, which a mode must not call), owns its camera since the overworld camera is off while a mode runs, never touches `Profile`, and reads one shared flag, `invincible`. The player comes back on the boss link tile, and `Session` hides the HUD for the whole encounter.
- **Community actions and shops (S8, S9).** The news half is done (S8). `Community` has `begin(overworld)`, `comment_on(board_id)`, `is_done(board_id)`, `worth(board_id, tone)` and the signal `commented`. A board pays in one frame right after the tone is chosen (one autosave), and the record is the flag `<board id>_done`. Dagens fynd and forum help follow the same pattern: a method on `Community`, a table under `data/`, a flag per finished thread, and rows in `data/dialogues.csv` with a `when` on flags for the NPC lines that depend on it (the `..._after_news` rows exist for S1 only: P-08 wrote no after-news text for D1 and O1, and the `..._after_help` rows are open). Call `Dialogue.say` and `ask_tone` back to back with nothing slow between them, or the box closes and reopens. Use `Profile.add_likes`, `add_points`, `spend_likes` and `set_flag`. S9 is done: `Inventory`, `Market` and `Trade` are nodes `Main` adds before `Session`, they register `inventory`, `equipment` and `market` with `Save.register` (not `payouts`), `Profile.set_gear` takes the gear bonus, and `B_DROPS_ENABLED` is 1. Every Marknad and bag screen sets `Overworld.locked` while open and joins the group `modal_screen`, which hides the HUD. Anyone who gives B a meaning on the overworld leaves the Konami code's last B alone (`Konami.awaiting_final()`). For S8's Dagens fynd: `Market.daily_posts()` returns the cycle's four retailer posts (1 bargain, 1 bot, 2 legit, the kind in `flag`) and `Market.cycle_started(cycle)` says when they change; the Gilla payout and the `fynd` board are S8's, and the posts hold no Likes of their own (`Market.buy` has the retailer purchase rules). For S10: `Trade.bought(listing_id, result)`, `Trade.sold(result)`, `Trade.gate_opened`, `Market.cycle_started(cycle)` and `Inventory.changed`. A new game resets all three save sections (S11).
- **Title screen (S11).** `Session.continue_game()` and `Session.new_game()`, `Save.has_save()`, `Save.delete()` and `Save.error` (`MISSING`, `CORRUPT`, `NEWER`) for the `ui_save_corrupt` notice. Until then `Main` continues the autosave, and `?new_game` in the URL (desktop: `-- --new-game`) starts over. The stage's `stage_clears` (first-clear flag, best time and best tier per stage) is not saved, because nothing reads it before the menu and the first-clear flag is already `boss_N` in `Profile.flags`. Saving it is `Save.register("stage_clears", ...)` plus a few lines in `Stage.rewards()` and `_clear()`.
- **Konami cheat and debug (S12).** The buffer ignores input while `Dialogue.active` is set. `EncounterManager.start({...})` runs an encounter by hand, and keys such as `mode`, `enemy_id`, `level`, `stub_outcome` and `stub_tier` win over the table. `Profile.set_flag("invincible")` makes the HUD show `Odödlig`, `"cheat_konami"` marks the activation, and `Profile.add_likes(KONAMI_LIKES)` pays the first one. `invincible` makes the player unhittable in a battle and stops hits (not pits) in a stage. A debug `EncounterManager.start({..., "mode": "battle", "enemy_id": ..., "level": ...})` runs any enemy: `seed` fixes the dice and `fast` skips typing and waits. In the browser `?test_hooks` adds `sweclockersTest.battle(enemy, level, withItems)`, `.stage(id, "arena")` and `.stageState()`. `Dialogue.active` is true for the whole news comment, so the buffer ignores input during it. Done (S12): the mode contract has four optional hooks (`cheat_ready`, `cheat_applied`, `cheat_say`, `cheat_spot`; a mode that keeps its own HP needs `cheat_applied`), `EncounterManager.mode_node` is the running mode scene, and a screen that opens inside a game without locking the overworld or holding a dialogue calls `get_tree().call_group(&"cheat", "block", &"<reason>")` and `unblock` (S9 for Marknad screens, S11 for a settings overlay). `Cheat`, `DebugKeys` and `Community` go in before the `Session`, which stays `Main`'s last child (`check_s6` relies on it). S10 connects `Cheat.activated(first, invincible)` to `cheat_on.wav`.
- **Build and release (S13).** Bump `config/version` (`0.<milestone>.<n>`, `1.0.0` for the submitted build) in the change before a release, and cut it with `tools/release.sh` from a clean commit; files named `-dirty` are never uploaded. A data file the game reads at run time with no import goes into `include_filter` of both presets, and `check_s13` fails when one does not. Set the window title with `get_window().title`. S11 shows `Game.version_string()` on the title screen and owns the fullscreen toggle in the settings, which nothing has yet.
- **Audio (S10).** Connect `Dialogue.blip` to the dialogue blip SFX. `Battle.event_played(event)` fires as each battle event starts, and `event.fx` is the sound key (`player_hit`, `player_special`, `player_miss`, `player_hit_back`, `enemy_hit`, `enemy_miss`, `enemy_special`, `enemy_heal`, `enemy_out`, `enemy_flee`, `defend`, `heal`, `item`, `steal`, `flee_ok`, `flee_fail`, `player_out`, `refused`). `Stage.sfx(sound)` emits names that are real files of `assets/audio/sfx` (`hit`, `hurt`, `like_earned`, `enemy_defeated`, `door`, `error`, `fan_whirr`, `overheat_hiss`), and the music ids (`boss_stage`, `final_boss`) are in `data/stages.csv`. Nothing plays any of it yet, and nothing plays at the encounter transition either.
- **Scene tree.** S2 owns `Main`: `ModeHost` (the current mode), `Ui` (CanvasLayer 10, with the `Hud` band) and `Fade` (CanvasLayer 100, the ink fade). The S1 test screen moved to `scenes/dev/s1_test.tscn`. The dialogue box is not under `Ui`: the `Dialogue` autoload owns it on its own CanvasLayer 11, above the HUD and below the Fade, so no mode or scene wires it. `Session` and `Community` are plain nodes that `Main` adds, not autoloads.
- **Data and export.** S2 added `data/rooms.csv`, `doors.csv`, `objects.csv` and the 19 grids in `data/rooms/*.txt`, S4 added `data/encounters.csv`, S5 one row of `data/constants.csv` (`B_DROPS_ENABLED`), S7 `data/stages.csv`, `data/stage_movers.csv`, `data/stage_tips.csv`, the four layouts `data/stages/b1.txt` to `b4.txt` and 48 constants rows (`ST_*`, `SE_*`, `BOSS_*`), and S8 `data/news.csv`. `data/constants.csv` has 373 rows now, and each CSV has its keep stub. Godot exports only imported resources, so both export presets list `data/rooms/*.txt` and `data/stages/*.txt` in `include_filter`. Any later folder of data files that Godot does not import needs the same entry in both presets.

Polish list (M6): juice (screen shake, particles on +Like), difficulty tuning, Swedish proofread, controller option if time allows, 3 external playtests, performance and audio-latency check in the browser and on Windows.

## 6. Risks and cut list

| Risk | Mitigation |
|---|---|
| Three game modes is the biggest scope risk | Modes are data-driven scenes behind `EncounterManager`. Build overworld and battle first (M3), boss stages second (M4). Fallback: boss stages become multi-phase battles. Community actions are dialogue, not mini-games. Status 19 Oct: the overworld, the battle and the four boss stages all run through the manager and are checked by headless tests and web smoke tests, but nobody has played them by hand yet. |
| Scope creep | MoSCoW from P-01. Feature freeze at M5. Change requests logged. |
| Sprite quality from code-generated art | Art spike at M0 with the mascot. Fallback: AI image tool plus manual cleanup, or a CC0 pack (license logged). |
| SweClockers marks (mascot, Likes icon, Awards) | Redraw as own pixel art, log originals as third-party, keep originals outside the repo, never ship them. |
| Real brand jokes | Parody names only. Never state invented facts about real companies. |
| Swedish text quality | You proofread each section (920 rows, about 4,700 words). Style guide and glossary in `locale/README.md`. |
| Usage limits hit mid-project | Ledger, percentage budget, one-shot modules (section 8). |
| Godot web export surprises | Test every milestone build in a browser, not just the editor. Known traps are handled in P-09 (audio start, Esc and fullscreen, saves). |
| Windows exe flagged by SmartScreen or antivirus (unsigned) | The web build stays the front door. The download page carries a short Swedish how-to for the warning (P-08 wrote it for itch.io, on hold since 19 Oct; it moves to whichever page hosts the zip). If the Windows export misbehaves, ship web only, since no design depends on it. |
| Illness or time loss | Internal deadline Fri 27 Nov, buffer 28 to 30 Nov. |
| Weekly hours (12 assumed) | Under 8 h/week, drop to 2 boss stages and 3 regions. |

Cut order if behind (first cut first):

1. Could regions (Processorer, moderkort och minnen; Modifikationer och egna konstruktioner) are never built
2. Controller support
3. Boss stages from 4 to 3 (drop the Stationära mini-boss)
4. Music from 9 tracks to 5
5. Combined-mode boss
6. Kylning och överklockning merges into Grafikkort (PSU boss moves there)
7. Boss stages replaced by multi-phase battles (full fallback)

Never cut: Swedish text pass, web build, write-up, dev log, About screen with code slot, Konami cheat.

## 7. Repo and evidence files

Repo: private GitHub repo `therealscienta/sweclockers-the-game`, cloned at `C:\Users\Logan\Documents\Code\sweclockers_the_game\sweclockers-the-game`. Open Claude Code inside that folder. The files below live in the clone. The original SweClockers images and your Q&A notes stay one level up, outside the repo.

| File | Purpose |
|---|---|
| `CLAUDE.md` | Core Block plus coding conventions. Claude Code reads it automatically, so you never paste the Core Block again for code work. |
| `README.md` | The repo front page: what the game is, status snapshot, how to build and play, AI use and rights. Refreshed at M3, M5 and M7; `docs/PLAN.md` is the source of truth for status. Its Play section waits for Dennis's choice of host. |
| `docs/GDD-systems.md` | Systems chapter from P-02 (rules, economy, gates, difficulty curve). |
| `docs/GDD-levels.md` | Level breakdown from P-03: 19 rooms, 4 boss stages, wild encounter table, hand-offs to P-04, P-05 and P-08. |
| `docs/GDD-items.md` | Items and market chapter from P-04: file formats, Marknad and Dagens fynd rules, pickups, checks run, hand-offs to P-03, P-05, P-08, P-09 and P-10. |
| `docs/ART-BIBLE.md` | Art Bible from P-05: palette, tech spec, sprite, tileset and UI spec. P-06 takes the palette and section 2 as input. |
| `data/assets.csv` | Master asset list from P-05, 145 rows (`id,type,size,frames,area,priority,description`). P-06 takes 12 rows per run in file order, mascot first. |
| `assets/audio/`, `tools/chip.py` | Music (11 OGG files), 21 SFX (WAV), `manifest.csv` with lengths and loop points, and the synth script that renders them (P-07). |
| `tools/forge.py`, `tools/forge_art/` | The sprite forge from P-06: text grids and shape code render to PNG under `assets/characters`, `assets/foes`, `assets/tiles`, `assets/backdrops`, `assets/items`, `assets/ui` (the font included) and `assets/fx`, checked against the Art Bible and `data/assets.csv`, with a contact sheet in `tools/forge_review/`. Runs 1 to 5 are done: all 52 first-priority rows. The second-priority rows (from row 53, `swec_side` first) are next. |
| `docs/GDD-tech.md` | Technical design chapter from P-09 (S1, extended for S2 to S9, S12 and S13): engine pin, folders, display and font, input, autoloads, the scene tree, the `EncounterManager` (section 7), data formats, the overworld and its signals (section 10), the text and dialogue contract (section 11), profile, save, HUD and gates (section 12), community actions (section 13), boss stages (section 14), the battle (section 15), build and release (section 16), the Konami cheat and debug keys (section 17), Marknad, the bag and the trade flows (section 18), how to verify each system. `docs/GDD.md` takes it at M2. |
| `locale/sections/`, `locale/README.md`, `tools/check_strings.py` | In-game text per section, its rules and glossary, and the checker that assembles `locale/strings.csv` (P-08). The assembled file is generated and git-ignored. |
| `docs/STORE-PAGE-SV.md` | The Swedish itch.io page text with the Windows warning how-to (P-08, for P-11). On hold with the itch.io page since 19 Oct; the warning how-to is reused on whatever page hosts the zip. |
| `docs/RELEASE.md` | How to cut a release with `tools/release.sh`, check the Windows zip by hand, and set up a page if one is wanted (S13). Hosting is open. |
| `data/constants.csv` | Every tunable number (name, value, unit, notes). The code reads it. |
| `data/items.csv`, `data/listings.csv`, `data/sellers.csv`, `data/pickups.csv` | Content tables from P-04: 24 items, 40 listing templates (20 Marknad annonser, 20 deal posts), 20 seller names, 22 pickups. The code reads them. |
| `data/rooms.csv`, `data/doors.csv`, `data/objects.csv`, `data/rooms/*.txt` | Overworld tables from S2: the 19 rooms (area, safe flag, zone scale, split column, hazard), the doors with their gates, the objects, and the 19 room grids copied from `docs/GDD-levels.md`. The code reads them. |
| `data/encounters.csv` | The zone table from S4 (`id,kind,enemy_id,weight,level,mode`): 47 wild rows (mode `battle`) and 4 boss rows (mode `stage`). The `mode` column picks the mode scene; `stub_battle` and `stub_stage` stay as test modes. |
| `data/dialogues.csv` | The NPC dialogue table from S3 (`id,when,kind,speaker,text,sets,notes`): rows for the seven characters you can talk to, with flag conditions. S8 and S9 add rows. |
| `data/news.csv` | The five news boards from S8 (`id,best_tone,headline,text,notes`). |
| `data/stages.csv`, `data/stages/b1.txt` to `b4.txt`, `data/stage_movers.csv`, `data/stage_tips.csv` | The boss stages from S7: per-stage settings with the boss, tileset, music id and enemy order, the four text layouts, the moving platforms and the tips on the bark line. The layouts are not imported, so `data/stages/*.txt` is in `include_filter` of both export presets. |
| `scenes/`, `scripts/` | The game code: `scenes/main.tscn` (S2), `scenes/modes/` and `scripts/modes/` (overworld, room data, encounter roller, art lookup, the battle in `battle*.gd` and the boss stage in `stage*.gd`), `scripts/autoload/` (`Game`, `Dialogue`, `EncounterManager`, `Profile`, `Save`), `scripts/session.gd` (starts a game and applies rewards) and `scripts/community.gd` (the news comment), both plain nodes that `Main` adds, `scripts/modes/stub_mode.gd` with the two stub scenes, `scripts/loc.gd`, `scenes/ui/` and `scripts/ui/` (the dialogue box, the HUD, the HP bar and the stage HUD), and `scenes/dev/` for demo screens that are not part of the game. |
| `tools/check_s1.gd`, `tools/check_s2.gd`, `tools/check_s3.gd`, `tools/check_s3_overworld.gd`, `tools/check_s4.gd`, `tools/check_s5.gd`, `tools/check_s6.gd`, `tools/check_s7.gd`, `tools/check_s8.gd`, `tools/check_s9.gd`, `tools/check_s12.gd`, `tools/check_s13.gd`, `tools/check_all.sh`, `tools/stage_bot.gd`, `tools/smoke_web.cjs`, `tools/smoke_s3_web.cjs`, `tools/smoke_s5_web.cjs`, `tools/smoke_s6_web.cjs`, `tools/smoke_s7_web.cjs`, `tools/smoke_s8_web.cjs`, `tools/smoke_s9_web.cjs`, `tools/smoke_s12_web.cjs` | Headless checks (each prints a PASS line; `check_s7.gd` takes one part as an argument, about 90 s for all) and the Chromium smoke tests that play the web export. `check_all.sh` runs every `tools/check_*.gd`, `check_strings.py` and `forge.py --check`, so a new check needs no registration. `stage_bot.gd` is the look-ahead player that `check_s7.gd` uses. |
| `tools/release.sh`, `tools/pack_release.py`, `tools/itch_push.sh`, `tools/smoke_release_web.cjs`, `tools/smoke_windows_wine.sh` | The release pipeline from S13: checks, both exports, the two zips with checksums, and the play tests of the packed web zip and the exe under Wine. `itch_push.sh` pushes both zips with butler if itch.io is used. |
| `docs/GDD.md` | Approved design, assembled at M2 from the chapter files. |
| `docs/CULTURE.md` | Culture sheet (section 9). |
| `docs/LOG.md` | One entry per session: date, module, what I tried, what went wrong, fix, lesson. Feeds the contest write-up. |
| `docs/TOKENS.md` | Token ledger. |
| `docs/ASSETS.md` | Every asset: source, tool or model, license. |
| `evidence/` | Weekly screenshots of usage and billing pages. Git-ignored because screenshots may show account details. |

## 8. Token strategy

Purpose: stay inside your own usage limits and keep a clean record for the contest report. The contest reports tokens; it does not state that fewer tokens score higher, so never trade quality for a lower count.

### 8.1 Rules

| # | Rule | How |
|---|---|---|
| 1 | One module, one chat, one deliverable | Start a fresh chat per module. After delivery allow one correction round, then close. |
| 2 | Context block first | Every prompt starts with the same Core Block. Add the culture sheet only to P-04, P-05 and P-08 (P-01 has run). |
| 3 | Output contracts | Fixed format (table, CSV, one script), word cap, "no preamble, no recap". |
| 4 | No questions mid-run | Missing input means pick a default and list it under `ASSUMED:`. You fix it in the correction round. |
| 5 | Batch, do not iterate | Ask for all 24 items or 120 strings in one go, not one at a time. |
| 6 | Deltas, not rewrites | Revisions return changed rows or changed functions only. |
| 7 | Files are memory | Chats read `docs/` instead of being re-briefed. Code work runs in Claude Code inside the repo, where `CLAUDE.md` replaces the Core Block. In chat, paste only the failing function and the error. |
| 8 | Model routing | Use your strongest model for P-02, P-03, architecture (S1, S4) and hard bugs. Use a mid-tier model, or your local model, for item tables, boilerplate and first-draft strings. Do one top-tier polish pass on Swedish strings. |
| 9 | Stop at good enough | Each module has an acceptance checklist in section 9. Done means checklist passed. |

### 8.2 Budget (share of your total AI usage until 27 Nov)

| Bucket | Share |
|---|---|
| P1 Concept | 8% |
| P2 GDD | 12% |
| P3 Assets and content | 22% |
| P4 Development | 40% |
| Entry write-up | 6% |
| Reserve | 12% |

Review the shares in each Monday check-in. If a bucket is 80% spent before its milestone, apply the cut list.

### 8.3 Ledger (`docs/TOKENS.md`)

| Date | Module | Tool | Model | Local tokens | Cloud tokens | Method | Outcome |
|---|---|---|---|---|---|---|---|
| | | chat / Claude Code / local | | | ≈ if estimated | counter / estimate | |

- For subscriptions without a token counter, estimate and mark "≈". The submission page provides an estimation prompt. Use it, and describe the method in two lines.
- Local tools (Ollama, LM Studio) show their own counts. Tools without tokens (image generators) are named, not counted.
- Every Friday take a screenshot of the usage page and save it to `evidence/`. Top-3 entries must show usage records, and these are hard to rebuild later.

## 9. Module prompts

How to use:

1. Copy the whole code block into a new chat (or Claude Code for P-09).
2. Replace each `<<PASTE: ...>>` with the named input.
3. Send. Review against the acceptance line. Allow one correction round.

Whenever the Core Block changes, every prompt below must carry the new text. Ask me in this thread and I will reissue the prompts.

### Culture sheet v0.4 (paste into P-04, P-05, P-08)

```
CULTURE SHEET v0.4 (from Dennis, 2026-10-17; extend as more comes to mind). Changes since v0.3: Dagens fynd sits in the forum subsection Fyndtrådar, and Webhallen and Inet have official accounts on the site. Earlier: v0.3 made Marknad the second-hand marketplace and its own site section, and Daily finds forum threads; v0.2 added Swedish words for Likes, in-game name of Daily finds, rank names, two April Fools jokes, the world is the forum.
Mascot: "swec-gubben", a bald man with round glasses and a tie. Playable character.
Likes: the site's thumbs-up icon is the "likes" button. Game currency and boss-stage coin. Swedish: the site's button is "Gilla"; the in-game currency noun is "upp-tummar" (Dennis's choice).
Product Awards (review verdict badges): Toppklass (orange star), Utmärkt (blue double thumbs-up), Bra produkt (black thumbs-up), Missar målet (target, arrow misses the bullseye), Undvik (red thumbs-down). Used as item and listing quality grades.
Forum sections by post count: Stationära datorer (1,748k), Grafikkort (1,479k), Processorer, moderkort och minnen (997k), Kylning och överklockning av processorer (804k), Modifikationer och egna konstruktioner (782k), Övriga ämnen (794k). Used as game regions.
Marknad: SweClockers' second-hand marketplace, its own section of the site like the forum or the articles, where members list used hardware (Dennis, 2026-10-17).
Daily finds: several threads in the forum about good deals on new products from retail stores, mostly large Swedish tech retailers. Parody names used in the game: Unet (Inet), Webhallon (Webhallen), Eljätten (Elgiganten), Inkomplett (Komplett), NetOffNet (NetOnNet). In-game name: "Dagens fynd" (Dennis's choice, confirmed), a subsection of the forum called "Fyndtrådar". The parody retailers appear in these deal threads, not in Marknad.
Store accounts: some retailers are registered users of SweClockers and answer questions, mainly in their own subsections. Only Webhallen and Inet do (Dennis, 2026-10-17). In the game their parody names Webhallon and Unet may have a friendly store-rep NPC; no real account names, and nothing claimed about what the real accounts say.
Memes and jokes: "Kan den köra Crysis?" (text only, no logos). A power supply from a Swedish PSU brand that gave off a burnt-electronics smell in a SweClockers roast test (use a parody brand name, never claim real fire). Overheating Nvidia GPUs as a running gag (use a parody brand, working names Nvidja and GrillForce; no real incidents stated as fact). Intel, AMD and Nvidia fanboys as regular enemies (parody names Intal, AMDÖ, Nvidja; poke fun at fan tribalism, not at the companies or real people). Konami code ↑↑↓↓←→←→BA as a built-in cheat.
Running joke: the archived 2007 April Fools forum section "Aprilskämt 2007: Vitvaror" (white goods: stoves, fridges, washing machines and more), where appliances are discussed like PC hardware (Dennis, 2026-10-17). Use the theme only: no real thread titles or member names.
Running joke: the 2008 April Fools news item "SweClockers lanserar SweCable Wolverine 3000" (a fake exclusive SATA cable with gold conductors, "objective tests" and a 1,499 SEK price; cables as the overlooked bottleneck) (Dennis, 2026-10-17). Use the theme with a parody name and no article text.
World: the game map is the forum of the site itself (Dennis, 2026-10-17). Working mapping: the hub is the forum index, each area is a forum section except Marknad, which is its own site section off the hub, each screen is a thread or page in it, and Swedish text uses forum words (tråd, sida, inlägg, klistrad tråd; annons for a Marknad listing), never "rum".
Ranks, lowest to highest: Nybörjare, Medlem, Veteran, Hedersmedlem, Entusiast, Legend.
Unknown, mark [CHECK]: other running jokes beyond the above. Never use real staff or member names.
```

### Core Block v0.6 (already included in every prompt)

```
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
```

### P-00 Producer check-in (weekly, Mondays)

```
ROLE: Project manager for an indie game with a hard deadline.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
MILESTONES: M0 18 Oct kickoff | M1 23 Oct concept lock (done 17 Oct) | M2 30 Oct GDD + skeleton | M3 6 Nov vertical slice (overworld + battle) | M4 13 Nov boss stage + Marknad | M5 20 Nov feature freeze | M6 25 Nov release candidate | M7 27 Nov submit | hard deadline 30 Nov.
CUT ORDER: Could regions never built, controller, boss stages 4 to 3, music 9 to 5 tracks, combined-mode boss, Kylning merged into Grafikkort, boss stages replaced by multi-phase battles. Never cut: Swedish pass, web build, write-up, dev log, About screen, Konami cheat.
INPUT: <<PASTE: today's date; what was done and not done since last check-in; share of token budget used; open blockers>>
TASK: Status per milestone (green/amber/red), top 3 risks, cuts required now, plan for the coming week (max 8 tasks, each tagged with a module ID P-01 to P-11), token forecast.
OUTPUT: One response, max 250 words, one status table plus bullets.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: Dates and cuts are concrete; every task has an owner module.
```

### P-01 Lore, Archetype and Encounter Designer (Phase 1, done: see `docs/CONCEPT.md`)

```
ROLE: Lead narrative and game designer for 8-bit indie games.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: Culture sheet v0.4 plus anything you added>>
TASK: Produce Concept Pack v1:
1. Pitch (3 sentences) and 3 design pillars.
2. Lore: the Site as a pixel-realm, central conflict, tone, 6 lore beats mapped to Startsidan, Marknad, Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen.
3. Core loop in 5 steps across overworld, battle and stage; how Likes and Points differ; what hurts the player; how rank progression feels; how the mascot is characterised (silent with dialogue choices, or voiced).
4. Archetype table for: the mascot, 8 NPCs (must include the 5 parody retailer clerks Unet, Webhallon, Eljätten, Inkomplett, NetOffNet), 3 troll types, 2 bot types, 3 fanboy camps (Intel, AMD, Nvidia fans; parody names Intal, AMDÖ, Nvidja), 4 bosses (Stationära datorer mini-boss, overheating-GPU boss with a parody brand, burnt-PSU boss with a parody brand, final troll boss). Columns: id, English working name, Swedish display name, role, personality, signature behaviour, visual hook (max 10 words), one sample Swedish line.
5. Encounter matrix: each regular troll, bot and fanboy camp is fought turn-based (give each a battle trick); each boss is a side-scroll stage with trolls and bots as stage enemies (give each boss a signature mechanic and hazard).
6. Gags: where "Kan den köra Crysis?", the overheating GPU and the Konami cheat appear (one line each).
7. MoSCoW scope table.
8. Five title options.
Fictional characters only. Do not make claims about real SweClockers staff, members or companies. Use [CHECK] where the culture sheet is silent.
OUTPUT: Markdown, max 1,600 words, tables for items 4, 5 and 7.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: All 21 characters present; each area has at least one lore beat; every boss has a signature mechanic; Swedish lines read like a native wrote them.
```

### P-02 Systems Designer (Phase 2: mechanics and Marketplace rules; drafted in `docs/GDD-systems.md`)

```
ROLE: Senior systems and economy designer for 2D action-adventure and RPG games.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: docs/CONCEPT.md (approved Concept Pack v1)>>
TASK: Write the GDD systems chapter:
1. Core loop with timings per minute of play across the three modes.
2. Likes (in-game Swedish: Gilla for the button, upp-tummar for the currency): how earned, spent, lost. Points and the 6-rank ladder Nybörjare, Medlem, Veteran, Hedersmedlem, Entusiast, Legend, with thresholds. Player health.
3. Encounter flow: wild-encounter trigger in zones (chance per step, cooldown after a fight, safe rooms, no visible enemies), transition, mode, result, rewards, return, game over.
4. Turn-based battle: turn order, 4 player actions (attack, defend or heal, special, item), damage formula, status effects, how Awards grades affect outcomes, enemy AI per troll, bot and fanboy type, an optional faction advantage triangle between the three fanboy camps (Pokemon-style type chart), rewards (regular encounters only).
5. Side-scrolling boss stages (4): movement constants (speed, jump height, gravity), stomp, hazards, Like coins, checkpoints, lives, stage length 60 to 90 s, how trolls and bots behave as stage enemies, and one boss pattern each (Stationära mini-boss, overheating GPU with heat hazards, burnt PSU with fire, final troll boss).
6. Community actions as 15 to 30 s overworld dialogue-choice interactions: news comment, Daily find (spot the real bargain), forum help. For each: trigger, choices, success and fail, reward formula.
7. Marketplace: listing data model, fair value vs asking price, Awards as quality grades with initial multipliers (Toppklass 2.0, Utmärkt 1.5, Bra produkt 1.0, Missar målet 0.5, Undvik 0.2), member sellers (the parody retailers post deals in Dagens fynd forum threads, not in Marknad), bargain, scam and bot listing flags, haggling, buy and sell, seller reputation, refresh rules, exploit protection.
8. Konami cheat (↑↑↓↓←→←→BA): input buffer rules, effect (+99 Likes, full health, invincibility toggle, joke message, save flag), where it works.
9. Difficulty curve across the 6 areas with fights (Fyndtrådar has none).
10. Save data contents.
11. Constants table with name, value, unit, notes. Also output the same table as CSV (`constants.csv`).
OUTPUT: Markdown, max 3,300 words plus the CSV block. Numbers must be concrete and internally consistent.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: A programmer can implement every system from this text without asking questions; the economy cannot be broken by repeating one action.
```

### P-03 Level Designer (Phase 2: level breakdown; drafted in `docs/GDD-levels.md`)

```
ROLE: Level designer for top-down 8-bit adventures and side-scrolling platformers.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: Concept Pack v1 (lore beats, archetypes, encounter matrix) and `docs/GDD-systems.md` (movement constants, enemy levels, gates, community actions)>>
TASK: Level breakdown.
A. Overworld, 19 rooms: Startsidan 2, Marknad 2, Fyndtrådar 3, Stationära datorer 3, Grafikkort 3, Kylning och överklockning 3, Övriga ämnen 3. Fyndtrådar is the pinned Dagens fynd thread with the five deal posts plus the Webhallon and Unet rep subsections: all safe, no wild zones, reps give hints only. Per area: purpose, objective chain, gating, estimated playtime, teaching beat. Every room is a thread or page of its forum section: give it a Swedish forum-style thread title, make exits links or page turns ("sida 2"), and make the first room of each area its pinned thread (klistrad tråd). Per room: wild encounter zones (zone tiles, enemy table with weights, trigger chance; enemies are never visible; all turn-based), NPC placement, item and reward placement, community action placement, exits. Then one ASCII layout per room at exactly 20 columns x 11 rows (1 character = one 16x16 tile). Legend: # wall, . floor, D door, N npc, Z encounter zone (floor tile where wild encounters can trigger; no visible enemy), I item, A community action, S shop, B boss, K Kaffemaskin (free rest point), ~ hazard.
B. Side-scroll boss stages, 4: Stationära datorer (mini-boss, tutorial), Grafikkort (overheating GPU), Kylning och överklockning (burnt PSU), Övriga ämnen (final troll boss). Per stage: theme, new hazard, which trolls and bots appear, boss pattern, length 60 to 90 s, checkpoint count. Then one ASCII layout per stage, 11 rows high and up to 100 columns wide. Legend: # solid, = one-way platform, ^ spike, F fire, o Like coin, b troll or bot spawn, C checkpoint, P start, X exit, . air.
C. Wild encounter table: area, zone, enemy (trolls, bots, fanboy camps; each Must area except Fyndtrådar has at least one camp, Grafikkort is the Nvidja vs AMDÖ GPU war, Stationära datorer the Intal vs AMDÖ CPU war), weight, level, reward.
D. Rules from the systems chapter: flag each room `safe` (no zone tiles) or not; in non-safe rooms about 25% of floor tiles are Z (`ENC_ZONE_SHARE`); every area's first room has a Kaffemaskin; use each area's enemy level range and the gates in section 9 of `docs/GDD-systems.md` (Stationära datorer needs Medlem; Grafikkort needs boss 1 and a Toppklass GPU at Grindvakten; Kylning och överklockning needs boss 2 and Hedersmedlem; Övriga ämnen needs boss 3); in boss stages keep gaps at most 3 tiles and ledges at most 3 tiles high (`ST_MAX_GAP_TILES`, `ST_MAX_STEP_TILES`).
Total playtime about 15 to 20 minutes.
OUTPUT: Markdown, max 4,000 words including layouts. One table per area, layouts in code blocks.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: All 19 rooms have a 20x11 layout; all 4 stages have layouts of 11 rows; every door and exit connects to a defined room or stage; each area introduces exactly one new idea; zone share is about 25% in non-safe rooms; every stage gap and ledge is within the jump limits.
```

### P-04 Item and Marketplace Content Designer (Phase 2: items; drafted in `docs/GDD-items.md`)

```
ROLE: Content designer for RPG-style item and shop systems.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: Culture sheet v0.4; `docs/GDD-systems.md` with `data/constants.csv` (Marketplace rules); `docs/GDD-levels.md` section 7 (pickups, Crysis-gate items); Concept Pack archetypes>>
TASK: Output two CSV files.
1. `items.csv`: 24 items (6 consumables, 8 gear and upgrades with a PC-hardware theme, 4 key items, 6 collectibles or junk). Columns: id, name_en, name_sv, type, effect, fair_value_likes, award (toppklass/utmarkt/bra_produkt/missar_malet/undvik), rarity, source, icon_description (max 8 words). Swedish names max 20 characters. Use parody names, never real trademarks.
2. `listings.csv`: 40 listing templates, 20 member annonser in Marknad and 20 deal posts in Dagens fynd (4 per retailer). Columns: id, title_sv, desc_sv (one line, max 36 characters), item_id, venue (marknad/unet/webhallon/eljatten/inkomplett/netoffnet), price_multiplier_min, price_multiplier_max, seller_archetype, flag (legit/bargain/scam/bot), hidden_award. Plus a pool of 20 fictional seller names.
Retailers post fixed-price deals and spam bots, never scams; scams and member bots live in Marknad. Spread the 22 one-time overworld pickups (5 collectibles, 17 consumables) over your item ids. After boss 1, Marknad lists a legit Toppklass GPU and an Undvik decoy GPU, both member annonser; Grindvakten checks the true grade.
Swedish must be native-level, dry and tech-literate. Numbers must follow the constants table. `fair_value_likes` is the grade-neutral base price (the price at Bra produkt); the `award` column sets the true grade and its multiplier (Toppklass x2, Utmärkt x1.5, Bra produkt x1, Missar målet x0.5, Undvik x0.2). For example, a key-item GPU with fair_value_likes 55 costs 110 at Toppklass. Include a legit Toppklass GPU for the Grafikkort gate and an Undvik decoy GPU in Marknad. Gear has three slots (Chip, Cooler, PSU); the Chip slot can carry a fanboy camp for the faction triangle.
OUTPUT: Two CSV code blocks and the seller name list. No prose.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: Every listing's item_id exists in items.csv; at least 10 scam or bot listings with clear tells a player can learn to spot (for example a hidden Undvik award); each retailer has 4 deal posts and Marknad has 20 annonser; the Toppklass GPU and the Undvik decoy exist and differ only in hidden award.
```

### P-05 Art Director (Phase 3: art bible and asset list; drafted in `docs/ART-BIBLE.md`)

```
ROLE: Pixel art director for 8-bit games.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: Culture sheet v0.4; Concept Pack archetypes; `docs/GDD-levels.md` (areas and moods; section 7 lists the new overworld and stage tiles; `Z` has no sprite); `data/items.csv` (its `icon_description` column is the item icon list). Attach swec-gubben.png if the chat allows images, as visual reference only>>
TASK: Produce the Art Bible:
1. 16-colour palette (hex, role per colour) plus one accent shift per area.
2. Tech spec: sprite sizes, frame counts, animation fps, outline rule, max 3 shading tones, naming `spr_<type>_<id>_<anim>.png`, atlas layout.
3. Mascot redraw spec: 3 views (overworld 16x16, side-view 16x16, battle portrait 32x32) built from the traits bald head with side tufts, round glasses, wide smile, white shirt, dark tie. Describe each frame in words. The original bitmap is never used.
4. Awards and Likes: pixel redesign of the 5 badges and the thumbs-up icon at 16x16, no text.
5. Master asset list as a file, `data/assets.csv` (145 rows would break the word cap): id, type, size, frames, area, priority (P0 vertical slice / P1 / P2), description (max 15 words). Cover: mascot, 8 NPCs, 8 regular enemies (3 trolls, 2 bots, 3 fanboy camps; one 32x32 battle portrait each; trolls and bots also get a 16x16 sprite for boss stages, fanboys do not; no enemy sprites on the overworld because enemies are hidden there), 4 bosses (32x32, final 48x48), 6 overworld tilesets (forum UI made walkable: post frames, quote boxes, pager buttons, avatar slots, in each section's colours; Fyndtrådar reuses the Startsidan set), 4 boss-stage tilesets, 4 battle backdrops, 5 awards, Likes coin, 24 item icons, UI set, 11 FX.
6. Font spec that supports å ä ö Å Ä Ö, 8x8 cell.
7. UI layout in ASCII for HUD, dialogue box, battle screen, Marketplace screen, title.
8. Five do and don't rules.
OUTPUT: Markdown, max 3,000 words, plus the asset list as the file `data/assets.csv`, not a CSV block.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: Colours are distinct and readable on every area background; every asset in the level and item inputs appears in the list; the mascot is recognisable at 16x16.
```

### P-06 Sprite Forge (Phase 3: sprite generation, max 12 per run, mascot first; runs 1 to 5 drafted in `tools/forge.py`, all 52 first-priority rows)

```
ROLE: Pixel artist who works in code.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: palette and tech spec from the Art Bible; the asset rows to produce (max 12)>>
TASK: Write one Python 3 script (Pillow only). Define each sprite as a list of strings, one character per pixel, with a character-to-palette map. Render each sprite to PNG using the naming spec, assemble per-asset sprite sheets for animations, and render one contact sheet at 8x scale for review. Design for readability at 16x16: bold silhouette, 1 px outline, at most 4 palette colours plus transparent per sprite, animation frames that differ clearly.
OUTPUT: The script only, in one code block, max 500 lines. No prose.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end as a code comment.
ACCEPTANCE: `python3 tools/forge.py --run N` writes that run's PNGs plus the contact sheet, `--check` fails if a PNG differs from a fresh render, and all colours come from the palette.
```

### P-07 Chiptune Composer (Phase 3: music and SFX; drafted in `tools/chip.py`)

```
ROLE: Chiptune composer and audio programmer.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: the music table and SFX list from the plan (section 5, Phase 3), or the subset to produce>>
TASK: Write one Python 3 script (numpy plus standard-library `wave`). Implement a small 4-channel synth (2 pulse channels with selectable duty, 1 triangle, 1 noise) and a pattern sequencer. Define each track as text patterns with key, tempo and motif per the table. Render each track as a seamless loop, 44.1 kHz, 16-bit mono WAV, 30 to 60 s. Render the SFX list from parameter dictionaries (frequency sweep, envelope, duty, noise mix). Melodies must be original and must not quote any existing game, including the Konami theme.
OUTPUT: The script only, in one code block, max 600 lines. No prose.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end as a code comment.
ACCEPTANCE: `python tools/chip.py --ogg` writes the music as OGG and one WAV per SFX; tracks loop without a click.
```

### P-08 Swedish Script Writer (Phase 3: in-game text)

```
ROLE: Native Swedish game writer with a tech-forum background.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: Culture sheet v0.4; Concept Pack archetypes (names, personalities); thread titles, board headlines and link labels from `docs/GDD-levels.md` (working English; Stammisen also speaks in D1 and O1 as the hint NPC); names and working Swedish text from `data/items.csv`, `data/listings.csv` and `data/sellers.csv`; list of existing keys for continuity; SECTION to write, e.g. thread_titles / npc_hub / npc_marknad / npc_stationara / npc_grafikkort / npc_kylning / npc_ovriga / battle / boss_stage / ui / enemy_barks / quest_log / ending>>
TASK: Write `strings.csv` rows for SECTION. Columns: key,sv,_context,_max_chars. Rules:
- Keys are English snake_case with the section prefix.
- Native-level Swedish, du-form, dry tech-forum humour, no literal translations of English memes, no särskrivning (except as a deliberate enemy gag), correct å ä ö.
- Max 36 characters per line, max 3 lines per box (use \n). Keep every row within max_chars.
- The world is the forum: use forum words (tråd, sida, inlägg, svar, klistrad tråd), never "rum" for a map screen.
- Plurals as separate _one and _other keys.
- A numbered run (_1, _2, ...) gets _context "box N of M" (read in order) or "variant N of M" (one is picked).
- Repeating barks get 2 to 3 variants.
- Retailer clerks speak in character using the parody names. No real member or staff names. Do not invent site jargon: if the culture sheet is silent, avoid it.
- Maximum 120 rows.
OUTPUT: One CSV code block, then one line "CHECK: <row count>, <rows over max_chars: none or list>".
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: Zero rows over max_chars; every NPC from the input speaks in a distinct voice; native reviewer would change fewer than 10% of rows.
```

### P-09 Systems Programmer (Phase 4: Godot code; run in Claude Code inside the repo)

```
ROLE: Senior Godot 4 GDScript engineer for 2D games.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: one system row from the plan's Phase 4 table (S1 to S13); the GDD excerpt for it; output of `tree` for the project; names of existing autoloads, signals and groups>>
If you have repo access: read CLAUDE.md, docs/GDD.md and the existing scripts first, write files directly, and reply with a summary of max 10 lines instead of printing code.
TASK: Implement the system in Godot 4.x GDScript.
- Typed GDScript, signals for decoupling, data loaded from CSV or JSON (constants.csv, items.csv, listings.csv), no hardcoded Swedish (use tr("key")).
- Modes are scenes loaded by EncounterManager, which passes in player state and receives a result dictionary. No mode may reference another mode directly.
- Pixel-perfect rendering: integer scaling, no texture filtering.
- Must run in both the web export and the Windows export from one project: no threads, no native extensions, Compatibility renderer, saves through `user://` only.
- Web traps: audio starts only after the first key press (the title screen takes it), and Esc leaves browser fullscreen (pause also on Enter and P).
- Give each file a header comment `# res://path`. Provide the exact scene tree and node settings as a numbered checklist, plus a small test scene script.
OUTPUT: File list, then each file in full, then a 5-line "How to verify" checklist. Max 600 lines of code.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: The "Done when" cell of the system's row is demonstrably true after following the checklist.
```

### P-10 QA and Balance Analyst (Phase 4: polish)

```
ROLE: QA lead and game balance analyst.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: raw playtest notes and bug list; current constants.csv; open retune items from section 10; days left until the next milestone>>
TASK:
1. Bug table: id, severity (blocker/major/minor), repro steps, suspected system (S1 to S13), fix owner module.
2. Balance changes: constant name, old value, new value, reason. Only change what the notes support.
3. The 10 highest-value fixes for the next 48 hours, ordered.
4. Cut recommendation, following the plan's cut order, if the remaining days cannot cover the blockers and majors.
OUTPUT: Markdown, max 800 words, tables only plus a numbered list.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: Every blocker has a repro and an owner; no balance change without a stated reason.
```

### P-11 Entry Writer (Phase 4: contest submission)

```
ROLE: Technical writer for a public contest entry.
CORE v0.6: Project "SweClockers the Game", entry for the SweClockers x ASUS ProArt P16 contest (deadline 30 Nov 2026, public vote, entry must work and document what went wrong). Godot 4.x/GDScript, web export. 8-bit pixel art, 320x180 viewport, 16x16 tiles, 16-colour palette (Mario/Zelda/Pokemon are style references only). Hybrid genre: top-down overworld that is the forum itself (Zelda-style exploration, NPC dialogue, shops); trolls, bots and Intel/AMD/Nvidia fanboys met while exploring are fought in a turn-based RPG battle (Pokemon-style menu); bosses are side-scrolling action-platformer stages with forum trolls and bots on the way to the boss (no fanboys). Bosses: Stationära datorer mini-boss, overheating GPU (Grafikkort), burnt PSU (Kylning och överklockning), final troll boss (Övriga ämnen). Playable character: the SweClockers mascot "swec-gubben" (bald, round glasses, tie), redrawn as own pixel art. Player earns Likes (thumbs-up icon, currency and stage coin) and Points (score/rank) via community actions: news comments, Dagens fynd deal threads, forum help. Product Awards (Toppklass, Utmärkt, Bra produkt, Missar målet, Undvik) are the item and listing quality grades. World: Sajten, the SweClockers forum itself. The hub Startsidan is the forum index with the news board. Every other area is a forum section (Stationära datorer, Grafikkort, Kylning och överklockning, Övriga ämnen) except Marknad, the site's separate second-hand marketplace off the hub, where members list used hardware. The parody retailers post new-product deals in Dagens fynd threads in the forum, not in Marknad. Rooms are threads or pages of their section, exits are links or page turns, and each area's first room is its safe pinned thread (klistrad tråd). Player-facing Swedish uses forum words (tråd, sida, inlägg; annons in Marknad), never "rum". Built-in Konami-code cheat. Audience: Swedish-speaking tech enthusiasts. Dev language English; ALL in-game text native-level Swedish. No copied names, sprites, music or real brand logos; real retailers and brands appear only as parody names (retailers: Unet, Webhallon, Eljätten, Inkomplett, NetOffNet; chip brands and fanboy camps: Intal, AMDÖ, Nvidja, GPU line GrillForce).
INPUT: <<PASTE: docs/LOG.md; docs/TOKENS.md; docs/ASSETS.md; hardware list; list of available screenshots; web build URL and Windows zip link>>
TASK: Draft the contest entry in Swedish (switch to English if Dennis chose that):
1. Title and one-sentence hook.
2. What was built (max 150 words).
3. How AI was used per phase (4 short paragraphs).
4. What went wrong: at least 5 honest items, each with cause, fix and lesson. Use only items present in the log.
5. Tools, models, libraries, hardware.
6. Local vs cloud statement with token figures; mark estimates "≈" and explain the method in two lines.
7. Asset provenance, including that the mascot, Likes icon and Awards are pixel redraws of SweClockers marks, and a statement on anything that pre-dates 16 Oct.
8. A list of 10 images with captions, and a 60 to 90 s trailer shot script.
Never invent facts: mark every gap as TODO.
OUTPUT: Markdown, max 1,200 words.
RULES: One response, complete. No questions, no preamble, no recap, no apologies. If input is missing, pick the sensible default and list it under "ASSUMED:" at the end.
ACCEPTANCE: Every claim traces to a log, ledger or asset row; all TODOs are listed at the end.
```

## 10. Decisions and open items

All questions from v0.1 and v0.2 are settled. Your own record is in `first_questions_and_answers.txt` and `second_questions_and_answer.txt`.

### Settled

| Topic | Decision |
|---|---|
| Genre | Hybrid: top-down overworld, turn-based battles for regular trolls and bots, side-scrolling boss stages that also contain trolls and bots |
| World | The overworld is the forum itself. Hub: forum index (Startsidan). Areas: forum sections, plus Marknad as its own site section. Rooms: threads or pages, with links and page turns as exits. First room of each area: its pinned thread. "Room" stays the technical term for a screen. |
| Marknad and Dagens fynd | Marknad is the site's second-hand marketplace, its own section with member listings, and an area off the hub rather than a forum section. Dagens fynd are forum threads about deals on new products from retailers, in the subsection Fyndtrådar. The parody retailers and their clerks appear there, not in Marknad (Dennis, 2026-10-17). |
| Store reps | Webhallen and Inet have official user accounts on SweClockers that answer questions, mainly in their own subsections. Default: Webhallon and Unet each get a small own subsection with a friendly store-rep NPC, never an enemy. The reps are hint NPCs only and need no item or listing, and they are the Webhallon and Unet clerks speaking from their own rooms, so the NPC count stays 8. No new systems. P-03 gave Fyndtrådar three safe rooms (the pinned thread F1 and the rep subsections F2 and F3), which takes the overworld from 16 to 19 rooms in 7 areas. |
| Bosses | 4: Stationära datorer mini-boss, overheating GPU, burnt PSU, final troll boss |
| Encounters | Enemies are hidden on the overworld. Wild encounters trigger in encounter zones ("A wild Intal-fanboy appears!"), then the turn-based debate. Boss stages are entered at fixed doors. |
| Encounter rate | 8% per zone step with a 12-step cooldown, about 10 wild fights on the typical route (the route model gives 10.0 at 8%, from 8.5 at 6%). |
| Rest points | Free Kaffemaskin in each area's first room: full heal, cures statuses |
| Boss stage HP | A boss stage returns the forum HP it was handed, on a clear and on a fail. Its own HP, which a checkpoint refills, is for the run only, and a rank-up from a clear heals fully as always (S7, 19 Oct). |
| Hint NPC | Stammisen guides in Startsidan and also in D1 and O1, since the Concept Pack has only eight NPCs. |
| Gear | Three slots (Chip, Cooler, PSU). The Chip slot carries a fanboy camp for the faction triangle. |
| Inventory | 12 stacks of up to 9. Key items (the receipts Garantibevis and Returkvitto included) and equipped gear sit outside the stacks. |
| Warranty and returns | Garantibevis is a one-use item bought from Eljätten for 12 Likes (`WARRANTY_FAIR_VALUE`) that covers one Marknad purchase. Returkvitto comes free with a NetOffNet purchase. Retailers never deliver Undvik. |
| Gates | Stationära datorer: Medlem. Grafikkort: boss 1 cleared plus a true Toppklass GPU at Grindvakten (the Undvik decoy is a member annons in Marknad and fails). Kylning och överklockning: boss 2 cleared plus Hedersmedlem. Övriga ämnen: boss 3 cleared. |
| Community actions | Short overworld dialogue interactions. A news board pays once whatever the tone, so the wrong tone's penalty is final, and Likes and Points round to whole numbers (S8, 18 Oct). |
| World | Hub, Marknad (second-hand marketplace) and 4 forum regions Must; CPU/motherboard/memory and mods Could |
| Brand assets | Redraw as own pixel art; SweClockers not asked |
| Repo | Private GitHub repo `therealscienta/sweclockers-the-game`, cloned locally |
| Parody retailers | Unet, Webhallon, Eljätten, Inkomplett, NetOffNet |
| Konami cheat | +99 Likes, full health, invincibility toggle, joke message, save flag |
| Engine | Godot 4.7.2.stable (pinned in `game/engine_pin`), GDScript |
| Platform | Web and Windows builds are co-primary, from one project. Web is the front door for voters and the binding constraint. A VPS mirror is a Could. The itch.io page is on hold and hosting is open (Dennis, 19 Oct): the contest needs no link (section 1, finding 11). |
| Version scheme | `config/version` is `0.<milestone>.<n>` (M3 is `0.3.0`), and the submitted build is `1.0.0` (S13, 19 Oct). |
| Hours per week | 12 |
| Art workflow | Code-generated sprites plus a free pixel editor |
| Claude interface | Chat for design and content, Claude Code in the repo for code |
| Write-up language | Swedish |
| Title and branding | "SweClockers: The Game", name plus pixel homage only |
| Swedish terms | Button "Gilla", currency "upp-tummar", deal threads "Dagens fynd" |
| Ranks | Nybörjare, Medlem, Veteran, Hedersmedlem, Entusiast, Legend |
| Mascot | Silent, three dialogue tones (Saklig, Syrlig, Snäll) |
| Boss names | Beigetornet, GrillForce Ugn 9000, Glödvolt 850, Stortrollet |
| Eligibility | Assumed met per your instruction. If it is not, the terms disqualify the entry (Sweden resident, 16 or older, no tie to SweClockers, ASUS or Geeks AB, one entry), so it stays your responsibility. |

### Open items (no action needed now)

| Item | When |
|---|---|
| PC specs (CPU, GPU, RAM) for the hardware disclosure | By M6 |
| The repo has no licence file yet (the README says so). Add one, or keep the repo private with all rights reserved. Dennis decides | Before submission (M7) |
| P-06 drew 23 props and decor for each of the hub and Stationära tilesets (slots 41 to 63), but `docs/GDD-levels.md` has no glyph or table that places them, so no room shows any. P-03 or a level pass defines where they go, and the 2×2 `##` blocks become props then | Before M3 for Startsidan and Stationära datorer, before M5 for the rest |
| The dialogue box and the HUD band still draw code-made styles. P-06 drew the replacements: the run 3 box (nine-slice box, speaker tab, arrow, cursor) and the run 4 HUD pieces (`spr_ui_hud_panel_cap_l`, `_mid` and `_cap_r`, the `spr_ui_hp_bar_*` cells). Swap them in, and raise `TAB_OVERLAP` in `scripts/ui/dialogue_box.gd` from 2 to 3 when doing it (P-06's note). The battle's `HpBar` already draws the run 4 cells, so the HUD can reuse it. The Likes icon loads from `spr_ui_hud_like_icon.png` by path and shows the drawn icon since run 4 | Before M3, with the vertical slice |
| Check on a real display that the "A wild X appears!" line reads well: it shows for 0.6 s at the shipped `ENC_TRANSITION_SEC` of 1.2 s, and S4 only saw it in a screenshot taken with a temporary 8 s value | At the M3 playtest |
| `data/encounters.csv` gives S2 level 1 and M2 level 2, the low end of the `1–2` and `2–3` ranges in `docs/GDD-levels.md` section 4. Raise them if the first fights feel easy. S5 measured 150 fights per enemy and level: careful play lands within a few points of the HP lost in `docs/GDD-systems.md` section 9, attack-only play is a little easier than the table (most in Kylning och överklockning), and Skalpbotten at level 7 and up cannot be beaten with Attacks alone (`TRICK_SCALPER_STEAL_ROUND` is the knob if that feels like a wall) | M6 balance pass |
| Placeholders to replace as the later P-06 runs land: Marknad, Grafikkort, Kylning och överklockning and Övriga ämnen reuse the Startsidan tile files until their tilesets exist. The boss link tiles (slots 37 to 40) and the NPC and item-icon sprites are code-drawn until P-06 draws them under the forge names `spr_npc_<id>_idle` and `spr_item_<item_id>_icon` (the interact prompt is drawn since run 4 and `art.gd` loads it by name). The battle draws code stand-ins of the same size for the foes `troll_whiner`, `bot_scalper` and `fan_nvidja` and for the backdrops `bg_battle_hardware` and `bg_battle_ovriga` (the forum backdrop stands in). The boss stages are drawn in code in `scripts/modes/stage_art.gd` and `stage_view.gd`, so `swec_side`, the five `*_st` enemies, the four bosses, the `st_*` tiles and tilesets and `boss_pips` change the drawing in those two files, and the stage does not use the drawn `likes_coin` yet | All by M5 |
| The SmartScreen wording is checked on Dennis's Swedish Windows (19 Oct: "Windows har skyddat datorn", "Mer information", "Kör ändå", Okänd utgivare), and S13's PR #68 quotes it in `docs/STORE-PAGE-SV.md` and `docs/RELEASE.md`. Still unchecked: the browser's "Behåll" download warning. The same file also says the game "only saves a small file": the exe also writes rotating `godot*.log` files and about 1 MB of shader cache next to `save.json`, so fix the line | At M3, with the first Windows zip |
| Hosting: the itch.io page is on hold (Dennis, 19 Oct). Pick a host if a public link is wanted (GitHub Pages, a VPS mirror or itch.io all play the web zip), then fill in the README Play section. A page needs a cover (630×500 for itch.io) and screenshots, which come with the entry art after S11 | When Dennis decides, before M7 |
| The exe keeps Godot's stock icon and file properties: `rcedit` needs Windows or Wine, so set `application/modify_resources` in the Windows preset on a Windows PC | Before M6 |
| There is no fullscreen on Windows and no way to start over in the browser until S11 (settings and title). A visitor has to clear the site data; `?new_game` only works on a page of your own | With S11, by M5 |
| Stammisen has no hint line for the Konami code: `npc_hub_stammisen_hint_konami` exists in P-08 but has no row in `data/dialogues.csv`. Default (S12's suggestion): one line once after the news comment (`news_s1_done`, flag `heard_konami_hint`), before the idle bark | Before M3, with the next Startsidan change |
| S5 interpreted eight battle rules where `docs/GDD-systems.md` section 4 leaves a gap (Tilt, Lagg and Reflekt count the player's actions; Betestrollet's "!"; Pedanten's block; Spambotten's copies; Skalpbotten acting first; AMDÖ's heal and Nvidja's reflect; the symmetric faction triangle; a defeat while Gnällspiken holds Likes). Each is one constant or one line in `scripts/modes/battle_rules.gd`, and the full list is under ASSUMED in `docs/GDD-tech.md` section 15. P-02 or P-10 confirms or overrules them | At the M3 playtest |
| Nobody has played the battle or the boss stages by hand: only headless checks, a bot and the Chromium smoke tests have. Judge the battle pace (about 5 s a round against `BATTLE_SEC_AVG` 26; the knobs are `CPS` and `HOLD_SEC` at the top of `scripts/modes/battle.gd`) and the stage feel (jump height, knockback, fight length: the bot's boss fight times, B1 21 s, B2 32 s, B3 4 s and B4 37 s, are lower bounds, because B3's lanes and B4's walls hurt a person and not the invincible bot) | Battle at the M3 playtest, stages at M4 |
| Text gaps for P-08: a key `battle_log_defend_full` (a Defend at full HP now reads "+0 HP"), after-news lines for D1 and O1, and the `..._after_help` rows for the S8 forum-help build | Before M5 |
| Two S8 rough edges: the news board tile keeps its blinking new-post dot after the comment (swapping the tile is S2's and P-06's), and the tone prompt cannot be cancelled (`Dialogue.ask_tone` has no cancel) | M5 polish |
| What the 4 local gemma-4-12b runs in `token_usage.txt` were, and whether the counts are input plus output | By M0, for the ledger |
| PSU retune: there is one PSU item (HP 12), so late-game HP runs 3 to 5 below the P-02 difficulty table. Retune in P-10, or raise the PSU base to 14 | M6 balance pass |
| Överklockaren's "volt gear that backfires" (Concept Pack) has no item or listing. For now it is dialogue-only brags in `npc_kylning`. Add a 25th item or keep it dialogue-only | Before M4, with the Marknad build |
| In Marknad the answer menu under a card covers the card's price (the list row above shows it too) | M5 polish |
| `docs/GDD-systems.md` sections 7 and 10 and `docs/GDD-levels.md` (G1) do not yet carry S9's rules: a succeeded haggle keeps the annons at the new price and a refused one withdraws it, the Garantibevis is asked for on every Marknad purchase and used up on yes, every Inkomplett gear piece is cableless, the Webhallon flash deal can hit a staple, selling is one unit at a time at the true grade, the three new save sections, and Grindvakten stepping aside to (10, 4). They are listed under ASSUMED in `docs/GDD-tech.md` section 18 | M2 assembly of `docs/GDD.md` |

Next step: every M3 system is merged and runs in Dennis's Windows build (the bag and Marknad too, from `main` f8a68db). Cut the M3 build with `tools/release.sh` and refresh the README. Running now (started 19 Oct): S10 (audio manager, GDD-tech section 19, the three tracks M4 needs), S11 (title, Continue, settings, fullscreen and About, section 20), S8's Dagens fynd on `Market.daily_posts()` and forum help (its own section 13), and P-06 checking `data/assets.csv` for the next run of second-priority rows. The M3 playtest covers the open items for the battle and the transition line. Parked: the Moderator idea below. M0 is closed and the P-08 text is merged.

#### Parked design ideas (not designed or scheduled)

- **The Moderator** (Dennis, 19 Oct; to be refined in a future session). A dark figure based on a forum moderator that chases the player and does devastating damage if it catches them. It wields moderator powers, such as editing a message or banning users. It stays a generic Moderator, never a real staff member's name or look (culture sheet rule). Open questions for that session: where it appears (overworld chase, a boss stage, a timed event, a random hunt in some threads), what a catch costs (HP, Likes, a "ban" back to the last Kaffemaskin), how the player escapes or avoids it, what "edit a message" and "ban" do as mechanics, whether it is fought at all, which mode runs it (the `EncounterManager` keeps a new mode as data), and what it costs in scope against the M5 feature freeze (Fri 20 Nov). Art (a sprite with a chase animation), text (P-08) and audio (a chase cue) follow once it is designed.
