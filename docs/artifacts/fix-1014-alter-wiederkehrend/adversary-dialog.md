# Adversary Dialog — fix-1014-alter-wiederkehrend
Spec: docs/specs/bugfix/fix-1014-alter-wiederkehrend.md
Datum: 2026-11-30 15:21

## Checkliste
- [x] **AC-1:** GIVEN eine monatliche Serie, Abhaken vor 35 Tagen, `anchor` und `dueDate` gestern WHEN die Ansicht „Alt“ berechnet wird THEN ist die Serie nicht in „Alt“.
- [x] **AC-2:** GIVEN dieselbe Serie WHEN der Kopfsatz „N liegen schon lange“ zählt THEN zählt er sie nicht.
- [x] **AC-3:** GIVEN dieselbe Serie und eine nicht wiederkehrende Aufgabe, 10 Tage offen WHEN `CarryReminders.longestOpen` sortiert THEN steht die Serie nicht vorn.
- [x] **AC-4:** GIVEN eine Serie mit `anchor` vor 40 Tagen, Runde nie abgehakt, nur verschoben, `dueDate` morgen WHEN „Alt“ berechnet wird THEN ist die Serie in „Alt“.
- [x] **AC-5:** GIVEN eine Serie mit `anchor` oder `dueDate` in der Zukunft WHEN `openSince(_, now:)` gelesen wird THEN gilt `openSince <= now`, und nie `openSince < capturedAt`.
- [x] **AC-6:** GIVEN eine Serie ohne `anchor` und ohne `dueDate` mit Abhaken WHEN `openSince` gelesen wird THEN gilt `max(letztes Abhaken, capturedAt)` wie bisher.
- [x] **AC-7:** GIVEN eine Serie mit zwei Runden, in jeder Verschiebungen, dazwischen ein Abhaken WHEN `postponeCount` zählt THEN zählt er nur die Verschiebungen mit `createdAt >=` letztes Abhaken; ohne Abhaken zählen alle.
- [x] **AC-8:** GIVEN eine nicht wiederkehrende Aufgabe WHEN `openSince` und `postponeCount` gelesen werden THEN sind die Werte unverändert (`capturedAt`, alle Verschiebungen); alle bisherigen Tests in `ListPolishTests` und `CarryRemindersTests` bleiben grün.
- [x] **AC-9:** GIVEN der Start im Simulator mit `--ui-testing --ui-testing-old-series` WHEN der UI-Test „Alt“ öffnet THEN erscheint die gerade wiedergekehrte Serie nicht, die lange verschobene schon; der Lauf ist über `./scripts/sim.sh test-proof` belegt.
- [x] **AC-10:** GIVEN die Änderung WHEN der Diff geprüft wird THEN betrifft er höchstens 5 App-Dateien und keine Datei unter `Shared/Models` außer `ViewRules.swift` und `StartHeadline.swift`, ohne Modell- oder CloudKit-Schema-Änderung.

## Dialog

