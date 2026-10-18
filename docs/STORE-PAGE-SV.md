# itch.io page text, Swedish (P-08)

Draft for the itch.io play page. The page text is Swedish; this note and the `[CHECK]` marks are dev text. The plan's risk table asks for a short how-to for the Windows warning (unsigned build); the rest is the minimum a visitor needs on the same page. The contest write-up is P-11's job and is not covered here.

---

## Kort beskrivning

Rädda Sajten från troll, spam och chipkrig. Ett fanspel för alla som någonsin skrivit "Kan den köra Crysis?".

## Spela

**I webbläsaren.** Starta spelet här på sidan. Ljudet startar först när du trycker på en tangent, det är webbläsarens regel och inte ett fel. Esc stänger helskärm, så pausa med Enter eller P.

**På Windows.** Ladda ned zip-filen, högerklicka och välj Extrahera alla, och starta sedan spelet från den nya mappen. Kör du det direkt från zip-filen saknas filer.

## Kontroller

| Tangent | Gör |
|---|---|
| Piltangenter eller WASD | Gå |
| Z eller mellanslag | Välj |
| X | Avbryt (håll nere i strid för att fly) |
| Esc, Enter eller P | Paus |

## Windows säger att appen är okänd

Windows kan visa rutan "Windows skyddade datorn" när du startar spelet. Det beror på att filen inte är signerad. Ett signeringscertifikat kostar pengar, och det här är ett hobbyprojekt.

1. Klicka på **Mer information** i rutan.
2. Klicka på **Kör ändå**.
3. Spelet startar. Det behöver ingen installation och inget konto, och det sparar bara en liten fil på din dator.

Varnar webbläsaren redan vid nedladdningen att filen inte laddas ned ofta, välj **Behåll**. Vill du hellre slippa allt det här kan du spela webbversionen, som är exakt samma spel.

## Om spelet

Ett fanprojekt. Alla företag och märken i spelet är parodier, och inga riktiga personer avses.

---

ASSUMED:
- The quoted Windows and browser wording ("Windows skyddade datorn", "Mer information", "Kör ändå", "Behåll") is written from memory of a Swedish Windows install. `[CHECK]` it on a real Swedish Windows 10 or 11 machine at M3, when the first Windows zip exists, and fix the strings to match.
- The "only a small file on your PC" claim follows `docs/GDD-systems.md` section 10 (one slot in `user://`). Re-check it if a build ever phones home.
- No SHA-256 line is given; add one next to the download if the final build gets one.
