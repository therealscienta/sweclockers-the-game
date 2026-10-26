<!-- Speltestpaketet, svensk text som Dennis skickar till testarna. Intern checklista före utskick, och vad varje fråga avgör: docs/PLAYTEST-DEV.md. -->

# Speltest: SweClockers: The Game

## Tack för att du testar

Det här är ett fanspel om SweClockers forum, gjort till SweClockers och ASUS tävling. Du spelar Swec-gubben och ska rädda Sajten från troll, spam och chipkrig. Spelet är byggt med hjälp av AI, och tävlingen vill att vi skriver ned vad som gick fel på vägen. Därför behöver vi dig: du hittar det vi inte hittar själva.

Spelet är inte klart. Det kan hänga sig, vara orättvist eller bara obegripligt på vissa ställen, och det är precis det vi vill veta. Du kan inte göra något fel.

**Vi ber dig om tre saker:**

1. Spela från **Nytt spel** till slutet. Planen räknar med ungefär 20 minuter om man går rakt på, men första gången tar det ofta längre, så avsätt en timme. Spelet sparar av sig självt, så du kan dela upp det på flera gånger med **Fortsätt**.
2. Fyll i formuläret längst ned. Det tar cirka 15 minuter. Korta svar duger, och hoppa över det du inte hann eller inte har någon åsikt om. Frågorna med ★ är de viktigaste.
3. Skicka tillbaka svaren till den som gav dig spelet.

Spelar du inte klart är det också ett svar. Skriv var du slutade och varför.

## 1. Starta spelet

**Bygget som testas: v1.0.0 (47d3103).** Det står längst ned till vänster på titelskärmen. Visar din titelskärm något annat, skriv det i formuläret.

Du får veta av den som skickade detta vilken version du ska börja med. Har du tid över får du gärna prova den andra en stund också.

### Windows

Fil: `SweClockers_the_Game_windows_v1.0.0_47d3103.zip` (cirka 44 MB). Vill du kontrollera filen är dess SHA-256 `7900eb421782bf2e9d67a0c89af40a7afe6f2ab518d2ee1a8bd58e017c6e597d`.

1. Ladda ned zip-filen, högerklicka och välj **Extrahera alla**. Kör du spelet direkt från zip-filen saknas filer.
2. Starta `SweClockers_the_Game.exe` från den nya mappen. Det behövs ingen installation och inget konto.
3. Windows kan visa rutan "Windows har skyddat datorn". Där står att Microsoft Defender SmartScreen förhindrade att en okänd app startades. Det beror på att filen inte är signerad: ett signeringscertifikat kostar pengar, och det här är ett hobbyprojekt.
   - Klicka på **Mer information**. Då visas appens namn och utgivaren, som står som "Okänd utgivare".
   - Klicka på **Kör ändå**.
4. Varnar webbläsaren redan vid nedladdningen att filen inte laddas ned ofta, välj **Behåll**. Vi har inte kontrollerat exakt vad den rutan säger, så skriv gärna av texten i formuläret.

Spelet skriver bara till en egen mapp, `%APPDATA%\Godot\app_userdata\SweClockers the Game`: ditt sparade spel och dina inställningar, några loggfiler och ungefär 1 MB shadercache. Radera mappen så är allt borta.

### Webbläsaren

Länk: **https://swecthegame.se/**

- Första laddningen är cirka 17 MB och Godots laddningsstapel visas en stund. Sedan ligger spelet i webbläsarens cache.
- **Ljudet startar först när du trycker på en tangent eller klickar.** Det är webbläsarens regel och inget fel. Ett knapptryck på en handkontroll räknas inte.
- Esc stänger helskärm, så pausa med **P**.
- Ditt sparade spel ligger i webbläsaren. Rensar du webbplatsdata börjar du om.
- Vi har provat mest i Chromium (som Chrome och Edge bygger på), lite i Firefox och inte alls i Safari eller i mobilen. Spelet har ingen pekstyrning. Provar du något annat än Chrome eller Edge, skriv hur det gick.
- Fick du en zip-fil i stället för en länk (`SweClockers_the_Game_web_v1.0.0_47d3103.zip`)? Packa upp den och dubbelklicka **inte** på `index.html`: webbläsaren stoppar det och du får en tom sida. Spelet måste serveras av en webbserver. Öppna en terminal i den uppackade mappen och kör `python -m http.server 8060` (`python3` på Mac och Linux), och öppna sedan `http://localhost:8060`. Har du inte Python är Windows-versionen enklare.

