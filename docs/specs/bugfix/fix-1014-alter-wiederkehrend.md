---
entity_id: fix-1014-alter-wiederkehrend
type: bugfix
created: 2026-11-30
updated: 2026-11-30
status: draft
workflow: fix-1014-alter-wiederkehrend
---

# Spec: Alter und Verschiebe-Zähler wiederkehrender Aufgaben zählen die laufende Runde (#1014)

## Approval

- [ ] Approved

## Purpose

Eine wiederkehrende Aufgabe, die gerade wiedergekehrt ist, steht in „Alt“ („letzten Monat · 4-mal verschoben“), im Kopfsatz „N liegen schon lange“ und in der Morgen-Erinnerung „am längsten offen“. Ursache: `ViewRules.openSince` beginnt eine Serie beim letzten Abhaken, und `ViewRules.postponeCount` zählt Verschiebungen aller Runden. Künftig beginnt die Runde mit ihrer Fälligkeit („seit der letzten Wiederkehr“, PO-Vorgabe 2026-11-27/30), und der Zähler zählt nur die laufende Runde. Es ändern sich nur Werte, kein Layout.

Analyse mit Belegen: `docs/context/fix-1014-alter-wiederkehrend.md`, Abschnitte „Befund“ und „Analysis“ (Variante A).

## Source

