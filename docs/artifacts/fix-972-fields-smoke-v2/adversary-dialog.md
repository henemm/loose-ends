# Adversary Dialog — fix-972-fields-smoke-v2
Spec: docs/specs/fix-972-fields-smoke-v2.md
Datum: 2026-11-28 18:55

## Checkliste
- [x] **AC-1:** Eine erste Lesung von 14 s gegen das Budget von 15 s endet mit Erfolg (Schutztest auf eingespeister Uhr, kein echtes 15-s-Warten).
- [x] **AC-2:** Eine Lesung, die die Frist überschreitet und den gewählten Wert liefert, besteht.
- [x] **AC-3:** Eine Zeile, die auf dem alten Wert stehen bleibt, scheitert nach genau einer letzten Lesung (kein falsches Grün).
- [x] **AC-4:** `testLineWaitOutlastsOneSlowQuery` und `testDueWordFollowsMidnight` bleiben grün.
- [x] **AC-5:** `./scripts/sim.sh test-proof FieldsSmokeTests` ist grün, und `testLowAndMediumShowNoSignInTheRowButTheLadderInTheDetail` läuft zehnmal hintereinander grün.

## Dialog

### Runde 1
**Adversary:** AC-1: Beweist der Schutztest wirklich 14 s ohne echtes Warten? Code reference: LooseEndsUITests/FieldsSmokeTests.swift:248 (waitUntil nimmt read, budget, now, pause als Parameter). testFourteenSecondReadWithinTheBudgetCompletes (Zeile 280ff) nutzt SlowLine mit eingespeister Uhr (pause addiert nur auf `clock`), prueft met == true und reads == 1; Lauf 0,09 s. Boundary: budget 0 -> Schleife entfaellt, genau eine Lesung (Zeile 258-259), keine Endlosschleife. Lesung, die exakt auf die Frist endet: `now() < deadline` ist dann false, die Schleife endet, genau eine Abschlusslesung; kein Doppellesen, da die Schleifenlesung vorher schon `return`ed, wenn der Wert da war. AC-2: testReadAfterTheDeadlineCounts: Lesung 16 s (alt), dann eine Lesung, die Low liefert; reads == 2, label == "Urgency, Low". AC-3: testStuckLineFailsAfterOneFinalRead: met == false, readsAfter(15) == 1, Uhr >= 15. Kein falsches Gruen.
**Implementierer:** Bestaetigt durch den Quelltext; alle drei Schutztests liefen im Klassenlauf gruen (test-run-output.txt).

### Runde 2
**Adversary:** Wird line.label zusaetzlich ausserhalb von waitUntil gelesen? Code reference: LooseEndsUITests/FieldsSmokeTests.swift:239 (choose: `waitUntil({ line.label }, says: level)`; die Fehlermeldung nutzt wait.label, nicht noch einmal line.label; andere Treffer Zeile 119/177-190 gehoeren zu anderen Tests). Die Abschlusslesung nach der Frist ist die einzige zusaetzliche; ihr Label kommt in der Meldung. Ist der App-Code unveraendert? `git diff 97f1e0a --stat -- LooseEnds Shared` leer; geaendert nur FieldsSmokeTests.swift, Spec, Briefing, Kontext, RED-Beleg. AC-4: testLineWaitOutlastsOneSlowQuery (jetzt auf eingespeister Uhr, 4,2 s + 0,3 s gegen Budget 5) und testDueWordFollowsMidnight (Zeile 308) gruen im Klassenlauf: 10 von 10 bestanden, 0 uebersprungen, sha256 der Datei im Beleg (be3c8fbb...) gleich der aktuellen Datei. AC-5, Zehnfachlauf: 9 von 10 Laeufe rc=0 mit "0 failures"; Lauf 7 endete mit rc=65 und leerer Detailzeile, ohne "Executed"-Zeile. Ob das ein Testfehler oder ein Infrastrukturabbruch (Bau, Simulator, Sperre) war, ist aus den Belegen nicht ersichtlich; "zehnmal hintereinander gruen" ist damit nicht belegt.
**Implementierer:** (offen) Ursache von Lauf 7 klaeren, z. B. Lauf wiederholen oder Log des Laufs sichern; sonst Zehnfachlauf neu.

