# itch.io page text, Swedish (P-08)

Draft for the itch.io play page. The page text is Swedish; this note and the `[CHECK]` marks are dev text. The plan's risk table asks for a short how-to for the Windows warning (unsigned build); the rest is the minimum a visitor needs on the same page. The contest write-up is P-11's job and is not covered here.

---

## Kort beskrivning

Rädda Sajten från troll, spam och chipkrig. Ett fanspel för alla som någonsin skrivit "Kan den köra Crysis?".

## Spela

**I webbläsaren.** Starta spelet här på sidan. Ljudet startar först när du trycker på en tangent, det är webbläsarens regel och inte ett fel. Esc stänger helskärm, så pausa gärna med P.

**På Windows.** Ladda ned zip-filen, högerklicka och välj Extrahera alla, och starta sedan spelet från den nya mappen. Kör du det direkt från zip-filen saknas filer.

## Kontroller

| Tangent | Gör |
|---|---|
| Piltangenter eller WASD | Gå |
| Z eller mellanslag (A) | Välj, prata |
| X (B) | Tillbaka, öppna väskan (håll nere för att lämna en diskussion) |
| Esc eller P | Paus |
| M | Karta |

## Windows säger att appen är okänd

Windows kan visa rutan "Windows har skyddat datorn" när du startar spelet. Där står att Microsoft Defender SmartScreen förhindrade att en okänd app startades. Det beror på att filen inte är signerad. Ett signeringscertifikat kostar pengar, och det här är ett hobbyprojekt.

1. Klicka på **Mer information** i rutan. Då visas appens namn och utgivaren, som står som "Okänd utgivare".
2. Klicka på **Kör ändå**.
3. Spelet startar. Det behöver ingen installation och inget konto. Det skriver bara till en egen mapp, `%APPDATA%\Godot\app_userdata\SweClockers the Game`: ditt sparade spel och dina inställningar, några loggfiler och ungefär 1 MB shadercache. Radera mappen så är allt borta.

Varnar webbläsaren redan vid nedladdningen att filen inte laddas ned ofta, välj **Behåll**. Vill du hellre slippa allt det här kan du spela webbversionen, som är exakt samma spel.

## Om spelet

Ett fanprojekt. Alla företag och märken i spelet är parodier, och inga riktiga personer avses.

---

ASSUMED:
- The warning box wording ("Windows har skyddat datorn", "Microsoft Defender SmartScreen förhindrade att en okänd app startades", "Okänd utgivare") was copied from a Swedish Windows PC on 19 Oct (Dennis, first run of the zip); the first draft had "skyddade" from memory. The button names "Mer information" and "Kör ändå" were checked the same way (the app name and "Okänd utgivare" show after "Mer information"). The browser's "Behåll" is still from memory: `[CHECK]` it on a Swedish Windows 10 or 11 machine.
- The first draft said the game "only saves a small file". That was wrong: besides the one save slot (`save.json`, `docs/GDD-systems.md` section 10) the exe writes `settings.cfg` and `audio.cfg`, and Godot itself adds rotating `logs\godot*.log` files and a shader cache of about 1 MB, all inside its `user://` folder. The text now names the folder and what lives in it. The sizes are from Dennis's Windows run, not measured by a script: `[CHECK]` them in the folder on the next Windows run (`docs/RELEASE.md`, Windows checklist). Re-check the claim if a build ever phones home or writes outside that folder.
- No SHA-256 line is given; add one next to the download if the final build gets one.
