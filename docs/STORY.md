# The story of Sajten (1.3.0, with the 1.4.0 act)

The narrative record of the game: the premise, the line that runs through it, the twist and how it is planted, the cliffhanger and
what 1.4.0 takes over. Dennis chose the direction on 28 Oct 2026: twist A ("Dubbelkontot") built now, with his own idea E (the hack)
as a cliffhanger at the end of the credits, and E's full act in the next minor, 1.4.0. The design review behind it, with the options
not taken (B, C, D), is the Claude Doc "Narrative review: humor, lore and the twist". The Swedish lines live in `locale/sections/`;
this file names their keys and says why they are there.

## 1. The premise

Sajten, the forum, has gone cold. Bait gets answers and questions do not, trolls sit in every thread and bots in every corner. Swec-gubben,
silent, arrives at Startsidan and earns Likes and Points by doing what a good member does: comments the news, answers help posts,
reads the thread before answering. Stammisen, the regular who is "everywhere", guides him from Startsidan through the four forum
sections to the hall of Övriga ämnen, where Stortrollet sits in "Tråden som aldrig stängs".

## 2. The through-line

Before 1.3.0 Stortrollet was first named in the last town and the three hardware bosses had no link to him. Now:

| Where | Key | What it says |
|---|---|---|
| S1, Stammisen's first talk, box 6 | `npc_hub_stammisen_intro_6` | One account stands behind the trolls: Stortrollet. "Jag har mina misstankar." |
| Boss link previews B1 to B3 | `boss_b1_preview` to `boss_b3_preview` | "Startad av: Stortrollet." under each boss thread |
| D1 Stammisen, Grindvakten | `npc_stationara_stammisen_hint_boss`, `npc_grafikkort_grind_hint_boss` | Up the stairs of the house, and who started the thread (they also no longer describe the old layout) |
| B4 preview | `boss_b4_preview` | "Startad av: Stortrollet." and his signature (section 4) |
| After the first clear of bosses 1 to 3 | `boss_troll_reply_b1` to `_b3` | His reply in the cleared thread, on the overworld (`Session._send_posts`, name tab "Svar från Stortrollet"): the villain's voice before the throne (30 Oct) |
| O1 Stammisen after the reveal | `npc_ovriga_stammisen_after_reveal_1` | The payoff: "Glödvolts tråd startade jag också. Samma fråga som 2019, andra kontot." |

## 3. Twist A: Dubbelkontot

**The truth.** Stortrollet is Stammisen's second account, and Stammisen played him all the way: every troll post and the fight on
the throne were his (Dennis, 29 Oct). In 2019 Stammisen came to Sajten with one question, "Mitt nätagg luktar
konstigt. Är det normalt?", and got "Använd sökfunktionen" before the thread drifted into LAN pizza (the O1 news article is that
thread, now on page 91). He stayed and answered everyone else, and watched the forum go quiet while only the trolls got replies. So he
became Stortrollet to wake the threads up. It worked, and he could not stop: the more people answered, the bigger he grew. Then he
went looking for a member who reads the thread first and could beat him, and walked him to his own throne. Under the troll face he
is still Stammisen, in a costume: the violet hoodie, the green gloves and legs.

**Why it fits.** The crime is the forum's own: one account per member is a real forum rule (Regelvakten's rule four). The Moderator
exists to hand down the sentence, Marknad already teaches the player to see through a seller's friend who is himself, and the
most-seen character gets an arc. The motive keeps it warm: he is sad, never cruel, and he chose to be stopped.

**Every player meets the Moderator first (29 Oct).** The reveal brings him in to read the sentence, so he must not be a stranger by
then. The first time the player walks to Stortrollet's door (O3) he stops them, "Stortrollets tråd? Här matar ingen trollet. Inte
när jag modererar." (`mod_guard_o3`), and chases them from the corner of the block; a ban there reads "Orsak: misstänkt trollmatning."
(`ban_reason_o3`), and that ban costs no Likes ("Indragna upp-tummar: inga i dag", `ban_cost_free`): the player broke no rule. He
does it once, and not for a save that has beaten boss 4 or has been inside O3 before (GDD-tech section 23). Before this the chase came only
to a player who walked into an Övriga house they had been in. The reveal closes it (30 Oct): after the verdict he tells the player
"Och du. Du lät trollet svälta. Misstanken mot dig är avskriven." (`ending_reveal_mod_cleared`).

