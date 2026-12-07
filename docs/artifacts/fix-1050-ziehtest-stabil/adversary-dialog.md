# Adversary Dialog — fix-1050-ziehtest-stabil
Spec: docs/specs/bugfix/fix-1050-ziehtest-stabil.md
Datum: 2026-12-07 07:49

## Checkliste
- [ ] **AC-1 (nachgelagert) (Ursache belegt):** GIVEN der Workflow `now-drag-repeat.yml` mit mindestens 20 Wiederholungen je Test im Arm 0,5 s (bei Bedarf erhöht oder unter Last, siehe Implementation Details) WHEN der Lauf ausgewertet wird THEN steht im Issue-Kommentar die Rate vorher je Arm und Test, und sie ist für 0,5 s größer als 0 oder die Abweichung davon ist ausdrücklich als Befund benannt. — NACHGELAGERT
- [x] **AC-2 (Haltedauer gemessen, ehrlich benannt):** GIVEN die Messung aller Arme WHEN der Kommentar an `defaultDragHold` gelesen wird THEN nennt er 1,5 s mit den Zahlen gegen das Bild „Zeile hebt nicht ab“ unter Last (0,5 s: 62 von 84, 1,5 s: 0 von 55), nennt das zweite Bild mit seiner Rate bei 1,5 s (3 von 230) und behauptet keine Ausfallfreiheit; `CLAUDE.md` sagt dasselbe.
- [x] **AC-3 (ein Helfer):** GIVEN `StartNumberTests.swift` WHEN der Diff geprüft wird THEN rufen alle drei Ziehtests denselben Ziehhelfer auf, und es gibt in diesen drei Tests keinen eigenen `press(forDuration:thenDragTo:…)`-Aufruf mehr.
- [x] **AC-4 (Aussage unverändert):** GIVEN die drei Ziehtests WHEN der Diff geprüft wird THEN sind ihre `assertOrder`-Erwartungen und die Prüfung der Zahl über „Jetzt“ unverändert und nicht abgeschwächt; nach dem letzten Versuch entscheidet allein die exakte Endreihenfolge.
- [x] **AC-4b (Zusatzversuch begrenzt):** GIVEN der Helfer `drag` WHEN nach einem Ziehen die Reihenfolge der Zeilen exakt die von vorher ist THEN zieht er erneut, höchstens zweimal, mit 100 und dann 50 pt/s; ist die Reihenfolge verändert, gleich wie, gibt es keinen weiteren Versuch.
- [x] **AC-4c (Zusatzversuch gezählt):** GIVEN ein Zusatzversuch WHEN er beginnt THEN steht genau eine Zeile `LE_DRAG_EXTRA_ATTEMPT <n>` im Protokoll, und die Auswertung weist je Arm und Test die Zahl der Zusatzversuche neben Nenner und Ausfällen aus (belegt durch Test 5b).
- [ ] **AC-5 (nachgelagert) (Rate nachher):** GIVEN mindestens drei frische Messläufe mit dem Arm `standard` (ohne `LE_DRAG_HOLD`), je mindestens 20 Wiederholungen je Ziehtest, ohne `-retry-tests-on-failure` WHEN sie ausgewertet werden THEN sind es 0 Ausfälle bei Nenner mindestens 60 je Test und in jedem Lauf ist die erste Wiederholung grün (dort fiel es bisher in 7 von 10 Läufen aus); die Zahl der Zusatzversuche je Lauf und Test steht mit Lauf-Nummern im Issue. Kein Lauf ohne Zusatzversuch ist kein Mangel, wird aber so benannt. — NACHGELAGERT
- [ ] **AC-6 (nachgelagert) (reguläre CI):** GIVEN der PR WHEN die CI läuft THEN sind `ui-smoke-lang (de)`, `ui-smoke-lang (en)`, alle UI-Smoke-Teile und „Script tests“ grün. — NACHGELAGERT
- [x] **AC-7 (Auswerteskript generisch geprüft):** GIVEN `scripts/test_now_drag_repeat_summary.py` WHEN `scripts/run_script_tests.py` läuft THEN besteht der Test über zufällig erzeugte Ergebnisdaten (fester Startwert 1050, Eigenschaft: Summe der Zähler = Zahl der `failed`-Zeilen, Nenner = Zahl der Fälle, Rate = Zähler / Nenner) und über die benannten Randfälle aus Test 2 bis 5.
- [ ] **AC-8 (nachgelagert) (Messung selbst ausgelöst):** GIVEN die Messläufe WHEN Claude sie über `gh workflow run now-drag-repeat.yml` startet THEN wird jeder Lauf sofort nach Ende ausgewertet und im Issue festgehalten; kein Ergebnis wird auf spätere Läufe vertagt. — NACHGELAGERT
- [x] **AC-9 (Umfang):** GIVEN der Diff WHEN er geprüft wird THEN enthält er keinen App-Code, höchstens 4 Code-Dateien (Workflow ohne `pull_request`-Auslöser, Skript, Skripttest, `StartNumberTests.swift`) und dazu nur Doku, und der Nebenbefund `testStruckThroughRowInNowOpensNoMenu` ist unberührt und als eigenes Issue angelegt.
- [x] **AC-10 (Simulator-Stufe):** GIVEN der Fix WHEN `./scripts/sim.sh test-proof StartNumberTests` läuft THEN ist der Lauf grün und der Beleg registriert.

