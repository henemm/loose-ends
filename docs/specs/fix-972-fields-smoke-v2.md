---
entity_id: fix-972-fields-smoke-v2
type: bugfix
created: 2026-11-28
updated: 2026-11-28
status: draft
workflow: fix-972-fields-smoke-v2
---

# Spec: FieldsSmokeTests warten per Abfrageschleife statt einer einzelnen Abfrage (#972, zweiter Anlauf)

## Approval

- [ ] Approved

## Purpose

`FieldsSmokeTests.testLowAndMediumShowNoSignInTheRowButTheLadderInTheDetail` scheiterte am 2026-11-24 auf `main` (Lauf 45341924477, UI Smoke Teil 3) trotz des 15-s-Budgets aus PR #973: Eine einzige Abfrage der Zeile `field_urgency` hing 14,2 s, danach war das Budget aufgebraucht, obwohl die App von Anfang an „Low“ zeigte (Bildschirmaufnahme, Nachlesen nach der Frist ergab „Urgency, Low“). Die Wartefunktion bekommt eine Abfrageschleife mit genau einer letzten Lesung nach der Frist; nur Testcode ändert sich, kein App-Code.

Analyse mit Belegen: `docs/context/fix-972-fields-smoke-v2.md`, Abschnitt „Analysis“.

## Source