**The rules for the clues** (they hold for anything added later):

- At least three clues, one in each third of the run. One is a coincidence, three are a pattern.
- Every clue has two readings: a joke first, the truth on the second look. A clue that only reads as a clue gives the twist away.
- The bluntest clue goes in the mouth of a joke character (Buggjägaren), because players dismiss what joke characters say.
- Clues sit in rotations, not in one-off lines: a line heard three times is remembered.
- The narrator never lies. Characters may.
- After the reveal, post-game lines admit the clues (flag `reveal_seen`).

### 3.1 The clues

Already in the game before 1.3.0, and now read twice:

| Where | Key | First reading | Second reading |
|---|---|---|---|
| S1, Stammisen's first box | `npc_hub_stammisen_intro_1` | "Eller ett gammalt med ny avatar. Jag minns inte." He is forgetful | He knows all about new avatars |
| D1, his first box | `npc_stationara_stammisen_greet_1` | "Jag är överallt." A joke on the hint NPC | So are the trolls; he repeats it in the reveal |
| S1 rotation | `npc_hub_stammisen_idle_1` | "Läs tråden innan du svarar." His motto | Nobody read his |
| S1 rotation | `npc_hub_stammisen_idle_2` | "Kaffet är kallt." Grumpy | He is never at his desk; paid off by epilogue box 7, and after the reveal the line stops and S1's coffee is warm (section 3.3) |
| O1 rotation | `npc_ovriga_stammisen_idle_1` | "Jag kom hit för att ställa en fråga. Det var 2019." | Boss 4's thread is "Jag ställer bara en fråga" |
| O1 news | `npc_ovriga_news_o1_body_1` | The pizza thread "började som en fråga om nätagg" | It was his question |
| B4, page 3 | `boss_troll_phase3` | "Jag har sett allt förut." | Stammisen's "Allt har diskuterats förut." |

New in 1.3.0:

| Third | Where | Key | The line, in short |
|---|---|---|---|
| Early | S1, Stammisen's first talk | `npc_hub_stammisen_intro_6` | "Jag har mina misstankar." |
| Early | S2 Regelvakten, rotation | `npc_hub_rules_8` | Rule four: one account per member. "Ingen bryter mot den. Officiellt." |
| Early | M3 Köpesökaren, rotation | `npc_marknad_wanted_alt` | The five-star seller's friend who likes everything is the seller himself |
| Middle | S4 Buggjägaren, rotation (from boss 2 until the reveal) | `npc_hub_bugs_login` | Stammisen and Stortrollet are never logged in at the same time. "Status: slump." |
| Middle | Stortrollet's reply after boss 2 | `boss_troll_reply_b2` | "Ugnen är släckt. Grattis." and a next thread about a nätagg; Stammisen's PM right after it opens with the same words |
| Middle | The Turbostolen PM after boss 2, box 3 | `ride_gift_3` | "PS. Min egen stol står i Övriga ämnen." |
| Middle | K1 Överklockaren, rotation | `npc_kylning_over_throne` | Stammisen borrowed his soldering iron for a throne. "En stol, menar jag. Med hjul." |
| Late | Stortrollet's reply after boss 3 | `boss_troll_reply_b3` | "Det tog bara sju år." (2019 to 2026) and "Tronen väntar." |
| Late | O1 Stammisen, rotation (until boss 4) | `npc_ovriga_stammisen_slip` | "Mitt andra konto... mitt gamla, menar jag. Det har jag inte rört på länge. Sedan i går." |
| Late | B4 preview | `boss_b4_preview` | "Signatur: Läs tråden innan du svarar", his motto under the troll's thread |
| Late | Boss 4, the first red bait the player starves | `boss_troll_ignored_first` | "Bra. Du läser tråden först." Sarcasm, or the mentor's pride |

