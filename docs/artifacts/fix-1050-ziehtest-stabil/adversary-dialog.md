# Adversary Dialog — fix-1050-ziehtest-stabil
Spec: docs/specs/bugfix/fix-1050-ziehtest-stabil.md
Datum: 2026-12-06 17:51

## Checkliste
- [ ] **AC-1 (nachgelagert) (Ursache belegt):** GIVEN der Workflow `now-drag-repeat.yml` mit mindestens 20 Wiederholungen je Test im Arm 0,5 s (bei Bedarf erhöht oder unter Last, siehe Implementation Details) WHEN der Lauf ausgewertet wird THEN steht im Issue-Kommentar die Rate vorher je Arm und Test, und sie ist für 0,5 s größer als 0 oder die Abweichung davon ist ausdrücklich als Befund benannt. — NACHGELAGERT: Beleg ist ein CI-Lauf nach dem Commit (Phase 7); Bau geprüft, Code reference: .github/workflows/now-drag-repeat.yml:103
- [ ] **AC-2 (nachgelagert) (Haltedauer gemessen):** GIVEN die Messung aller Arme WHEN die Entscheidungsregel angewandt wird THEN ist die Haltedauer des Fixes die kleinste mit 0 Ausfällen bei mindestens 20 Wiederholungen je Test, und ihr Wert steht mit Messung in einem Kommentar an der Konstante. — NACHGELAGERT: Beleg ist ein CI-Lauf nach dem Commit (Phase 7); Bau geprüft, Code reference: .github/workflows/now-drag-repeat.yml:103
- [x] **AC-3 (ein Helfer):** GIVEN `StartNumberTests.swift` WHEN der Diff geprüft wird THEN rufen alle drei Ziehtests denselben Ziehhelfer auf, und es gibt in diesen drei Tests keinen eigenen `press(forDuration:thenDragTo:…)`-Aufruf mehr. — BEWIESEN. Code reference: LooseEndsUITests/StartNumberTests.swift:157 (auch :175, :187); einziger press(…thenDragTo:) im Helfer :141
- [x] **AC-4 (Aussage unverändert):** GIVEN die drei Ziehtests WHEN der Diff geprüft wird THEN sind ihre `assertOrder`-Erwartungen und die Prüfung der Zahl über „Jetzt“ unverändert, und es gibt keine Wiederholung und keine Abschwächung im Test. — BEWIESEN. Code reference: LooseEndsUITests/StartNumberTests.swift:145 — Diff berührt keine assertOrder-Erwartung, keine Wiederholung
- [ ] **AC-5 (nachgelagert) (Rate nachher):** GIVEN der Nachher-Arm ohne `LE_DRAG_HOLD` WHEN mindestens 20 Wiederholungen je Ziehtest ohne Wiederholung bei Fehler laufen THEN sind es 0 Ausfälle bei Nenner 20 je Test, belegt durch Lauf-Nummer und Step Summary im Issue. — NACHGELAGERT: Beleg ist ein CI-Lauf nach dem Commit (Phase 7); Bau geprüft, Code reference: .github/workflows/now-drag-repeat.yml:103
- [ ] **AC-6 (nachgelagert) (reguläre CI):** GIVEN der PR WHEN die CI läuft THEN sind `ui-smoke-lang (de)`, `ui-smoke-lang (en)`, alle UI-Smoke-Teile und „Script tests“ grün. — NACHGELAGERT: Beleg ist ein CI-Lauf nach dem Commit (Phase 7); Bau geprüft, Code reference: .github/workflows/now-drag-repeat.yml:103
- [x] **AC-7 (Auswerteskript generisch geprüft):** GIVEN `scripts/test_now_drag_repeat_summary.py` WHEN `scripts/run_script_tests.py` läuft THEN besteht der Test über zufällig erzeugte Ergebnisdaten (fester Startwert 1050, Eigenschaft: Summe der Zähler = Zahl der `failed`-Zeilen, Nenner = Zahl der Fälle, Rate = Zähler / Nenner) und über die benannten Randfälle aus Test 2 bis 5. — BEWIESEN. Code reference: scripts/test_now_drag_repeat_summary.py:79 (Random(1050), 200 Durchgänge), Randfälle samt :192; 12 Tests grün
- [ ] **AC-8 (nachgelagert) (Messung selbst ausgelöst):** GIVEN die Messläufe WHEN Claude sie über `gh workflow run now-drag-repeat.yml` startet THEN wird jeder Lauf sofort nach Ende ausgewertet und im Issue festgehalten; kein Ergebnis wird auf spätere Läufe vertagt. — NACHGELAGERT: Beleg ist ein CI-Lauf nach dem Commit (Phase 7); Bau geprüft, Code reference: .github/workflows/now-drag-repeat.yml:103
- [x] **AC-9 (Umfang):** GIVEN der Diff WHEN er geprüft wird THEN enthält er keinen App-Code, höchstens 4 Dateien (Workflow, Skript, Skripttest, `StartNumberTests.swift`), und der Nebenbefund `testStruckThroughRowInNowOpensNoMenu` ist unberührt und als eigenes Issue angelegt. — BEWIESEN. Code reference: scripts/now_drag_repeat_summary.py:26 — Diff: 4 Dateien, kein App-Code; Nebenbefund als #1057 angelegt
- [x] **AC-10 (Simulator-Stufe):** GIVEN der Fix WHEN `./scripts/sim.sh test-proof StartNumberTests` läuft THEN ist der Lauf grün und der Beleg registriert. — BEWIESEN. Code reference: docs/artifacts/fix-1050-ziehtest-stabil/simulator-run.txt:1 — test-proof StartNumberTests 12 von 12 grün

