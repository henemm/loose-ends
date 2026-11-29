# Adversary Dialog — fix-882-picker-smoke
Spec: docs/specs/fix-882-picker-smoke.md
Datum: 2026-11-29 09:06

## Checkliste
- [x] **AC-1:** Eine erste Lesung von 14 s gegen das Budget von 15 s endet in `waitUntil` mit Erfolg (Schutztest in `UIWait.swift` auf eingespeister Uhr, kein echtes 15-s-Warten).
- [x] **AC-2:** Eine Lesung, die die Frist überschreitet und den erwarteten Wert liefert, besteht; ein dauerhaft falscher Wert scheitert nach genau einer Lesung nach der Frist und liefert diese Lesung zurück.
- [x] **AC-3:** Die Kalendertests vergleichen den Namensteil nach „Calendar, “ und nicht `CONTAINS "Calendar"`; der Wächtertest aus Test 4 belegt, dass „Calendar, Calendar“ ohne den erwarteten Namen nicht besteht.
- [x] **AC-4:** Unter `--ui-testing` startet die App mit leerem Standardkalender (`CalendarSync.deviceDefault` ist `nil`); ohne `--ui-testing` schreibt der Start nichts; der Block „Clean up“ ist aus `testDefaultCalendarIsStampedOnSwitchOn` entfernt.
- [x] **AC-5:** Alle entscheidenden Prüfungen in `CalendarTargetTests` (Schritt 3 und 4, `pickDefault`, Zeile aktiviert vor dem Tippen, Beschriftung nach der Auswahl, `testSwitchOnShowsTargetCalendar`) und die Picker-Waits in `testFileAndPhotoButtonsOpenTheirPickers` laufen über die Abfrageschleife, die Budgets (60 s, 20 s, 10 s) bleiben unverändert, und die Fehlermeldungen nennen die letzte gelesene Beschriftung.
- [x] **AC-6:** `FieldsSmokeTests.swift` ist byteweise unverändert, und `./scripts/sim.sh test-proof CalendarTargetTests`, `test-proof CaptureSmokeTests` und `test-proof FieldsSmokeTests` sind grün.

## Dialog

### Runde 1
**Adversary:** Diff gegen 64a3ce83 gelesen (4 Dateien, FieldsSmokeTests nicht im Diff, 0 Zeilen). Angriffe:
(a) AC-1: `waitUntil` liest zuerst, prueft `satisfies` vor jeder Frist-Pruefung (UIWait.swift:13-17) - 14-s-Lesung endet nach einer Lesung; Test testFourteenSecondReadWithinTheBudgetSucceeds belegt count==1, now<15.
(b) AC-2: Nach der Schleife genau eine weitere Lesung, Entscheidung auf ihr (UIWait.swift:19-20); Tests 2 und 3 belegen started(atOrAfter:15)==1 und `last`.
(c) AC-3: `calendarName(in:after:)` nutzt hasPrefix+dropFirst (UIWait.swift:25-27); "Calendar, Calendar" != "Loose Ends" im Test 4; grep nach `CONTAINS "Calendar"` in LooseEndsUITests findet nur Kommentare.
(d) AC-4: LooseEndsApp.swift:61 `if ModelContainerFactory.isUITesting { CalendarSync.setDeviceDefault(nil) }` steht VOR `CalendarBridge(container:)` (Zeile 62), dessen `deviceDefault` im Initialwert (CalendarBridge.swift:22) liest - Reihenfolge stimmt. isUITesting = Launch-Argument `--ui-testing` (ModelContainerFactory.swift:46-48), im Produkt nie gesetzt; Unit-Test-Host startet die App ohne dieses Argument (isRunningTests ist ein anderes Signal), also nicht betroffen. Block "Clean up" im Diff entfernt.
(e) Falsch-gruen: Schliess-Pruefung `!cancel.exists` waere sofort wahr, wenn der Picker nie offen war - aber Oeffnen wird zuvor mit XCTAssertTrue erzwungen, continueAfterFailure=false in CaptureSmokeTests.swift:7, gleiche Reihenfolge wie vorher. Kein neuer Falsch-Gruen-Weg.
(f) Budgets 60/10/20/10 unveraendert (CaptureSmokeTests.swift:1163-1176). Meldungen nennen letzte Lesung.
**Implementierer:** (Belege) test-green-uiwait/calendar/capture, test-proof-*: 4/0, 29/0, 10/0; RED-Belege vorhanden.

### Runde 2
**Adversary:** Eigener Lauf `./scripts/sim.sh test UIWaitTests` -> 4 Tests, 0 Fehler (adversary-uiwait-run.txt). Weitere Angriffe:
- Zweite Seiteneffekt-Frage: andere UI-Tests, die einen persistierten Standardkalender ueber einen Neustart erwarten? grep: nur CalendarTargetTests setzt/liest ihn; AccountSettingsTests.swift:113 und MacGalleryTests.swift:274 lesen nur die Zeile. Kein Regress.
- Namensvergleich ist Gleichheit, kein Praefix: ein Kalender "Loose Ends 2" besteht nicht fuer "Loose Ends". Gut. Ein Kalender, der selbst "Calendar" heisst, wird nun korrekt unterschieden.
- `waitUntil` bei Budget 0 oder bereits ueberschrittener Uhr: Schleife uebersprungen, genau eine Lesung - korrekt.
- Zeile-aktiviert-Wait (`row.isEnabled`, 10 s) vor `row.tap()` in pickDefault vorhanden; Schritt 3 (stamped) und 4 (stays) laufen ueber waitForName.
- testDefaultIsEmptyAfterRelaunch beweist AC-4 end-to-end (RED: test-red-relaunch-output.txt 1 Fehler, GRUEN in test-proof-CalendarTargetTests 4/0).
- Restrisiko: Reale Gruenheit der Laufzeit auf CI-Last ist nicht belegbar (nur Simulator lokal); kein Spec-Verstoss.
- FieldsSmokeTests.swift: `git diff 64a3ce83 --stat` leer fuer die Datei.
**Implementierer:** keine weiteren Aenderungen noetig.

