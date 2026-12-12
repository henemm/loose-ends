---
entity_id: feat-1067-mac-loose-ends-verschieben
type: feature
created: 2026-12-12
updated: 2026-12-12
status: draft
workflow: feat-1067-mac-loose-ends-verschieben
---

# Mini-Spec: #1067 (Epic #1064, Schnitt S3) Mac: Aufgaben ohne Datum in „Loose ends“ mit Maus und ⌥↑/⌥↓ verschieben

## Approval

- [ ] Approved

## Purpose

Auf iPhone und iPad lässt sich seit #1066 eine Zeile des Blocks „Kein Datum“ in „Loose ends“ ziehen; der Platz bleibt
(`TaskItem.looseSlot`, #1065). Auf dem Mac geht das noch nicht. S3 holt den Mac nach, nach dem Vorbild von „Jetzt“ (#1047):
**mit der Maus ziehen** und **mit ⌥↑/⌥↓ die gewählte Zeile um einen Platz verschieben**. Kein neuer sichtbarer Text, kein
neues Zeichen; die Einfügelinie beim Ziehen ist die der System-Liste. Das Kontextmenü (Rechtsklick) bleibt auf dem Mac
(`nowRowMenu` gibt dort das Menü). Schreiben wie #1066: `TaskActions.moveLoose`, keine Revision (ADR-6), danach
`actions.save("reorder")`. Rein regelbasiert, kein Modell.

## Source

- **File:** `LooseEnds/Views/TaskListView.swift`
- **Identifier:** `looseEndsSections` (Zug auch auf macOS), `keyed` (⌥↑/⌥↓), neu `moveChosenLoose`, `looseUndatedBlock`

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `TaskActions.moveLoose` (#1066) | module | schreibt den `looseSlot` an der Ablage |
| `NowKeyMove.resolve` (#1047) | module | reine Regel: eine Stelle hoch/runter, Ränder, gesperrte Zeilen (hier: durchgestrichene Zeile im Erledigt-Fenster), Schreibfeld |
| `ViewRules.looseEndsStage`, `ViewRules.leftovers` | module | welche Zeilen den Block „Kein Datum“ bilden, in der gezeigten Reihenfolge |
| `ChosenRows` / `selectedID` (#480) | view | die gewählte Zeile, die ⌥-Pfeile bewegen; die Wahl bleibt auf der bewegten Zeile |
| `--ui-testing-loose-order` (#1066) | test seed | vier Zeilen ohne Datum, eine datierte |

## Scope

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `LooseEnds/Views/TaskListView.swift` | MODIFY: `#if os(iOS)` um den Zug entfällt; ⌥↑/⌥↓ in `onKeyPress` und `onMoveCommand` nur in „Loose ends“ | ~45 |
| `Shared/Services/TaskActions.swift` | MODIFY: `moveLooseByKey(_:selection:direction:locked:textFocused:) -> Bool` (Regel `NowKeyMove.resolve` mit gesperrten Zeilen als Anker, dann `moveLoose`) | ~15 |
| `LooseEndsTests/LooseKeyMoveTests.swift` | CREATE: Eigenschaftstest ⌥-Pfeil + `moveLoose` über Zufallsblöcke | zählt nicht |
| `LooseEndsUITests/MacKeyboardTests.swift`, `LooseEndsUITests/MacGalleryTests.swift` | MODIFY: Mac-UI-Tests (Tasten, Maus), laufen in der CI („Mac Gallery“) | zählt nicht |
| `CLAUDE.md` | MODIFY: „the Mac follows in #1067“ → Mac kann es | Doku |

## Acceptance Criteria

- **AC-1:** Auf dem Mac lässt sich in „Loose ends“ eine Zeile des Blocks „Kein Datum“ mit der Maus an eine andere Stelle dieses Blocks ziehen; sie steht danach genau dort, und der Klick beim Ziehen öffnet die Aufgabe nicht (Mac-UI-Test mit `--ui-testing-loose-order`).
- **AC-2:** ⌥↓ bzw. ⌥↑ verschiebt die gewählte Zeile des Blocks „Kein Datum“ um genau einen Platz nach unten bzw. oben; die Wahl bleibt auf der bewegten Zeile, die Aufgabe öffnet sich nicht (Mac-UI-Test).
- **AC-3:** ⌥↑ auf der obersten und ⌥↓ auf der untersten Zeile des Blocks bewegen nichts; ⌥ zusammen mit ⇧, ⌘ oder ⌃ bewegt nichts; eine gewählte datierte Zeile oder eine Zeile in einer anderen Liste bewegt ⌥-Pfeil nicht.
- **AC-4:** Für beliebige Blöcke (zufällig erzeugt mit festem Startwert, viele Fälle: Länge, vorhandene Plätze, Dringlichkeit, gewählte Zeile, Richtung) gilt: nach ⌥-Pfeil (Regel `NowKeyMove.resolve` mit dem Block, dann `moveLoose`) zeigt `ViewRules.bySlotThenWeight` die gewählte Zeile genau einen Platz weiter, alle anderen Zeilen in unveränderter Reihenfolge; am Rand ändert sich nichts.
- **AC-5:** Die durchgestrichene Zeile im Erledigt-Fenster lässt sich weder ziehen noch per ⌥-Pfeil bewegen; eine andere Zeile springt per ⌥-Pfeil über sie hinweg wie über jede Zeile.
- **AC-6:** Kein Verschieben schreibt eine Revision; die bloßen Pfeile, Leertaste und Entf aus #480 wirken in „Loose ends“ unverändert, und der Rechtsklick öffnet auf dem Mac weiter das Menü.
- **AC-7:** iPhone und iPad bleiben wie in #1066 (LooseOrderTests grün, Simulator-Beleg).

## Test Plan

- **Unit (Simulator, `LooseEndsTests/LooseKeyMoveTests.swift`):** Eigenschaftstest AC-4 über 500 zufällige Blöcke mit festem
  Startwert; benannte Randfälle oben/unten, ⌥-Pfeil auf gesperrter Zeile (AC-5), Schreibfeld fokussiert, keine Revision (AC-6).
  Zuerst rot, weil die Hilfsfunktion, die Block und Regel zusammenführt, noch fehlt.
- **Mac-UI (CI „Mac Gallery“):** `MacKeyboardTests.testLooseOptionArrowsMoveOnePlace` (AC-2, AC-3),
  `MacGalleryTests.testLooseRowDraggedWithTheMouse` (AC-1, mit Bild vorher/nachher); bestehende #480-Tests bleiben grün (AC-6).
- **iOS:** `LooseOrderTests` per `./scripts/sim.sh test-proof LooseOrderTests` (AC-7).

## Nicht im Umfang

Ziehen über Blockgrenzen, andere Listen als „Loose ends“, neue Texte oder Zeichen.

## Definition of Done

Unit-Tests grün (Simulator), LooseOrderTests im Simulator grün (`test-proof`), Mac-UI-Tests grün in der CI („Mac Gallery“
mit Bildern), keine Gerätestufe: „Kein Pfad der Geräteliste berührt.“