### Runde 1
**Adversary:** Beweise je Punkt, Randfaelle gesucht.
- AC-1/AC-2/AC-3: Alle drei Leser reichen `now` durch: ViewRules.swift:354-358 (`.old`-Filter und Sortierung), StartHeadline.swift:106 (Kopfsatz), CarryReminders.swift:128 (longestOpen). Aufrufer-Grep ueber LooseEnds, Shared, LooseEndsWatch, LooseEndsWidgets, LooseEndsShare: nur diese vier Stellen plus TaskListView.swift:607 (`now: Date()`); kein Aufrufer ohne `now` bleibt (Default `Date()` nur fuer Altaufrufer, keiner vorhanden). Gruene Tests carry (AC-1..AC-6) und listpolish (AC-7, AC-8) in den Belegen.
- AC-4: ViewRules.swift:147-151 nimmt `rule.anchor ?? task.dueDate`; Verschieben aendert den anchor nicht (TaskActions.swift:48 setzt ihn nur beim Abhaken), also bleibt die Serie alt. Test AC-4 gruen.
- AC-5: `max(capturedAt, min(now, roundDue))` (ViewRules.swift:149) garantiert <= now und >= capturedAt (ausser capturedAt > now, dann capturedAt, Altverhalten).
- AC-6: ViewRules.swift:151-152 Fallback unveraendert. 
- AC-7: ViewRules.swift:430-434, `>=` wie Spec. Abhaken schreibt keine Revision (TaskActions.swift:38-48 setzt dueDate direkt), die Rollover-Aenderung zaehlt also nicht als Verschiebung, auch nicht bei createdAt == Abhakzeitpunkt.
- AC-8: ohne repeatRule `capturedAt` (ViewRules.swift:145) bzw. roundStart nil (alle zaehlen). Test plainTaskUnchanged gruen.
- AC-9: LooseEndsApp.swift:153-189 Seed nur unter --ui-testing und Flag; test-green-ui.txt: 1 Test, 0 Fehler; Screenshot laut Beleg nur Fenster putzen.
- AC-10: git diff --stat: exakt 5 App-Dateien; unter Shared/Models nur ViewRules und StartHeadline; kein Modell-/Schema-Eintrag.
Randfaelle: (a) anchor in der Zukunft (fromCompletion setzt anchor = naechste Runde in der Zukunft): min(now, anchor) = now, Serie jung, korrekt. (b) anchor nil, dueDate gesetzt: dueDate zaehlt; wird sie in die Zukunft verschoben, gilt die Serie als jung (nur Serien aus der Zeit vor #552 ohne anchor; spec-konform, LOW). (c) Verschieben nach vorn: zaehlt nicht (new > old). (d) Serie ueberfaellig seit 40 Tagen, nie abgehakt: alt, gewollt.
**Implementierer:** keine Gegenrede, Belege liegen vor.

### Runde 2
**Adversary:** Zweiter Angriff. Sortierung `.old` jetzt nach Rundenbeginn statt letztem Abhaken: aeltester Rundenstart zuerst, deterministisch, keine Mutation. Zeilenuntertitel TaskListView.swift:607 nutzt dasselbe `openSince`, daher "vor einem Monat" zu "Fenster putzen" konsistent mit Filter; postponeCount (TaskListView.swift:608) zaehlt nur die laufende Runde, passt zur neuen Altersangabe. Seeding in LooseEndsApp.swift:153 laeuft nur im In-Memory-UI-Testspeicher (`isUITesting`), beruehrt kein Produktivdatum. Eigener Testlauf nicht noetig: Belege tragen Zeitstempel 14:54 bis 15:20 und die gestempelten Dateien stimmen mit dem Stand ueberein. Kein Befund mit Schweregrad ueber LOW.
**Implementierer:** n/a

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Models/ViewRules.swift:149
  Description: Serie ohne anchor, deren dueDate in die Zukunft verschoben wurde, zaehlt als jung (min(now, dueDate) = now).
  Spec requirement: AC-5 — openSince <= now
  Conflict: kein Verstoss; nur Altdaten ohne anchor betroffen (anchor wird seit #552 bei jedem Abhaken gesetzt).
  Remediation: keine noetig.

Confirmation:
  AC: AC-1
  Code reference: Shared/Models/ViewRules.swift:354
  Evidence: .old filtert mit openSince(_, now:); Test AC-1 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: Shared/Models/StartHeadline.swift:106
  Evidence: oldCount nutzt openSince($0, now: now); Test AC-2 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: Shared/Notifications/CarryReminders.swift:128
  Evidence: byAge sortiert nach openSince(now:); Test AC-3 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: Shared/Models/ViewRules.swift:148
  Evidence: anchor ?? dueDate, Verschieben aendert anchor nicht; Test AC-4 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: Shared/Models/ViewRules.swift:149
  Evidence: max(capturedAt, min(now, roundDue)).
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: Shared/Models/ViewRules.swift:151
  Evidence: Fallback max(letztes Abhaken, capturedAt) unveraendert.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: Shared/Models/ViewRules.swift:430
  Evidence: roundStart-Filter `createdAt >= letztes Abhaken` nur bei repeatRule; Test AC-7 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: Shared/Models/ViewRules.swift:145
  Evidence: ohne Regel capturedAt, alle Verschiebungen; Tests ListPolish/Carry gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-9
  Code reference: LooseEnds/App/LooseEndsApp.swift:153
  Evidence: Seed fuer OldSeriesTests; test-green-ui.txt 1 Test, 0 Fehler; Anzeige in TaskListView.swift:607.
  Status: CONFIRMED

Confirmation:
  AC: AC-10
  Code reference: LooseEnds/Views/TaskListView.swift:607
  Evidence: git diff --stat: 5 App-Dateien, nur ViewRules/StartHeadline unter Shared/Models, kein Schema.
  Status: CONFIRMED

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict

═══════════════════════════════════════
VERDICT: VERIFIED
═══════════════════════════════════════
Tests: gruen laut Belegen (CarryReminders, ListPolish, UI OldSeriesTests 1/1), 0 failed, 0 uebersprungen
Edge cases: geprueft, nichts gebrochen (F001 LOW, kein Verstoss)
Regressions: keine; alle Aufrufer von openSince reichen now durch
Checklist: 10/10 points proven

## Geprüfte Dateien

- sha256:47e985e1b233e56ed032d9efad9bbdfa4b1acb64794b4d593c8ca428bc898384  LooseEnds/App/LooseEndsApp.swift
- sha256:9415422f0f7eeb5a559f5acc7bec99268e06e164340fb3ff6e5730385715d673  LooseEnds/Views/TaskListView.swift
- sha256:e1e98a1f140af78ef4f55fde9b17bfee5eda09ded5acb5b212078b2633ba3c55  Shared/Models/StartHeadline.swift
- sha256:027562b00a1b2a7245794eac72b54daff3697d13311ba02c22aa253a5c4aadb9  Shared/Models/ViewRules.swift
- sha256:cc6fb5963d95961ecf9de760b5a90968c11a6be5d16f520a9ec2d35433b9a2ed  Shared/Notifications/CarryReminders.swift

## Prüfbasis

- base: cb06355ba3c96cfb5f66e019858e943f2295edab
- blob:929f494cf3bcae33b1bb9709dd56177049a550f9  LooseEnds/App/LooseEndsApp.swift
- blob:ced1fa33ce890267cc7f67840e453a7540828ce7  LooseEnds/Views/TaskListView.swift
- blob:87fbc17caa6978c86e8ece557aa9c5a5fad16039  Shared/Models/StartHeadline.swift
- blob:de18668f360ac0dc9e38e8deda94c8993c4deb2b  Shared/Models/ViewRules.swift
- blob:0805a279906bd50a00b4158da2b8db0692b2193a  Shared/Notifications/CarryReminders.swift
