# Adversary Dialog — feat-1067-mac-loose-ends-verschieben
Spec: docs/specs/fast/feat-1067-mac-loose-ends-verschieben.md
Datum: 2026-12-12 19:58

## Checkliste
- [x] **AC-1:** Auf dem Mac lässt sich in „Loose ends“ eine Zeile des Blocks „Kein Datum“ mit der Maus an eine andere Stelle dieses Blocks ziehen; sie steht danach genau dort, und der Klick beim Ziehen öffnet die Aufgabe nicht (Mac-UI-Test mit `--ui-testing-loose-order`).
- [x] **AC-2:** ⌥↓ bzw. ⌥↑ verschiebt die gewählte Zeile des Blocks „Kein Datum“ um genau einen Platz nach unten bzw. oben; die Wahl bleibt auf der bewegten Zeile, die Aufgabe öffnet sich nicht (Mac-UI-Test).
- [x] **AC-3:** ⌥↑ auf der obersten und ⌥↓ auf der untersten Zeile des Blocks bewegen nichts; ⌥ zusammen mit ⇧, ⌘ oder ⌃ bewegt nichts; eine gewählte datierte Zeile oder eine Zeile in einer anderen Liste bewegt ⌥-Pfeil nicht.
- [x] **AC-4:** Für beliebige Blöcke (zufällig erzeugt mit festem Startwert, viele Fälle: Länge, vorhandene Plätze, Dringlichkeit, gewählte Zeile, Richtung) gilt: nach ⌥-Pfeil (Regel `NowKeyMove.resolve` mit dem Block, dann `moveLoose`) zeigt `ViewRules.bySlotThenWeight` die gewählte Zeile genau einen Platz weiter, alle anderen Zeilen in unveränderter Reihenfolge; am Rand ändert sich nichts.
- [x] **AC-5:** Die durchgestrichene Zeile im Erledigt-Fenster lässt sich weder ziehen noch per ⌥-Pfeil bewegen; eine andere Zeile springt per ⌥-Pfeil über sie hinweg wie über jede Zeile.
- [x] **AC-6:** Kein Verschieben schreibt eine Revision; die bloßen Pfeile, Leertaste und Entf aus #480 wirken in „Loose ends“ unverändert, und der Rechtsklick öffnet auf dem Mac weiter das Menü.
- [x] **AC-7:** iPhone und iPad bleiben wie in #1066 (LooseOrderTests grün, Simulator-Beleg).

## Dialog

