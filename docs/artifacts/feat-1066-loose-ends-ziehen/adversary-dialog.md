# Adversary Dialog — feat-1066-loose-ends-ziehen
Spec: docs/specs/feat-1064-s2-loose-ends-ziehen.md
Datum: 2026-12-12 13:08

## Checkliste
- [x] **AC-1:** GIVEN eine Zeile im Block „Kein Datum“ der Liste „Loose ends“ WHEN sie auf iPhone oder iPad lang gehalten und an eine andere Stelle desselben Blocks gezogen wird THEN steht sie nach dem Ablegen genau dort, und die Folge bleibt nach Neuaufbau der Ansicht gleich. Test: UI-Test `LooseOrderTests`, Eigenschaftstest.
- [x] **AC-2:** GIVEN beliebige Blöcke mit und ohne `looseSlot` und ein beliebiger Zug WHEN `moveLoose` läuft und mit `bySlotThenWeight` sortiert wird THEN steht die gezogene Zeile genau am Ablageort und die übrigen behalten ihre relative Folge. Test: generischer Eigenschaftstest in `LooseMoveTests` (fester Startwert, mindestens 500 Fälle).
- [x] **AC-3:** GIVEN ein Zug WHEN `moveLoose` schreibt THEN werden nur die gezogene Zeile und die für die Ablage nötigen Nachbarn verändert, und es entsteht keine `Revision` (ADR-6, wie `nowSlot`). Test: Eigenschaftstest in `LooseMoveTests`.
- [x] **AC-4:** GIVEN eine Ablage auf den eigenen Platz WHEN `moveLoose` läuft THEN Rückgabe `false`, kein Feld geschrieben, der Host speichert nicht. Test: Randfälle in `LooseMoveTests`.
- [x] **AC-5:** GIVEN die Randfälle Ablage ganz oben, ganz unten, zwischen zwei Zeilen ohne Platz und bei gleichem Platz WHEN abgelegt wird THEN stimmt die Folge (erster − 1, letzter + 1, Schwanz-Nummerierung, Gleichstandsregel). Test: benannte Fälle in `LooseMoveTests`.
- [x] **AC-6:** GIVEN eine Zeile unter „Kein Datum“ WHEN man versucht, sie über die Blockgrenze in „Heute“, „Später“, „Geparkt“ oder „Neues Datum nötig“ zu ziehen THEN bleibt die Folge aller Blöcke unverändert; in diesen Blöcken, in Quick, in Tags und in Projekten lässt sich nichts ziehen. Test: UI-Test, Quelltext-Prüfung des einzigen `.onMove` im Block `.undated`.
- [x] **AC-7:** GIVEN eine Zeile unter „Kein Datum“ in „Loose ends“ WHEN sie auf iPhone oder iPad lang gedrückt wird (gleich wie lange, mit oder ohne Bewegen) THEN öffnet sich **kein** Kontextmenü und kein Menüeintrag wird ausgelöst; mit Bewegen wird gezogen (PO-Entscheidung „Ziehen statt Menü“, 2026-12-12). Test: UI-Test mit Haltezeiten 0,5 / 1,0 / 1,5 s.
- [x] **AC-8:** GIVEN die durchgestrichene Zeile im Drei-Sekunden-Fenster unter „Kein Datum“ WHEN sie lang gedrückt wird THEN öffnet sich kein Menü, sie lässt sich nicht ziehen (`.moveDisabled`), „Undo“ geht weiter; Wischen erledigt weiter und „…“ im Detail bleibt. Test: UI-Test.
- [x] **AC-9:** GIVEN eine datierte oder geparkte Zeile in „Loose ends“, eine Zeile in jeder anderen Liste oder der Mac WHEN lang gedrückt (Mac: Rechtsklick) THEN öffnet sich das Kontextmenü wie bisher. Test: UI-Test für die datierte Zeile, Mac-Bau grün.
- [x] **AC-10:** GIVEN der Mac WHEN „Loose ends“ angezeigt wird THEN ist das Ziehen nicht angeschlossen (`#if os(iOS)`), der Mac verhält sich wie vor #1066; er folgt in #1067. Test: Mac-Bau grün, Quelltext-Prüfung.
- [x] **AC-11:** Kein neuer sichtbarer Text, kein neues Katalogwort, kein Griff, kein neues Zeichen; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- [x] **AC-12:** GIVEN die Verallgemeinerung von `NowDrop` WHEN `moveNow` und die Mac-Tasten laufen THEN ist ihr Verhalten unverändert. Test: `NowMoveTests`, `NowKeyMoveTests`, `NowOrderTests` unverändert grün.
- [x] **AC-13:** GIVEN der herausgelöste Zieh-Helfer WHEN `StartNumberTests` und `LooseOrderTests` laufen THEN nutzen beide denselben Helfer (Haltezeit 1,5 s, Wiederholung bei unveränderter Folge, #1050). Test: `./scripts/sim.sh test-proof StartNumberTests` und `LooseOrderTests`, Screenshot geöffnet und beschrieben.

## Dialog

### Runde 1
**Adversary:** Diff `git diff 3aba241 HEAD` gelesen (TaskActions, TaskListView, LooseEndsApp, CLAUDE.md, Skript). Eigene Läufe: `sim-unit LooseMoveAnyBlockTests` (500 Seeds x 20 Züge) grün, `sim-unit NowMoveTests` grün, `test LooseOrderTests` grün (6 Tests), `mac-build` erfolgreich, `test_catalog_languages.py` 9 OK, `test_now_drag_repeat_summary.py` 16 OK. Screenshots geöffnet: Folge nach Zug (Fenster, Buch, Rad, Keller) und Menü der datierten Zeile (Complete, Next up, Tangle, Bead, Move, Park, Analyze, Delete).
Randfälle von `moveLoose` am Code durchgespielt: Gleichstand (lo == hi, `spread`), fast gleiche Plätze (mean == lo, fällt auf `spread`, kein Absturz), platzlose Blöcke (Ablage oben: -1; Mitte/unten: `tail()` nummeriert nur die Zeilen darüber, darunter bleiben platzlos), Ablage am Ende (lo + 1), `to == from`/`from + 1`, mehrere Quellen, Index außerhalb (Guard, `false`). Eigenschaftstest nutzt Plätze nil/-2/0/1/1/2.5/7/100, gemischte Gewichte, 20 aufeinanderfolgende Züge (Plätze früherer Züge werden Nachbarn), prüft Folge, Rückgabewert, "ein zusammenhängender Lauf" geschriebener Zeilen, keine Revision. Kein Gegenbeispiel gefunden. NaN: nicht erreichbar, Plätze kommen nur aus dieser Platzwahl.
Weiche: `.onMove` hängt nur an `step == .undated` (TaskListView.swift:436/443), `moveUndated` setzt nur `looseEndsSections` (Zeile 412, nur `kind == .open`, `#if os(iOS)`); Quick/Tag (Zeile 123) und Projekt (465) rufen `stagedSections` ohne Zug. Auf dem Mac ist `move` nil, `dragsInBlock` false, `.onMove(perform: nil)` ist ein No-op. Datierte/geparkte Zeilen: `dragsInBlock` false, `.contextMenu` bleibt. `moveNow` ruft jetzt `NowDrop(...slot: \.nowSlot).write()`, sonst gleicher Code.
Testsaat: `guard ModelContainerFactory.isUITesting` plus Argument, In-Memory. Neuer sichtbarer Text: keine neuen `Text(`/Katalogwörter im Diff, kein xcstrings geändert.
**Implementierer:** (keine Rückfrage; Belege aus green-targeted/green-ui/simulator-run geprüft.)

### Runde 2
**Adversary:** Gezielt auf Schwächen der Belege: (a) simulator-run.txt nennt `head: 6865b5d` (RED-Stand), die App-Änderung stand damals unversioniert im Arbeitsbaum; ich habe deshalb den Lauf selbst auf cb9727c wiederholt (grün). (b) AC-6/AC-10 verlangen eine "Quelltext-Prüfung", es gibt aber keinen automatisierten Test dafür (grep nach `onMove` in Tests/Skripten: kein Treffer); die Gewähr liegt allein im Lesen. (c) UI-Test deckt die Blockgrenze nur zu "Heute" ab, nicht zu Später/Geparkt/Neues Datum nötig; dort fehlt `.onMove` im Code, also strukturell sicher. (d) Kommentar in LooseOrderTests.swift (Kopf) sagt, "Steuer abgeben" sei "due in three days (block later, above no date)", die Saat setzt aber heute (Block Heute); `later` stünde außerdem darunter. (e) Pending-Zeile im Block: `.moveDisabled(dragsInBlock)` plus `inNow:`-Weiche; UI-Test für Haltezeiten 1,0/3,0 s grün; Wischen und Undo im Test grün. (f) Mac-Rechtsklick/Quick/Tag/Projekt-Menü: nicht per UI-Test belegt, aber Code unverändert (`contextMenu` bleibt im else-Zweig; `nowRowMenu` unter macOS = `contextMenu`). Keine Spec-Verletzung gefunden.
**Implementierer:** (keine Rückfrage.)

## Befunde

Finding:
  ID: F001
  Severity: LOW
  Category: anti_pattern
  Code reference: LooseEnds/Views/TaskListView.swift:436
  Description: Der einzige `.onMove` im Block `.undated` (und seine Zwillingsstelle Zeile 443) ist nur durch Lesen gesichert; es gibt keinen Quelltext-Test. AC-6 und AC-10 nennen eine solche Prüfung ausdrücklich.
  Spec requirement: AC-6, AC-10 — Quelltext-Prüfung
  Conflict: Eine spätere Änderung könnte `.onMove` an Quick/Tag/Projekt oder den Mac hängen, ohne dass ein Test anschlägt.
  Remediation: Kleinen Skript-Test (wie `test_now_drag_repeat_summary.py`), der `.onMove(` in TaskListView.swift zählt und `moveUndated`-Gebrauch prüft.

Finding:
  ID: F002
  Severity: LOW
  Category: anti_pattern
  Code reference: LooseEnds/App/LooseEndsApp.swift:199
  Description: Doku der Testsaat (Zeile ~199: "due today without a time") stimmt mit der Saat überein, aber der Kopfkommentar in LooseEndsUITests/LooseOrderTests.swift (Zeile 8-10) behauptet "due in three days, block later, above no date". Falsch (Block Heute).
  Spec requirement: AC-13 (Beleg nachvollziehbar), Spec-Abschnitt Testsaat
  Conflict: Irreführender Kommentar, kein Verhaltensfehler.
  Remediation: Kommentar auf "due today (block Heute)" korrigieren.

Finding:
  ID: F003
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Services/TaskActions.swift:129
  Description: `NowDrop.slots()` setzt voraus, dass `block` nach `bySlotThenWeight` sortiert ist; bei Mitternachtswechsel (`looseEndsStage` nutzt `Date()`) könnte die gerenderte Liste kurzzeitig abweichen. Praktisch folgenlos (Platzwahl lokal, nächster Zug korrigiert).
  Spec requirement: AC-2
  Conflict: Keiner nachweisbar; nur Hinweis.
  Remediation: Keine nötig.

Finding:
  ID: F004
  Severity: LOW
  Category: anti_pattern
  Code reference: docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt:1
  Description: Der Beleg nennt head 6865b5d (RED-Stand) statt cb9727c.
  Spec requirement: Definition of Done — Simulator-Beleg
  Conflict: Beleg nicht an den Commit gebunden; ich habe `LooseOrderTests` auf cb9727c selbst wiederholt, grün.
  Remediation: Beleg nach dem Commit neu erzeugen (`test-proof`), falls das Gate es verlangt.

## Bestätigungen

Confirmation:
  AC: AC-1
  Code reference: LooseEnds/Views/TaskListView.swift:436
  Evidence: `.onMove` im Block `.undated`; UI-Test `testDraggedRowStaysWhereItWasDropped` grün (eigener Lauf), Screenshot zeigt Fenster, Buch, Rad, Keller, nach Neuaufbau gleich.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: Shared/Services/TaskActions.swift:129
  Evidence: `LooseMoveAnyBlockTests.anyDrag` 500 Seeds x 20 Züge grün (eigener Lauf), Folge wie erwartet.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: Shared/Services/TaskActions.swift:268
  Evidence: `write()` setzt nur `looseSlot` der von `slots()` genannten Zeilen, keine Revision; Test prüft zusammenhängenden Lauf und Revisionszahl.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: Shared/Services/TaskActions.swift:124
  Evidence: Guard liefert `false` bei `to == from`, `from + 1`, mehreren Quellen, Index außerhalb; Host speichert nur bei `true` (TaskListView.swift:639).
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: Shared/Services/TaskActions.swift:279
  Evidence: benannte Fälle in `LooseMoveTests` (X,Z,Y; erster-1; letzter+1; Gleichstand; ganz platzlos oben -1) grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: LooseEnds/Views/TaskListView.swift:430
  Evidence: `move` nur für `step == .undated`; Quick/Tag/Projekt ohne `moveUndated` (Zeilen 123, 465); UI-Test Blockgrenze grün. Schwäche siehe F001.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: LooseEnds/Views/TaskListView.swift:593
  Evidence: `dragsInBlock` nimmt `.nowRowMenu` (iOS: kein Menü); UI-Tests 0,5/1,0/1,5 s mit und ohne Bewegen grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: LooseEnds/Views/TaskListView.swift:572
  Evidence: `.moveDisabled(dragsInBlock)`, `pendingRow(inNow:)` ohne Menü; UI-Test Struck-through grün, Undo geht.
  Status: CONFIRMED

Confirmation:
  AC: AC-9
  Code reference: LooseEnds/Views/TaskListView.swift:593
  Evidence: else-Zweig behält `.contextMenu`; Screenshot der datierten Zeile zeigt das volle Menü.
  Status: CONFIRMED

Confirmation:
  AC: AC-10
  Code reference: LooseEnds/Views/TaskListView.swift:408
  Evidence: `#if os(iOS)` setzt `move`, sonst nil; `mac-build` erfolgreich (eigener Lauf).
  Status: CONFIRMED

Confirmation:
  AC: AC-11
  Code reference: LooseEnds/App/LooseEndsApp.swift:199
  Evidence: Diff ohne neue Texte/Katalogwörter; `test_catalog_languages.py` 9 OK.
  Status: CONFIRMED

Confirmation:
  AC: AC-12
  Code reference: Shared/Services/TaskActions.swift:113
  Evidence: `moveNow` nur auf `NowDrop(... slot: \.nowSlot).write()` umgestellt; `NowMoveTests` grün (eigener Lauf), Beleg green-targeted grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-13
  Code reference: LooseEndsUITests/ListDrag.swift:1
  Evidence: Skript-Test prüft, dass `StartNumberTests` nur `ListDrag` nutzt und `LE_DRAG_HOLD` im Helfer steht (16 OK); `StartNumberTests` 13/13 und `LooseOrderTests` 6/6 im Beleg.
  Status: CONFIRMED

Confirmation:
  AC: AC-9
  Code reference: LooseEndsUITests/LooseOrderTests.swift:1
  Evidence: UI-Test-Datei vorhanden und grün (6 Tests), Datei in der Prüfmenge.
  Status: CONFIRMED

Confirmation:
  AC: AC-13
  Code reference: LooseEndsTests/LooseMoveTests.swift:1
  Evidence: Unit-Testdatei der Randfälle in der Prüfmenge.
  Status: CONFIRMED

Confirmation:
  AC: AC-13
  Code reference: LooseEndsUITests/StartNumberTests.swift:1
  Evidence: nutzt `ListDrag`, eigener Ziehcode entfernt.
  Status: CONFIRMED

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`). Neues Schreibfeld `looseSlot` wird nur in `NowDrop.write()` (TaskActions.swift) von `moveLoose` geschrieben; Bedingung davor: genau eine gültige Quelle, Ablage nicht auf eigenem Platz. Test für diesen Weg: `LooseMoveAnyBlockTests.anyDrag`, `LooseMoveTests`.

## Verdict

═══════════════════════════════════════
VERDICT: VERIFIED
═══════════════════════════════════════
Alle 13 ACs bewiesen; zwei Runden; nur LOW-Befunde (F001 fehlender Quelltext-Test, F002 falscher Kommentar, F003 Hinweis, F004 Beleg-Head), keine Spec-Verletzung.
Tests (eigene Läufe): LooseMoveAnyBlockTests (500 x 20 Züge), NowMoveTests, LooseOrderTests 6/6, Skript-Tests 9 + 16 grün, 0 fehlgeschlagen, 0 übersprungen in den gezielten Läufen; Mac-Build erfolgreich.

## Geprüfte Dateien

- sha256:2e0a601fb4299ffeaf70071d09c29045a39c01db64163f18bc802f69ac715272  LooseEnds/App/LooseEndsApp.swift
- sha256:1314ceeace76c8071a2ae3b9ef412d68fd28b3f15ed5ad0684fbeeac4141071a  LooseEnds/Views/TaskListView.swift
- sha256:d229eef343d376800aebbae2de26fdb5c19d3c696464410251357d5e49cb305b  LooseEndsTests/LooseMoveTests.swift
- sha256:1fb50ee5b38c374f0792333bb15daefd4330968f13ffd4e52ff003208af593e9  LooseEndsUITests/ListDrag.swift
- sha256:61a5c304ed1e8b3cc381d1bc60ba9bcd8fc16bda035445be24499ed4223a1410  LooseEndsUITests/LooseOrderTests.swift
- sha256:90717a9b3cb21cc31a893cc2db9b2a8f76da754ed2881e434cfeddfb22967b04  LooseEndsUITests/StartNumberTests.swift
- sha256:6d5dfb9e816b1c6d6f6fb10c9123ccc6a37f7853978a672deb198f9293393c12  Shared/Services/TaskActions.swift
- sha256:e4520e70672e20e6a3cbaff475f3dec61510663017f410c1771a08ae0342ed10  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt

## Prüfbasis

- base: 3aba2417138c35b970f48ab840eb75a2f14b7098
- blob:d40916efb8edfdfd3f09108a157ab54cac93b213  LooseEnds/App/LooseEndsApp.swift
- blob:3de6293132a3633c99509c067e6605b1000ea10b  LooseEnds/Views/TaskListView.swift
- blob:5981d035db6a42314641cd5d0e78bfd736317c33  LooseEndsTests/LooseMoveTests.swift
- blob:e602cb6a7adaae7720fc9495f72568a013cf7a1e  LooseEndsUITests/ListDrag.swift
- blob:0b3dc03916ad7b36b4e74693d10b404ab21e0697  LooseEndsUITests/LooseOrderTests.swift
- blob:88eb1bbc9f20252c78c9666a7e06eed1b9db1eb0  LooseEndsUITests/StartNumberTests.swift
- blob:d932a5b64dc79665793acb9eab75112b45f2fcfe  Shared/Services/TaskActions.swift
- blob:c6e5cbcabf426f7cbaa3ec09cab38c26fead5191  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt
- fp:06ad39f4573540bc66b73c2e3e246ac15453090f78582e9b5adebeeff6c85be0  LooseEnds/App/LooseEndsApp.swift
- fp:510c6ec848f35102a64814c7d0ad8066c20c5957feaafdeac0f2af248753dea5  LooseEnds/Views/TaskListView.swift
- fp:9a7d96a052e9b6996c395b502ba11c038df6f1e051e9ac5e137f724ef77b1335  LooseEndsTests/LooseMoveTests.swift
- fp:a550ba2ca76a4932b3908157386987e6b7c42d74e250899b528962449bdc48d9  LooseEndsUITests/ListDrag.swift
- fp:916176849ab7ce61d35a87522000d5d7b3000c1dd68f9ccfb5967f66272b888e  LooseEndsUITests/LooseOrderTests.swift
- fp:088f5dc4e6e07fd7f3cde0148af707342d322d7e2d48e2dc566e953c315565c8  LooseEndsUITests/StartNumberTests.swift
- fp:ffde01e090a68dba061dc610a97007a0ede9026ba66db7672fa93ca246e07d36  Shared/Services/TaskActions.swift
- fp:017ebe659829897b031d1de0347e920e11d4eb3ece8042bd4fa35536cd072507  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt

## Geprüfte Dateien

- sha256:2e0a601fb4299ffeaf70071d09c29045a39c01db64163f18bc802f69ac715272  LooseEnds/App/LooseEndsApp.swift
- sha256:1314ceeace76c8071a2ae3b9ef412d68fd28b3f15ed5ad0684fbeeac4141071a  LooseEnds/Views/TaskListView.swift
- sha256:d229eef343d376800aebbae2de26fdb5c19d3c696464410251357d5e49cb305b  LooseEndsTests/LooseMoveTests.swift
- sha256:1fb50ee5b38c374f0792333bb15daefd4330968f13ffd4e52ff003208af593e9  LooseEndsUITests/ListDrag.swift
- sha256:61a5c304ed1e8b3cc381d1bc60ba9bcd8fc16bda035445be24499ed4223a1410  LooseEndsUITests/LooseOrderTests.swift
- sha256:90717a9b3cb21cc31a893cc2db9b2a8f76da754ed2881e434cfeddfb22967b04  LooseEndsUITests/StartNumberTests.swift
- sha256:6d5dfb9e816b1c6d6f6fb10c9123ccc6a37f7853978a672deb198f9293393c12  Shared/Services/TaskActions.swift
- sha256:e4520e70672e20e6a3cbaff475f3dec61510663017f410c1771a08ae0342ed10  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt

## Prüfbasis

- base: 3aba2417138c35b970f48ab840eb75a2f14b7098
- blob:d40916efb8edfdfd3f09108a157ab54cac93b213  LooseEnds/App/LooseEndsApp.swift
- blob:3de6293132a3633c99509c067e6605b1000ea10b  LooseEnds/Views/TaskListView.swift
- blob:5981d035db6a42314641cd5d0e78bfd736317c33  LooseEndsTests/LooseMoveTests.swift
- blob:e602cb6a7adaae7720fc9495f72568a013cf7a1e  LooseEndsUITests/ListDrag.swift
- blob:0b3dc03916ad7b36b4e74693d10b404ab21e0697  LooseEndsUITests/LooseOrderTests.swift
- blob:88eb1bbc9f20252c78c9666a7e06eed1b9db1eb0  LooseEndsUITests/StartNumberTests.swift
- blob:d932a5b64dc79665793acb9eab75112b45f2fcfe  Shared/Services/TaskActions.swift
- blob:c6e5cbcabf426f7cbaa3ec09cab38c26fead5191  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt
- fp:06ad39f4573540bc66b73c2e3e246ac15453090f78582e9b5adebeeff6c85be0  LooseEnds/App/LooseEndsApp.swift
- fp:510c6ec848f35102a64814c7d0ad8066c20c5957feaafdeac0f2af248753dea5  LooseEnds/Views/TaskListView.swift
- fp:9a7d96a052e9b6996c395b502ba11c038df6f1e051e9ac5e137f724ef77b1335  LooseEndsTests/LooseMoveTests.swift
- fp:a550ba2ca76a4932b3908157386987e6b7c42d74e250899b528962449bdc48d9  LooseEndsUITests/ListDrag.swift
- fp:916176849ab7ce61d35a87522000d5d7b3000c1dd68f9ccfb5967f66272b888e  LooseEndsUITests/LooseOrderTests.swift
- fp:088f5dc4e6e07fd7f3cde0148af707342d322d7e2d48e2dc566e953c315565c8  LooseEndsUITests/StartNumberTests.swift
- fp:ffde01e090a68dba061dc610a97007a0ede9026ba66db7672fa93ca246e07d36  Shared/Services/TaskActions.swift
- fp:017ebe659829897b031d1de0347e920e11d4eb3ece8042bd4fa35536cd072507  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt

## Geprüfte Dateien

- sha256:2e0a601fb4299ffeaf70071d09c29045a39c01db64163f18bc802f69ac715272  LooseEnds/App/LooseEndsApp.swift
- sha256:1314ceeace76c8071a2ae3b9ef412d68fd28b3f15ed5ad0684fbeeac4141071a  LooseEnds/Views/TaskListView.swift
- sha256:d229eef343d376800aebbae2de26fdb5c19d3c696464410251357d5e49cb305b  LooseEndsTests/LooseMoveTests.swift
- sha256:1fb50ee5b38c374f0792333bb15daefd4330968f13ffd4e52ff003208af593e9  LooseEndsUITests/ListDrag.swift
- sha256:61a5c304ed1e8b3cc381d1bc60ba9bcd8fc16bda035445be24499ed4223a1410  LooseEndsUITests/LooseOrderTests.swift
- sha256:90717a9b3cb21cc31a893cc2db9b2a8f76da754ed2881e434cfeddfb22967b04  LooseEndsUITests/StartNumberTests.swift
- sha256:6d5dfb9e816b1c6d6f6fb10c9123ccc6a37f7853978a672deb198f9293393c12  Shared/Services/TaskActions.swift
- sha256:1dc9b3e8d8d568816d7180aee8cc4a8f6814fcbca9c86985c4732342dc9c2438  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt

## Prüfbasis

- base: 3aba2417138c35b970f48ab840eb75a2f14b7098
- blob:d40916efb8edfdfd3f09108a157ab54cac93b213  LooseEnds/App/LooseEndsApp.swift
- blob:3de6293132a3633c99509c067e6605b1000ea10b  LooseEnds/Views/TaskListView.swift
- blob:5981d035db6a42314641cd5d0e78bfd736317c33  LooseEndsTests/LooseMoveTests.swift
- blob:e602cb6a7adaae7720fc9495f72568a013cf7a1e  LooseEndsUITests/ListDrag.swift
- blob:0b3dc03916ad7b36b4e74693d10b404ab21e0697  LooseEndsUITests/LooseOrderTests.swift
- blob:88eb1bbc9f20252c78c9666a7e06eed1b9db1eb0  LooseEndsUITests/StartNumberTests.swift
- blob:d932a5b64dc79665793acb9eab75112b45f2fcfe  Shared/Services/TaskActions.swift
- blob:866dadff4e95ddcc87141bc56db1957b9596ef85  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt
- fp:06ad39f4573540bc66b73c2e3e246ac15453090f78582e9b5adebeeff6c85be0  LooseEnds/App/LooseEndsApp.swift
- fp:510c6ec848f35102a64814c7d0ad8066c20c5957feaafdeac0f2af248753dea5  LooseEnds/Views/TaskListView.swift
- fp:9a7d96a052e9b6996c395b502ba11c038df6f1e051e9ac5e137f724ef77b1335  LooseEndsTests/LooseMoveTests.swift
- fp:a550ba2ca76a4932b3908157386987e6b7c42d74e250899b528962449bdc48d9  LooseEndsUITests/ListDrag.swift
- fp:916176849ab7ce61d35a87522000d5d7b3000c1dd68f9ccfb5967f66272b888e  LooseEndsUITests/LooseOrderTests.swift
- fp:088f5dc4e6e07fd7f3cde0148af707342d322d7e2d48e2dc566e953c315565c8  LooseEndsUITests/StartNumberTests.swift
- fp:ffde01e090a68dba061dc610a97007a0ede9026ba66db7672fa93ca246e07d36  Shared/Services/TaskActions.swift
- fp:a507328421e77f89af727ef1a11855a40c8ab3151811587881e618d7fd6c72c4  docs/artifacts/feat-1066-loose-ends-ziehen/simulator-run.txt
