# Context: fix-1022-kalenderzeile (#1022)

## Request Summary

Nach einem fehlgeschlagenen Kalenderabgleich zeigt die Detailseite „The calendar couldn't be updated.“ und
blendet die Zeile „Kalender“ aus. Sie kommt erst beim nächsten Speichern wieder, weil nur Speichern,
App-Start und `EKEventStoreChanged` einen neuen Abgleich anstoßen. Gefunden in CI-Lauf 44076601507
(2026-11-17, `CalendarTargetTests.testDefaultCalendarIsStampedOnSwitchOn`, Schritt 3), 1 von ~200 Läufen,
stark ausgelasteter Simulator. DoD: Ursache mit Log belegt; Detailseite erholt sich ohne neues Speichern
(oder begründet, warum nicht); Unit-Test für den Fehlerweg.

„Hat es bisher funktioniert?“ — aus Ticket und Verlauf: das Ausblenden ist gewollt seit #203 Teil C
(AC-8, Spec `docs/specs/feat-203-teil-c-zielkalender.md:51`): „Scheitert ein Abgleich, verschwindet die alte
Kalenderzeile, statt neben dem Hinweis stehen zu bleiben.“ Neu ist nur, dass ein einzelner, vermutlich
vorübergehender Fehler den Zustand bis zum nächsten Speichern festhält. Keine Verschlechterung, eine Lücke.

## Related Files

| Datei | Rolle |
|---|---|
| `LooseEnds/Calendar/CalendarBridge.swift:125-159` | `sync()`; `catch` setzt `problem = .syncFailed` und ruft `forgetCalendars()` (`appCalendarID = nil`, `calendars = []`) |
| `LooseEnds/Calendar/CalendarBridge.swift:108-119` | `syncSoon()` — 500 ms Entprellung, einziger Wiederholungsweg |
| `LooseEnds/Calendar/CalendarBridge.swift:48-57` | `init`: `EKEventStoreChanged` → `syncSoon()` |
| `LooseEnds/Views/TaskDetailView.swift:515` | Zeile `calendarTargetRow` nur mit `calendar.appCalendarID != nil` |
| `LooseEnds/Views/TaskDetailView.swift:678-689` | Hinweis `calendarNote`, `.syncFailed` → „The calendar couldn't be updated.“ |
| `LooseEnds/App/ContentView.swift:154-157` | `ModelContext.didSave` → `calendar?.syncSoon()` |
| `LooseEnds/App/ContentView.swift:258` | Start: `await calendar?.sync()` |
| `LooseEnds/Views/SettingsView.swift:110` | Einstellungen: `refreshIfAllowed()` |
| `Shared/Services/CalendarSync.swift:216-229` | `Problem`, `Note`, `note(for:problem:missing:)` — reine Logik, Unit-getestet |
| `LooseEndsTests/CalendarSyncTests.swift` | Unit-Tests der reinen Kalenderlogik (Bridge selbst ist unter Tests `suppressed`) |
| `LooseEndsUITests/CalendarTargetTests.swift:121-170` | UI-Test, der den Fehlschlag in der CI zeigte (`--ui-testing-calendar`, echter Simulatorkalender) |

## Existing Patterns

- Reine Entscheidungen liegen in `CalendarSync` (Shared, testbar), EventKit-Verdrahtung in `CalendarBridge`
  (unter Unit-Tests stumm). Ein Unit-Test für den Fehlerweg braucht also eine reine Regel (z. B. „nach
  Fehlschlag einmal wiederholen nach N s“) oder eine injizierbare Stelle in der Bridge.
- Entprellung per `Task` + `Task.sleep` (`syncSoon`), Abbruch durch `debounce?.cancel()`.
- Fehler werden mit `Logger` (Kategorie `Calendar`) und `privacy: .public` geloggt; im xcresult der CI
  fehlt das App-Log (Issue), daher ist die EventKit-Fehlerursache bisher unbelegt.

## Dependencies / Dependents

- Abhängig: EventKit (`EKEventStore.commit`, `save`, `remove`, `calendars(for:)`, `appCalendar()` legt ggf.
  einen Kalender an → `CalendarError.noWritableSource`).
- Abhängig von der Bridge: Detailseite (Zeile + Hinweis), Einstellungen (Standardkalender-Liste),
  `defaultForNewEvents`/`defaultTarget` (leer nach `forgetCalendars`).

## Existing Specs

- `docs/specs/fix-203-kalender-quelle.md` (Teil A, Hinweistext syncFailed)
- `docs/specs/feat-203-teil-c-zielkalender.md` (AC-8: Zeile verschwindet bei Fehlschlag)
- `docs/specs/feat-203-teil-c2-standardkalender.md`

## Risks

- Eine Wiederholung darf nicht in eine Endlosschleife laufen (dauerhafter Fehler, z. B. `noWritableSource`)
  und keinen Zugriffsdialog auslösen (Teil C2: nie Zugriff nur fürs Aufräumen erfragen).