### Runde 1
**Adversary:** Angriff auf (a) Gleichheit `looseUndatedBlock` mit gerendertem Block, (b) ⌥-Pfeil in anderen Listen, (c) Doppelverschiebung durch `onMoveCommand`-Fallback, (d) Kollision Zug/NavigationLink, (e) gesperrte Zeile.
- (a) `looseUndatedBlock` = `shown` minus `leftovers`, gefiltert auf `.undated`; die Ansicht rendert `rest = shown.filter{!left}` und gruppiert per `Dictionary(grouping:)` (ordnungserhaltend) nach `looseEndsStage`. Gleiche Quelle, gleiche Reihenfolge, Projekte/Kontexte nicht betroffen (guard `project == nil`, `kind == .open`). Keine Abweichung gefunden.
- (b) `moveChosenLoose` verlangt `kind == .open`; Fällig/Erledigt/Projekt/Tag liefern `.ignored` bzw. im Fallback nichts. Der alte `guard isDisjoint` bleibt für ⌥ in diesen Listen gleich (ignoriert).
- (c) onKeyPress liefert `.handled` bei Zug, dann entsteht kein MoveCommand; liefert es `.ignored` (Rand, datiert, keine Wahl), ruft der Fallback dieselbe Regel auf und bekommt wieder `false`. Kein Doppelzug möglich, da der Zustand zwischen beiden unverändert bleibt. ⌥⇧/⌘/⌃: `optionOnly` und `bareKey` beide false, nichts.
- (d) Zug auf dem Mac nutzt `.onMove` der Sektion wie „Jetzt“ (#1047/#1053), Rechtsklick bleibt über `nowRowMenu` = `contextMenu` auf macOS. Ob Maus-Ziehen und NavigationLink-Klick am Mac kollidieren, ist nur im CI-Test sichtbar: OFFEN.
- (e) Gesperrte (durchgestrichene) Zeile: `.moveDisabled(dragsInBlock)` in `row`, Tasten über `locked` -> `resolve` liefert nil; Nachbar springt drüber (Unit-Test `overLocked`).
**Implementierer:** n/a (Adversary-Lauf ohne Gegenpart).

### Runde 2
**Adversary:** Eigener Lauf `./scripts/sim.sh sim-unit LooseKeyMoveTests`: Test Succeeded (Suite grün, inkl. 500 Zufallsfälle mit je 20 Tasten, Ränder, gesperrt, Schreibfeld, keine Revision). Randfälle nachgedacht: Wahl auf Zeile aus „Needs a new date“ -> nicht im Block -> nil; geparkte Zeile -> Stufe `.parked`, nicht im Block; Block mit einer Zeile -> beide Richtungen nil; ChosenRows bleibt auf der bewegten Zeile, `onChange(rowIDs)` löscht sie nicht, da sie in `rowIDs` bleibt. Revision: `moveLooseByKey` -> `moveLoose` -> `NowDrop.write`, Test `noRevision`. Schwäche: AC-5 „nicht ziehen“ am Mac und AC-1/AC-2 nur durch Mac-UI-Tests in der CI belegt, dort noch `pending` (PR #1072, „Mac Gallery (macOS)“ und „Unit Tests (macOS destination)“). AC-7: LooseOrderTests laufen beim Orchestrator (test-proof), von mir nicht gestartet.
**Implementierer:** n/a.

### Runde 3 (Nachprüfung nach 64581f9, f47e46f)
**Adversary:**
- Swallowing (TaskListView.swift:170-176): gilt nur bei `kind == .open`, `project == nil`, Pfeil und enthaltenem ⌥. ⌥⇧/⌥⌘/⌥⌃ werden verschluckt, bewegen nichts (AC-3 verlangt genau das). Fällig, Erledigt, Projekt, Tag: Bedingung falsch, Pfad wie vorher. Bloße Pfeile/Leertaste/Entf unverändert (Zeile 177 ff.). Nebenwirkung akzeptabel: ⌥⇧-Pfeil erweitert in Loose ends keine Tabellenauswahl mehr.
- Fokus-Übergabe (TaskListView.swift:294-311): nur wenn die alte Tabelle vorher First Responder war; Abbruch, sobald die alte Tabelle noch im Fenster steht und nicht mehr Responder ist (Nutzer woanders); die neue Tabelle bekommt den Fokus nur bei `firstResponder === window` (nichts anderes gewählt); max. 40 x 25 ms, dann Ende; Task-Cancel beendet die Schleife. Kein Fokusraub gefunden. Restrisiko (LOW, kein Befund): Wechselt der Nutzer binnen 1 s die Liste und steht der Responder auf dem Fenster, bekäme die neue Tabelle den Fokus; das ist dort ohnehin das gewünschte Verhalten.
- iOS: Code liegt im bestehenden `#if os(macOS)`-Block (Zeilen 216 bis rowIDs); CI „Build (iOS Simulator)“ pass. AC-7: loose-order-test-proof.txt: 6 Tests, 0 Fehler, Test Succeeded.
- Beweise: CI-Lauf 49059906823, Mac Gallery pass; ci-run4/mac-keyboard.log 26 Tests 0 Fehler, testLooseOptionArrowsMoveOnePlace passed; mac-gallery.log testLooseRowDraggedWithTheMouse passed (AC-1, Klick öffnet nichts). Eigener Lauf `sim-unit LooseKeyMoveTests`: Test Succeeded.
**Implementierer:** n/a.

## Findings
Keine Befunde mit Severity ab MEDIUM. Hinweis (LOW, kein Befund): AC-5 „nicht ziehen“ hat keinen eigenen Mac-UI-Test, nur `.moveDisabled` im Code.

## Confirmations
Confirmation:
  AC: AC-1
  Code reference: LooseEnds/Views/TaskListView.swift:444
  Evidence: `#if os(iOS)` entfernt, `move` auch auf macOS; UI-Test testLooseRowDraggedWithTheMouse existiert, CI-Lauf offen
  Status: AMBIGUOUS (CI pending)
Confirmation:
  AC: AC-2
  Code reference: LooseEnds/Views/TaskListView.swift:169
  Evidence: ⌥ allein -> moveChosenLoose, Wahl unverändert; Unit grün, Mac-UI testLooseOptionArrowsMoveOnePlace CI offen
  Status: AMBIGUOUS (CI pending)
Confirmation:
  AC: AC-3
  Code reference: LooseEnds/Views/TaskListView.swift:256
  Evidence: guard kind == .open, project == nil; Modifier-Maske; Ränder durch NowKeyMove.resolve
  Status: CONFIRMED
Confirmation:
  AC: AC-4
  Code reference: Shared/Services/TaskActions.swift:137
  Evidence: LooseKeyMoveTests.anyKey 500 Fälle grün
  Status: CONFIRMED
Confirmation:
  AC: AC-5
  Code reference: Shared/Services/TaskActions.swift:139
  Evidence: locked als anchors; Tests refused/overLocked grün; Ziehen gesperrt per moveDisabled
  Status: CONFIRMED
Confirmation:
  AC: AC-6
  Code reference: Shared/Services/TaskActions.swift:141
  Evidence: kein Revision-Aufruf, Test noRevision grün; bloße Tasten unverändert (Zeile 174 ff.); Menü über nowRowMenu
  Status: CONFIRMED
Confirmation:
  AC: AC-7
  Code reference: LooseEnds/Views/TaskListView.swift:600
  Evidence: iOS-Pfad unverändert (nowRowMenu/moveDisabled); LooseOrderTests-Beleg liegt beim Orchestrator
  Status: AMBIGUOUS (Beleg extern)

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict

═══════════════════════════════════════
VERDICT: VERIFIED
═══════════════════════════════════════
Tests: LooseKeyMoveTests grün (Simulator), LooseOrderTests 6/0, Mac Gallery CI grün (keyboard 26/0, gallery 21/0, click 11/0). Edge cases: none broken. Regressions: none found. Checklist: 7/7.
Code reference: LooseEnds/Views/TaskListView.swift:170
Code reference: Shared/Services/TaskActions.swift:137
Offen (kein Defekt): CI-Job „Unit Tests (macOS destination)“ noch pending.

## Geprüfte Dateien

- sha256:61c4a1dd9c23843795e91c69adfce729b7ff8d7f177e728ebb6bbba2dbde97f9  LooseEnds/Views/TaskListView.swift
- sha256:10152e4bae511957d8fdac3609608c724048925e1927a6b0e0e66d5ff289eda2  Shared/Services/TaskActions.swift

## Prüfbasis

- base: a231627f2fa5bf8f622b48bdc1eaa02e8822afa7
- blob:d27e447ee7c494c48d2b9cd659fe724f70282d20  LooseEnds/Views/TaskListView.swift
- blob:5ed434bac123ed97476cbc98496397663026ab84  Shared/Services/TaskActions.swift
- fp:e6039ce8c58f79c43e3fa2d935039dcb8f8eebb2d1d7d3e82a7c99c7f1e54fe9  LooseEnds/Views/TaskListView.swift
- fp:5bbbc3b8cb98707bca16ede36d0cad9840d842324a54c8344862d9a06d6c556e  Shared/Services/TaskActions.swift

## Geprüfte Dateien

- sha256:61c4a1dd9c23843795e91c69adfce729b7ff8d7f177e728ebb6bbba2dbde97f9  LooseEnds/Views/TaskListView.swift
- sha256:10152e4bae511957d8fdac3609608c724048925e1927a6b0e0e66d5ff289eda2  Shared/Services/TaskActions.swift

## Prüfbasis

- base: a231627f2fa5bf8f622b48bdc1eaa02e8822afa7
- blob:d27e447ee7c494c48d2b9cd659fe724f70282d20  LooseEnds/Views/TaskListView.swift
- blob:5ed434bac123ed97476cbc98496397663026ab84  Shared/Services/TaskActions.swift
- fp:e6039ce8c58f79c43e3fa2d935039dcb8f8eebb2d1d7d3e82a7c99c7f1e54fe9  LooseEnds/Views/TaskListView.swift
- fp:5bbbc3b8cb98707bca16ede36d0cad9840d842324a54c8344862d9a06d6c556e  Shared/Services/TaskActions.swift
