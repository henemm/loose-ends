# Diagnose Mac-Ziehen in „Jetzt“ (#1047, 2026-12-06)

Wegwerf-Zweig `probe-1047-mac-drag` (nie gemergt), Run https://github.com/henemm/loose-ends/actions/runs/47628302367,
Job „Mac Panel Repeat (macOS)“ mit `-only-testing:LooseEndsUITests/MacDragProbeTests`, 2 Iterationen.
Geste je Variante: Koordinaten-Klickzug von „Wäsche“ auf „Anna anrufen“ (0,5 s halten, langsam, 0,5 s halten).

| Variante | Zeile | bewegt |
|---|---|---|
| today | heute: Button + onTapGesture + contextMenu + Tasten | 0/2 |
| plain | ohne Button, ohne onTapGesture | 2/2 |
| nobutton | ohne Button, mit onTapGesture | 2/2 |
| notap | Button, ohne onTapGesture | 0/2 |
| nomenu | Button + onTapGesture, ohne contextMenu | 0/2 |
| nokeys | heute, Liste ohne focused/onKeyPress/onMoveCommand | 0/2 |
| plain-nokeys | ohne Button, ohne Tasten | 2/2 |
| nextup | „Als Nächstes“ (NavigationLink-Zeilen) | 0/2 → #1053 |
| today-hold1.5 | heute, 1,5 s halten | 0/2 |
| today-element-fast | heute, Element-Zug, Standardtempo | 0/2 |


**Korrektur (#1053, 2026-12-11):** Die Zeile `nextup` 0/2 ist ein Messfehler. Die Liste hatte zwei Zeilen, und der Ablagepunkt lag unter der
Schwelle für „davor“: „Wäsche“ landete hinter „Anna anrufen“, also an ihrer alten Stelle. Das Ziehen geht dort
(`docs/artifacts/feat-1053-mac-naechstes-ziehen/messung-ziehen.md`).

Kein Lauf öffnete die Aufgabe. Rohzeilen:

```
PROBE today-element-fast moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE today-element-fast moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE today moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE today moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE plain moved=true opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Wäsche", "Anna anrufen", "Telefonat", "Steuerbescheid"]
PROBE plain moved=true opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Wäsche", "Anna anrufen", "Telefonat", "Steuerbescheid"]
PROBE nobutton moved=true opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Wäsche", "Anna anrufen", "Telefonat", "Steuerbescheid"]
PROBE nobutton moved=true opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Wäsche", "Anna anrufen", "Telefonat", "Steuerbescheid"]
PROBE notap moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE notap moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE nomenu moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE nomenu moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE nokeys moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE nokeys moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE plain-nokeys moved=true opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Wäsche", "Anna anrufen", "Telefonat", "Steuerbescheid"]
PROBE plain-nokeys moved=true opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Wäsche", "Anna anrufen", "Telefonat", "Steuerbescheid"]
PROBE nextup moved=false opened=false before=["Anna anrufen", "Wäsche"] after=["Anna anrufen", "Wäsche"]
PROBE nextup moved=false opened=false before=["Anna anrufen", "Wäsche"] after=["Anna anrufen", "Wäsche"]
PROBE today-hold1.5 moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
PROBE today-hold1.5 moved=false opened=false before=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"] after=["Zahnarzt", "Anna anrufen", "Telefonat", "Steuerbescheid", "Wäsche"]
```