The spread (storyline review, 30 Oct): the login clue waited for boss 2, because four second-account lines at Startsidan and
Marknad before boss 1 could give the twist away while the middle had two; Stortrollet's replies after bosses 2 and 3 thicken the
middle and late thirds. His reply after boss 1 is a taunt with no clue ("Läs dem, om du hinner.").

### 3.2 The reveal

After the boss 4 win, before the title card, on the night street (`Ending.REVEAL`, `docs/GDD-tech.md` section 21). Dennis found the
first version too fast and unclear on 29 Oct (the narrator named Stammisen, and a lost password made the troll sound like someone
else), so it is shown now, with beats:

1. The beaten Stortrollet sits on his throne beside Swec-gubben. A beat with no text, then the narration "Stortrollet sitter kvar på
   tronen. Han skriver ingenting." and his last line in the troll face: "...Okej. Du vann diskussionen." (the battle's win header).
2. The unmasking, with no text: a hand to his jaw, the troll face coming up over a grey beard, held up high, then laid in his lap.
   Stammisen's own face is under it (`EndingScreen.unmask`, the strip `spr_enemy_boss_troll_reveal_unmask.png`).
3. A beat, then the narration pays off the chair clues: "Tronen har hjul. Det är Stammisens egen stol."
4. Stammisen repeats his D1 greeting and turns it: "Och troll, visar det sig."
5. A beat, and the Moderator walks in: "Två konton. Samma IP. Regel fyra."
6. Stammisen tells why, in five boxes: the 2019 question, "Använd sökfunktionen", the quiet forum where only the trolls got answers,
   "Så jag blev Stortrollet", "Men jag kunde inte sluta. Ju fler som svarade, desto större blev jag.", and the member he waited
   for at Startsidan: "Så jag väntade på någon som läser tråden först. Någon som kunde slå mig. Dig." (He tested the newcomer on
   the news headline; "väntade", not "letade upp", since 30 Oct.)