- **File:** `LooseEndsUITests/FieldsSmokeTests.swift`
- **Identifier:** `waitUntil(_:says:)`, `choose(_:in:app:)`, `SlowLine`, `testLineWaitOutlastsOneSlowQuery`

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| XCUITest-Abfrage-Engine (`XCUIElement.label`) | framework | Jede Lesung der Beschriftung ist eine volle Abfrage, die lange hängen kann |
| `LooseEnds/Views/TaskDetailView.swift` (`fieldRow`, id `field_<field>`) | module | Zeile, deren Beschriftung gelesen wird (unverändert) |
| `LooseEnds/Views/EditorPage.swift` (`LevelLadder`, id `levelOption_<raw>`) | module | Option, die in `choose` getippt wird (unverändert) |
| `docs/specs/fix-972-fields-smoke-flaky.md` | spec | Erster Anlauf (Budget 15 s, Warten auf das Schließen des Editors), bleibt gültig |
| CI-Job „UI Smoke (iOS Simulator)“ (#939) | ci | Umgebung, in der die Abfrage hängt |

## Scope

### Affected Files
| File | Change Type | Description |
|------|-------------|-------------|
| LooseEndsUITests/FieldsSmokeTests.swift | MODIFY | `waitUntil` als Abfrageschleife mit eingespeister Uhr und Pause, nach der Frist genau eine letzte Lesung, Rückgabe Erfolg plus letzte Beschriftung; `choose` prüft und nutzt diese Beschriftung in der Meldung; `SlowLine` bildet Lesedauern je Lesung auf der eingespeisten Uhr ab; neue Schutztests |

### Estimated Changes
- Files: 1 (nur Testcode)
- LoC: +25/-6, App-LoC 0

## Implementation Details

- `waitUntil(_:says:budget:now:pause:)` ersetzt den `XCTNSPredicateExpectation`/`XCTWaiter`-Aufruf. Es liest die Beschriftung, prüft sie gegen das erwartete Wort und pausiert etwa 0,25 s, bis `now()` die Frist (Start plus Budget) erreicht. Danach liest es genau einmal mehr und entscheidet auf dieser Lesung. Rückgabe: Erfolg und letzte gelesene Beschriftung. `now` und `pause` haben Standardwerte für den echten Lauf (Systemuhr, `Thread.sleep`).
- Eine Lesung, die über die Frist hinaus hängt, zählt nicht als Fehlschlag, sondern liefert ihren Wert; ist er der gewählte, ist die Wartebedingung erfüllt. Hängt die Zeile dauerhaft auf dem alten Wert, scheitert der Test nach der einen letzten Lesung, also ohne falsches Grün.
- `choose` prüft den Rückgabewert mit `XCTAssertTrue` und setzt die zurückgegebene Beschriftung in die Meldung. Es liest `line.label` nicht ein weiteres Mal (das ist die zweite, bis zu 30 s dauernde Abfrage der bisherigen Fehlermeldung).
- `SlowLine` (Testdouble des Guards aus dem ersten Anlauf) bekommt je Lesung Dauer und Wert und stellt die eingespeiste Uhr entsprechend vor; die Schutztests laufen auf dieser Uhr, ohne echtes Warten.
- Schlechtester Fehlpfad: Budget plus eine hängende Lesung; nur der scheiternde Test wird länger.
- Außerhalb dieses Schnitts: dasselbe Muster in `RecognitionWalkthroughTests.swift:136` und `CaptureSmokeTests.swift:79`; wird als Folgenotiz an #882 gehängt (Ziel „UI-Tests beim ersten Versuch grün“).

### Alternativen (verworfen)
- Budget auf 45 s: war mit 5 s und 15 s schon zweimal die Lösung und scheiterte zweimal; verschiebt nur die Grenze.
- `wait(for:toEqual:)` auf `\.label`: dieselbe Abfrage, keine Garantie gegen hängende Lesungen, nur Gleichheit, nicht testbar auf eingespeister Uhr.
- Nichts tun: die Definition of Done von #972 bliebe gebrochen.

## Test Plan

### Automated Tests (TDD RED)
- [ ] Test 1: GIVEN eine `SlowLine`, deren erste Lesung 14 s dauert und „Urgency, Low“ liefert, WHEN `waitUntil` mit 15 s Budget auf „Low“ wartet THEN endet die Wartefunktion mit Erfolg, ohne dass eine echte Sekunde vergeht.
- [ ] Test 2: GIVEN eine `SlowLine`, deren Lesung die Frist überschreitet und dabei den gewählten Wert liefert WHEN `waitUntil` läuft THEN gilt die Bedingung als erfüllt (Erfolg, letzte Beschriftung enthält „Low“).
- [ ] Test 3: GIVEN eine `SlowLine`, die dauerhaft den alten Wert „High“ zeigt WHEN `waitUntil` läuft THEN scheitert sie nach genau einer letzten Lesung nach der Frist und liefert „High“ als letzte Beschriftung (kein falsches Grün).
- [ ] Test 4: GIVEN die bestehenden Guards WHEN die Klasse läuft THEN bleiben `testLineWaitOutlastsOneSlowQuery` und `testDueWordFollowsMidnight` grün.

## Acceptance Criteria

- **AC-1:** Eine erste Lesung von 14 s gegen das Budget von 15 s endet mit Erfolg (Schutztest auf eingespeister Uhr, kein echtes 15-s-Warten).
- **AC-2:** Eine Lesung, die die Frist überschreitet und den gewählten Wert liefert, besteht.
- **AC-3:** Eine Zeile, die auf dem alten Wert stehen bleibt, scheitert nach genau einer letzten Lesung (kein falsches Grün).
- **AC-4:** `testLineWaitOutlastsOneSlowQuery` und `testDueWordFollowsMidnight` bleiben grün.
- **AC-5:** `./scripts/sim.sh test-proof FieldsSmokeTests` ist grün, und `testLowAndMediumShowNoSignInTheRowButTheLadderInTheDetail` läuft zehnmal hintereinander grün.

## Definition of Done (außerhalb der ACs)

- [ ] Der CI-Job „UI Smoke (iOS Simulator)“ ist auf dem PR grün (vor dem Merge; nicht als AC, weil der PR erst nach dem Adversary-Verdict entsteht).
- [ ] Kein Fehlschlag dieses Tests in den nächsten fünf `main`-Läufen von „UI Smoke (iOS Simulator)“; Claude prüft das selbst und schließt #972 danach (Beobachtung im CI, kein Workflow-AC).
- [ ] Gerätestufe: „Kein Pfad der Geräteliste berührt.“

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Nur die Wartelogik eines UI-Tests ändert sich; keine Struktur-, Daten- oder Schnittstellenentscheidung, keine bestehende ADR betroffen.

## Changelog

- 2026-11-28: Initial spec created
- 2026-11-28: AC-6 (CI auf dem PR) in die Definition of Done verschoben: vor dem Commit nicht belegbar, das Gate kennt keinen Aufschub