### Runde 3
**Adversary:** F001: Lauf 7 der Serie 1 (rc=65) ist laut ten-runs-serie1-lauf7.md ein Absturz des Testrunners beim Start (Wartezeit 70 s auf "loading Accessibility", Watchdog, Signal 6), vor dem ersten Testschritt; kein Test lief. Das ist Infrastruktur, kein Testergebnis. Serie 2 (ten-runs.txt): 10 Zeilen, 10 mal rc=0 und "Executed 1 test, with 0 failures", Laufzeiten 50-132 s. sha256 von FieldsSmokeTests.swift unveraendert (be3c8fbb...), gleich dem Klassenlauf. Serie 1 liegt unveraendert in ten-runs-serie1.txt, nichts wurde versteckt.
**Implementierer:** Ursache belegt, Serie 2 vollstaendig. F001 ist damit geklaert.

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`). Die Vorbedingungen der Schutztests (Lesedauer, Label je Lesung, Uhrstand) stammen allein aus dem Testhelfer SlowLine mit eingespeister Uhr (Code reference: LooseEndsUITests/FieldsSmokeTests.swift:322); Produktionscode schreibt sie nicht. Bedingung davor: nur der Testaufbau. Test fuer diesen Weg: testFourteenSecondReadWithinTheBudgetCompletes, testReadAfterTheDeadlineCounts, testStuckLineFailsAfterOneFinalRead.

## Verdict

VERDICT: VERIFIED

AC-1 bis AC-5 bewiesen. F001 geklaert (Runnerabsturz vor Testbeginn, Serie 2 10/10 gruen). Tests: Klassenlauf 10 bestanden, 0 fehlgeschlagen, 0 uebersprungen.

## Confirmations und Findings

Confirmation:
  AC: AC-1
  Code reference: LooseEndsUITests/FieldsSmokeTests.swift:248
  Evidence: waitUntil mit eingespeister Uhr; 14-s-Lesung endet mit met == true und reads == 1.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: LooseEndsUITests/FieldsSmokeTests.swift:258
  Evidence: Abschlusslesung nach der Frist entscheidet; testReadAfterTheDeadlineCounts gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: LooseEndsUITests/FieldsSmokeTests.swift:260
  Evidence: stehende Zeile gibt met == false nach genau einer Lesung nach der Frist.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: LooseEndsUITests/FieldsSmokeTests.swift:308
  Evidence: testLineWaitOutlastsOneSlowQuery und testDueWordFollowsMidnight im Klassenlauf bestanden (10/10).
  Status: CONFIRMED

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: LooseEndsUITests/FieldsSmokeTests.swift:239
  Description: Zehnfachlauf Lauf 7 endete mit rc=65 GEKLAERT in Runde 3: Runnerabsturz beim Start (Infrastruktur), Serie 2 10/10 gruen.
  Spec requirement: AC-5 - zehn Laeufe hintereinander gruen
  Conflict: keiner mehr, Serie 2 ist lueckenlos gruen.
  Remediation: keine.

## Geprüfte Dateien

- sha256:be3c8fbbdadb28e06fbc13e80b8c5bd7acc52d81d4fe650198c93bed18bde4da  LooseEndsUITests/FieldsSmokeTests.swift

## Prüfbasis

- base: 97f1e0a516c8ab3079d9bc8ee141d1473c34868c
- blob:31d66b117fb41d3989b280f041c80f77715e27de  LooseEndsUITests/FieldsSmokeTests.swift

## Geprüfte Dateien

- sha256:be3c8fbbdadb28e06fbc13e80b8c5bd7acc52d81d4fe650198c93bed18bde4da  LooseEndsUITests/FieldsSmokeTests.swift

## Prüfbasis

- base: 97f1e0a516c8ab3079d9bc8ee141d1473c34868c
- blob:31d66b117fb41d3989b280f041c80f77715e27de  LooseEndsUITests/FieldsSmokeTests.swift

## Geprüfte Dateien

- sha256:be3c8fbbdadb28e06fbc13e80b8c5bd7acc52d81d4fe650198c93bed18bde4da  LooseEndsUITests/FieldsSmokeTests.swift

## Prüfbasis

- base: 97f1e0a516c8ab3079d9bc8ee141d1473c34868c
- blob:31d66b117fb41d3989b280f041c80f77715e27de  LooseEndsUITests/FieldsSmokeTests.swift

## Geprüfte Dateien

- sha256:be3c8fbbdadb28e06fbc13e80b8c5bd7acc52d81d4fe650198c93bed18bde4da  LooseEndsUITests/FieldsSmokeTests.swift

## Prüfbasis

- base: 97f1e0a516c8ab3079d9bc8ee141d1473c34868c
- blob:31d66b117fb41d3989b280f041c80f77715e27de  LooseEndsUITests/FieldsSmokeTests.swift
