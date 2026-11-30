# Adversary Dialog — fix-1022-kalenderzeile
Spec: docs/specs/fix-1022-kalenderzeile.md
Datum: 2026-11-30 22:16

## Checkliste
- [x] **AC-1:** Given ein Abgleich ist mit `.syncFailed` gescheitert und voller Kalenderzugriff besteht / When `CalendarSync.retryDelay(after:attempt:fullAccess:)` mit attempt 0, 1, 2 gefragt wird / Then liefert sie 2 s, 10 s, nil; für `.accessDenied`, `.noWritableSource` und nil immer nil (Unit-Tests 1, 2).
- [x] **AC-2:** Given eine eingeschaltete Aufgabe mit Fälligkeit und ein Abgleich, der vor dem Festschreiben scheitert (`--ui-testing-calendar-fail-once`) / When danach nichts mehr gespeichert wird / Then erscheint die Zeile „Kalender“ in der Detailseite von selbst wieder (UI-Test 3; vor dem Fix rot, danach grün).
- [x] **AC-3:** Given eine Fehlerserie / When die Regel ohne vollen Zugriff oder bei Zugriff aus bzw. fehlendem schreibbaren Konto gefragt wird / Then gibt es keine Wiederholung und nie einen Zugriffsdialog; mit vollem Zugriff höchstens zwei Wiederholungen (Unit-Test 2b).
- [x] **AC-4:** Given der Fehler steht noch / When die Detailseite gezeigt wird / Then zeigt sie den Hinweis „The calendar couldn't be updated.“ und keine Kalenderzeile — AC-8 aus #203 Teil C bleibt unverändert (Unit-Test 5).
- [x] **AC-5:** Given ein Abgleich scheitert / When der Fehler geloggt wird / Then nennt das Log Domain und Code (`privacy: .public`), und die CI sammelt die Kategorie `Calendar` in `calendar.log` im Artefakt `UITestResults-<n>` (Skript-Test 6).
- [x] **AC-6:** Given der Wiederholungslauf war erfolgreich / When die Detailseite die Zeile wieder zeigt / Then nennt sie „Loose Ends“, und es gibt genau eine Kalenderzeile — kein doppelter Termin, kein zweiter „Loose Ends“-Kalender (UI-Test 4).
- [x] **AC-7:** Given Startargumente / When `CalendarSync.injectsFailure(arguments:)` gefragt wird / Then ist sie nur mit `--ui-testing`, `--ui-testing-calendar` und `--ui-testing-calendar-fail-once` zusammen wahr (Unit-Test 2c), und der Hook wirft genau einmal je Prozess (UI-Test 3); ohne ihn ändert sich nichts.

## Dialog

### Runde 1
**Adversary:** Alle sieben Punkte gegen den Code und eigene Läufe geprüft (CalendarSyncTests 24/24 aus test-green-unit.txt, CalendarTargetTests 5/5 eigener Lauf, xcresult passed 5 failed 0 skipped 0; Skript-Test 2/2 eigener Lauf).

