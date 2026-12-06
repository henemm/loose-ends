# Context: #1047 (Epic #1042, S4) Mac – Zeile in „Jetzt“ mit Maus und Tastatur verschieben

## Request Summary

Auf dem Mac soll eine freie Zeile in „Jetzt“ (kein Termin mit Uhrzeit heute) an eine andere Stelle kommen:
mit der Maus (Ziehen) und mit der Tastatur (Wahltaste+Pfeil hoch/runter verschiebt die gewählte Zeile um einen Platz).
Anker (Uhrzeit heute) bleiben fest; die bisherigen Tasten (#480: Pfeile wählen, Leertaste erledigt, Entf fragt) bleiben.
Vorgänger: #1044 (Feld `nowSlot`, Regel), #1045 (Ziehen iPhone/iPad), #1046 (Reihenfolge an Claude), alle gemergt.

## Related Files

| Datei | Rolle |
|---|---|
| `Shared/Models/RowKeyAction.swift` (48 Z.) | reine Tastenregel `RowKey` (up, down, space, delete) → `RowKeyAction` (select, complete, delete, ignore). Hier käme `moveUp`/`moveDown` dazu. |
| `LooseEnds/Views/StartPage.swift` | `NowBlock(onReorder: { actions.save("reorder") })` (Z. 80, auf allen Plattformen); `macNowRow` (Z. 172: `Button` + `.contextMenu` + `.onTapGesture` + `wideListRow`); `keyed` (Z. 222: `onKeyPress` nur für bare Tasten, Modifikatoren → `.ignored`; `onMoveCommand`-Rückfall, `bareKey`); `handle(_:)`; `rowIDs` (gezeigte Zeilen, gefaltet 5). |
| `LooseEnds/Views/StartZones.swift` | `NowBlock`: `ForEach(shown) … .moveDisabled(anchor)` und `.onMove { TaskActions.moveNow(now.all, anchors:, from:, to:) }` (Z. 186–210). Das `onMove` hängt auch auf dem Mac schon an. |
| `Shared/Services/TaskActions.swift` | `moveNow(rows, anchors, from: IndexSet, to:)` (Z. 97): reine Logik, schreibt `nowSlot` über `NowDrop`, lehnt Anker, Nichtbewegung ab; gibt `Bool` zurück. Für die Tastatur wiederverwendbar: hoch = `to: i-1`, runter = `to: i+2`. |
| `LooseEndsTests/NowMoveTests.swift` | Unit-Tests zu `moveNow`/`NowDrop` (inkl. Zufallstest mit festem Startwert). |
| `LooseEndsUITests/MacKeyboardTests.swift` | Mac-Tasten-Tests (`testStartArrowsSelectAndSpaceCompletes`, `testStartDeleteAsksFirst` …), läuft im CI-Job „Mac Gallery (macOS)“. |
| `LooseEndsUITests/MacGalleryTests.swift` | dort lag `testNowRowDraggedWithTheMouse` (entfernt in 31cd3cb9, Wortlaut in der Git-Historie und im Issue). |
| Startoption `--ui-testing-now-order` | fünf Aufgaben, Uhr 08:00: Zahnarzt (Anker 09:30), Anna anrufen, Telefonat, Steuerbescheid, Wäsche. |

## Existing Patterns

- Tasten: reine Regel in `Shared/Models` (testbar ohne UI), View führt nur aus (`handle`).
- Verschieben: eine Stelle (`TaskActions.moveNow`), alle Hosts rufen sie; Speichern über `actions.save("reorder")`, keine Revision.
- Mac-UI-Belege nur aus der CI (`MacGalleryTests`, `MacKeyboardTests`), nie von Hennings Mac.
- Generisch prüfen: Regel per Zufallstest mit festem Startwert, Einzelfälle nur als Randfälle (CLAUDE.md, 2026-12-05).

## Dependencies / Dependents

- Abhängig von: `ViewRules.now` (`all`, `anchorIDs`), `NowDrop`, `nowKey`.
- Wer `RowKeyAction` nutzt: `TaskListView` (Mac-Listen) und `StartPage`. Neue Tasten dürfen das Verhalten in `TaskListView` nicht ändern (dort gibt es kein Verschieben).
- `TranscriptCodec` liest `now.order` (#1046) – folgt automatisch der neuen Reihenfolge.

## Existing Specs

- `docs/specs/feat-1042-s2-jetzt-ziehen.md` (#1045): Z. 90 „Mac: Ziehen in `List` ist nativ; zu prüfen ist, dass `Button`/`onTapGesture` in `macNowRow` den Zug nicht schlucken.“ AC-2 (geändert 2026-12-05): Maus-Ziehen auf dem Mac im ersten CI-Lauf **nicht belegbar, die Zeile blieb an ihrem Platz** → zu #1047. AC-10: der Mac behält das Kontextmenü.
- `docs/specs/feat-1042-s1-jetzt-reihenfolge.md`, `feat-1042-s3-jetzt-an-claude.md`.

## Risks

1. **Maus-Ziehen auf dem Mac geht heute nicht** (CI-Befund #1045). Mögliche Ursachen, in der Analyse zu klären und nachzustellen:
   `Button`/`.onTapGesture` in `macNowRow` fangen den Mausdruck; `.contextMenu`; `.focused`/`onKeyPress` auf der Liste;
   oder das XCUITest-`click(forDuration:thenDragTo:)` löst in einer SwiftUI-`List` auf macOS keinen Zug aus (Testproblem statt App-Problem).
   Zuerst recherchieren (macOS `List` `onMove` mit Button-Zeilen, XCUITest Drag in macOS List).
2. Wahltaste+Pfeil: `onKeyPress` lehnt Modifikatoren heute ab, `onMoveCommand` prüft `bareKey`. macOS nutzt ⌥↑/⌥↓ in Listen evtl. selbst (Scrollen/Seitenanfang) – Konflikt prüfen.
3. Gefaltete Liste (5 Zeilen): Verschieben aus der fünften nach unten zieht eine versteckte Zeile nach oben; Auswahl muss der Zeile folgen und sichtbar bleiben.
4. Verschieben an einem Anker vorbei: `moveNow` erlaubt Ablage vor/nach Ankern; die Taste soll in einem Schritt über einen Anker springen können (sonst klemmt die Zeile).
5. Mac-UI-Tests laufen nur in der CI (Job „Mac Gallery“), jede Runde kostet einen CI-Lauf.

## Analysis

### Type
Feature (Tastatur, neu) + Bug-Anteil (Maus-Ziehen auf dem Mac geht nicht, #1045 AC-2).

### Recherche (2026-12-06)
- Apple-Foren: Gesten auf Zeilen/Liste können auf macOS das Zeilenverhalten der `List` blockieren
  (https://developer.apple.com/forums/thread/680228 „onDrag conflicts with clicks on macOS“,
  https://developer.apple.com/forums/thread/677707, https://developer.apple.com/forums/thread/719582);
  `draggable` neben `onMove` schaltet `onMove` ab (https://developer.apple.com/forums/thread/732970).
  Mehrfach-Ziehen in einer SwiftUI-`List` mit `onMove` funktioniert auf dem Mac grundsätzlich
  (https://developer.apple.com/forums/thread/749089).
- XCUITest: `click(forDuration:thenDragTo:withVelocity:thenHoldForDuration:)` ist die Mac-Variante
  (https://developer.apple.com/documentation/xcuiautomation/xcuielement/click(forduration:thendragto:withvelocity:thenholdforduration:)).
- Tasten: `onKeyPress` liefert `modifiers` (macOS 14+), `onMoveCommand` trägt keine Modifikatoren
  (https://developer.apple.com/documentation/swiftui/view/onmovecommand(perform:)); ob die `List` ⌥↑/⌥↓ vorher
  selbst nimmt, ist nicht dokumentiert → im CI-Test belegen; Rückfall wie heute über `onMoveCommand` + `NSEvent.modifierFlags`.

### Reproduktion Maus-Ziehen
Zwei CI-Läufe von #1045 (Runs 47553245123, 47557221405, Job „Mac Gallery“): `testNowRowDraggedWithTheMouse`
(Koordinaten-Klickzug 0,5 s, langsam, 0,5 s halten) → Reihenfolge unverändert. Bild `mac-gallery-now-dragged.png`:
„Anna anrufen“ nur im Hover-Grau, kein Detail geöffnet, keine Bewegung. Also: Der Zug startet gar nicht.

Mögliche Ursachen: (1) `Button` um die Zeile, (2) `.onTapGesture` über der ganzen Zelle, (3) `.contextMenu`,
(4) `.focused`/`onKeyPress`/`onMoveCommand` auf der Liste (`keyed`), (5) XCUITest kann auf macOS keinen
`List`-Zug auslösen (Testproblem).

Diagnose-Lauf (Wegwerf-Zweig `probe-1047-mac-drag`, nie gemergt, Run 47627603236 über `mac-panel-repeat.yml`):
Varianten heute / ohne Button+Tap / ohne Button / ohne Tap / ohne Menü / ohne Tasten / plain ohne Tasten /
„Next up“-Liste (NavigationLink-Zeilen, eigenes `onMove`, Kontrolle für Ursache 5) / längeres Halten / Element-Zug.
Erster Lauf 47627603236 brach vor den Tests ab (`-test-iterations` verlangt ≥ 2), zweiter Lauf 47628302367 mit 2 Iterationen.

**Ergebnis (2/2 je Variante, Beleg `docs/artifacts/feat-1047-mac-jetzt-verschieben/diagnose-ziehen.md`):**
ohne `Button` bewegt sich die Zeile (plain, nobutton, plain-nokeys: 2/2), mit `Button` nie (today, notap, nomenu,
nokeys, längeres Halten, Element-Zug: 0/2). `onTapGesture`, `contextMenu` und die Tasten der Liste sind nicht die Ursache;
XCUITest kann den Zug auf dem Mac auslösen (Ursache 5 widerlegt). Kein Lauf öffnete die Aufgabe.

### Root Cause
Der `Button { open(task) }` um die Zeile in `StartPage.macNowRow` (StartPage.swift ~L178) nimmt den Mausdruck als
Klick an sich; die `List` (NSTableView darunter) beginnt daher keinen Zeilenzug, `onMove` in `NowBlock` wird nie gerufen.
Nebenbefund: „Als Nächstes“ (`NavigationLink`-Zeilen in `TaskListView.openRow`) zieht ebenfalls nicht → eigenes Issue #1053.

### Affected Files
| Datei | Change | Warum |
|---|---|---|
| `LooseEnds/Views/StartPage.swift` | MODIFY | `macNowRow` ohne `Button`: Zeile + `contentShape` + `onTapGesture { open }` (wie Variante nobutton), Bedienhilfe `.isButton` + `accessibilityAction`; `keyed`: ⌥↑/⌥↓ annehmen (nur Wahltaste, sonst wie heute ignoriert), Rückfall in `onMoveCommand` über `NSEvent.modifierFlags`; Ausführung über `TaskActions.moveNow` + `onReorder`-Speichern |
| `Shared/Models/NowKeyMove.swift` | CREATE | reine Regel: (Richtung, Auswahl, gezeigte IDs, Anker, Schreibfeld hat Fokus) → `(from, to)` für `moveNow` oder nichts |
| `LooseEndsTests/NowKeyMoveTests.swift` | CREATE | Zufallstest mit festem Startwert (Listen, Anker, Faltung) + benannte Randfälle; Zusammenspiel mit `moveNow`/`ViewRules.now` |
| `LooseEndsUITests/MacGalleryTests.swift` oder `MacKeyboardTests.swift` | MODIFY | `testNowRowDraggedWithTheMouse` zurück (Geste wie im Diagnose-Lauf), ⌥↓/⌥↑-Test, Klick öffnet weiter (#480) |
| `RowKeyAction.swift`, `TaskListView.swift`, `TaskActions.swift` | — | unverändert |

### Scope / Risk
2 App-Dateien, ~80–110 LoC App-Code (Regel ~40, StartPage ~40–60), Tests extra. Risiko mittel: Ohne `Button` muss der
Klick weiter öffnen und markieren (#480 AC-7/8) und VoiceOver die Zeile als bedienbar ansagen; die Mac-Tasten-Tests
(`MacKeyboardTests`) decken das in der CI ab. Ob die `List` ⌥↑/⌥↓ vor `onKeyPress` nimmt, ist nicht dokumentiert →
Rückfall über `onMoveCommand` von Anfang an eingebaut, Beleg im UI-Test.

### Technical Approach
1. Regel `NowKeyMove.resolve`: nur eine gewählte freie Zeile unter den gezeigten bewegt sich, um einen Platz; der
   Nachbar darf ein Anker sein (dann landet die Zeile auf dessen anderer Seite, `moveNow` + `NowDrop` erlauben das, #1045).
   Oben/unten am Rand der gezeigten Zeilen (gefaltet: fünf) passiert nichts – gleiche Grenze wie die Pfeilauswahl (#480 S2 AC-2).
   Anker gewählt, keine Auswahl, Schreibfeld fokussiert → nichts. Die Auswahl bleibt auf der bewegten Zeile.
2. `macNowRow` ohne `Button`.
3. UI-Tests in der CI (Mac Gallery / Mac Keyboard).

### Alternativen
- **Kontextmenü „Nach oben“/„Nach unten“** statt Wahltaste+Pfeil: einfacher (~40 LoC), aber verfehlt die Bitte im Issue; keine ADR betroffen.
- **Griff am Zeilenrand** (`draggable`-Griff) statt der ganzen Zeile: würde den `Button` behalten, aber `draggable` schaltet `onMove` ab (Apple-Forum 732970) und bräuchte eigenes Ablegen.
- **Gefaltet automatisch aufklappen**, wenn die Zeile über die fünfte hinaus soll: +~6 LoC, ändert den Faltzustand als Nebenwirkung.

### Dependencies
`ViewRules.now` (`all`, `anchorIDs`), `TaskActions.moveNow`/`NowDrop`, `NowBlock.limit`, `ChosenRows.start` (Auswahl).
`TranscriptCodec` folgt der neuen Reihenfolge von selbst (#1046).

### Open Questions
Keine für den PO: Verhalten an der Faltgrenze folgt der bestehenden Grenze der Pfeilauswahl (#480); sichtbar neu ist nur,
dass Ziehen und ⌥-Pfeile auf dem Mac gehen, wie im Issue verlangt.