## Dialog

### Runde 1
**Adversary:** Zweite Prüfrunde nach BROKEN (Stand 2026-12-07, Schnitt 2b „Rückfall B“). Forderungen: (1) AC-2: Kommentar an `defaultDragHold` und CLAUDE.md dürfen keine Ausfallfreiheit behaupten. (2) AC-3/AC-4: ein Helfer, Erwartungen der drei Ziehtests unverändert. (3) AC-4b: Beweis, dass eine falsche Ablage nie wiederholt wird und dass ein Test mit erwarteter unveränderter Reihenfolge nicht dreimal zieht. (4) AC-4c: genau eine Markerzeile je Zusatzversuch, die im ausgewerteten Log ankommt. (5) AC-7/Test 5b: wird der Zufallstest rot, wenn das Skript falsch zählt? (6) AC-9: kein App-Code, Workflow ohne `pull_request`, YAML gültig. (7) AC-10: Simulator-Beleg passt zum aktuellen Stand.
**Implementierer:** (1) Kommentar `LooseEndsUITests/StartNumberTests.swift:125-131` nennt 62/84 bei 0,5 s und 0/55 bei 1,5 s unter Last, 3/230 ohne Last, und sagt, dass 1,5 s das zweite Bild nicht behebt; CLAUDE.md Zeile 315 ebenso. (2) `drag` wird in den drei Ziehtests aufgerufen (Zeilen 219, 237, 249), kein eigener `thenDragTo` darin; im Diff gegen die Merge-Basis keine geänderte `assertOrder`-Zeile. (3) Zusatzversuch nur, wenn `orderChanged` (Zeile 154) nach 1 s exakt die Reihenfolge von vorher liest; jede Abweichung beendet `drag` (Zeile 191-211) sofort. `testAnchorDoesNotMove` ruft `drag(…, extraAttempts: false)` (Zeile 284). (4) `XCTContext.runActivity(named: "LE_DRAG_EXTRA_ATTEMPT <n>")`; echtes Rohlog eines Laufs mit erzwungenen Zusatzversuchen: zwei Zeilen `    t =    15.53s LE_DRAG_EXTRA_ATTEMPT 1` und `    t =    22.94s LE_DRAG_EXTRA_ATTEMPT 2` zwischen started und passed; der Workflow wertet die Rohausgabe aus (`tee "drag-$arm.log"` vor xcbeautify, Zeile 105). (6) Diff: Workflow, Testdatei, Skript, Skripttest, dazu Doku. (7) `simulator-run.txt`: 12 von 12 bestanden; sha256 der Testdatei im Beleg gleich dem des Arbeitsbaums.