- Wiederholung schreibt EventKit erneut: doppelte Termine sind durch Marke/`writesNew` (#691) abgesichert,
  trotzdem prüfen.
- AC-8 bleibt: während der Fehler steht, keine alte Zeile neben dem Hinweis.
- Fehlerursache: in der CI nur 1/200, Nachstellen braucht eine gezielt erzeugte Fehlerquelle
  (Test-Startargument, das einen Abgleich scheitern lässt) — Gerätepfad nicht berührt (`LooseEnds/Calendar`
  steht nicht in der Geräteliste).
- Alternative zu „wiederholen“: Zeile bei Fehlschlag stehen lassen — kippt AC-8 von #203 Teil C (PO-Entscheidung).

## Analysis

**Type:** Bug (Lücke im Fehlerweg; das Ausblenden selbst ist gewollt, AC-8 #203 Teil C).

**Root Cause (Code, belegt):** `CalendarBridge.sync()` setzt im `catch` `problem = .syncFailed` und ruft
`forgetCalendars()` (`CalendarBridge.swift:148-153`). Danach stößt nichts einen neuen Abgleich an: der Fehlerlauf
speichert nicht (kein `ModelContext.didSave`, `ContentView.swift:154-157`), ein gescheiterter Commit erzeugt kein
`EKEventStoreChanged` (`CalendarBridge.swift:53-56`), Start (`ContentView.swift:258`) und Einstellungen
(`SettingsView.swift:110`) sind keine Wiederholung. Die Zeile hängt an `appCalendarID` (`TaskDetailView.swift:515`).

**EventKit-Ursache des Fehlers: nicht mehr belegbar.** CI-Lauf 44076601507 nachgeladen: xcresult ohne App-Log
(`xcresulttool get log --type console` leer), `ci.yml:282` sammelt nur Kategorie `Watchdog`, nicht `Calendar`.
Der Lauf war extrem überlastet (Taps bis 80 s, Hauptthread wiederholt > 1 s blockiert, `watchdog.log`). Recherche:
Apple-Doku `EKEventStore.commit()` — scheitert er, werden alle nicht committeten `save`-Änderungen zurückgerollt;
EKCADErrorDomain 1013 auf frischen Simulatoren, solange der Kalender nicht bereit ist (ekeventkit.example #9);
Apple-Forum 116840 (Store verliert zeitweise Kalender). Nächster Fall wird belegbar durch Log-Sammlung in der CI.

**Affected Files:**
| Datei | Change |
|---|---|
| `Shared/Services/CalendarSync.swift` | MODIFY — reine Regel `retryDelay(after:attempt:)`: `.syncFailed` → 2 s, 10 s, danach nil; sonst nil |
| `LooseEnds/Calendar/CalendarBridge.swift` | MODIFY — eigener `retry`-Task nach Fehlschlag (nicht über `syncSoon`), Zähler nur im Erfolgszweig zurück; Retry nur wenn `problem == .syncFailed` und `.fullAccess`; Retry auch bei Rückkehr in den Vordergrund, solange `.syncFailed`; Log mit Domain+Code; Test-Hook `--ui-testing-calendar-fail-once` (nur unter `--ui-testing`, wirft einmal vor `store.commit()`) |
| `LooseEndsTests/CalendarSyncTests.swift` | MODIFY — Unit-Tests der Regel |
| `LooseEndsUITests/CalendarTargetTests.swift` | MODIFY — Nachstellung: Fehlschlag, Zeile kommt ohne erneutes Speichern zurück (vor Fix rot) |
| `.github/workflows/ci.yml` | MODIFY — Log-Kategorie `Calendar` mitsammeln |

**Scope/Risk:** 5 Dateien, App-Code ~50 LoC, Tests ~70. Risiko mittel-niedrig. Doppel-Termine: Retry ist ein
weiterer idempotenter `sync()`, Marke/#691 greifen; Endlosschleife ausgeschlossen (Obergrenze, Reset nur bei Erfolg);
kein Zugriffsdialog (nur `.syncFailed`, nur `.fullAccess`). Kein Pfad der Geräteliste berührt.

**Varianten:**
| Variante | App-LoC | Heilt | AC-8 |
|---|---|---|---|
| A Retry 2 s/10 s + Vordergrund (gewählt) | ~50 | ja, vorübergehende Fehler sofort, längere beim nächsten Vordergrund | bleibt |
| B Zeile bei Fehler stehen lassen | ~5 | nur optisch | gekippt (PO, Spec #203 Teil C) |
| C Retry nur im Vordergrund | ~15 | erst beim App-Wechsel | bleibt |

**Nebenbefund (nicht im Scope):** Der `catch` rollt `calendarEventID`-Änderungen im `mainContext` nicht zurück;
ein späteres Speichern übernimmt sie. Der Retry heilt das mit (neuer Lauf, `writesNew` über die gemerkten Ids).

**Open Questions:** keine PO-Frage (A lässt AC-8 unverändert; Nachweis-Art ist Tech-Lead-Sache).
