---
entity_id: fix-1050-ziehtest-stabil
type: bugfix
created: 2026-12-06
updated: 2026-12-07
status: draft
workflow: fix-1050-ziehtest-stabil
---

# Spec: Ziehtests in „Jetzt“ heben die Zeile auch auf langsamem Runner ab (#1050)

## Approval

- [ ] Approved

## Purpose

`StartNumberTests.testDraggedRowStaysWhereItWasDropped` fiel einmal im CI-Job `ui-smoke-lang (de)` aus („After the drag: expected Wäsche here, found Anna anrufen“, Lauf 47572145128, Versuch 1; Versuch 2 grün). Ursache laut Bildschirmaufnahme des Fehllaufs: Der Test hält die Zeile nur 0,5 s (`press(forDuration: 0.5, thenDragTo: …)`); auf dem überlasteten Runner (Suche der Quelle 2,4 s) hebt keine Zeile ab, die Liste liest die Bewegung als Scrollen, die ganze Seite rutscht und federt zurück. Die Hebeverzögerung der UIKit-Ziehinteraktion ist bei Apple nicht als Zahl dokumentiert. Diese Spec belegt die Ursache mit einer Wiederholungsmessung (Rate vorher), setzt die Haltedauer aller drei Ziehtests auf den gemessenen Wert in einem gemeinsamen Helfer und belegt die Wirkung mit einer Wiederholungsmessung (Rate nachher). Die Aussage der Tests (exakte Endreihenfolge) wird nicht abgeschwächt.

**Stand 2026-12-07 (zweite Analyse, Issue-Kommentar 7473872850):** Die Messung zeigt ein zweites Ausfallbild, das die Haltedauer nicht behebt. Allgemein: Ein Ziehen misslingt, wenn die Bewegung des Fingers endet, bevor das System die Ziehsitzung übernommen hat; die Zeile hebt ab und erreicht das Ziel, die Liste macht aber keinen Platz, beim Loslassen fliegt die Zeile zurück und die Reihenfolge ist exakt die von vorher. Das trifft vor allem das erste Ziehen auf einem frisch gestarteten Simulator (erste Wiederholung des ersten Arms in 7 von 10 Läufen), sonst 5 Fälle in rund 600 Wiederholungen; bei 1,5 s Haltedauer 3 von 230. Deshalb wird Rückfall B gebaut: höchstens zwei Zusatzversuche mit langsamerer Bewegung, nur bei exakt unveränderter Reihenfolge, jeder sichtbar gezählt.

Analyse mit Belegen: `docs/context/fix-1050-ziehtest-stabil.md`, Abschnitt „Analysis“ samt „Zweite Analyse“.

## Source

