---
entity_id: fix-882-picker-smoke
type: bugfix
created: 2026-11-29
updated: 2026-11-29
status: draft
workflow: fix-882-picker-smoke
---

# Spec: Kalender-Ziel- und Picker-Smoke-Tests warten per Abfrageschleife, Standardkalender wird beim Start geleert (#882)

## Approval

- [ ] Approved

## Purpose

Zwei UI-Smoke-Tests scheitern sporadisch in der CI: `CalendarTargetTests.testDefaultCalendarIsStampedOnSwitchOn` und `CaptureSmokeTests.testFileAndPhotoButtonsOpenTheirPickers`. Ursachen laut xcresult-Auswertung (`docs/context/fix-882-picker-smoke.md`, Abschnitt „Analysis“): (1) eine einzelne hängende Barrierefreiheits-Abfrage frisst das 10-s-Budget, obwohl die Beschriftung stimmt (Lauf 45086485011, dieselbe Klasse wie #972); (2) der Standardkalender liegt in `UserDefaults.standard`, überlebt App-Starts im selben Simulator, und das Zurücksetzen am Ende des Tests entfällt bei einem Fehlschlag, sodass die Folgetests der Klasse am durchgereichten Namen scheitern (Kaskade); (3) das Prädikat `label CONTAINS "Calendar"` ist immer wahr, weil die Zeile selbst „Calendar“ heißt. Die Tests warten künftig per Abfrageschleife (Muster #972) auf den Namensteil nach „Calendar, “, und die App leert unter `--ui-testing` einmal beim Start den Standardkalender. Nicht Teil dieser Spec: der Synchronisationsfehler aus Lauf 44076601507 (#1022).

## Source

- **File:** `LooseEndsUITests/CalendarTargetTests.swift`
- **Identifier:** `testDefaultCalendarIsStampedOnSwitchOn`, `testSettingsShowDefaultCalendarRow`, `testSwitchOnShowsTargetCalendar`, `switchOnNewTask`, `pickDefault`

Weitere Stellen: `LooseEndsUITests/CaptureSmokeTests.swift` (`testFileAndPhotoButtonsOpenTheirPickers`), neue Datei `LooseEndsUITests/UIWait.swift`, `LooseEnds/App/LooseEndsApp.swift` (`init`).

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| XCUITest-Abfrage-Engine (`XCUIElement.label`, `exists`, `isEnabled`) | framework | Jede Lesung ist eine volle Abfrage, die lange hängen kann |
| `Shared/Services/CalendarSync.swift` (`setDeviceDefault(_:in:)`, `deviceDefault`) | module | Standardkalender in `UserDefaults.standard`; wird beim UI-Test-Start auf `nil` gesetzt |
| `LooseEnds/Calendar/CalendarBridge.swift` (`deviceDefault`, `defaultTarget`) | module | Liest den Standardkalender; der Reset muss davor laufen |
| `ModelContainerFactory.isUITesting` | module | Schalter, der den Reset auf `--ui-testing` begrenzt |
| `LooseEndsUITests/FieldsSmokeTests.swift` (`waitUntil`, `SlowLine`) | test | Vorlage des Musters (#972); bleibt byteweise unverändert |
| `scripts/sim_prepare.sh` (#578) | script | Kalenderzugriff vorab erteilt, kein Systemdialog erwartet |
| CI-Job „UI Smoke (iOS Simulator)“ (#939) | ci | Umgebung, in der die Abfragen hängen |

## Scope

### Affected Files
| File | Change Type | Description |
|------|-------------|-------------|
| LooseEnds/App/LooseEndsApp.swift | MODIFY | In `init`, nur unter `ModelContainerFactory.isUITesting`: `CalendarSync.setDeviceDefault(nil)` einmal beim Start, vor jeder Lesung durch `CalendarBridge` |
| LooseEndsUITests/UIWait.swift | CREATE | Gemeinsame Abfrageschleife `waitUntil(read:satisfies:budget:now:pause:)` mit Rückgabe Erfolg plus letzter Lesung; eigene Schutztests mit eingespeister Uhr und eigenem Testdouble |
| LooseEndsUITests/CalendarTargetTests.swift | MODIFY | Alle entscheidenden Prüfungen über die Schleife, Namensteil nach „Calendar, “ vergleichen, Fehlermeldungen mit letzter Lesung, Block „Clean up“ entfällt |
| LooseEndsUITests/CaptureSmokeTests.swift | MODIFY | `testFileAndPhotoButtonsOpenTheirPickers`: Picker-Waits über die Schleife, Budgets unverändert |

### Estimated Changes
- Files: 4
- LoC: App +6/-0 (`LooseEnds/App`); Testcode ca. +110/-40 (zählt nicht zum 250-LoC-Limit)

## Implementation Details

1. **App (ca. 6 LoC, `LooseEndsApp.init`):** `if ModelContainerFactory.isUITesting { CalendarSync.setDeviceDefault(nil) }`, platziert vor dem Aufbau von `CalendarBridge`. Außerhalb von `--ui-testing` wird nie etwas geschrieben. Ein Startargument `-calendarDefaultAccount ""` taugt nicht: Die Argumentdomäne überdeckt die eigenen Schreibzugriffe des Tests (`string(forKey:)` liefert dann dauerhaft ""). Damit startet jeder Testlauf mit „Loose Ends“ als Ziel, und kein Test kann den Standard an den nächsten durchreichen.
2. **`UIWait.swift`:** `waitUntil(read:satisfies:budget:now:pause:)` liest, prüft mit `satisfies`, pausiert 0,25 s, bis `now()` die Frist (Start plus Budget) erreicht; danach genau eine weitere Lesung, auf der entschieden wird. Rückgabe: Erfolg und letzte Lesung. Uhr und Pause sind einspeisbar (Standard: Systemuhr, `Thread.sleep`). Eigenes Testdouble (nicht das private `SlowLine` aus `FieldsSmokeTests`), das je Lesung Dauer und Wert auf der eingespeisten Uhr abbildet. `FieldsSmokeTests` bleibt byteweise gleich; das Entdoppeln ist Folgearbeit.
3. **`CalendarTargetTests`:** Jede entscheidende Prüfung läuft über die Schleife: der gestempelte Name in Schritt 3, „die erste Aufgabe behält ihren Kalender“ in Schritt 4, die Existenz der Auswahl in `pickDefault`, der Zustand „aktiviert“ der Einstellungszeile vor dem Tippen (die Zeile ist bis zur ersten Synchronisation `.disabled(!ready)`), die Beschriftung der Zeile nach der Auswahl und die Beschriftungsprüfungen in `testSwitchOnShowsTargetCalendar`. Verglichen wird der Namensteil nach „Calendar, “, nicht `CONTAINS "Calendar"` (die Zeile heißt selbst „Calendar“, das Prädikat ist immer wahr). Meldungen nennen die letzte gelesene Beschriftung und fragen nicht erneut ab. Der Block „Clean up“ am Ende von `testDefaultCalendarIsStampedOnSwitchOn` entfällt.
4. **`CaptureSmokeTests`:** Die Waits auf Dokumenten-Auswahl (60 s) und Foto-Auswahl (20 s) und das Schließen (10 s) laufen über die Schleife mit denselben Budgets; entschieden wird auf der einen Lesung nach der Frist.
5. Schlechtester Fehlpfad: Budget plus eine hängende Lesung; nur der scheiternde Test wird länger. Ein echter Fehler bleibt rot (keine Wiederholung, keine Toleranz).

### Alternativen (verworfen)
- Zurücksetzen über die Einstellungen zu Beginn jedes Kalendertests: kann selbst flaken, +15–25 s je Test, in `testSettingsShowDefaultCalendarRow` nicht möglich (Zeile dort deaktiviert).
- Kalendertests aus dem Smoke in einen eigenen Job mit Wiederholung: verbirgt echte Fehler, widerspricht „beim ersten Versuch grün“ (#972/#172).
- Budgets weiter anheben: verschiebt nur die Grenze (in #972 zweimal gescheitert).

### Außerhalb des Schnitts
Der Synchronisationsfehler (`CalendarBridge.sync` wirft, Zeile `calendarTargetRow` fehlt, Lauf 44076601507, ca. 1 von 200 Läufen) wird in #1022 behandelt und kann einen Lauf weiterhin rot färben.

## Test Plan

### Automated Tests (TDD RED)
- [ ] Test 1: GIVEN ein Testdouble, dessen erste Lesung 14 s dauert und den erwarteten Wert liefert WHEN `waitUntil` mit 15 s Budget auf der eingespeisten Uhr läuft THEN endet es mit Erfolg ohne echtes Warten.
- [ ] Test 2: GIVEN eine Lesung, die die Frist überschreitet und dabei den erwarteten Wert liefert WHEN `waitUntil` läuft THEN gilt die Bedingung als erfüllt und die letzte Lesung ist dieser Wert.
- [ ] Test 3: GIVEN ein Testdouble, das dauerhaft den falschen Wert liefert WHEN `waitUntil` läuft THEN scheitert es nach genau einer Lesung nach der Frist und liefert den falschen Wert als letzte Lesung (kein falsches Grün).
- [ ] Test 4: GIVEN die Beschriftung „Calendar, Calendar“ der Zeile mit dem Namen „Calendar“ nur als Zeilenbeschriftung WHEN der Namensteil nach „Calendar, “ gegen den erwarteten Kalendernamen geprüft wird THEN schlägt die Prüfung fehl, wenn nur die Zeilenbeschriftung und nicht der erwartete Name dasteht (Wächter gegen das immer wahre `CONTAINS "Calendar"`).
- [ ] Test 5: GIVEN `testDefaultCalendarIsStampedOnSwitchOn`, `testSettingsShowDefaultCalendarRow`, `testSwitchOnShowsTargetCalendar` und `testFileAndPhotoButtonsOpenTheirPickers` WHEN sie über `./scripts/sim.sh test-proof` laufen THEN sind alle grün, und die Folgetests der Klasse sehen nach einem vorangehenden Test, der einen anderen Standardkalender wählt, wieder „Loose Ends“.

## Acceptance Criteria

- **AC-1:** Eine erste Lesung von 14 s gegen das Budget von 15 s endet in `waitUntil` mit Erfolg (Schutztest in `UIWait.swift` auf eingespeister Uhr, kein echtes 15-s-Warten).
- **AC-2:** Eine Lesung, die die Frist überschreitet und den erwarteten Wert liefert, besteht; ein dauerhaft falscher Wert scheitert nach genau einer Lesung nach der Frist und liefert diese Lesung zurück.
- **AC-3:** Die Kalendertests vergleichen den Namensteil nach „Calendar, “ und nicht `CONTAINS "Calendar"`; der Wächtertest aus Test 4 belegt, dass „Calendar, Calendar“ ohne den erwarteten Namen nicht besteht.
- **AC-4:** Unter `--ui-testing` startet die App mit leerem Standardkalender (`CalendarSync.deviceDefault` ist `nil`); ohne `--ui-testing` schreibt der Start nichts; der Block „Clean up“ ist aus `testDefaultCalendarIsStampedOnSwitchOn` entfernt.
- **AC-5:** Alle entscheidenden Prüfungen in `CalendarTargetTests` (Schritt 3 und 4, `pickDefault`, Zeile aktiviert vor dem Tippen, Beschriftung nach der Auswahl, `testSwitchOnShowsTargetCalendar`) und die Picker-Waits in `testFileAndPhotoButtonsOpenTheirPickers` laufen über die Abfrageschleife, die Budgets (60 s, 20 s, 10 s) bleiben unverändert, und die Fehlermeldungen nennen die letzte gelesene Beschriftung.
- **AC-6:** `FieldsSmokeTests.swift` ist byteweise unverändert, und `./scripts/sim.sh test-proof CalendarTargetTests`, `test-proof CaptureSmokeTests` und `test-proof FieldsSmokeTests` sind grün.

## Definition of Done (außerhalb der ACs)

- [ ] Der CI-Job „UI Smoke (iOS Simulator)“ ist auf dem PR beim ersten Versuch grün, in fünf aufeinanderfolgenden Läufen (Wiederholungsläufe des Jobs auf dem PR); Claude prüft das selbst. Nicht als AC, weil das Gate keinen Aufschub kennt und der PR erst nach dem Adversary-Verdict entsteht.
- [ ] Die Folgenotiz zum Synchronisationsfehler steht in #1022; #882 wird nach den fünf grünen Läufen geschlossen.
- [ ] Gerätestufe: „Kein Pfad der Geräteliste berührt.“

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Es ändern sich Wartelogik von UI-Tests und ein Rücksetzen eines Testzustands unter `--ui-testing`; keine Struktur-, Daten- oder Schnittstellenentscheidung, keine bestehende ADR betroffen.

## Changelog

- 2026-11-29: Initial spec created