## Dialog

### Runde 1
**Adversary:** VERIFIED für AC-3, 4, 7, 9 (Diff), 10; AC-1, 2, 5, 6, 8 erst nach CI-Läufen belegbar, der Bau lässt die Messung zu (jede Iteration zählt, kein Retry, Arm `standard` ohne LE_DRAG_HOLD, roter Arm bricht die übrigen nicht ab, Rohprotokoll vor xcbeautify). Befunde:
- F001 MEDIUM edge_case: `concurrency`-Gruppe je Zweig verdrängt nacheinander ausgelöste Messläufe (AC-8). Code reference: .github/workflows/now-drag-repeat.yml:31
- F002 LOW edge_case: `_CASE` nicht am Zeilenanfang verankert, zitierter Text in einer Fehlermeldung zählte mit. Code reference: scripts/now_drag_repeat_summary.py:26
- F003 LOW anti_pattern: `dragHold` nahm negative und nicht endliche Werte. Code reference: LooseEndsUITests/StartNumberTests.swift:135
- F004 LOW Hinweis: `testAnchorDoesNotMove` nutzt denselben Helfer und hält jetzt ebenfalls die gemeinsame Dauer; Erwartung unverändert. Code reference: LooseEndsUITests/StartNumberTests.swift:226
- Nebenbefund-Issue zu `testStruckThroughRowInNowOpensNoMenu` fehlte noch.
**Implementierer:** F001: Gruppe ist `now-drag-repeat-${{ github.run_id }}`, Hinweis an `iterationen` zum Zeitlimit. F002: `^[ \t]*` und `re.M`, neuer Randfalltest `LineStartTests`. F003: nur endlich und > 0, sonst Standard. F004: im Bericht benannt, keine Änderung. Issue #1057 angelegt. Skripttests 12 grün, test-proof StartNumberTests 12 von 12 grün, Unit-Tests 1370 grün.
**Bewertung:** VERIFIED mit Auflagen, alle behoben

### Runde 2
**Adversary:** Eigene Gegenproben: F001, F002, F003 behoben (CRLF, führender Tab, „started“-Zeile, Text mitten in Fehlermeldung, Vergleich mit Rohprotokollen im Repo: keine echte Zeile geht verloren). Nichts Neues gebrochen: Skripttests 12 grün, YAML lädt, nur die Spec-Dateien im Diff, Erwartungen unverändert. Neuer Angriff ohne Befund: `-only-testing`-Kennungen stimmen mit Target, Klasse und Methoden überein; Aufruf wie `ui-smoke-lang` (gleiche Destination, gleicher derivedDataPath für Bau und Test); Ergebnisbündel je Arm eigener Pfad; Auswerteschritt liefert die Tabelle auch bei rotem Arm. Hinweis LOW: doppelte Arme (`1.0,1.0`) kollidieren im Ergebnisbündel, nur bei Fehleingabe, wird als „Fehlt“ gemeldet.
**Implementierer:** Hinweis angenommen, keine Änderung (Fehleingabe wird laut gemeldet). CI-abhängige ACs werden in Phase 7 mit Lauf-Nummern im Issue belegt; die Konstante bleibt bis dahin als vorläufig gekennzeichnet.
**Bewertung:** VERIFIED

## Herkunft der Vorbedingungen

Kein App-Code geändert; die Tests stellen ihren Ausgangszustand wie bisher über `launchNowOrder()` her, unverändert.

## Geprüfte Stellen

Code reference: LooseEndsUITests/StartNumberTests.swift:145
Code reference: scripts/now_drag_repeat_summary.py:26
Code reference: scripts/test_now_drag_repeat_summary.py:192
Code reference: .github/workflows/now-drag-repeat.yml:31

## Verdict
**VERIFIED**

## Geprüfte Dateien

- sha256:7e0d5127d6b016c2654b60c1f0469ecd33ac0309734230b834bbdced005da13f  .github/workflows/now-drag-repeat.yml
- sha256:fea709cc055a219b89242da592f1836d5f7978129636b96c22dabf79c9f57b97  LooseEndsUITests/StartNumberTests.swift
- sha256:9202a57a1477b46e56b2daa5802194f0581ae9cd33638d66d57e1b37a0b4bcaf  scripts/now_drag_repeat_summary.py
- sha256:f713afbac7f5b4dc24e330b5643a1253b4c23d75112160bd3a3839244d3756a0  scripts/test_now_drag_repeat_summary.py

## Prüfbasis