- **File:** `LooseEndsUITests/StartNumberTests.swift`
- **Identifier:** `StartNumberTests.drag(_:onto:in:)`, `testDraggedRowStaysWhereItWasDropped`, `testMiddleRowDraggedToTheEnd`, `testMiddleRowDraggedToTheMiddle`

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `.github/workflows/mac-panel-repeat.yml` (#978) | module | Vorbild für den Wiederholungs-Workflow (`workflow_dispatch`, `-test-iterations`, Zusammenfassung im Step Summary) |
| `scripts/mac_panel_repeat_summary.py` (#978) | module | Vorbild für Aufbau und Stil des Auswerteskripts |
| `scripts/run_script_tests.py` | module | Führt `scripts/test_*.py` in der CI aus; nimmt den neuen Python-Test auf |
| `.github/workflows/ci.yml`, Job `ui-smoke-lang` | module | Der Job, in dem der Ausfall auftrat; Auswahl der Simulatorumgebung (iPhone 17, iOS 27.0, Sprache de) |
| `LooseEndsUITests/CaptureSmokeTests.swift` (`openMenu`, #114, #165) | module | Vorbild für gestaffelte Haltedauer; Rückfall B |
| `LooseEnds/Views/StartZones.swift` (Z. 187-210, `onMove`) | module | Gegenstand der Geste; bleibt unverändert |
| `Shared/Services/TaskActions.swift` (`moveNow`), `NowMoveTests` | module | Ablage-Logik; durch Unit-Tests belegt, hier ausgeschlossen als Ursache |

## Scope

### Affected Files
| File | Change Type | Description |
|------|-------------|-------------|
| .github/workflows/now-drag-repeat.yml | CREATE | Wiederholungs-Workflow: drei Ziehtests, je Haltedauer-Arm eigener Lauf, `-test-iterations N` |
| scripts/now_drag_repeat_summary.py | CREATE | Zählt je Arm und je Test Nenner, Zähler (Ausfälle), Rate aus den Testprotokollen |
| scripts/test_now_drag_repeat_summary.py | CREATE | Python-Test des Auswerteskripts (zufällige Eingaben, fester Startwert, benannte Randfälle) |
| LooseEndsUITests/StartNumberTests.swift | MODIFY | Gemeinsamer Ziehhelfer mit Haltedauer aus `LE_DRAG_HOLD` (Standard 1,5 s), alle drei Ziehtests nutzen ihn; Zusatzversuche mit langsamerer Bewegung (Rückfall B), jeder gezählt |

Dazu als Doku, ohne Code: `CLAUDE.md` (Absatz zu `now-drag-repeat.yml`). In `now-drag-repeat.yml` entfällt der `pull_request`-Auslöser (jeder Push startete einen langen Messlauf); die Auswertung zählt zusätzlich die Zusatzversuche.

### Estimated Changes
- Dateien: 4, davon kein App-Code
- LoC: App-Code +0/-0 (zählt nicht mit); Test- und Werkzeugcode ca. +260/-12, für Rückfall B zusätzlich ca. +110/-15

## Implementation Details

Zwei Schnitte in einem Workflow-Durchlauf, Reihenfolge verbindlich: erst Messung, dann Fix.

**Schnitt 1, Messung (Ursache und Rate vorher)**

- `now-drag-repeat.yml`, nach Muster `mac-panel-repeat.yml`: `workflow_dispatch` mit den Eingaben `iterationen` (Standard 20) und `arme` (kommagetrennte Haltedauern in Sekunden, Standard `0.5,1.0,1.5`); Runner `xcode-27`, iOS-Simulator iPhone 17 mit iOS 27.0 wie `ui-smoke-lang`, Sprache de (`LOOSEENDS_UI_LANG=de`). Ein `pull_request`-Auslöser nur für die eigene Datei (wie #978), damit der Workflow vor dem Merge laufen kann.
- Je Arm ein eigener `xcodebuild test-without-building` auf demselben Bau, mit `-only-testing` für genau die drei Tests (`testDraggedRowStaysWhereItWasDropped`, `testMiddleRowDraggedToTheEnd`, `testMiddleRowDraggedToTheMiddle`), `-test-iterations $ITERATIONS` **ohne** `-retry-tests-on-failure`, damit jede Iteration zählt und kein Ausfall verdeckt wird. Die Haltedauer geht als `TEST_RUNNER_LE_DRAG_HOLD=<Sekunden>` an den Test.
- Je Arm Protokoll `drag-<arm>.log` und Ergebnisbündel als Artefakt; `scripts/now_drag_repeat_summary.py` schreibt die Auswertung ins Step Summary und als Artefakt.
- **Auswerteskript:** Eingabe je Arm eine Protokolldatei (`--arm <Sekunden>=<Datei>`, mehrfach) und `--expected N`. Es zählt aus den Zeilen „Test Case '…testName…' passed|failed“ je Arm und je Test: Nenner (passed + failed), Zähler (failed), Rate = Zähler / Nenner. Es nennt jede Abweichung des Nenners von N und liefert Ausgang 1, wenn der Nenner eines Arms fehlt (Test lief nicht), sonst 0; Ausfälle sind Messwert, kein Fehler des Skripts. Ausgabe nur Zahlen und Testnamen.
- **Entscheidungsregel (vorab festgelegt):** Die Haltedauer des Fixes ist die kleinste gemessene, bei der der Arm mit mindestens 20 Wiederholungen je Test 0 Ausfälle zeigt, mindestens aber so lang, dass der Arm 0,5 s sichtbar schlechter war. Voraussichtlich 1,5 s; festgelegt wird aus der Messung, nicht vorab.
- **Rate vorher > 0 muss belegt sein.** Zeigt der Arm 0,5 s in der CI keinen Ausfall, wird nicht mit „sieht gut aus“ weitergemacht: erst `iterationen` erhöhen (50, dann 100), dann den Arm unter künstlicher CPU-Last wiederholen (ein paralleler Lastschritt im selben Job, z. B. mehrere `yes > /dev/null`-Prozesse, die der Job nach dem Lauf beendet), bis ein Ausfall mit der Pan-Signatur (Reihenfolge unverändert) auftritt. Gelingt das auch so nicht, steht das als Befund im Issue, die Ursache bleibt „belegt am Fehllauf, Rate nicht nachgestellt“, und der Fix läuft trotzdem, ist aber im Bericht so benannt.
- Die Messläufe stößt Claude selbst an (`gh workflow run now-drag-repeat.yml`) und wertet sie sofort aus; kein Warten auf Läufe, die erst anfallen sollen. Die Zahlen kommen als Kommentar ins Issue.

**Schnitt 2, Fix A (Haltedauer gemeinsam)**

- In `StartNumberTests.swift` liest ein privater Helfer `dragHold` die Umgebungsvariable `LE_DRAG_HOLD` (Sekunden, `TimeInterval`); fehlt sie oder ist sie nicht lesbar, gilt eine Konstante mit dem gemessenen Wert (voraussichtlich 1,5). Der Helfer `drag(_:onto:in:)` nutzt `dragHold` als `forDuration`; `testMiddleRowDraggedToTheEnd` ruft den Helfer mit Ziel-Versatz `dy: 0.9` über einen zusätzlichen Parameter `targetOffsetY` (Standard 0,2) statt eigenem `press`-Aufruf. `thenHoldForDuration` und `withVelocity: .slow` bleiben wie bisher.
- Die Tests prüfen weiter die exakte Endreihenfolge über `assertOrder`; keine Wiederholung im Test, keine gelockerte Erwartung, kein `waitForExistence`-Ersatz für die Reihenfolge.
- Der Konstante steht ein Kommentar mit der Messung (Arm, Wiederholungen, Rate vorher und nachher, Lauf-Nummern) und dem Verweis auf #1050.

**Nachweis**

1. Nachher-Arm (Haltedauer = Standard des Tests, **ohne** `LE_DRAG_HOLD`, damit der Standard selbst geprüft wird): mindestens 20 Wiederholungen je Ziehtest, 0 Ausfälle, im selben Workflow wie die Messung vorher.
2. Reguläre CI auf dem PR grün, inklusive `ui-smoke-lang (de)` und `(en)`.
3. Simulator-Stufe lokal: `./scripts/sim.sh test-proof StartNumberTests` grün.

**Schnitt 2b, Rückfall B (gebaut seit 2026-12-07, weil der Nachher-Arm Ausfälle zeigte)**

- **Regel, allgemein:** Der Helfer `drag` liest vor dem Ziehen die Reihenfolge der Zeilen von „Jetzt“ (Titel von oben nach unten) und nach dem Ziehen erneut. Ist sie **exakt unverändert**, hat die Ablage nicht stattgefunden, und er zieht noch einmal, mit langsamerer Bewegung. Ist sie verändert, gleich wie, endet der Helfer sofort: eine falsche Ablage wird nie wiederholt, sie fällt in der `assertOrder`-Prüfung des Tests auf.
- **Stufen:** Bewegung 250 pt/s (wie bisher `.slow`), dann 100 pt/s, dann 50 pt/s (`XCUIGestureVelocity(rawValue:)`); also höchstens zwei Zusatzversuche. Haltedauer (`dragHold`) und Halten am Ziel (0,5 s) bleiben in jeder Stufe gleich. Vor einem Zusatzversuch wartet der Helfer, bis die Zeile wieder liegt (Zeilen neu gelesen, kein fester Schlaf über 1 s), und sucht Quelle und Ziel neu.
- **Nach der letzten Stufe** gibt es keine weitere Sonderbehandlung: der Test prüft wie bisher die exakte Endreihenfolge und fällt aus, wenn sie nicht stimmt.
- **Sichtbar gezählt:** Jeder Zusatzversuch schreibt genau eine Zeile mit dem festen Wortlaut `LE_DRAG_EXTRA_ATTEMPT <n>` (n = 1 oder 2) ins Testprotokoll, das die Auswertung liest (als `XCTContext.runActivity` mit diesem Namen; kommt der Name nicht in `drag-<arm>.log` an, zusätzlich auf dem Weg, der dort belegt ankommt). `now_drag_repeat_summary.py` zählt je Arm und Test die Zusatzversuche neben Nenner und Ausfällen und weist sie in der Ausgabe aus (Zuordnung über die Zeilen „Test Case '…' started“ bis „passed|failed“). Ein Zusatzversuch ist kein Ausfall und ändert den Ausgang des Skripts nicht.
- **Messworkflow:** der `pull_request`-Auslöser entfällt, der Workflow läuft nur noch von Hand (`workflow_dispatch`).
- **Berichtigung:** Der Kommentar an `defaultDragHold` nennt 1,5 s als Wert gegen das Bild „Zeile hebt nicht ab“ unter Last (0,5 s: 62 von 84; 1,5 s: 0 von 55) und sagt ausdrücklich, dass 1,5 s das zweite Bild nicht behebt (3 von 230 ohne Last); keine Aussage „ausfallfrei“. Der Absatz in `CLAUDE.md` wird entsprechend berichtigt.

Eine Wiederholung bleibt eine Wiederholung: deshalb ist sie auf das eine belegte Bild begrenzt (Reihenfolge exakt unverändert), auf zwei begrenzt und wird gezählt, damit die Rate sichtbar bleibt.

### Alternativen (verworfen)

- **B, gestaffelte Wiederholung gleich bauen:** mehr Testcode, eine Wiederholung bleibt eine Wiederholung. War nur Rückfall, falls A nicht reicht; A reichte nicht (zweite Analyse), B ist seit 2026-12-07 Teil des Umfangs.
- **Nur langsamer ziehen, ohne Zusatzversuch** (zweite Analyse, Empfehlung dort): behebt die Ursache, wenn die Annahme stimmt, ist aber lokal nicht nachstellbar und bei rund 1,3 % Restrate mit 20 Wiederholungen nicht belegbar. Die langsamere Bewegung steckt deshalb in den Zusatzversuchen, deren Zahl die Messung ausweist: bleibt sie bei 100 pt/s ohne zweiten Zusatzversuch, ist das der Beleg für die Annahme.
- **Aufwärm-Ziehen vor dem eigentlichen:** deckt nur den Kaltstart, nicht die verstreuten Fälle. Verworfen.
- **Länger am Ziel halten:** in den Fehlfällen rückte die Liste in 0,6 s nicht um; Wirkung fraglich. Verworfen.
- **C, App meldet das Abheben unter `--ui-testing`:** `List.onMove` hat keinen Haken fürs Abheben; hieße App-Code, eigener Zustand und ein zweiter Weg nur für den Test. Verworfen. Gekippt würde nichts im Bestand, aber es widerspräche der Regel „kein Testhaken im Produktpfad ohne Not“.
- **D, Drücken, Bewegen und Loslassen getrennt steuern:** XCUITest bietet das nur über private API. Verworfen.
- **Ziehtests aus `ui-smoke-lang` herausnehmen** (dort nur Zahl und Sprache prüfen, die Ablage nur in den UI-Smoke-Teilen halten): senkt die Last, behebt aber die Ursache nicht; die Smoke-Teile laufen auf demselben Runner-Typ. Verworfen.
- **Test so lockern, dass er die Pan-Signatur als grün zählt:** schwächere Aussage, vom PO ausgeschlossen (DoD des Issues).

Keine ADR wird gekippt.

### Nicht im Umfang

- `testStruckThroughRowInNowOpensNoMenu` (fiel im Lauf 47633799468 aus, gleiche Klasse, gleicher Job, eigenes Zeitverhalten) und `testPressAndDragOpensNoMenu` (prüft keine Ablage): eigenes Issue, dort mit einer eigenen Messung.
- App-Code, `onMove`, Hebeverhalten der Liste.

## Test Plan

### Automated Tests (TDD RED)
- [ ] Test 1 (`scripts/test_now_drag_repeat_summary.py`, zufällig): GIVEN für 200 Durchgänge mit festem Startwert (`random.Random(1050)`) je zufällig 1 bis 4 Arme, je Arm zufällig 1 bis 60 Wiederholungen je Test mit zufällig erzeugten Zeilen „Test Case … passed|failed“ WHEN das Skript auswertet THEN gilt je Arm und Test: Nenner = Anzahl Zeilen, Zähler = Anzahl `failed`, Rate = Zähler / Nenner, und die Summe aller Zähler und Nenner stimmt mit der erzeugten Gesamtzahl überein.
- [ ] Test 2 (Randfall): GIVEN ein Arm ohne einen einzigen Ausfall WHEN ausgewertet THEN Zähler 0, Rate 0, Ausgang 0.
- [ ] Test 3 (Randfall): GIVEN ein Arm, in dem alle Wiederholungen ausfallen WHEN ausgewertet THEN Rate 1.
- [ ] Test 4 (Randfall): GIVEN ein Protokoll, in dem ein erwarteter Test fehlt, oder ein Nenner ungleich `--expected` WHEN ausgewertet THEN nennt der Bericht die Abweichung, bei fehlendem Test Ausgang 1.
- [ ] Test 5 (Randfall): GIVEN Zeilen anderer Tests im selben Protokoll und eine leere Datei WHEN ausgewertet THEN zählen fremde Tests nicht mit, die leere Datei gibt Nenner 0 und Ausgang 1.
- [ ] Test 5b (`scripts/test_now_drag_repeat_summary.py`, zufällig, Rückfall B): GIVEN für 200 Durchgänge mit festem Startwert (`random.Random(1050)`) zufällig erzeugte Protokolle, in denen je Wiederholung zufällig 0 bis 2 Zeilen `LE_DRAG_EXTRA_ATTEMPT <n>` zwischen „started“ und „passed|failed“ stehen WHEN das Skript auswertet THEN ist je Arm und Test die Zahl der Zusatzversuche gleich der Zahl der erzeugten Zeilen, Nenner, Zähler und Ausgang sind dieselben wie ohne diese Zeilen. Benannte Randfälle: kein Zusatzversuch (0 ausgewiesen), Zusatzversuch in einer ausgefallenen Wiederholung (zählt bei beiden), Markerzeile außerhalb eines Testfalls (zählt nicht).
- [ ] Test 6 (UI, Simulator): GIVEN `launchNowOrder()` WHEN `testDraggedRowStaysWhereItWasDropped`, `testMiddleRowDraggedToTheEnd` und `testMiddleRowDraggedToTheMiddle` mit dem neuen Helfer laufen THEN ist die Endreihenfolge exakt wie bisher (`./scripts/sim.sh test-proof StartNumberTests`).
- [ ] Test 7 (Messung, CI): GIVEN `now-drag-repeat.yml` mit `iterationen=20` und den Armen 0,5, 1,0, 1,5 WHEN der Lauf endet THEN liegt je Arm und Test ein Nenner von 20 vor und die Rate steht im Step Summary.

## Acceptance Criteria

- **AC-1 (nachgelagert) (Ursache belegt):** GIVEN der Workflow `now-drag-repeat.yml` mit mindestens 20 Wiederholungen je Test im Arm 0,5 s (bei Bedarf erhöht oder unter Last, siehe Implementation Details) WHEN der Lauf ausgewertet wird THEN steht im Issue-Kommentar die Rate vorher je Arm und Test, und sie ist für 0,5 s größer als 0 oder die Abweichung davon ist ausdrücklich als Befund benannt.
- **AC-2 (Haltedauer gemessen, ehrlich benannt):** GIVEN die Messung aller Arme WHEN der Kommentar an `defaultDragHold` gelesen wird THEN nennt er 1,5 s mit den Zahlen gegen das Bild „Zeile hebt nicht ab“ unter Last (0,5 s: 62 von 84, 1,5 s: 0 von 55), nennt das zweite Bild mit seiner Rate bei 1,5 s (3 von 230) und behauptet keine Ausfallfreiheit; `CLAUDE.md` sagt dasselbe.
- **AC-3 (ein Helfer):** GIVEN `StartNumberTests.swift` WHEN der Diff geprüft wird THEN rufen alle drei Ziehtests denselben Ziehhelfer auf, und es gibt in diesen drei Tests keinen eigenen `press(forDuration:thenDragTo:…)`-Aufruf mehr.
- **AC-4 (Aussage unverändert):** GIVEN die drei Ziehtests WHEN der Diff geprüft wird THEN sind ihre `assertOrder`-Erwartungen und die Prüfung der Zahl über „Jetzt“ unverändert und nicht abgeschwächt; nach dem letzten Versuch entscheidet allein die exakte Endreihenfolge.
- **AC-4b (Zusatzversuch begrenzt):** GIVEN der Helfer `drag` WHEN nach einem Ziehen die Reihenfolge der Zeilen exakt die von vorher ist THEN zieht er erneut, höchstens zweimal, mit 100 und dann 50 pt/s; ist die Reihenfolge verändert, gleich wie, gibt es keinen weiteren Versuch.
- **AC-4c (Zusatzversuch gezählt):** GIVEN ein Zusatzversuch WHEN er beginnt THEN steht genau eine Zeile `LE_DRAG_EXTRA_ATTEMPT <n>` im Protokoll, und die Auswertung weist je Arm und Test die Zahl der Zusatzversuche neben Nenner und Ausfällen aus (belegt durch Test 5b).
- **AC-5 (nachgelagert) (Rate nachher):** GIVEN mindestens drei frische Messläufe mit dem Arm `standard` (ohne `LE_DRAG_HOLD`), je mindestens 20 Wiederholungen je Ziehtest, ohne `-retry-tests-on-failure` WHEN sie ausgewertet werden THEN sind es 0 Ausfälle bei Nenner mindestens 60 je Test und in jedem Lauf ist die erste Wiederholung grün (dort fiel es bisher in 7 von 10 Läufen aus); die Zahl der Zusatzversuche je Lauf und Test steht mit Lauf-Nummern im Issue. Kein Lauf ohne Zusatzversuch ist kein Mangel, wird aber so benannt.
- **AC-6 (nachgelagert) (reguläre CI):** GIVEN der PR WHEN die CI läuft THEN sind `ui-smoke-lang (de)`, `ui-smoke-lang (en)`, alle UI-Smoke-Teile und „Script tests“ grün.
- **AC-7 (Auswerteskript generisch geprüft):** GIVEN `scripts/test_now_drag_repeat_summary.py` WHEN `scripts/run_script_tests.py` läuft THEN besteht der Test über zufällig erzeugte Ergebnisdaten (fester Startwert 1050, Eigenschaft: Summe der Zähler = Zahl der `failed`-Zeilen, Nenner = Zahl der Fälle, Rate = Zähler / Nenner) und über die benannten Randfälle aus Test 2 bis 5.
- **AC-8 (nachgelagert) (Messung selbst ausgelöst):** GIVEN die Messläufe WHEN Claude sie über `gh workflow run now-drag-repeat.yml` startet THEN wird jeder Lauf sofort nach Ende ausgewertet und im Issue festgehalten; kein Ergebnis wird auf spätere Läufe vertagt.
- **AC-9 (Umfang):** GIVEN der Diff WHEN er geprüft wird THEN enthält er keinen App-Code, höchstens 4 Code-Dateien (Workflow ohne `pull_request`-Auslöser, Skript, Skripttest, `StartNumberTests.swift`) und dazu nur Doku, und der Nebenbefund `testStruckThroughRowInNowOpensNoMenu` ist unberührt und als eigenes Issue angelegt.
- **AC-10 (Simulator-Stufe):** GIVEN der Fix WHEN `./scripts/sim.sh test-proof StartNumberTests` läuft THEN ist der Lauf grün und der Beleg registriert.

## Definition of Done (außerhalb der ACs)

- [ ] Gerätestufe: „Kein Pfad der Geräteliste berührt.“ (nur Testcode, Workflow und Skript; kein Pfad der Geräteliste). Die Abnahme endet nach Stufe 2.
- [x] Rückfall B nur, falls AC-5 verfehlt wird; dann Rückkehr in die Analyse, nicht stilles Nachbauen. (AC-5 verfehlt, zweite Analyse 2026-12-07 im Issue, B danach in die Spec aufgenommen.)

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Es ändern sich nur eine Testkonstante, ein gemeinsamer Testhelfer und ein Messwerkzeug. Weder Produktverhalten noch Architektur noch eine bestehende ADR sind berührt.

## Changelog

- 2026-12-06: Initial spec created
- 2026-12-06: AC-1, 2, 5, 6, 8 als nachgelagert gekennzeichnet: ihre Belege sind CI-Läufe, die erst nach dem ersten Commit starten können (Commit-Gate verlangt vorher den Dialog); Inhalt der ACs unverändert, Nachweis in Phase 7.
- 2026-12-07: Zweite Analyse (Issue-Kommentar 7473872850): zweites Ausfallbild, das die Haltedauer nicht behebt. Rückfall B in den Umfang genommen (Schnitt 2b), AC-2, AC-4, AC-5, AC-9 neu gefasst, AC-4b und AC-4c neu, Test 5b neu, `pull_request`-Auslöser des Messworkflows entfällt.