### Bestaetigungen
Confirmation: AC: AC-1
  Code reference: LooseEndsUITests/UIWait.swift:13
  Evidence: Lesung vor Fristpruefung, Erfolg sofort; Test mit eingespeister Uhr, eigener Lauf 4/0
  Status: CONFIRMED
Confirmation: AC: AC-2
  Code reference: LooseEndsUITests/UIWait.swift:19
  Evidence: genau eine Lesung nach der Schleife, Rueckgabe (satisfies, value)
  Status: CONFIRMED
Confirmation: AC: AC-3
  Code reference: LooseEndsUITests/CalendarTargetTests.swift:286
  Evidence: waitForName vergleicht calendarName(in:after:) == name (hasPrefix, UIWait.swift:25); Wächtertest UIWait.swift:66
  Status: CONFIRMED
Confirmation: AC: AC-4
  Code reference: LooseEnds/App/LooseEndsApp.swift:61
  Evidence: Leeren nur unter --ui-testing, vor CalendarBridge-Init (Zeile 62); Clean-up-Block entfernt; Relaunch-Test gruen
  Status: CONFIRMED
Confirmation: AC: AC-5
  Code reference: LooseEndsUITests/CaptureSmokeTests.swift:1163
  Evidence: Picker-Waits ueber waitUntil mit Budgets 60/10/20/10; CalendarTargetTests nutzt waitForName/waitUntil an allen genannten Stellen
  Status: CONFIRMED
Confirmation: AC: AC-6
  Code reference: LooseEndsUITests/FieldsSmokeTests.swift:1
  Evidence: kein Diff zu 64a3ce83; test-proof 10/0, 4/0, 29/0
  Status: CONFIRMED

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict

═══════════════════════════════════════
VERDICT: VERIFIED
═══════════════════════════════════════
Tests: UIWaitTests 4 passed (eigener Lauf), Belege 4/0, 29/0, 10/0, 0 uebersprungen
Edge cases: All checked, none broken
Regressions: None found
Checklist: 6/6 points proven

## Geprüfte Dateien

- sha256:e1e07ef6e33624b58ab9358002b68392262f515cc9addfd3499e0ff2e89cd569  LooseEnds/App/LooseEndsApp.swift
- sha256:7f675823ceb1b31734e26e2af8ca59b4ed81cc4a9a3870e59f783d0e2db73fe8  LooseEndsUITests/CalendarTargetTests.swift
- sha256:807fd9229323d894a5d1383e69062a5ef3c868d0fa4b03eff413f9864d741d90  LooseEndsUITests/CaptureSmokeTests.swift
- sha256:be3c8fbbdadb28e06fbc13e80b8c5bd7acc52d81d4fe650198c93bed18bde4da  LooseEndsUITests/FieldsSmokeTests.swift
- sha256:f7b57ec56ababd68aa54ce20995249abcff1ef9953d8095476eb8ab75bdcc19b  LooseEndsUITests/UIWait.swift

## Prüfbasis

- base: 64a3ce83dbfad56c8fc4ca7a779806a9d591a52d
- blob:dc317daddd4b333db7e5d0aa1b2c5a16e3f16934  LooseEnds/App/LooseEndsApp.swift
- blob:d327c79decece260f46be65122f958f8ce1c842f  LooseEndsUITests/CalendarTargetTests.swift
- blob:c4e81e7b5a69cc1020dc1ca92412015039c049b8  LooseEndsUITests/CaptureSmokeTests.swift
- blob:31d66b117fb41d3989b280f041c80f77715e27de  LooseEndsUITests/FieldsSmokeTests.swift
- blob:63688d6a708e9978560a9e72462b2988d02363d4  LooseEndsUITests/UIWait.swift

## Geprüfte Dateien

- sha256:e1e07ef6e33624b58ab9358002b68392262f515cc9addfd3499e0ff2e89cd569  LooseEnds/App/LooseEndsApp.swift
- sha256:7f675823ceb1b31734e26e2af8ca59b4ed81cc4a9a3870e59f783d0e2db73fe8  LooseEndsUITests/CalendarTargetTests.swift
- sha256:807fd9229323d894a5d1383e69062a5ef3c868d0fa4b03eff413f9864d741d90  LooseEndsUITests/CaptureSmokeTests.swift
- sha256:be3c8fbbdadb28e06fbc13e80b8c5bd7acc52d81d4fe650198c93bed18bde4da  LooseEndsUITests/FieldsSmokeTests.swift
- sha256:f7b57ec56ababd68aa54ce20995249abcff1ef9953d8095476eb8ab75bdcc19b  LooseEndsUITests/UIWait.swift

## Prüfbasis

- base: 64a3ce83dbfad56c8fc4ca7a779806a9d591a52d
- blob:dc317daddd4b333db7e5d0aa1b2c5a16e3f16934  LooseEnds/App/LooseEndsApp.swift
- blob:d327c79decece260f46be65122f958f8ce1c842f  LooseEndsUITests/CalendarTargetTests.swift
- blob:c4e81e7b5a69cc1020dc1ca92412015039c049b8  LooseEndsUITests/CaptureSmokeTests.swift
- blob:31d66b117fb41d3989b280f041c80f77715e27de  LooseEndsUITests/FieldsSmokeTests.swift
- blob:63688d6a708e9978560a9e72462b2988d02363d4  LooseEndsUITests/UIWait.swift