### Runde 2
**Adversary:** Eigene Nachprüfung der stärksten Einwände. Feindliches Protokoll gegen `scripts/now_drag_repeat_summary.py`: Marker vor dem ersten started, nach passed, in fremdem Test und am Dateiende zählen nicht; zwei Marker in bestandener Wiederholung: Nenner 1, Ausfälle 0, Zusatzversuche 2; doppeltes started plus Marker in ausgefallener Wiederholung: Nenner 1, Ausfälle 1, Zusatzversuche 1; leere Datei: Nenner 0, Ausgang 1. Mutationsprobe in einer Kopie: acht von neun Mutationen (Marker außerhalb zählen, doppelt zählen, `running` nicht zurücksetzen, Ausfälle nicht zählen, Marker nur am Zeilenanfang, falsche Rate, fremde Tests mitzählen, Zeilen ohne Treffer) machen den Test rot. YAML lädt, `on` enthält nur `workflow_dispatch`, kein `pull_request`/`github.event` mehr. Befund F1 (LOW, edge_case): die Mutation „Marker nur in eingerückten Zeilen zählen“ bleibt grün, weil Test 5b nur eingerückte Markerzeilen erzeugt; echte xcodebuild-Zeilen sind immer eingerückt, das Messergebnis ist nicht betroffen. Restrisiko ohne AC-Bezug: liest `orderChanged` im Zurückfliegen zweimal dieselbe abweichende Reihenfolge, entfällt der Zusatzversuch; der Test fällt dann aus wie bisher, ein falsches Ergebnis wird nie versteckt.
**Implementierer:** F1 angenommen als nicht blockierend; keine Änderung in dieser Runde. AC-1, AC-5, AC-6, AC-8 sind nachgelagert: ihre Belege sind CI-Läufe nach dem Commit (drei frische Messläufe Arm `standard`, reguläre CI), Nachweis in Phase 7. Der Code ermöglicht sie (Arm `standard` ohne `LE_DRAG_HOLD`, Zählung der Zusatzversuche, `--expected`).

## Herkunft der Vorbedingungen

Kein App-Code geändert; die Tests stellen ihren Ausgangszustand wie bisher über `launchNowOrder()` her, unverändert.

## Geprüfte Stellen

Code reference: LooseEndsUITests/StartNumberTests.swift:191
Code reference: scripts/now_drag_repeat_summary.py:55
Code reference: scripts/test_now_drag_repeat_summary.py:187
Code reference: .github/workflows/now-drag-repeat.yml:13

## Verdict
**VERIFIED**

## Geprüfte Dateien

- sha256:72519c72e3cb1275795c0f127c7abdabfac1c4c362542176cff42818e756eb39  .github/workflows/now-drag-repeat.yml
- sha256:d636ff8b568c6fd5ac22b492842eee15e47f9b92eed3517bd7f25cbabd143f21  LooseEndsUITests/StartNumberTests.swift
- sha256:01f23eaf0c9dec66b77c2966fdc611f9d85897fe18fdfea783240260023fd78b  scripts/now_drag_repeat_summary.py
- sha256:cdcfc0be1f42534a093ba3668d8aa293963ffa850aac31b9ec8efaec00b1cf33  scripts/test_now_drag_repeat_summary.py

## Prüfbasis

- base: 035526cf18b158ac8a9fb8b7bf51237ff52ead52
- blob:e0742a40a273a779f7662606d1ef2b3b1bf1c1ff  .github/workflows/now-drag-repeat.yml
- blob:c51d0765b9016af1acab027cd37ea4076bf9e1dd  LooseEndsUITests/StartNumberTests.swift
- blob:9142dd4e7b4f1c8491d26713fd9a4e83233dcef1  scripts/now_drag_repeat_summary.py
- blob:ac03c718af3c66173f1a39eac7136611b7a3ac67  scripts/test_now_drag_repeat_summary.py
- fp:fc5726aad7cb1522cf48d6ac0cc24af8be075a0c271e840b1a862af2b6fd7a9f  .github/workflows/now-drag-repeat.yml
- fp:b9ee62974bdb08409dfaed3a783f6f877502edca564ab1dc212f929e1023dc73  LooseEndsUITests/StartNumberTests.swift
- fp:75db260e9d7da835f8886b10d1b3f576ec620d6521bcd6df72aeeff30d86faf9  scripts/now_drag_repeat_summary.py
- fp:5b01301267545e0b76d355db19e9f45c609d33ffd85f3aaab9e48eb31d3355d2  scripts/test_now_drag_repeat_summary.py