## 2. Kontroller

| Tangent | Gör |
|---|---|
| Piltangenter eller WASD | Gå |
| Z eller mellanslag (A) | Välj, prata |
| X (B) | Tillbaka, öppna väskan på kartan (håll nere för att lämna en diskussion) |
| Esc eller P | Paus |
| M | Karta |

Handkontroll fungerar också. I Chrome och Firefox måste du trycka på en knapp på den först, annars ser inte webbläsaren den. Enter gör ingenting.

## 3. Så testar du

- **Spela som du själv vill.** Läs ingen guide och fråga ingen. Spelets egen text är guiden. Går du vilse finns **Uppdrag** i pausmenyn (Esc eller P).
- **Använd inte fusk före slutet.** Spelet har ett gammalt fusk, och Stammisen på Startsidan kan hjälpa dig minnas det. Använder du det blir du odödlig, och då säger dina svar om svårigheten ingenting. Prova det gärna när du är klar.
- **Starta inte om** med Nytt spel mitt i, om du inte vill börja om på riktigt. Nytt spel raderar sparfilen (spelet frågar först).
- **Anteckna medan du spelar.** En rad räcker: var du var, vad som hände och vad du väntade dig. Det är svårt att minnas i efterhand, särskilt när något irriterar.
- **Hör av dig direkt** om spelet kraschar eller hänger sig, se nedan.

## 4. Vad du ska spela

Målet är att ta dig från Startsidan till slutet ("Sajten är räddad!"). Sajten är forumet självt. Varje sektion är en stad och varje tråd en byggnad. Längs vägen kan det börja en diskussion av sig självt, och i varje sektion väntar en boss.

Det här vill vi att du kommer i kontakt med. Du behöver inte göra det i någon särskild ordning, och inget av det är ett krav:

- **Startsidan:** prata med folk, läs nyhetstråden och kommentera den (välj ton), svara på frågan i hjälptråden.
- **Marknad:** läs annonserna noga, köp, pruta när du kan och lägg ut en egen annons.
- **Dagens fynd (Fyndtrådar):** butikernas erbjudanden. Läs noga innan du gillar något.
- **Diskussionerna längs vägen:** prova alla fem valen i menyn, även att lämna tråden (håll nere X).
- **De fyra sektionerna med sina bossar:** Stationära datorer, Grafikkort, Kylning och överklockning och Övriga ämnen. Nya sektioner öppnas när du klarat tidigare steg.
- **Pausmenyn:** Uppdrag och Logg, och Inställningar (prova ljudreglagen, Helskärm och Skärmskakning).
- **Spara och fortsätt:** gå till titelskärmen via pausmenyn och välj Fortsätt. Hamnar du där du var?
- **Slutet:** epilog, eftertexter och sedan skärmen "Din tråd i siffror". Skriv av eller ta en skärmdump av den.

### Moderatorn (en särskild uppgift)

I Övriga ämnen finns dörrar vars namn börjar med "Apropå", "Sidospår" eller "Se även". Första gången du går genom en får du en varning. Gör det en gång till och se vad som händer. Ingen har spelat den för hand ännu, så vi vill veta hur det gick: blev du fast, kom du undan, förstod du vad som pågick? Mötte du honom inte på egen hand, gå tillbaka dit efter slutet (välj "Utforska Sajten igen") och prova med flit.

## 5. Om något går sönder

- Beskriv var du var, vad du tryckte på och vad du väntade dig. Kan du få det att hända igen, skriv hur.
- **Windows:** skicka gärna den senaste filen i `%APPDATA%\Godot\app_userdata\SweClockers the Game\logs` (klistra in sökvägen i Utforskarens adressfält) och en skärmdump (Windowstangenten + Shift + S).
- **Webbläsaren:** tryck F12 och öppna fliken Konsol. Första raden ska vara `[Game] v1.0.0 (47d3103) Godot 4.7.2.stable`. Skicka den och eventuella röda rader, och en skärmdump.

---

## Formulär

