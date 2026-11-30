---
entity_id: fix-1022-kalenderzeile
type: bugfix
created: 2026-11-30
updated: 2026-11-30
status: draft
workflow: fix-1022-kalenderzeile
---

# Spec: #1022 Kalenderzeile erholt sich nach fehlgeschlagenem Abgleich

## Approval

- [ ] Approved

## Purpose

Scheitert ein Kalenderabgleich einmal, zeigt die Detailseite „The calendar couldn't be updated.“ und blendet die Zeile „Kalender“ aus, bis zufällig der nächste Abgleich läuft (Speichern, App-Start, `EKEventStoreChanged`). Die Spec sorgt dafür, dass sich die Seite nach einem vorübergehenden Fehler selbst erholt, ohne AC-8 aus #203 Teil C zu kippen.

## Problem und Ursache

Gefunden in CI-Lauf 44076601507 (2026-11-17, `CalendarTargetTests.testDefaultCalendarIsStampedOnSwitchOn`, Schritt 3), 1 von ~200 Läufen, stark überlasteter Simulator. Hat es bisher funktioniert? Das Ausblenden ist gewollt (AC-8 #203 Teil C, `docs/specs/feat-203-teil-c-zielkalender.md`); neu ist nur, dass ein einzelner Fehler den Zustand festhält. Keine Verschlechterung, sondern eine Lücke.

Ursache im Code: `CalendarBridge.sync()` setzt im `catch` `problem = .syncFailed` und ruft `forgetCalendars()` (`LooseEnds/Calendar/CalendarBridge.swift:148-153`). Danach stößt nichts einen neuen Abgleich an: Der Fehlerlauf speichert nicht (kein `ModelContext.didSave`, `LooseEnds/App/ContentView.swift:154-157`), ein gescheiterter Commit erzeugt kein `EKEventStoreChanged` (`CalendarBridge.swift:53-56`), Start (`ContentView.swift:258`) und Einstellungen (`SettingsView.swift:110`) sind keine Wiederholung. `syncSoon()` (`CalendarBridge.swift:108-119`) ist der einzige Wiederholungsweg. Die Zeile hängt an `appCalendarID != nil` (`LooseEnds/Views/TaskDetailView.swift:515`), der Hinweis kommt aus `calendarNote` (`TaskDetailView.swift:678-689`).

Ehrlich: Die EventKit-Fehlerursache des CI-Falls ist nicht mehr belegbar. Das xcresult enthält kein App-Log (`xcresulttool get log --type console` leer), und `ci.yml` sammelt nur die Log-Kategorie `Watchdog`, nicht `Calendar`. Der Lauf war extrem überlastet (Taps bis 80 s, Hauptthread wiederholt über 1 s blockiert). Recherche, die die Vermutung „vorübergehender Fehler“ stützt, aber nicht beweist:

- Apple-Doku `EKEventStore.commit()`: scheitert er, werden alle nicht committeten `save`-Änderungen zurückgerollt.
- Apple-Forum, thread 116840: der Store verliert zeitweise Kalender.
- github `nemecek-filip/ekeventkit.example`, issue 9: EKCADErrorDomain 1013 auf frischen Simulatoren, solange der Kalender nicht bereit ist.
- Apple-Doku `EKError`: Fehlercodes und Domäne, daher loggt die Lösung Domain und Code.

Der nächste Fall wird belegbar, weil Fehlerlog und CI-Sammlung (AC-5) dazukommen.

## Source

- **File:** `LooseEnds/Calendar/CalendarBridge.swift`
- **Identifier:** `CalendarBridge.sync()` und `CalendarSync.retryDelay(after:attempt:)` (neu, `Shared/Services/CalendarSync.swift`)

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| EventKit (`EKEventStore.commit`, `calendars(for:)`) | framework | Quelle des Fehlers, Wiederholung ist ein weiterer idempotenter `sync()` |
| `CalendarSync.Problem` / `note(for:problem:missing:)` | module | Hinweislogik, bleibt unverändert |
| `TaskDetailView.calendarTargetRow` / `calendarNote` | view | Zeile und Hinweis, bleiben unverändert |
| Marke `looseends://task/<id>` / `writesNew` (#691, AC-6 #203 C) | module | verhindert doppelte Termine beim Wiederholungslauf |
| feat-203-teil-c-zielkalender (AC-8) | spec | bleibt gültig |
| `Logger` Kategorie `Calendar` | module | Fehlerlog mit Domain und Code |

## Lösung (Variante A)

1. **Reine Regeln** in `CalendarSync`: `retryDelay(after: Problem?, attempt: Int, fullAccess: Bool) -> Duration?`: nur bei `.syncFailed` und `fullAccess == true`; `attempt` 0 gibt 2 s, 1 gibt 10 s, jeder höhere Wert nil. `.accessDenied`, `.noWritableSource`, nil oder ohne vollen Zugriff immer nil. Dazu `injectsFailure(arguments: [String]) -> Bool`: true nur, wenn `--ui-testing`, `--ui-testing-calendar` und `--ui-testing-calendar-fail-once` alle in den Startargumenten stehen. Die Bridge entscheidet ausschließlich über diese beiden Regeln, damit AC-3 und AC-7 unit-testbar sind.
2. **CalendarBridge**: Nach einem Fehlschlag plant `sync()` einen eigenen abbrechbaren `retry`-Task (nicht über `syncSoon`, damit die 500-ms-Entprellung ihn nicht verschluckt). Der Zähler springt nur im Erfolgszweig auf 0 zurück, nie im Fehlerzweig, damit es keine Endlosschleife gibt. Der Retry läuft nur, wenn `problem` noch `.syncFailed` ist und der Status `.fullAccess` ist; er fragt nie nach Zugriff. Ein neuer Abgleich (Speichern, Store-Änderung) bricht den wartenden Retry ab.
3. **Vordergrund**: Bei `UIApplication.didBecomeActive` (iOS) beziehungsweise `NSApplication.didBecomeActive` (Mac) läuft ein Abgleich, solange `problem == .syncFailed` (gleiche Bedingungen wie oben, Zähler für diese Fehlerserie beginnt neu).
4. **Fehlerlog**: Der `catch` loggt Domain und Code des `NSError` mit `privacy: .public`, sonst nichts Personenbezogenes.
5. **Test-Hook** `--ui-testing-calendar-fail-once`: wirkt nur, wenn zugleich `--ui-testing` und `--ui-testing-calendar` gesetzt sind, und wirft genau einmal je Prozess im ersten Abgleich, der einen Termin schreiben will, **vor** `apply` (also bevor Store oder Aufgaben angefasst werden). Grund (RED, 2026-11-30): Ein Wurf erst vor `store.commit()` ließ die in `apply` gesetzte `calendarEventID` ungespeichert im `mainContext`; dessen Autosave löste `didSave` und damit einen neuen, erfolgreichen Abgleich aus, die Zeile kam auch ohne Fix zurück (zwei Läufe grün). Im CI-Fall kam sie nicht zurück, der Fehler lag also vor einer Änderung am Kontext. Der Hook ist im RED-Schritt als Nachstellung eingebaut; der Fix ist die Wiederholung.
6. **CI**: Im Schritt „Diagnose UI query timeouts (#228)“ (`.github/workflows/ci.yml`, um Zeile 277) wird zusätzlich die Kategorie `Calendar` von `com.henning.looseends` per `simctl spawn … log show` nach `calendar.log` gesammelt; `calendar.log` kommt in die Pfadliste des Schritts „Upload UI test results“ (`UITestResults-<n>`, um Zeile 376).

AC-8 bleibt: Während der Fehler steht, gibt es keine Kalenderzeile neben dem Hinweis. Erst der erfolgreiche Wiederholungslauf bringt die Zeile zurück.

## Alternativen

- **B, Zeile bei Fehler stehen lassen** (~5 LoC): Abgelehnt. Sie heilt nur optisch (der Zielkalender ist dann unbekannt, `defaultForNewEvents` leer) und kippt AC-8 aus #203 Teil C, eine frühere Produktentscheidung, die hier nicht angefasst wird.
- **C, Wiederholung nur im Vordergrund** (~15 LoC): Abgelehnt. Ein vorübergehender Fehler bliebe bis zum nächsten App-Wechsel sichtbar, obwohl der Nutzer die Seite offen hält. Der Vordergrund-Abgleich ist in A als Ergänzung enthalten, für längere Fehler.

## Scope

### Affected Files
| File | Change Type | Description |
|------|-------------|-------------|
| Shared/Services/CalendarSync.swift | MODIFY | Reine Regeln `retryDelay(after:attempt:fullAccess:)`, `injectsFailure(arguments:)` |
| LooseEnds/Calendar/CalendarBridge.swift | MODIFY | `retry`-Task, Zähler, Vordergrund-Abgleich, Fehlerlog mit Domain/Code, Test-Hook fail-once |
| LooseEndsTests/CalendarSyncTests.swift | MODIFY | Unit-Tests der Regel |
| LooseEndsUITests/CalendarTargetTests.swift | MODIFY | UI-Test mit fail-once (Erholung, genau eine Zeile) |
| .github/workflows/ci.yml | MODIFY | Log-Kategorie `Calendar` sammeln und hochladen |
| scripts/test_ci_calendar_log.py | CREATE | Skript-Test für AC-5 (Testcode) |

### Estimated Changes
- Files: 5
- LoC: App-Code ca. +50/-0, Tests ca. +70

## Implementation Details

Kein neuer sichtbarer Text, kein neuer Katalogschlüssel, kein neues Modellfeld (kein CloudKit-Schema, keine Info.plist). Der Retry ist ein weiterer `sync()` über denselben Pfad, daher greifen Marke und `writesNew` (#691) gegen doppelte Termine. Der Nebenbefund, dass der `catch` `calendarEventID`-Änderungen im `mainContext` nicht zurückrollt, bleibt außerhalb des Scopes; der Retry heilt ihn mit (neuer Lauf über die gemerkten Ids). Obergrenze: höchstens zwei automatische Wiederholungen je Fehlerserie (2 s, 10 s), danach nur noch Vordergrund, Speichern oder Store-Änderung.

Abnahme: Stufe 1 (Tests) und Stufe 2 (Simulator, Fehlerfall mit `--ui-testing-calendar-fail-once` durchgespielt, Screenshot der erholten Zeile). Kein Pfad der Geräteliste berührt (`LooseEnds/Calendar` steht nicht darin). Gerätepunkte gibt es nicht.

## Test Plan

### Automated Tests (TDD RED)
- [ ] Test 1 (Unit): GIVEN Problem `.syncFailed` WHEN `retryDelay` mit attempt 0, 1, 2 und 5 THEN 2 s, 10 s, nil, nil.
- [ ] Test 2 (Unit): GIVEN Problem `.accessDenied`, `.noWritableSource` oder nil WHEN `retryDelay` mit attempt 0 und 1 THEN immer nil.
- [ ] Test 2b (Unit, AC-3): GIVEN `.syncFailed` und `fullAccess == false` WHEN `retryDelay` mit attempt 0 THEN nil (kein Abgleich ohne vollen Zugriff, also nie ein Zugriffsdialog); GIVEN `.syncFailed`, voller Zugriff WHEN attempt 0, 1, 2 der Reihe nach THEN genau zwei Werte, danach nil (höchstens zwei Wiederholungen).
- [ ] Test 2c (Unit, AC-7): GIVEN Startargumente WHEN `injectsFailure` THEN true nur mit allen drei Argumenten; false bei fehlendem `--ui-testing`, fehlendem `--ui-testing-calendar`, fehlendem Schalter und leerer Liste.
- [ ] Test 3 (UI, `CalendarTargetTests`): GIVEN Start mit `--ui-testing --ui-testing-calendar --ui-testing-calendar-fail-once` WHEN der erste Abgleich, der einen Termin schreiben will, vor `apply` scheitert und nichts mehr gespeichert wird THEN erscheint die Zeile „Kalender“ in der Detailseite wieder (Wartezeit über der 2-s-Wiederholung); vor dem Fix rot. Dass die Zeile zurückkommt, belegt zugleich „genau einmal je Prozess“ (AC-7): würfe der Schalter bei jedem Lauf, bliebe sie weg.
- [ ] Test 4 (UI): GIVEN derselbe Ablauf WHEN die Zeile zurück ist THEN zeigt sie „Loose Ends“, und es gibt genau eine Kalenderzeile.
- [ ] Test 6 (Skript, AC-5): GIVEN `.github/workflows/ci.yml` WHEN `scripts/test_ci_calendar_log.py` läuft THEN sammelt der Schritt „Diagnose UI query timeouts (#228)“ im Job `ui-smoke-shard` die Kategorie `Calendar` nach `calendar.log`, und „Upload UI test results“ lädt `calendar.log` hoch; vor der Änderung rot.
- [ ] Test 5 (Unit): GIVEN `problem == .syncFailed` WHEN `CalendarSync.note` für eine eingeschaltete Aufgabe mit Fälligkeit THEN `.syncFailed` (AC-8 unverändert; der kurze Fehlerzustand vor der 2-s-Wiederholung wird im UI-Test bewusst nicht abgefragt, weil das auf einem ausgelasteten Simulator ein Wettlauf wäre — die Bedingung `appCalendarID != nil` der Zeile bleibt unverändert).

## Acceptance Criteria

- **AC-1:** Given ein Abgleich ist mit `.syncFailed` gescheitert und voller Kalenderzugriff besteht / When `CalendarSync.retryDelay(after:attempt:fullAccess:)` mit attempt 0, 1, 2 gefragt wird / Then liefert sie 2 s, 10 s, nil; für `.accessDenied`, `.noWritableSource` und nil immer nil (Unit-Tests 1, 2).
- **AC-2:** Given eine eingeschaltete Aufgabe mit Fälligkeit und ein Abgleich, der vor dem Festschreiben scheitert (`--ui-testing-calendar-fail-once`) / When danach nichts mehr gespeichert wird / Then erscheint die Zeile „Kalender“ in der Detailseite von selbst wieder (UI-Test 3; vor dem Fix rot, danach grün).
- **AC-3:** Given eine Fehlerserie / When die Regel ohne vollen Zugriff oder bei Zugriff aus bzw. fehlendem schreibbaren Konto gefragt wird / Then gibt es keine Wiederholung und nie einen Zugriffsdialog; mit vollem Zugriff höchstens zwei Wiederholungen (Unit-Test 2b).
- **AC-4:** Given der Fehler steht noch / When die Detailseite gezeigt wird / Then zeigt sie den Hinweis „The calendar couldn't be updated.“ und keine Kalenderzeile — AC-8 aus #203 Teil C bleibt unverändert (Unit-Test 5).
- **AC-5:** Given ein Abgleich scheitert / When der Fehler geloggt wird / Then nennt das Log Domain und Code (`privacy: .public`), und die CI sammelt die Kategorie `Calendar` in `calendar.log` im Artefakt `UITestResults-<n>` (Skript-Test 6).
- **AC-6:** Given der Wiederholungslauf war erfolgreich / When die Detailseite die Zeile wieder zeigt / Then nennt sie „Loose Ends“, und es gibt genau eine Kalenderzeile — kein doppelter Termin, kein zweiter „Loose Ends“-Kalender (UI-Test 4).
- **AC-7:** Given Startargumente / When `CalendarSync.injectsFailure(arguments:)` gefragt wird / Then ist sie nur mit `--ui-testing`, `--ui-testing-calendar` und `--ui-testing-calendar-fail-once` zusammen wahr (Unit-Test 2c), und der Hook wirft genau einmal je Prozess (UI-Test 3); ohne ihn ändert sich nichts.

## Definition of Done

- [ ] Build für den Simulator erfolgreich
- [ ] Alle Unit-Tests grün (inkl. Test 1, 2, 2b, 2c, 5)
- [ ] UI-Test aus Test 3/4 vor dem Fix rot, danach grün (`./scripts/sim.sh test-proof CalendarTargetTests`)
- [ ] Simulator: Fehlerfall mit `--ui-testing-calendar-fail-once` durchgespielt, Screenshot der erholten Zeile geöffnet und beschrieben
- [ ] CI grün, `calendar.log` liegt im Artefakt `UITestResults-<n>`
- [ ] Issue #1022 mit Befund (Ursache EventKit nicht mehr belegbar, Log-Sammlung ab jetzt) kommentiert und geschlossen

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine — Verdrahtung im bestehenden Fehlerweg, keine ADR berührt
- **Rationale:** Verdrahtung im bestehenden Fehlerweg der Kalender-Bridge; keine neue ADR nötig und keine bestehende gekippt (ADR-13 bleibt, AC-8 aus #203 Teil C bleibt).

## Changelog

- 2026-11-30: Initial spec created
- 2026-11-30: AC-3 und AC-7 über reine Regeln unit-testbar gemacht (PO-Briefing Ampel rot)
- 2026-11-30: Skript-Test 6 für AC-5 (Fehlerlog-Sammlung in der CI)
- 2026-11-30: Test-Hook wirft vor `apply` statt vor `commit` (Autosave hätte den Fehler sonst selbst geheilt; RED-Befund)