- base: 035526cf18b158ac8a9fb8b7bf51237ff52ead52
- blob:0028ca8ee53db0b0f2ba2fcff9e4f42adb041ccd  .github/workflows/now-drag-repeat.yml
- blob:c67523f0cda5a5c3d109213bd9ce42cf6fad18c4  LooseEndsUITests/StartNumberTests.swift
- blob:466c4cf03ed527e2672c863d321e48322aca5660  scripts/now_drag_repeat_summary.py
- blob:17b3a871fd46bea187048ce40115b8448ab69581  scripts/test_now_drag_repeat_summary.py
- fp:f7202fc1640acc9fa59ab9f376cc81ce9337ce7bb6bc59ec7e8e729f15dcb762  .github/workflows/now-drag-repeat.yml
- fp:6414b4f91a669f1a9f8eb735aa63b65e9b899546ec3002ce6a68218d14b71c0f  LooseEndsUITests/StartNumberTests.swift
- fp:d6eb999c974afc11fcd52d3941ff245289afbf00dc5050762acb78be45ad945a  scripts/now_drag_repeat_summary.py
- fp:bd55695461a50a48fa585b8c98660dab45b216a0bac1d32f63f93d80578c5f48  scripts/test_now_drag_repeat_summary.py

## Geprüfte Dateien

- sha256:7e0d5127d6b016c2654b60c1f0469ecd33ac0309734230b834bbdced005da13f  .github/workflows/now-drag-repeat.yml
- sha256:070b899175ffc12bee2226c9b4ab0442c5ef21597629d8e1d40d0bdb01667534  LooseEndsUITests/StartNumberTests.swift
- sha256:9202a57a1477b46e56b2daa5802194f0581ae9cd33638d66d57e1b37a0b4bcaf  scripts/now_drag_repeat_summary.py
- sha256:f713afbac7f5b4dc24e330b5643a1253b4c23d75112160bd3a3839244d3756a0  scripts/test_now_drag_repeat_summary.py

## Prüfbasis

- base: 035526cf18b158ac8a9fb8b7bf51237ff52ead52
- blob:0028ca8ee53db0b0f2ba2fcff9e4f42adb041ccd  .github/workflows/now-drag-repeat.yml
- blob:99a3fae0f296d6e1e389dc2c543b8c954de6b39d  LooseEndsUITests/StartNumberTests.swift
- blob:466c4cf03ed527e2672c863d321e48322aca5660  scripts/now_drag_repeat_summary.py
- blob:17b3a871fd46bea187048ce40115b8448ab69581  scripts/test_now_drag_repeat_summary.py
- fp:f7202fc1640acc9fa59ab9f376cc81ce9337ce7bb6bc59ec7e8e729f15dcb762  .github/workflows/now-drag-repeat.yml
- fp:ea8b5baa8cf46c6a37d1e4e2108277421f4ea88e28f21d3b47147e24b392b625  LooseEndsUITests/StartNumberTests.swift
- fp:d6eb999c974afc11fcd52d3941ff245289afbf00dc5050762acb78be45ad945a  scripts/now_drag_repeat_summary.py
- fp:bd55695461a50a48fa585b8c98660dab45b216a0bac1d32f63f93d80578c5f48  scripts/test_now_drag_repeat_summary.py

## Geprüfte Dateien

- sha256:7e0d5127d6b016c2654b60c1f0469ecd33ac0309734230b834bbdced005da13f  .github/workflows/now-drag-repeat.yml
- sha256:b7de2cfd7f750084184d56824ac87557706f17c035128327d6e43ac4a1c11228  LooseEndsUITests/StartNumberTests.swift
- sha256:9202a57a1477b46e56b2daa5802194f0581ae9cd33638d66d57e1b37a0b4bcaf  scripts/now_drag_repeat_summary.py
- sha256:f713afbac7f5b4dc24e330b5643a1253b4c23d75112160bd3a3839244d3756a0  scripts/test_now_drag_repeat_summary.py

## Prüfbasis

- base: 035526cf18b158ac8a9fb8b7bf51237ff52ead52
- blob:0028ca8ee53db0b0f2ba2fcff9e4f42adb041ccd  .github/workflows/now-drag-repeat.yml
- blob:c876b7b9ded85ca66ba56299426c754fa18825a0  LooseEndsUITests/StartNumberTests.swift
- blob:466c4cf03ed527e2672c863d321e48322aca5660  scripts/now_drag_repeat_summary.py
- blob:17b3a871fd46bea187048ce40115b8448ab69581  scripts/test_now_drag_repeat_summary.py
- fp:f7202fc1640acc9fa59ab9f376cc81ce9337ce7bb6bc59ec7e8e729f15dcb762  .github/workflows/now-drag-repeat.yml
- fp:0c4db4d5acdb3401038cf169b8baee903a6d1bde392ff7e436773172492f4948  LooseEndsUITests/StartNumberTests.swift
- fp:d6eb999c974afc11fcd52d3941ff245289afbf00dc5050762acb78be45ad945a  scripts/now_drag_repeat_summary.py
- fp:bd55695461a50a48fa585b8c98660dab45b216a0bac1d32f63f93d80578c5f48  scripts/test_now_drag_repeat_summary.py
