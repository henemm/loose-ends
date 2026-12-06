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
Ergebnis: siehe unten (wird nachgetragen).