7. The game's last choice, in a tone. None of them fails, none pays anything (`reveal_tone_<tone>` records it):
   - **Saklig**, "Regel fyra gäller alla.": the Moderator says "Instämmer.", Stammisen agrees it applies to him.
   - **Snäll**, "Vad var din fråga?": he asks the 2019 question, the hero answers what Glödvolt taught ("Nej. Det är
     kondensatorerna."), and "Sju år. Och svaret var nej. Tack."
   - **Syrlig**, "Använd sökfunktionen.": "...Den förtjänade jag."
8. The Moderator: the account Stortrollet is banned, Stammisen gets a warning (the rules' "först en varning"). Then he clears the
   player he chased from Stortrollet's door: "Och du. Du lät trollet svälta. Misstanken mot dig är avskriven." Stammisen offers
   coffee.

The epilogue keeps its first five boxes. Box 6 becomes "Du läste tråden innan du svarade. Även min." and box 7 is new: "Hans kaffe var
varmt. För första gången på sju år." The credits say of Stammisen "Läste tråden först. Skrev den också."

### 3.3 After the reveal

| Who | Key | Flag |
|---|---|---|
| Stammisen, S1, once | `npc_hub_stammisen_after_reveal_1`, `_2` | `reveal_seen`, sets `heard_after_reveal` |
| Stammisen, O1, once (where the ending hands the player back) | `npc_ovriga_stammisen_after_reveal_1`, `_2`: Glödvolt's thread was his 2019 question from the second account; the trolls were there before him and stay after ("Jag var bara den största"), which squares his first talk's "Bakom trollen står ett konto" with the wild trolls that still roam | `reveal_seen`, sets `heard_o1_after_reveal` |
| Regelvakten | `npc_hub_rules_reveal` | `reveal_seen` |
| Buggjägaren | `npc_hub_bugs_reveal` (his login report stops) | `reveal_seen` |
| Nya medlemmen | `npc_hub_newbie_react_reveal` | `reveal_seen` |
| Köpesökaren | `npc_marknad_wanted_reveal` | `reveal_seen` |
| Överklockaren | `npc_kylning_over_reveal` | `reveal_seen` |
| Stammisen, S1 rotation | `npc_hub_stammisen_idle_2` ("Kaffet är kallt") stops | `!reveal_seen` in its rotation entry |
| S1's Kaffemaskin | `ui_coffee_use_s1_reveal`: "Kaffet är varmt. Stammisen bjuder." in place of the cold coffee | `reveal_seen` (`Session._drink_coffee` takes a room's `_reveal` line when there is one) |

A save that finished the game before 1.3.0 (`ending_done` without `reveal_seen`) gets the reveal and the cliffhanger alone when it
loads, then the overworld.

## 4. The cliffhanger: E, the hack

Dennis's idea, kept as a teaser in 1.3.0. As the credits roll, the screen starts to break up at Grindvakten's credit line, a little,
then falls apart while the last line rests. The music cuts to a modem's burst and a notice cuts in, in the look of the ban notice
with a red heading: "Sajten har tagits över. Alla konton granskas. Ange lösenord. Behörighet krävs. Tack för att ni rensade bort
trollet. Nu är Sajten vår. Mvh M0deratorerna", with a CAPTCHA, "Bevisa att du inte är ett troll: Kan den köra Crysis?". Then
"Fortsättning följer...", the statistics and the last question as before. The flag `hack_teased` records it.

**They read as fake in 1.3.0 alone** (30 Oct). The contest build may end here, and the only Moderator the player knows has just
sentenced Stammisen, so the notice must not read as the real moderators turning on the players. It is signed with a zero for the
o ("M0deratorerna", the spelling the 1.4.0 draft gives them, "M0deratorn"), and it asks for the password, which rule twelve says no
moderator ever does and which Spambotten's bark already asked. Buggjägaren's line after it spots the zero.

**How it sits with A.** The hackers never had the troll account: Stammisen was Stortrollet to the end. They got in while the whole
site watched the troll war, and his ban took away the last account loud enough to notice them, which is why the notice thanks the
player for clearing the troll away. (The first version of 1.3.0 had them hijack the troll account, which made the troll sound like
someone other than Stammisen; Dennis settled it on 29 Oct.)

**The seeds**, each a plain joke until the notice:

| Where | Key | The line, in short |
|---|---|---|
| Spambotten's barks | `enemy_spam_bark_3` | "MODERATORN HÄR!!! ANGE LÖSENORD!!!" |
| S2 Regelvakten | `npc_hub_rules_9` | Rule twelve: no moderator asks for your password (paid off by the notice's "Ange lösenord") |
| S4 Buggjägaren | `npc_hub_bugs_admin` | "Grindvakten har adminbehörighet. Varför? Status: under utredning." |
| G1 Grindvakten between bosses 2 and 3 | `npc_grafikkort_grind_after_gpu` | "Såg du något konstigt i tråden nyss? Nej. Ingenting hände. Gå vidare." (only until boss 3, since it says "nyss") |
| G1 Grindvakten after the reveal | `npc_grafikkort_grind_reveal` | "Alla konton ska granskas. Alla." |
| G1 Grindvakten's rotation, gate open | `npc_grafikkort_grind_hammer` | "Moderatorn har en hammare. Jag har bara en grind. Än så länge." |
| The credits | `EndingScreen` | The glitch starts on Grindvakten's own credit line, "Grindvakten / Kan den köra Crysis?" (his alone since 30 Oct; Överklockaren has the next) |
| S4 Buggjägaren after the cliffhanger | `npc_hub_bugs_glitch` | "Eftertexterna glitchade. Någon stavade Moderatorerna med en nolla." |

What already pointed at Grindvakten: he reads every card's hidden grade, which nobody else can; he knows what happened in Stationära
datorer and the gate of Kylning; "Här finns regler"; and his look (a helmet, a tiny gate, a huge monitor). A gatekeeper is a firewall
in plain words.

**Guardrails.** Moderators are real people on SweClockers. Sajten has several moderators, but before the hack the game shows only
one of them, the Moderator, and he is on the player's side (Dennis, 30 Oct). The villains only pose as moderators, and the hackers
stay a joke (script kiddies, CAPTCHA gags), never a thriller. The glitch stays in the 16 colours, never flashes the whole screen,
changes eight times a second at most and does not move the picture when Skärmskakning is off.

## 5. 1.4.0: the act after the credits (built on a feature branch, 29 Oct)

Dennis asked for it on 29 Oct ("I want a new thread to start working on implementing twist option E"), not to ship yet, and that
ask is his go for a fifth boss, which the Concept Pack lists under Won't (`docs/CONCEPT.md` notes it). The technical side is
`docs/GDD-tech.md` section 37, the boss `docs/GDD-bosses.md` section 3.5.

**How it plays.** "Fortsättning följer..." no longer leads to the statistics. The screen fades and the player wakes on the floor of
S1 behind the sofa (`hack_wake_1`, `_2`). The real Moderator crouches there, locked out of his own account (`hack_mod_brief_1` to
`_8`): the moderators outside are fake and every real one is locked out, not only he (Sajten has several moderators and the game
shows one of them, Dennis, 30 Oct), someone logged in with the moderators' accounts while everyone watched the troll war, they
hold an old copy of the member register whose passwords are salted so they cannot read them, so they ask people instead, and no
real moderator ever asks for a password (rule twelve, planted in 1.3.0), and Grindvakten got admin rights long ago, so read his
screen in Grafikkort. While the act runs he is off the map: no derail link is warned or moved and no door is guarded, so the fake
moderators are the act's only threat. His rotation then points at the next step (`hack_mod_hint_screen`, `_door`, `_boss`) and jokes while the
player is between steps (`hack_mod_idle_1` to `_3`, "Det nya är hunter2. Säg inget.").

- **The fake moderators.** Seven stand by the roads into the towns, one each (`fake_s` to `fake_o`, `data/guards.csv`), in the
  Moderator's robe in other colours with a toy hammer and a badge. Each looks one way of his row, turns every `FAKE_TURN_SEC`, and a
  player who walks into his line within three tiles is stopped: a red "!", a line under the name "M0deratorn" (`hack_fake_spot_1` to
  `_3`) and a battle with the new wild enemy Fejkmodden (Falsk moderator, `enemy_fake_*`). Speaking to one is the same fight. A beaten
  one leaves the map for good (`fake_<x>_down`), and the statistics count them. His trick, every third turn, is "Ange lösenord": a
  Håll god ton refuses, exposes him and makes him take more from then on; anything else gives the password away (every FOCUS point
  and a hit). That is rule twelve as a battle rule.
- **Grindvakten's monitor** stays at his empty post in G2 (`grind_screen`): logged in as ADMIN (by mistake), a to-do list that moves
  into Nya funktioner and never deletes the backup it gave his friends, and a sticky note with the CAPTCHA's answer, "Nej, men den kör Doom." (`hack_screen_note_1` to
  `_4`). Buggjägaren's bug log points there too and finds the backup (`hack_bugs_log_1` to `_4`, once).
- **The CAPTCHA.** S5, "Nya funktioner: kommer snart", the boarded house of Startsidan since 1.0, is where the hackers sit. Its
  front asks "Bevisa att du inte är ett troll: Kan den köra Crysis?" with Ja and Nej, and the monitor's answer once it is read. Ja
  and Nej are wrong ("Misstänkt troll!") and bring a fake moderator; the right answer takes the boards off the door
  (`hack_s5_open`). The joke ends the 1.3.0 thread of "Kan den köra Crysis?" (Grindvakten's own quiz and gate) on its sequel meme.
- **Boss 5, Grindvakten**, waits in S5 by the link "Adminpanelen: endast behöriga" (`hack_grind_motive_1` to `_6`: "Nu när
  trollen är borta släpps vem som helst in. Inte på min vakt."; he took the moderators' accounts "just to keep order", and his
  friends "look like moderators. Almost." and ask for passwords because they got the old member register and could not read
  it). The title card says "Boss 5 av 4", on purpose. His rule is Behörighet: he locks the
  menu row used last, and Faktakoll, boss 1's lesson, breaks the lock; every third round he asks the CAPTCHA and the answer is to
  refuse it. So boss 1's lesson and rule twelve end the game.
- **The finale** (`Ending.play_finale`) plays on the clear: the night street with Swec-gubben and Grindvakten, no throne, the
  admin panel goes dark ("Någon trycker på Logga ut för första gången"), the Moderator walks in with his hammer and they talk
  (`hack_finale_1` to `_8`: everyone changes their password, also on other sites where they used the same one, the fake
  moderators were "tre tolvåringar och en bot", Grindvakten gets a warning and goes back to his
  gate with plain rights), the title card "Sajten är tillbaka!", seven epilogue boxes (`hack_epilogue_1` to `_7`), the credits
  whole this time, and then the statistics (with "Falska moderatorer: n/7") and the last question of the 1.3.0 ending.
- **After it** the Moderator is out from behind the sofa, Grindvakten is back at his post with new lines (`hack_grind_after_1`,
  `_2` once, then `hack_grind_post`), his monitor shows his apology (`hack_screen_after`), and Buggjägaren closes his report
  (`hack_bugs_fixed`). Stammisen, asked during the act, says it is not him this time (`hack_stammisen_1`, `_2`), which keeps
  twist A whole: he was the troll, the hack is someone else. Regelvakten repeats rule twelve while it runs (`hack_rules`).

**The quest** "Hacket" (`h`, a main quest) follows the four steps: the Moderator, the monitor, the CAPTCHA, Grindvakten. The map
marks the house of the next one.

**Against 1.3.0 (3 Nov).** Dennis asked for the act to be checked against the releases since it was built. 1.3.0 made S1's coffee
warm after the reveal ("Stammisen bjuder"), so the wake says it went cold while the player was out ("Kaffet hann kallna",
`hack_wake_1`) and S1's machine asks for a password while the act runs (`ui_coffee_use_s1_hack`). 1.3.0's hacked notice already
signs "M0deratorerna" and asks "Ange lösenord", the act's spelling and its fake moderators' trick, so those stand as built.

The act builds on what 1.3.0 left (the report "Hack act vs 1.3.0", a Claude Doc in the project thread; Dennis was asked which to
take and the thread went ahead with all seven, its recommendation):

1. **Stammisen spots the fakes.** Twist A made him the game's expert in second accounts, so in the act his crime is the help: "Sju
   moderatorer, tre IP-adresser", a few kids with many tabs (`hack_stammisen_3` and its toned twins), which echoes the Moderator's
   "Två konton. Samma IP." and sets up the finale's "Tre tolvåringar och en bot".
2. **The reveal's tone carries on.** His first box in the act answers the tone the player picked (`hack_stammisen_saklig`,
   `_snall`, `_syrlig`: rule four applies to him, a new question, he used the search), and so does the finale's box about him
   (`hack_epilogue_4_<tone>`). A save with no tone gets `hack_stammisen` and `hack_epilogue_4`.
3. **The Moderator picks up where he left off.** His brief opens on his last words at the reveal: "I går skrev jag av misstanken
   mot dig. I dag granskar de alla konton." (`hack_mod_brief_2`, so the brief became seven boxes; the leak's box of 30 Nov makes eight).
4. **Grindvakten posts like Stortrollet did.** "Svar från M0deratorn" after the first fake moderator falls ("Sex till.") and after
   the CAPTCHA ("Vem läste min skärm?", he gives himself away), as Stortrollet answered after bosses 1 to 3.
5. **"Läs tråden innan du svarar" is the act's key.** The Moderator's hint quotes it (`hack_mod_hint_screen`: the CAPTCHA's answer
   is on the monitor, so the one who reads first gets in), and Grindvakten turns it into his motive in S5 (`hack_grind_s5_4`:
   "Ingen läser tråden innan de svarar. Därför behövs en grind.").
6. **The fridge answers the CAPTCHA.** A player who carries Kylskåpet (the Doom quest) gets a fourth answer, "Mitt kylskåp kör
   Doom." (`hack_captcha_fridge`), right with or without the monitor, and Buggjägaren's rotation hints at it while S5 is shut
   (`hack_bugs_fridge`).
7. **The credits run clean for Grindvakten too.** The finale's credits give him "Vanlig behörighet" (`hack_credits_gate`) where the
   broken credits of 1.3.0 had "Kan den köra Crysis?", the line the glitch starts on.

**The 2015 leak (30 Nov).** Dennis asked for the act to be based on the real event: in 2015 someone got an older copy of
SweClockers' member database (usernames, email addresses and salted, hashed passwords), and the site told every member to change
their password, also on other services where they used the same one, and later moved to a modern hash function. The act takes
that as its why, in text only, with no new flag or mechanic: Grindvakten gave his friends an old copy of the member register, its
passwords are salted, so the kids cannot read them and dress up as moderators to ask instead (`hack_mod_brief_6`,
`hack_grind_motive_5`, `hack_screen_note_3`, `hack_bugs_log_4`); the finale has everyone change their password, the player too
(`hack_finale_3`), the epilogue gives the site a new hash function "mer salt än kommentarsfälten" (`hack_epilogue_5`) and the
Moderator the password hunter3 (`hack_epilogue_1`, after his hunter2). The guardrails: no attacker, real date or account count is
named, the game never says how the real copy got out (the forgotten backup is its own fiction), the jokes land on the kids,
Grindvakten and password reuse and never on the members whose data leaked, and the advice (never give your password away, change
it where you reused it) is played straight. The research and the beat-by-beat table are in the Claude Doc "Hack act: story summary
and the 2015 leak" in the project thread.

**The password mini-game (30 Nov, `docs/GDD-tech.md` section 38).** Dennis's idea, in two steps, as the climax before boss 5: the first step
into S5 after the CAPTCHA sits the player at Grindvakten's open admin console (`mini_pw_raid_1` to `_3`). The kids' old copy of the member
register was salted, so now they go for today's database. Step 1 protects the player's own account (sort five private messages from real
and fake moderators, then build a passphrase from forum words and watch a cracker bot fail or not), step 2 protects the database (four
cables, four waves, a handful of defences). The leak is the result and boss 5 carries it: a tight database makes Grindvakten weaker, a
total leak makes him stronger and says so (`boss_gate_leak_<tier>`). Rule twelve gets its lesson in play (the fake moderators ask for a
password, the real ones never do), and so does the advice of the finale (a long passphrase of odd words, not 123456). It never asks for a
real password and names no real account or leak.

**A save from 1.3.** A game that has seen the cliffhanger and not the act (`hack_teased` without `hack_on`) is taken into the act
on its next load, with a fade into S1 and the wake; one that beat boss 5 and quit in the finale plays the finale again. Every flag
is new, so nothing an older save holds changes meaning.

## 6. The humor pass of 1.3.0

The jokes added beside the story, all forum habits, never at a real person, company or member:

- Three more encounter openers: quoting a whole post, bumping an old thread, "Första!" (`battle_encounter_4` to `6`).
- A forum signature as the last box of each house person's first talk (`*_intro_N`, "Signatur: ...").
- Buggjägaren files two true bugs from the dev log: the pause menu that said "Pausad" all game for want of a `super()`, and the
  side-scrolling boss stages asleep in the cellar (`npc_hub_bugs_7`, `_8`).
- Grindvakten and Överklockaren notice the silent hero (`npc_grafikkort_grind_silent`, `npc_kylning_over_silent`).
- Each pinned thread's Kaffemaskin has its own line (`ui_coffee_use_<room>`), all ending "Full HP igen." S1's is Stammisen's cold
  coffee until the reveal and warm after it (`ui_coffee_use_s1_reveal`, 30 Oct).
- The Doom quest (29 Oct, Dennis; the ask rewritten 30 Oct): Buggjägaren's second talk is his motive, "Min dator klarar inte att
  köra Doom. En miniräknare kan. En skrivare kan. En bankomat kan. Men inte min dator.", then a request for a machine that can, the
  low-end twin of Grindvakten's Crysis question. His hints stay vague on purpose ("Sök där ingen söker", later "Prova stängda
  grindar") and Överklockaren names the place. The side quest "Kan den köra Doom?" sends the player for Kylskåpet, a fridge from the old
  Vitvaror thread (the 2007 April Fools theme, never its real title) that a modder flashed with Doom and left at the closed gate of
  Modifikationer (`npc_hub_bugs_doom_*`, `item_key_kylskap_*`, `npc_kylning_over_doom`; the new flags
  `met_doom_s4`, `doom_s4_done`, `item_key_kylskap` and `got_doom_gift` are added only). The reward is Buggjägaren's old compressor
  cooler, Kompressorkylare VapoKyl, a nod to the forum's FAQ on kompressorkylning. Off the through-line: no clue or seed rides on it.
- Kisellotteriet (29 Oct, Dennis): Pastamannen dreams of delidding a processor but will not risk his own; the player brings any chip,
  even the worst, and it wins the silicon lottery (`npc_kylning_paste_delid_*`, the flags `met_delid_k4` and `delid_k4_done`,
  added only). The reward is Guldexemplaret, the best chip in the game. Off the through-line.
- Gemtestet (29 Oct, Dennis): after Glödvolt, Chassifrågaren's first build will not start and he dares not touch the power supply;
  the forum says paperclip test, Regelvakten lends a clip from his rules, and the test does nothing until he finds the switch on the
  back at 0 all along; switched on, the fan spins (the first order had the fan spin with the switch at 0, which cannot happen; fixed
  30 Oct) (`npc_stationara_chassis_gem_*`, `npc_hub_rules_gem_*`, the flags `met_gem_d4`, `heard_gem_s2`, `item_key_gem`, `gem_d4_done`
  and `got_gem_gift`, added only). The reward is his panic-bought spare, Nätagg Platina 1000, the best power supply in the game.
  Off the through-line.
  `docs/GDD-tech.md` section 21 has the build.

Left for later, with drafts in the review: a flavour line for each rank-up, the Sökfunktionen terminal that never finds anything,
classic Marknad ad phrases on honest listings, the Vitvaror plot sign, and news follow-ups after each boss.

## 7. Flags and saves

Only new flags and text keys were added; nothing a save holds was renamed, so every older save loads.

| Flag | Set by | Read by |
|---|---|---|
| `reveal_seen` | `Ending._reveal()` when the tone is answered | post-game rotations, `Ending.reveal_pending()` |
| `reveal_tone_saklig`, `_syrlig`, `_snall` | the same (one set, the other two cleared; an ending resumed after the answer does not ask again) | 1.4.0's act: Stammisen's talk in S1 and the finale's box about him (`Ending.toned`) |
| `heard_after_reveal` | Stammisen's S1 boxes after the reveal | `data/dialogues.csv` |
| `heard_o1_after_reveal` | Stammisen's O1 boxes after the reveal | `data/dialogues.csv` |
| `hack_teased` | `Ending._cliffhanger()` after "Fortsättning följer..." | Buggjägaren's rotation; `HackAct.owed()` (a 1.3 save is taken into the act) |
| `hack_on` | `HackAct.enter()` as the act begins | `HackAct.running()` (with `boss_5`), the quest `h`, the act's dialogue rows |
| `hack_briefed` | the Moderator's brief behind the sofa | the quest step `h/brief`, his rotation |
| `hack_note_read` | Grindvakten's monitor during the act | the CAPTCHA lists its answer; the quest step `h/screen` |
| `hack_s5_open` | the right answer to the CAPTCHA | the gate atom `soon:hack_s5_open` of S5's front door; the quest step `h/captcha` |
| `fake_s_down` to `fake_o_down` | a won fight with that fake moderator | `HackAct.present()` (he is gone), the statistics |
| `boss_5` | `Profile.clear_boss(5)` | `HackAct.running()` ends; `HackAct.finale_owed()` |
| `hack_done` | `Ending.play_finale()` after the credits | the act is over; the after-lines of Grindvakten, his monitor and Buggjägaren |
| `heard_stammisen_hack`, `heard_bugs_hack`, `heard_grind_after_hack`, `met_grind_s5` | the once-only talks of the act | `data/dialogues.csv` |
| `hack_posted_fake`, `hack_posted_captcha` | Grindvakten's two replies as "M0deratorn" (`HackAct._post`) | the replies themselves, once each |