- **File:** `Shared/Models/ViewRules.swift`
- **Identifier:** `ViewRules.openSince(_:)` und `ViewRules.postponeCount(_:)`

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `RepeatRule.anchor` (#552) in `Shared/Models/RepeatRule.swift` | module | Fälligkeit der laufenden Runde vor jeder Verschiebung; Rundenbeginn |
| `CompletionRecord.completedAt` | module | Zeitpunkt des letzten Abhakens; Grenze für den Verschiebe-Zähler, Rückfall ohne `anchor` und `dueDate` |
| `TaskActions.complete` in `Shared/Services/TaskActions.swift` | module | Einziger Abhak-Weg, rollt `dueDate` ab `anchor` weiter; unverändert |
| `Revision` (Feld `dueDate`, `createdAt`) | module | Quelle der Verschiebungen für `postponeCount` |
| `LooseEnds/Views/TaskListView.swift` (`note`) | module | Liest `openSince` und `postponeCount` für die „Alt“-Notiz; reicht `now` durch |
| `Shared/Models/StartHeadline.swift` (Z. 105-106) | module | Kopfsatz „liegen schon lange“; reicht `now` durch |
| `Shared/Notifications/CarryReminders.swift` (`longestOpen`, Z. 101-128) | module | Morgen-Erinnerung, sortiert nach `openSince`; reicht `now` durch |
| `LooseEnds/App/LooseEndsApp.swift` (Launch-Argument `--ui-testing-leftovers`, Z. 121) | module | Vorbild für ein neues Testdaten-Argument mit vorbereiteter Serie |
| `LooseEndsTests/ListPolishTests.swift`, `LooseEndsTests/CarryRemindersTests.swift` | module | Bestehende Tests für `openSince`/`postponeCount` (#701), werden erweitert |
| ADR-7 (Wiederholung ohne Serie) | adr | Bleibt unberührt: kein neues Modellfeld |

## Scope

### Affected Files
| File | Change Type | Description |
|------|-------------|-------------|
| Shared/Models/ViewRules.swift | MODIFY | `openSince(_:now:)` mit Rundenregel, `postponeCount` zählt ab letztem Abhaken, `.old` reicht `now` durch |
| LooseEnds/Views/TaskListView.swift | MODIFY | `note` reicht `now` an `openSince` |
| Shared/Models/StartHeadline.swift | MODIFY | Zeile 106 reicht `now` an `openSince` |
| Shared/Notifications/CarryReminders.swift | MODIFY | Zeile 128 (`longestOpen`) reicht `now` an `openSince` |
| LooseEnds/App/LooseEndsApp.swift | MODIFY | Neues Testdaten-Argument `--ui-testing-old-series` (nur unter `--ui-testing`, in-memory), Serie mit Abhaken vor 35 Tagen und gestern fälliger Runde |
| LooseEndsTests/ListPolishTests.swift | MODIFY | Tests `postponeCount` über Runden, Regression nicht wiederkehrend |
| LooseEndsTests/CarryRemindersTests.swift | MODIFY | Tests `openSince`, Kopfsatz-Zähler, `longestOpen` |
| LooseEndsUITests/OldSeriesTests.swift | CREATE | UI-Test: „Alt“ mit vorbereiteter Serie zeigt sie nicht |

### Estimated Changes
- Files: 5 App-Dateien (Obergrenze der Scoping-Limits), 3 Testdateien
- LoC: App-Code +50/-10 (davon ca. 15 für das Testdaten-Argument); Testcode zählt nicht mit

## Implementation Details

Reine Regeln in `ViewRules`, Unit-Tests zuerst (TDD).

**Regel 1, `openSince(_ task, now: Date = Date())`:**
- Nicht wiederkehrend (`repeatRule == nil`): `capturedAt`, unverändert.
- Serie mit `rule.anchor` oder `dueDate`: `max(capturedAt, min(now, rule.anchor ?? dueDate))`. `anchor` ist die Fälligkeit der laufenden Runde vor jeder Verschiebung (#552), also „seit der letzten Wiederkehr“. `min(now, …)` verhindert ein Alter in der Zukunft, `max(capturedAt, …)` ein Alter vor der Anlage.
- Serie ohne `anchor` und ohne `dueDate`: wie bisher `max(letztes Abhaken, capturedAt)`.

Aufrufer ohne eigenes `now` bekommen den Default `Date()`; `TaskListView.note`, `StartHeadline` (Z. 106), `CarryReminders.longestOpen` (Z. 128) und die Ansicht `.old` (`ViewRules.swift` Z. 352-354) reichen das `now` durch, mit dem sie ohnehin rechnen, damit Schwelle und Alter denselben Zeitpunkt benutzen.

**Regel 2, `postponeCount`:** Bei Serien zählen nur Nutzer-Revisionen `dueDate` (neues Datum > altes) mit `createdAt >= letztes CompletionRecord.completedAt`. Ohne Abhaken zählen alle wie bisher. Nicht wiederkehrende Aufgaben unverändert.

**Testdaten für den Simulator:** Das Argument `--ui-testing-old-series` legt neben `--ui-testing-leftovers` im Speicher eine monatliche Serie an (Abhaken vor 35 Tagen, `anchor` und `dueDate` gestern) sowie eine monatliche Serie mit `anchor` vor 40 Tagen, nie abgehakt, nur verschoben, `dueDate` morgen. Ein UI-Test öffnet „Alt“ und prüft, dass die erste fehlt und die zweite dasteht.

### Alternativen (verworfen)
- **B, „Alt“ blendet Serien mit junger Fälligkeit aus:** repariert nur eine der drei Stellen, Kopfsatz und Morgen-Erinnerung nennen die Aufgabe weiter, der Zähler bleibt falsch. Flickwerk.
- **C, neues Modellfeld `roundStartedAt`:** exakt, braucht aber CloudKit-Schema (Production nur additiv), Geräteliste-Pfad `Shared/Persistence/` und Gerätestufe; für eine Regel, die sich aus `anchor` und `dueDate` ableiten lässt, unverhältnismäßig.
- **Nicht gewählt (Rückfall):** Beginn beim Abhaken beibehalten. Genau das ist der Fehler (Takt ≥ ~1 Monat: Abhaken liegt bei Wiederkehr > 30 Tage zurück).

### Überholte Festlegung
Kippt die Festlegung von #701 („am längsten offen zählt die Runde“, `openSince` = „offen seit dem letzten Erledigen“): Die Runde beginnt nicht mehr beim Abhaken, sondern bei der Fälligkeit der Runde. Eine eigene Spec-Datei zu #701 gibt es im Repo nicht; die Festlegung steht in `ViewRules.openSince` (`Shared/Models/ViewRules.swift`, Kommentar #701) und in den Tests `CarryRemindersTests`/`ListPolishTests`, die Erwähnung „was am längsten offen ist“ in `docs/project/00-entscheidungen.md` (Z. 212) bleibt inhaltlich gültig. Diese Spec ist in dem Punkt „offen seit dem letzten Erledigen“ maßgeblich.

## Test Plan

### Automated Tests (TDD RED)
- [ ] Test 1: GIVEN eine monatliche Serie, vor 35 Tagen abgehakt, `anchor` und `dueDate` gestern WHEN `ViewRules.old` und der Kopfsatz-Zähler rechnen THEN fehlt sie in „Alt“ und im Zähler (RED: heute `openSince` = Abhaken vor 35 Tagen).
- [ ] Test 2: GIVEN dieselbe Serie plus eine nicht wiederkehrende Aufgabe mit `capturedAt` vor 10 Tagen WHEN `CarryReminders.longestOpen` ordnet THEN steht die Serie nicht vorn.
- [ ] Test 3: GIVEN eine Serie mit `anchor` vor 40 Tagen, nie abgehakt, nur verschoben, `dueDate` morgen WHEN „Alt“ rechnet THEN steht sie in „Alt“ (Verschieben verjüngt nicht).
- [ ] Test 4: GIVEN eine Serie mit `anchor` in der Zukunft WHEN `openSince(_, now:)` gelesen wird THEN ist das Ergebnis <= `now`.
- [ ] Test 5: GIVEN eine Serie mit zwei Runden mit je Verschiebungen und einem `CompletionRecord` dazwischen WHEN `postponeCount` zählt THEN nur die Verschiebungen seit dem Abhaken.
- [ ] Test 6: GIVEN eine nicht wiederkehrende Aufgabe mit Verschiebungen WHEN `openSince` und `postponeCount` rechnen THEN unverändert `capturedAt` und alle Verschiebungen (Regression #701, `ListPolishTests`).
- [ ] Test 8 (AC-6): GIVEN eine Serie ohne `anchor` und ohne `dueDate`, vor 12 Tagen abgehakt, `capturedAt` vor 50 Tagen WHEN `openSince(_, now:)` gelesen wird THEN ist das Ergebnis der Zeitpunkt des Abhakens (vor 12 Tagen); ohne Abhaken `capturedAt`.
- [ ] Test 7 (UI, Simulator): GIVEN der Start mit `--ui-testing --ui-testing-old-series` WHEN der Test „Alt“ öffnet THEN steht die gerade wiedergekehrte Serie nicht darin, die lange verschobene Serie schon.

## Acceptance Criteria

- **AC-1:** GIVEN eine monatliche Serie, Abhaken vor 35 Tagen, `anchor` und `dueDate` gestern WHEN die Ansicht „Alt“ berechnet wird THEN ist die Serie nicht in „Alt“.
- **AC-2:** GIVEN dieselbe Serie WHEN der Kopfsatz „N liegen schon lange“ zählt THEN zählt er sie nicht.
- **AC-3:** GIVEN dieselbe Serie und eine nicht wiederkehrende Aufgabe, 10 Tage offen WHEN `CarryReminders.longestOpen` sortiert THEN steht die Serie nicht vorn.
- **AC-4:** GIVEN eine Serie mit `anchor` vor 40 Tagen, Runde nie abgehakt, nur verschoben, `dueDate` morgen WHEN „Alt“ berechnet wird THEN ist die Serie in „Alt“.
- **AC-5:** GIVEN eine Serie mit `anchor` oder `dueDate` in der Zukunft WHEN `openSince(_, now:)` gelesen wird THEN gilt `openSince <= now`, und nie `openSince < capturedAt`.
- **AC-6:** GIVEN eine Serie ohne `anchor` und ohne `dueDate` mit Abhaken WHEN `openSince` gelesen wird THEN gilt `max(letztes Abhaken, capturedAt)` wie bisher.
- **AC-7:** GIVEN eine Serie mit zwei Runden, in jeder Verschiebungen, dazwischen ein Abhaken WHEN `postponeCount` zählt THEN zählt er nur die Verschiebungen mit `createdAt >=` letztes Abhaken; ohne Abhaken zählen alle.
- **AC-8:** GIVEN eine nicht wiederkehrende Aufgabe WHEN `openSince` und `postponeCount` gelesen werden THEN sind die Werte unverändert (`capturedAt`, alle Verschiebungen); alle bisherigen Tests in `ListPolishTests` und `CarryRemindersTests` bleiben grün.
- **AC-9:** GIVEN der Start im Simulator mit `--ui-testing --ui-testing-old-series` WHEN der UI-Test „Alt“ öffnet THEN erscheint die gerade wiedergekehrte Serie nicht, die lange verschobene schon; der Lauf ist über `./scripts/sim.sh test-proof` belegt.
- **AC-10:** GIVEN die Änderung WHEN der Diff geprüft wird THEN betrifft er höchstens 5 App-Dateien und keine Datei unter `Shared/Models` außer `ViewRules.swift` und `StartHeadline.swift`, ohne Modell- oder CloudKit-Schema-Änderung.

## Definition of Done (außerhalb der ACs)

- [ ] Gerätestufe: „Kein Pfad der Geräteliste berührt.“ (Regel, kein Modell, kein Schema)
- [ ] Simulator-Durchlauf der Liste „Alt“ mit `--ui-testing-old-series`, Bild geöffnet und beschrieben.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Es ändert sich eine reine Berechnungsregel (Rundenbeginn und Zähler) auf vorhandenen Feldern. Die Festlegung „offen seit dem letzten Erledigen“ aus #701 wird in dieser Spec überholt. ADR-7 (Wiederholung ohne Serie) bleibt unberührt, weil kein Feld und keine Serienstruktur hinzukommt.

## Changelog

- 2026-11-30: Initial spec created