Kopiera allt i rutan nedan till ett mejl eller ett meddelande och fyll i. Du behöver inte besvara allt. Frågor med ★ är viktigast. Skalorna förklaras vid frågan.

```text
SPELTEST: SweClockers: The Game. Mina svar

A. OM DIG OCH DATORN
A1 ★ Versionen på titelskärmen (längst ned till vänster):

A2 ★ Hur spelade du? Windows-exe, webbläsare (vilken och på vilket system)
     eller handkontroll (vilken)?

A3   Datorn: ungefär processor, grafikkort, RAM och skärmupplösning:

A4   Ljud: hörlurar, vanliga högtalare eller högtalarna i en bärbar?

A5   Hur van är du vid spel som Zelda och Pokémon (strider i menyer)?
     1 = ovan, 5 = mycket van. Läser eller skriver du på
     SweClockers forum (aldrig / läser / skriver)?

B. STARTEN
B1 ★ Hur gick det att få igång spelet? 1 = krångligt, 5 = enkelt.
     Vad hakade upp sig? Vad stod det exakt i varningsrutorna (SmartScreen,
     webbläsarens nedladdningsvarning)?

B2   Webben: ungefär hur lång tid tog det att ladda? Hörde du ljud efter
     första tangenttrycket på titelskärmen?

C. GENOMSPELNINGEN
C1 ★ Kom du till slutet ("Sajten är räddad!")? Om inte: var slutade du och varför?

C2 ★ Siffrorna på slutskärmen "Din tråd i siffror":
     Speltid:
     Rang:
     Upp-tummar:
     Poäng:
     Samlarobjekt:

C3 ★ Rang och poäng direkt efter varje boss (statusraden längst ned till vänster
     växlar mellan poäng och rang). Det du minns eller har skrivit ned:
     Efter bossen i Stationära datorer:
     Efter bossen i Grafikkort:
     Efter bossen i Kylning och överklockning:
     Efter bossen i Övriga ämnen:

C4 ★ Vad gjorde du utöver det som krävs för att ta dig vidare?
     Kommenterade nyhetstrådar (av 5):
     Svarade på hjälpfrågor (av 5):
     Gillade fynd i Dagens fynd (hur många):
     Lade ut en egen annons på Marknad (ja/nej):
     Samlarobjekt (av 5):
     Ungefär hur många diskussioner längs vägen:
     Mötte Moderatorn (ja/nej):

C5   Hur många gånger förlorade du en diskussion? Hur många gånger förlorade du
     mot en boss eller fick tråden låst? Blev du avstängd av Moderatorn?

D. SVÅRIGHET
D1 ★ Hur svårt var det? 1 = för lätt, 3 = lagom, 5 = för svårt.
     Diskussionerna längs vägen:
     Bossarna:
     Marknad och Dagens fynd (vad man ska köpa och till vilket pris):
     Helheten:

D2 ★ Hur spelade du diskussionerna? Tryckte du nästan bara Argumentera, mest
     Argumentera men blandade, eller blandade du jämnt? Använde du Håll god ton,
     Källhänvisning, Prylar eller Lämna tråden?

D3 ★ Var någon diskussion orättvis eller omöjlig? Vilken fiende, vilken nivå
     ("Nivå N" visas), var i spelet och vad hände?

D4 ★ Fastnade du, så att du inte visste vad du skulle göra eller vart du skulle gå?
     Var, hur länge och vad löste det?

D5   Vad förstod du inte i diskussionerna? Till exempel Fokus, Triggad, Lagg,
     Spamkopior, Fisketrollets "!" eller att Besserwissern spärrade en handling.

D6   Marknad och Dagens fynd: kunde du se skillnad på ett riktigt fynd och en bluff?
     Blev du lurad någon gång? Var Betyget (Toppklass till Undvik) tydligt?

D7   När du förlorade upp-tummar efter ett nederlag: kändes det för hårt, lagom
     eller för milt?

E. KÄNSLAN I SPELET
E1 ★ Textfarten i diskussioner och dialoger: för snabb, lagom eller för långsam?
     Hur kändes det att trycka A för varje textsida? Raden "... dyker upp i
     tråden!" som inleder varje diskussion: hann du läsa den, eller stod den
     kvar för länge?

E2 ★ Hur ofta kom diskussionerna längs vägen? För ofta, lagom eller för sällan?

E3 ★ Bossarna: förstod du regeln i varje bosstrid (Beigetornets rusning,
     GrillForces värme, Glödvolts ström, Stortrollets trollmat)? Hur långa var
     striderna? Förlorade du av något du inte förstod?

E4 ★ Skärmskakningen och de korta "frysningarna" när något träffar (i diskussioner
     och bosstrider): för mycket, lagom, för lite eller märkte du dem inte?
     Provade du Skärmskakning Av i Inställningar? Blev du illamående eller störd?

E5   Hur lång kändes helheten: för kort, lagom eller för lång?

F. MODERATORN
F1 ★ Mötte du Moderatorn? Ja av misstag, ja med flit eller nej.

F2 ★ Förstod du att han kom? Kom du undan (och hur: genom den andra byggnaden eller
     ut på vägen) eller blev du avstängd? Ungefär hur lång tid tog jakten?

F3 ★ Var jakten rättvis? 1 = orättvis, 5 = rättvis. Straffet för avstängning
     (förlorade upp-tummar, du vaknar vid Kaffemaskinen): för hårt, lagom eller
     för milt?

F4   Första gången du kom undan fick du poäng. Borde du få upp-tummar också?
     Ja, nej eller spelar ingen roll?

G. LJUD
G1 ★ Musik och ljudeffekter: musiken för hög, lagom eller för låg? Effekterna för
     höga, lagom eller för låga? Ändrade du reglagen i Inställningar?

G2 ★ Efter en vunnen diskussion eller bosstrid spelas en segermelodi på cirka
     14 sekunder, och områdets vanliga musik kommer tillbaka först efter den.
     Kändes det för långt, lagom eller för kort? Märkte du att musiken var borta?

G3   Klangen när du väljer Nytt spel: låter den som en dator som startar, eller
     som ljudet när man gillar något?

G4   Moderatorn: var jaktmusiken spänd utan att bli tjatig? Var hammarslaget
     tungt nog? Lät ljudet när du kom undan som lättnad, eller som Gilla-ljudet?

G5   Knäppar, hack, tysta hål eller plötsliga hopp i musiken? Ljud som var för höga
     eller för tjatiga? Var hände det?

G6   Webben: bytte du flik eller minimerade fönstret en stund? Kom ljudet
     tillbaka som det skulle?

H. TEXT OCH SKÄMT
H1 ★ Stavfel, konstiga formuleringar och ord som ingen på SweClockers skulle säga.
     Skriv var (plats och vem som pratar), vad som stod och vad som borde stå:

H2   Vilka skämt fungerade och vilka föll platt?

H3   Såg du något som kändes för nära en riktig person eller ett riktigt företag?

I. GRAFIK, KONTROLLER OCH PRESTANDA
I1 ★ Gick spelet jämnt? Var det hack eller segt i promenaden, diskussionerna,
     bosstriderna, när skärmen byter eller när musiken byter? Vilken skärm var värst?

I2   Helskärm (Inställningar, Helskärm): fungerade det? På Windows: hur ser
     programmets ikon ut i Utforskaren och i aktivitetsfältet?

I3   Läsbarhet: vilken figur eller fiende var svårast att tolka? Såg något ut som
     en sak du kunde plocka upp men som inte gick (till exempel något på golvet)?

I4   Tangentbord: kändes styrningen bra? Prövade du musen i menyerna?

I5   Handkontroll, om du har en: vilken? Fungerade den direkt efter en
     knapptryckning? Stämde knappnamnen under Inställningar, Kontroller,
     Handkontroll med din kontroll? Fick du ljud utan att trycka på en tangent
     eller klicka?

J. BUGGAR
J1 ★ Kraschar, fel och konstigheter: var, vad du gjorde, vad som hände och om du
     kan få det att hända igen.

K. HELHETEN
K1 ★ Det bästa med spelet:
     Det sämsta med spelet:

K2 ★ Hur troligt är det att du skulle rösta på det här spelet om du såg det i
     tävlingen? 1 = inte alls, 5 = säkert.

K3   Hur skulle du beskriva spelet för en kompis, i en mening?

K4   Något vi inte frågade om?
```

Tack! Det du hittar gör spelet bättre, och det som gick fel kan hamna i tävlingens redogörelse.
