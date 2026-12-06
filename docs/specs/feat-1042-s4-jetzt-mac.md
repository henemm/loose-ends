---
entity_id: feat-1042-s4-jetzt-mac
type: feature
created: 2026-12-06
updated: 2026-12-06
status: draft
workflow: feat-1047-mac-jetzt-verschieben
---

# Spec: #1047 (Epic #1042, Schnitt S4) Mac: Zeile in „Jetzt“ mit Maus und Tastatur verschieben

## Approval

- [ ] Approved

Grundlage: Epic #1042, Entwurf A (freigegeben 2026-12-05, kein neuer sichtbarer Text, keine Griffe); Kontext und Analyse:
`docs/context/feat-1047-mac-jetzt-verschieben.md`; Beleg der Diagnose: `docs/artifacts/feat-1047-mac-jetzt-verschieben/diagnose-ziehen.md`.
Vorgänger: `docs/specs/feat-1042-s1-jetzt-reihenfolge.md` (#1044, Feld `nowSlot`), `docs/specs/feat-1042-s2-jetzt-ziehen.md` (#1045, `moveNow`,
Ziehen auf iPhone/iPad; AC-2 dort schob den Mac hierher), `docs/specs/feat-1042-s3-jetzt-an-claude.md` (#1046). Kein Entwurf nötig: keine neue
Gestaltung, nur Verhalten.

## Purpose

Auf dem Mac lässt sich eine freie Zeile in „Jetzt“ (Startseite) mit der Maus ziehen und mit ⌥↑/⌥↓ um einen Platz verschieben. Anker (heute fällig,
Uhrzeit noch voraus) bleiben fest. iPhone und iPad bleiben unverändert. Die Mac-Tasten aus #480 (Pfeile wählen, Leertaste erledigt, Entf fragt) bleiben.

**Rein regelbasiert, kein Modell.** Ohne Modell geht es nicht nur, es braucht auch keins: Die Taste übersetzt sich in zwei Indizes für die bestehende `moveNow`.

### Root Cause (Maus)

Der `Button { open(task) }` um die Zeile in `StartPage.macNowRow` nimmt den Mausdruck als Klick; die `List` (NSTableView darunter) beginnt keinen Zeilenzug,
das `onMove` aus `NowBlock` wird nie gerufen. Beleg: CI-Diagnose-Lauf 47628302367 (Wegwerf-Zweig, 2 Iterationen je Variante): ohne `Button` bewegt sich die Zeile
(plain, nobutton, plain-nokeys: 2/2), mit `Button` nie (heute, ohne Tap, ohne Menü, ohne Tasten, längeres Halten, Element-Zug: 0/2). `onTapGesture`, `contextMenu` und
die Tasten der Liste sind nicht die Ursache; XCUITest kann den Zug auf dem Mac auslösen. Nebenbefund „Als Nächstes“ zieht auf dem Mac ebenfalls nicht: eigenes Issue #1053, nicht hier.

## Source

- **File:** `LooseEnds/Views/StartPage.swift`, `Shared/Models/NowKeyMove.swift`
- **Identifier:** `StartPage.macNowRow`, `StartPage.keyed`, `NowKeyMove.resolve`, `TaskActions.moveNow` (unverändert)

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `TaskActions.moveNow(_:anchors:from:to:calendar:)` (#1045) | module | schreibt `nowSlot`, lehnt Anker und Nichtbewegung ab; Indizes über die ganze Folge `now.all`, die gezeigten Zeilen sind ein Präfix davon (gefaltet fünf) |
| `ViewRules.now`, `NowTasks.anchorIDs`, `NowBlock.limit` | module | Folge, Anker, Faltgrenze |
| `RowKeyAction` (#480) | module | bleibt unverändert; Pfeilauswahl und gleiche Randgrenze |
| `NowBlock(onReorder:)` in `StartZones.swift` | view | hängt das `onMove` schon an (auch auf dem Mac); Speichern über `actions.save("reorder")` |
| `ChosenRows.start`, `selectedID` | state | Auswahl bleibt auf der bewegten Zeile |
| `--ui-testing-now-order` | test seed | Zahnarzt (Anker 09:30), Anna anrufen, Telefonat, Steuerbescheid, Wäsche; feste Uhr 08:00 |
| `MacUITestSupport.swift` (`mac…`-Helfer), Job „Mac Gallery (macOS)“ | tests | Mac-UI-Belege nur aus der CI |

## Scope

### Affected Files

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `LooseEnds/Views/StartPage.swift` | MODIFY: `macNowRow` ohne `Button` (`contentShape` + `onTapGesture { open }`, `.accessibilityAddTraits(.isButton)` + `accessibilityAction`); `keyed`: ⌥↑/⌥↓ annehmen, Rückfall über `onMoveCommand`; neue Ausführung `moveChosen(_:)` | 45 |
| `Shared/Models/NowKeyMove.swift` | CREATE: reine Regel | 40 |
| `LooseEndsTests/NowKeyMoveTests.swift` | CREATE: Unit-Tests | zählt nicht (~140) |
| `LooseEndsUITests/MacGalleryTests.swift` | MODIFY: `testNowRowDraggedWithTheMouse` zurück | zählt nicht (~50) |
| `LooseEndsUITests/MacKeyboardTests.swift` | MODIFY: ⌥↓/⌥↑-Test, Klick öffnet weiter | zählt nicht (~70) |
| `RowKeyAction.swift`, `TaskListView.swift`, `TaskActions.swift` | unverändert | 0 |

### Estimated Changes

- Dateien: 5 (2 App-Code, 3 Test); Grenze 4–5.
- LoC: etwa +85 App-Code (Grenze ±250); Tests zählen nicht mit.

## Implementation Details

### Maus

`macNowRow` verliert den `Button`. Die Zeile bleibt `TaskRow` mit `contentShape(Rectangle())` und `.onTapGesture { open(task) }` (Variante „nobutton“ des Diagnose-Laufs: bewegt 2/2).
Wischaktionen, `contextMenu`, `paperRow`, `wideListRow(selected:)` und das Auswahl-Merkmal bleiben. Bedienhilfe: ohne `Button` fehlt die Rolle, deshalb `.accessibilityAddTraits(.isButton)`
und `.accessibilityAction { open(task) }` (Standardaktion), damit VoiceOver die Zeile weiter als bedienbar ansagt und sie öffnet. Der Klick markiert die Zeile wie bisher (`open` setzt `selectedID`, #480).

### Regel `NowKeyMove`

Datei `Shared/Models/NowKeyMove.swift`, rein, ohne UI. Form: `NowKeyMove.resolve(_ direction: Direction, selection: UUID?, shown: [UUID], anchors: Set<UUID>, textFocused: Bool) -> NowKeyMove.Move?`
mit `Direction { up, down }` und `Move { from: Int, to: Int }` (Indizes für `TaskActions.moveNow(now.all, anchors:, from: IndexSet(integer: from), to:)`).
`shown` sind die gezeigten Zeilen von oben nach unten (gefaltet die ersten fünf von `now.all`), also dieselben Indizes wie in `now.all`; der Aufrufer reicht `now.all` an `moveNow`.

Regeln (Ergebnis `nil` heißt: Taste nicht annehmen, nichts schreiben):

1. `textFocused` (Schreibzeile hat Fokus) → `nil`.
2. Keine Auswahl oder Auswahl nicht unter `shown` → `nil`.
3. Gewählte Zeile ist ein Anker → `nil`.
4. `up`: steht die Zeile oben (Index 0) → `nil` (gleiche Grenze wie die Pfeilauswahl, #480 S2). Sonst `Move(from: i, to: i - 1)`.
5. `down`: steht die Zeile auf dem letzten gezeigten Platz → `nil` (gefaltet kein Zug in die versteckte Zeile, kein Auto-Aufklappen). Sonst `Move(from: i, to: i + 2)` (`onMove`-Semantik: Zielindex vor dem Entfernen).
6. Ist der Nachbar ein Anker, landet die Zeile in demselben einen Schritt auf dessen anderer Seite; `moveNow`/`NowDrop` erlauben das (#1045). Der Schritt ist immer genau ein Platz in der gezeigten Folge.

### Ausführung in `StartPage`

`keyed` nimmt ⌥↑/⌥↓ an: in `onKeyPress` genau dann, wenn die Modifikatoren exakt `[.option]` sind (keine weiteren); jede andere Kombination bleibt `.ignored` wie heute (⌘, ⇧, ⌃, ⌥ mit weiteren). Die bloßen Tasten laufen unverändert über `handle`.
`moveChosen(_:)` löst über `NowKeyMove.resolve` auf, ruft `TaskActions.moveNow(ViewRules.now(in: tasks).all, anchors: now.anchorIDs, from:, to:)` und speichert nur bei `true` mit `actions.save("reorder")`
(wie `NowBlock.onReorder`; keine Revision). Gibt `resolve` `nil` oder `moveNow` `false`, ist das Ergebnis `.ignored`. `selectedID` bleibt unverändert, also steht die Auswahl auf der bewegten Zeile; ist sie danach
nicht im Blick, folgt der bestehende `scrollTo` (bei Bedarf zusätzlich bei Änderung von `rowIDs`).
Rückfall: nimmt die `List` ⌥-Pfeile vor `onKeyPress`, greift `onMoveCommand` mit `NSEvent.modifierFlags` (nur Wahltaste, `deviceIndependentFlagsMask`); die bare-Prüfung `bareKey` bleibt für die Pfeilauswahl bestehen. Beide Wege führen zu derselben `moveChosen`; ein behandelter `onKeyPress` löst den Rückfall nicht zusätzlich aus.

## Alternativen

- **Kontextmenü „Nach oben“/„Nach unten“** statt Wahltaste und Pfeil: einfacher (~40 LoC), verfehlt aber die Bitte im Issue und bräuchte neue Menütexte (Katalog, fünf Sprachdateien). Keine ADR betroffen.
- **Griff am Zeilenrand mit `draggable`** statt der ganzen Zeile: würde den `Button` behalten, aber `draggable` schaltet `onMove` ab (Apple-Forum 732970) und bräuchte eigenes Ablegen. Verworfen.
- **Gefaltet automatisch aufklappen**, wenn die Zeile über die fünfte hinaus soll: +~6 LoC, ändert den Faltzustand als Nebenwirkung. Verworfen (Nicht-Ziel).
- **Regelweg vs. Modell:** kein Modell im Pfad (ADR-22); die Regel ist die ganze Lösung.

## Nicht-Ziele

- Kein Ziehen in „Als Nächstes“ (Nebenbefund, #1053).
- Kein Auto-Aufklappen der Faltung und kein Zug aus oder in die versteckte Zeile.
- Kein Kontextmenü „Nach oben/unten“, kein Griff, kein neuer sichtbarer Text.
- Keine Änderung an `RowKeyAction`, `TaskListView` (Mac-Listen ohne Verschieben), `TaskActions`, iPhone/iPad.
- Keine Geräteprüfung durch Henning.

## Test Plan

### Automated Tests (TDD RED)

Unit-Tests `LooseEndsTests/NowKeyMoveTests.swift` (CLAUDE.md „Generisch prüfen, nicht am Beispiel“): ein Zufallstest mit festem Startwert über viele erzeugte Fälle, die Eigenschaft als Erwartung, dazu benannte Randfälle.

- [ ] **Zufallstest Regel** (fester Startwert, mindestens 500 Fälle): GIVEN beliebige Listenlänge 1…12, beliebige Ankerpositionen, Faltung (gezeigt = min(Länge, 5) oder alle), beliebige Auswahl (auch keine oder fremde) und Richtung WHEN `resolve` THEN `nil` genau dann, wenn Schreibzeile fokussiert, keine gültige Auswahl unter den gezeigten, Auswahl ist Anker, oder die Zeile steht am Rand der gezeigten Zeilen in Zugrichtung; sonst `from` = Index der Auswahl und `to` = `from - 1` (up) bzw. `from + 2` (down).
- [ ] **Zufallstest mit `moveNow` und `ViewRules.now`** (fester Startwert, Aufgaben mit Ankern verschiedener Minuten, freien Zeilen mit und ohne `nowSlot`, feste Uhr; Ties ausgeschlossen): GIVEN ein beliebiger Aufbau und ein Zug mit Ergebnis ungleich `nil` WHEN `moveNow` mit `from`/`to` läuft THEN gibt es `true`, die neue Folge `ViewRules.now(...).all` ist die alte, in der die gewählte Zeile mit ihrem Nachbarn in Zugrichtung die Plätze getauscht hat (ein Platz, auch über einen Anker); alle Anker behalten ihre Zeile relativ zueinander und die Menge der Ids, `nowCount` und das Knäuel bleiben gleich; es entsteht keine `Revision`.
- [ ] **Zufallstest Nicht-Anker unverändert:** GIVEN ein Ergebnis `nil` WHEN der Aufrufer nichts ausführt THEN bleibt jedes `nowSlot` unverändert (Regel schreibt nie selbst).
- [ ] Randfall: GIVEN gefaltet, gewählte Zeile auf Platz 5 (Index 4) von acht WHEN down THEN `nil` (kein Zug in die versteckte Zeile).
- [ ] Randfall: GIVEN gewählte Zeile auf Platz 1 WHEN up THEN `nil`; GIVEN Anker oben und Auswahl auf Platz 2 WHEN up THEN `Move(1, 0)` und die Zeile steht vor dem Anker.
- [ ] Randfall: GIVEN zwei Anker nebeneinander, Auswahl direkt darüber WHEN down THEN steht die Zeile hinter dem ersten Anker, in einem Schritt.
- [ ] Randfall: GIVEN Auswahl ein Anker oder keine Auswahl WHEN up/down THEN `nil`.
- [ ] Randfall: GIVEN eine Liste mit nur einer Zeile WHEN up oder down THEN `nil`.

UI-Tests, nur im CI-Job „Mac Gallery (macOS)“ (Sandbox der echten App), Start mit `--ui-testing --ui-testing-now-order`, feste Uhr 08:00:

- [ ] **`testNowRowDraggedWithTheMouse`** (`MacGalleryTests`, Wortlaut aus Issue #1047, Geste wie im Diagnose-Lauf: Koordinaten-Klickzug von „Wäsche“ auf „Anna anrufen“, 0,5 s halten, langsam, 0,5 s halten): GIVEN die Standardfolge Zahnarzt, Anna anrufen, Telefonat, Steuerbescheid, Wäsche WHEN „Wäsche“ auf „Anna anrufen“ gezogen THEN steht „Wäsche“ nach `frame.minY` vor „Anna anrufen“, Anker bleiben auf ihren Plätzen, `nowCount` bleibt 5; Bilder `mac-gallery-now-before-drag` und `-dragged`, geöffnet und beschrieben.
- [ ] **⌥↓/⌥↑-Test** (`MacKeyboardTests`): GIVEN „Anna anrufen“ gewählt WHEN ⌥↓ THEN steht sie nach „Telefonat“ (ein Schritt über den Anker); WHEN danach ⌥↑ THEN wieder vor „Telefonat“; GIVEN „Zahnarzt“ (Anker) gewählt WHEN ⌥↓ THEN unverändert; GIVEN die erste/letzte freie Zeile an der Faltgrenze WHEN weiter in die Randrichtung THEN unverändert; die Auswahl (Merkmal `selected`) bleibt auf der bewegten Zeile.
- [ ] **Klick öffnet weiter** (`MacKeyboardTests`, #480 AC): GIVEN die Startseite ohne `Button` WHEN auf eine Zeile in „Jetzt“ geklickt wird THEN öffnet sich das Detail dieser Aufgabe und die Zeile ist markiert.
- [ ] **Bestehende `MacKeyboardTests` bleiben grün:** Pfeile wählen, Leertaste erledigt, Entf fragt; ⌘/⇧/⌃-Kombinationen und ⌥ mit weiteren Modifikatoren werden weiter ignoriert.

## Acceptance Criteria

- **AC-1:** GIVEN eine freie Zeile in „Jetzt“ auf der Mac-Startseite WHEN sie mit der Maus auf einen anderen Platz gezogen und abgelegt wird THEN steht sie dort, bleibt nach Neuaufbau dort, und die Folge folgt `moveNow` wie auf iPhone/iPad. Test: `testNowRowDraggedWithTheMouse` (CI), Bilder.
- **AC-2:** GIVEN eine Zeile mit Uhrzeit (Anker) WHEN sie gezogen wird oder ⌥↑/⌥↓ bei ihr gedrückt wird THEN bewegt sie sich nicht und nichts wird geschrieben. Test: `NowKeyMoveTests`, ⌥-Test (CI).
- **AC-3:** GIVEN eine gewählte freie Zeile WHEN ⌥↓ oder ⌥↑ (nur die Wahltaste) gedrückt wird THEN verschiebt sie sich um genau einen Platz in der gezeigten Folge; ist der Nachbar ein Anker, steht sie in demselben Schritt auf dessen anderer Seite. Test: Zufallstest mit `moveNow`, ⌥-Test (CI).
- **AC-4:** GIVEN die gewählte Zeile steht am oberen oder unteren Rand der gezeigten Zeilen (gefaltet: fünf) WHEN ⌥ in Randrichtung THEN passiert nichts, auch kein Zug in die versteckte Zeile und kein Aufklappen. Test: Zufallstest, Randfälle.
- **AC-5:** GIVEN keine Auswahl, ein Anker gewählt oder die Schreibzeile hat Fokus WHEN ⌥↑/⌥↓ THEN wird die Taste nicht angenommen (`nil`, `.ignored`), nichts geschrieben. Test: Zufallstest.
- **AC-6:** GIVEN ein Zug per Taste WHEN ausgeführt THEN bleibt die Auswahl auf der bewegten Zeile, gespeichert wird nur bei `true` über `actions.save("reorder")`, es entsteht keine `Revision`; Zahl über „Jetzt“, Symbolzahl, Mitgliedschaft und Knäuel bleiben unverändert (#637). Test: Zufallstest mit `moveNow`, ⌥-Test.
- **AC-7:** GIVEN die Zeile ohne `Button` WHEN sie angeklickt wird THEN öffnet sie wie bisher das Detail und markiert sich (#480); die Zeile trägt `.isButton` und eine Standardaktion „öffnen“ für VoiceOver. Test: Klick-Test (CI), Prüfung des Merkmals im selben Test.
- **AC-8:** GIVEN bare Pfeiltasten, Leertaste, Entf und alle anderen Modifikator-Kombinationen WHEN gedrückt THEN verhalten sie sich wie vor diesem Schnitt (Pfeile wählen, Leertaste erledigt, Entf fragt; ⌘, ⇧, ⌃ und ⌥ mit weiteren Modifikatoren ignoriert). Test: bestehende `MacKeyboardTests`.
- **AC-9:** iPhone und iPad bleiben unverändert (Haltegeste, kein Menü, `NowBlock` wie in #1045); `RowKeyAction`, `TaskListView` und `TaskActions` sind in diesem Schnitt nicht geändert; Mac-Listen außer „Jetzt“ verschieben nicht. Test: bestehende Unit- und UI-Tests, Diff-Prüfung.
- **AC-10:** Kein neuer sichtbarer Text und kein neues Katalogwort; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- **AC-11:** Das Maus-Ziehen und die Tasten sind auf dem Mac belegt: Belege nur aus der CI (Job „Mac Gallery (macOS)“, Artefakt `MacGallery`), Bilder geöffnet und beschrieben, nichts von Hennings Mac.

## Definition of Done

- [ ] Alle ACs belegt; `NowKeyMoveTests`, `NowMoveTests`, voller Unit-Lauf und Skript-Tests grün
- [ ] CI-Job „Mac Gallery (macOS)“ grün mit `testNowRowDraggedWithTheMouse`, ⌥-Test und Klick-Test; Bilder geöffnet und beschrieben
- [ ] Simulator-Stufe 2 für iOS: `./scripts/sim.sh build` und `./scripts/sim.sh test-proof StartNumberTests` unverändert grün (Regression, iPhone-Verhalten unberührt)
- [ ] Doku: ein Satz in `docs/project/02-datenmodell-und-ansichten.md` und `CLAUDE.md` („Jetzt“ lässt sich auf dem Mac ziehen und mit ⌥↑/⌥↓ verschieben, `NowKeyMove`)
- [ ] PR mit `Closes #1047`, CI grün, gemergt

## Abnahme

Stufe 1: `NowKeyMoveTests`, `NowMoveTests`, voller Unit-Lauf, Skript-Tests. Stufe 2: Mac-Belege aus der CI (Job „Mac Gallery (macOS)“), iOS-Simulator für die Regression.
Stufe 3: **Kein Pfad der Geräteliste berührt.** (`LooseEnds/Views`, `Shared/Models` und die Tests stehen nicht in der Liste; `Shared/Persistence/`, `project.yml`, Entitlements, `Info.plist` bleiben unberührt.)
Henning bekommt keine Testpunkte.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine neue.
- **Rationale:** Der Nachtrag zu ADR-17 („Jetzt“ ist von Hand ordenbar, Anker bleiben fest) steht schon in S1. Dieser Schnitt folgt den bestehenden Mustern (reine Regel in `Shared/Models`, `moveNow`, keine Revision),
  ohne neue Abhängigkeit, ohne Modell, ohne Schemaänderung.

## Changelog

- 2026-12-06: Initial spec created