Confirmation:
  AC: AC-1
  Code reference: Shared/Services/CalendarSync.swift:226
  Evidence: guard problem == .syncFailed, fullAccess; Fall 0 -> 2 s, 1 -> 10 s, sonst nil; .accessDenied, .noWritableSource, nil liefern nil.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: LooseEnds/Calendar/CalendarBridge.swift:205
  Evidence: scheduleRetry nach Fehlschlag; Retry-Task wartet, ruft sync(). adversary-screenshot.png (aus xcresult-Anhang detail-recovered-calendar) zeigt Detailseite "Zahnarzt" mit Schalter "Show in calendar" an, "Appointment Tue, Dec 1 2:00-3:00 PM" und Zeile "Calendar - Loose Ends"; kein Fehlerhinweis. RED-Beleg test-red-output.txt vorhanden.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: LooseEnds/Calendar/CalendarBridge.swift:206
  Evidence: Retry nur mit fullAccess (Regel plus erneute Pruefung nach dem Schlafen), es wird nie ensureAccess/requestAccess im Retry-Pfad getrieben. retryAttempt zaehlt hoch und wird nur bei Erfolg (Z.190) oder Vordergrund (Z.74) zurueckgesetzt. Scheitert der Retry-Abgleich selbst, ruft der catch scheduleRetry mit erhoehtem Zaehler: 2 s, 10 s, dann Ende. Ein Speichern bricht den Retry ab (syncSoon, Z.144) und der folgende Fehler setzt die Serie fort statt neu zu starten, also nie mehr als zwei Wiederholungen. Vordergrund startet bewusst eine neue Serie, nur bei problem == .syncFailed und vollem Zugriff.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: LooseEnds/Calendar/CalendarBridge.swift:196
  Evidence: Im catch wird problem gesetzt und forgetCalendars() aufgerufen, solange der Fehler steht; CalendarSync-Unit-Test 5 gruen, #203-C-Verhalten unveraendert (Diff beruehrt die Note-Logik nicht).
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: LooseEnds/Calendar/CalendarBridge.swift:193
  Evidence: logger.error mit failure.domain und failure.code, beide privacy: .public, kein Fehlertext/keine Titel. ci.yml sammelt category == "Calendar" nach calendar.log und fuegt die Datei dem Upload hinzu; test_ci_calendar_log 2/2 gruen (eigener Lauf).
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: LooseEnds/Calendar/CalendarBridge.swift:177
  Evidence: Der Fehler wird vor store/Tasks geworfen (kein Teilzustand); der Retry nutzt dieselbe appCalendar()-Suche, UI-Test 4 gruen, Screenshot zeigt eine Zeile "Loose Ends".
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: Shared/Services/CalendarSync.swift:221
  Evidence: allSatisfy ueber alle drei Argumente; failsNextCommit wird beim Wurf auf false gesetzt (Bridge Z.183), also genau einmal je Prozess; ohne Argumente false.
  Status: CONFIRMED

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: LooseEnds/Calendar/CalendarBridge.swift:74
  Description: Jedes didBecomeActive bei stehendem .syncFailed setzt retryAttempt auf 0 und startet eine neue Serie (bis zu 3 Laeufe).
  Spec requirement: AC-3 — hoechstens zwei Wiederholungen je Serie
  Conflict: Keiner im Sinne der Spec (Vordergrund = neue Serie, vom Auftrag so gewollt); nur Hinweis: bei dauerhaftem Fehler und haeufigem Wechsel entsteht pro Vordergrundwechsel ein Abgleich. Keine Endlosschleife.
  Remediation: Keine noetig; optional Mindestabstand.

### Runde 2
**Adversary:** Gezielte Angriffe: (a) Retry-Task laeuft schon in sync(), waehrenddessen Speichern: retry ist bereits nil, kein Doppel-Retry; sync() bricht bei Start einen wartenden Retry ab, der Retry loescht sich vor dem Aufruf selbst. (b) Zugriff entzogen waehrend des Wartens: Guard Z.211 verwirft den Retry, kein Dialog. (c) Fruehe Returns in sync() (accessDenied, ensureAccess false) lassen kein Retry zurueck. (d) Fremder Fehler mit nil-Domain: NSError-Bridge liefert immer Domain/Code. (e) Hook verbraucht nur bei nicht leeren Aenderungen, daher kein Verbrauch durch leeren Abgleich. Kein Bruch gefunden.
**Implementierer:** keine Gegenrede noetig.

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict

VERDICT: VERIFIED
Tests: CalendarSyncTests 24 passed, CalendarTargetTests 5 passed, Skript 2 passed, 0 failed, 0 uebersprungen
Edge cases: All checked, none broken (F001 LOW, by design)
Regressions: None found
Checklist: 7/7 points proven

## Geprüfte Dateien

- sha256:8039f49439b77d20d6edd52ccaf35806e2342a532e8170878d4e37c88212f5ea  LooseEnds/Calendar/CalendarBridge.swift
- sha256:c20eb599c313dfb51762dfa88b2edff2035a9798b41b4dd01942ab95a1ea21f3  Shared/Services/CalendarSync.swift

## Prüfbasis

- base: 45843835a07a51063e422e9bada0695824ba9826
- blob:d7bedbab9f20ad0a1f818a5b84e7cab1d93b25fb  LooseEnds/Calendar/CalendarBridge.swift
- blob:9f6ee55f5938a0ec27591fe9b5d0777f702bfcb7  Shared/Services/CalendarSync.swift
