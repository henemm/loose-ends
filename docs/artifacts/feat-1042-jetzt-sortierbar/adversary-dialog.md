# Adversary Dialog — feat-1042-jetzt-sortierbar
Spec: docs/specs/feat-1042-s1-jetzt-reihenfolge.md
Datum: 2026-12-05 08:39

## Checkliste
- [x] **AC-1:** `TaskItem` hat `nowSlot: Double?` (Standard nil), `cloudkit/schema.ckdb` hat `CD_nowSlot DOUBLE`; `scripts/test_cloudkit_schema.py` ist grün. Test: Skript-Test, `NowOrderTests`.
- [x] **AC-2:** Mitgliedschaft und Zahl von „Jetzt“ sind unverändert: dieselben Aufgaben, `count`, `nowCount` und Symbolzahl mit und ohne `nowSlot`; Knäuel steht weiter vorn in eigener Zeile und nicht in `all`. Test: `NowOrderTests` (Zahl, Knäuel), bestehende `NowRuleTests`/`KnaeuelTests`.
- [x] **AC-3:** Anker (heute fällig, Uhrzeit, Frist noch voraus) stehen in `all` nach der Minute der Uhrzeit; gleiche Minute in der Folge von `byDueThenRank`. Test: `NowOrderTests`.
- [x] **AC-4:** Freie Zeilen mit `nowSlot` stehen nach Schlüssel zwischen den Ankern; bei Gleichstand der Anker zuerst, sonst die bisherige Folge. Test: `NowOrderTests`.
- [x] **AC-5:** Freie Zeilen ohne `nowSlot` stehen am Ende in der bisherigen Folge (today ohne Zeit, lined, waiting). Test: `NowOrderTests`.
- [x] **AC-6:** Eine Aufgabe, deren Uhrzeit heute verstrichen ist, ist kein Anker mehr, sondern eine freie Liegengebliebene. Test: `NowOrderTests`.
- [x] **AC-7:** `nowSlot` wird nil bei Erledigen (auch weiterrollende Wiederholung), Parken, Löschen mit Teilaufgaben und jeder Änderung des Fälligkeitsdatums, über `OrderExecutor` ebenso; ein unveränderter Datumswert lässt ihn stehen. Test: `NowOrderTests`.
- [x] **AC-8:** Alle Oberflächen beziehen die neue Folge aus `all`/`nowRows`: Startseite, Mac-Zeilen, Seitenleiste, Uhr, Widget. Test: `NowOrderTests` (`nowRows` = Knäuel plus `all`), UI-Test.
- [x] **AC-9:** Die Abschrift für Claude bleibt in S1 unverändert in der alten Gruppenfolge; die Abweichung ist in dieser Spec festgehalten (Behebung S3, #1046). Test: `NowOrderTests` (`TranscriptCodec`), `TranscriptCodecTests` unverändert grün.
- [x] **AC-10:** Die geänderte Standardfolge ist im Simulator belegt: Termine mit Uhrzeit stehen vor den Aufgaben ohne Uhrzeit, ein Slot sortiert dazwischen. Test: `StartNumberTests.testDefaultOrderPutsTimedAppointmentsFirst`, Beleg per `./scripts/sim.sh test-proof StartNumberTests`.
- [x] **AC-11:** Keine neue Oberfläche, kein neuer sichtbarer Text, kein neues Katalogwort; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- [x] **AC-12:** Die Doku ist mitgezogen: `02-datenmodell-und-ansichten.md` Punkt 4 („Nur ‚Als nächstes‘ hat manuellen Zustand“), `03-design-briefing.md` Zeile „Nur ‚Als nächstes‘ ist manuell sortierbar“, `00-entscheidungen.md` ADR-17 (Nachtrag), `01-user-story.md` Zeile „Manuelle Sortierung nur in ‚Als nächstes‘“, und `CLAUDE.md` (ein Satz bei `ViewRules`: „Now“ mischt Anker und `nowSlot`). Test: Durchsicht im PR.

## Dialog

### Runde 1
**Adversary:**
Tests selbst gefahren (docs/artifacts/feat-1042-jetzt-sortierbar/adversary-run.txt): NowOrderTests 15/15 (Swift Testing, Filter `NowOrderTests`; der XCTest-Zaehler zeigt dort "0 tests", die Swift-Testing-Zeilen zaehlen), NowRuleTests, KnaeuelTests, TranscriptCodecTests gruen, test_cloudkit_schema.py OK (2), test_catalog_languages.py OK (9). Keine uebersprungenen Tests in diesen Klassen.

Confirmation:
  AC: AC-1
  Code reference: Shared/Models/TaskItem.swift:38
  Evidence: `var nowSlot: Double?` ohne Standardwert = nil; cloudkit/schema.ckdb:204 `CD_nowSlot DOUBLE QUERYABLE SORTABLE`; Schema-Test OK.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: Shared/Models/ViewRules.swift:190
  Evidence: today/lined/waiting und Knaeuel werden unveraendert gebildet (Zeilen 190-205); `all` nur neu gemischt, `count` (Zeile 181) = all.count + Knaeuel; Knaeuel aus today/lined gefiltert. Test "A slot changes the order, never the members or the number" und Knaeuel-Test gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: Shared/Models/ViewRules.swift:213
  Evidence: `mix` schluesselt Anker mit Minute (Stunde*60+Minute), stabile Sortierung ueber Offset, Anker aus sortedToday (byDueThenRank) -> gleiche Minute in dieser Folge. Test AC-3 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: Shared/Models/ViewRules.swift:219
  Evidence: Tupel-Sortierung (key, rank 0 Anker / 1 frei, offset): Gleichstand Anker zuerst, sonst gegebene Folge. Tests "between the anchors" und "same minute" gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: Shared/Models/ViewRules.swift:222
  Evidence: `placed + free.filter { $0.nowSlot == nil }`, free = sortedToday ohne Anker + sortedLined + waiting (Zeile 205). Zwei Tests gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: Shared/Models/ViewRules.swift:192
  Evidence: Verstrichene Uhrzeit heute -> NewDateRule macht sie zur Liegengebliebenen (`left`), aus `today` gefiltert (Zeile 194), damit kein Anker; Anker nur aus today (Zeile 203). Test AC-6 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: Shared/Services/TaskActions.swift:22
  Evidence: nowSlot=nil in delete(.removed) :22, complete Wiederholung :52, complete erledigt :60, park :97; Shared/Services/FieldCodec.swift:54 in `.dueDate` (einziger Schreibweg ins Datum ausser Wiederholungs-Rollen :47 und EnrichmentCoordinator:287, beide abgedeckt bzw. als Rand in der Spec). Grep `.dueDate =` in Shared/LooseEnds bestaetigt: weitere Treffer nur Seeds. Tests inkl. OrderExecutor gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: Shared/Models/ViewRules.swift:147
  Evidence: nowRows = Knaeuel + now.all. Grep nach `.today/.lined/.waiting` in Shared, LooseEnds, Watch, Widgets: einziger getrennter Leser ist TranscriptCodec (Zeilen 57-59, gewollt AC-9); kein Aufrufer setzt today+lined+waiting selbst zusammen.
  Status: CONFIRMED

Confirmation:
  AC: AC-9
  Code reference: Shared/Services/TranscriptCodec.swift:57
  Evidence: liest weiter rows.today/lined/waiting (nicht veraendert, nicht im Diff); TranscriptCodecTests und NowOrderTests-Transkripttest gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-10
  Code reference: LooseEnds/App/LooseEndsApp.swift:154
  Evidence: Seed unter --ui-testing und --ui-testing-now-order, feste Uhr ViewRules.clock(). simulator-run.txt: StartNumberTests 3 gesamt, 3 bestanden, 0 uebersprungen, Head 281e641c (danach nur Doku/Test-Commits, App-Code unveraendert). Screenshot 17F312CA...png geoeffnet: Kopf "Now 5", Zeilen von oben Zahnarzt (9:30 AM), Anna anrufen (Slot), Telefonat (2:00 PM), Steuerbescheid (Today), Waesche; Contents Next up 2, Due 3. Entspricht der Spec-Folge, hell. Randbemerkung: 9:30 AM steht rot, weil die Zeilenmarkierung Date() liest (Spec nennt das als bekannten Rand).
  Status: CONFIRMED

Confirmation:
  AC: AC-11
  Code reference: LooseEnds/App/LooseEndsApp.swift:45
  Evidence: Diff enthaelt kein String(localized:)/Katalogwort; Seed-Titel nur unter --ui-testing. test_catalog_languages.py OK.
  Status: CONFIRMED

Confirmation:
  AC: AC-12
  Code reference: Shared/Models/ViewRules.swift:8
  Evidence: Diff zeigt Aenderungen in docs/project/00-entscheidungen.md (ADR-17 Nachtrag), 01-user-story, 02-datenmodell Punkt 4, 03-design-briefing und CLAUDE.md-Satz bei ViewRules; Text sachlich passend.
  Status: CONFIRMED

Code reference: LooseEnds/App/LooseEndsApp.swift:154
Code reference: Shared/Models/TaskItem.swift:38
Code reference: Shared/Models/ViewRules.swift:213
Code reference: Shared/Services/FieldCodec.swift:54
Code reference: Shared/Services/TaskActions.swift:52

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Models/ViewRules.swift:213
  Description: `mix` sortiert freie Zeilen mit `nowSlot` = NaN (nicht nil) im Tupelvergleich; NaN ist mit nichts vergleichbar, die Sortierung waere dann nicht streng schwach geordnet. Kein Absturz erwartet, Folge unbestimmt.
  Spec requirement: AC-4 — Sortierung nach Schluessel; Spec sagt "jeden endlichen Wert"
  Conflict: NaN/unendlich ist nicht ausgeschlossen; S1 hat keinen Schreibweg (S2 schreibt), also nur theoretisch.
  Remediation: In S2 beim Schreiben nur endliche Werte zulassen oder in mix `isFinite` pruefen.

**Implementierer:**
Nicht ausgefuellt (Prueflauf ohne Implementierer); F001 ist LOW und in S1 nicht erreichbar, da kein Schreibweg ausser Tests/Seed existiert.

### Runde 2
**Adversary:**
Gezielte Gegenpruefung der Randfaelle per Code und Test.
- Anker ohne dueDate: Filter `dueHasTime && dueDate != nil` (ViewRules.swift:203); `.distantPast`-Rueckfall in mix unerreichbar. OK.
- nowSlot negativ/ueber 1440: sortiert vor dem ersten bzw. nach dem letzten Anker, bleibt vor den Slotlosen (placed + slotlose). Gewollt (Spec: kein Bereich verlangt).
- Knaeuel mit nowSlot: aus today/lined/waiting herausgefiltert, nie in all; Test gruen.
- Liegengebliebene mit nowSlot: frei, nimmt am Mix teil (Test AC-6 prueft mit und ohne Slot).
- Mehrere Anker gleiche Minute: Reihenfolge byDueThenRank, stabile Sortierung ueber enumerated-Offset.
- Wiederholung, die weiterrollt: nowSlot nil an TaskActions.swift:52; Datum wird dort direkt gesetzt (:47), nicht ueber FieldCodec, deshalb eigene Zeile noetig und vorhanden.
- Unveraenderter Datumswert: RevisionService ruft apply nicht auf, Test "same date again keeps it" gruen.
- Mac/Widget/Watch: Grep zeigt alle Leser nutzen all/nowRows; kein Aufrufer setzt die Gruppen selbst zusammen ausser TranscriptCodec (AC-9).
- Standardparameter clock(): fixedClock nur mit --ui-testing UND --ui-testing-now-order (ViewRules.swift:87-92); Produktbuilds lesen Date().
- Rand (Spec dokumentiert): EnrichmentCoordinator.swift:287 loescht nowSlot nicht; nur bei fehlendem Datum, also praktisch ohne Slot.
Kein neuer Befund ueber F001 hinaus.
**Implementierer:**
Keine Gegenrede; Raender sind in der Spec als bewusst nicht behandelt vermerkt.

## Herkunft der Vorbedingungen

Kein Sprachprofil konfiguriert (`precondition_origins.default_lang`). Einziger neuer Schreibweg ist `nowSlot` in Produktionscode: ausschliesslich `= nil` (TaskActions, FieldCodec); gesetzt wird der Wert in S1 nur vom Seed unter `--ui-testing-now-order` und in Tests (Test fuer diesen Weg: NowOrderTests, StartNumberTests.testDefaultOrderPutsTimedAppointmentsFirst).

## Verdict

VERDICT: VERIFIED
Tests: NowOrderTests 15 bestanden, NowRuleTests, KnaeuelTests, TranscriptCodecTests gruen, 0 fehlgeschlagen, 0 uebersprungen; Schema-Test 2 OK, Katalog-Test 9 OK; UI-Beleg 3/3
Edge cases: geprueft, nur F001 (LOW, NaN, in S1 nicht erreichbar)
Regressions: keine gefunden
Checklist: 12/12 Punkte bewiesen

## Geprüfte Dateien

- sha256:b04cf3991b758415fe902427f72cea1120513b207d3444d3c3edeefc94111883  LooseEnds/App/LooseEndsApp.swift
- sha256:2a5d8c0cbd55976dc403597b0d14c647fffdf94516abc1fef175c7461e7dc898  Shared/Models/TaskItem.swift
- sha256:64771ac93481c4db074a470fdd014a3fd9ff30763e53a6aaa95f37479be7d40c  Shared/Models/ViewRules.swift
- sha256:7bcc28e903ced87620e4d07aff197551a3f922ff5b3c39d026f689d1ad82b0c4  Shared/Services/FieldCodec.swift
- sha256:7875e168085f8a3b798b5450e05f47ec012b6803cd24832776c8797694fc82c1  Shared/Services/TaskActions.swift
- sha256:55a2914b1e5ea0345432f3cef2acc5e78441d6a406acb7014f1eaa6006fff322  Shared/Services/TranscriptCodec.swift

## Prüfbasis

- base: e263551958d2d5cf5df95978d510fa1ab0e1079e
- blob:7e1209711431dde8f1b14bb207a7123cf3185d0e  LooseEnds/App/LooseEndsApp.swift
- blob:f94db3cb4e6c4e78ceaa6fb881ed47edbe72aad5  Shared/Models/TaskItem.swift
- blob:b97d0a7faa6c7d6e4c2336a935050374ca9cf661  Shared/Models/ViewRules.swift
- blob:db6377f2af84d9c3194d3ba2511bcdd34f636be9  Shared/Services/FieldCodec.swift
- blob:d32f21296be24ca4a1bfa982d514cc491d18c948  Shared/Services/TaskActions.swift
- blob:d005d477181f0746d05832b5df5c3b48795ed8c0  Shared/Services/TranscriptCodec.swift
- fp:7145ec368e63299e59e33d5523d40ae3ba5cee425e8c24fd46ea734f2a09530b  LooseEnds/App/LooseEndsApp.swift
- fp:a901d1c3f46ba4df02f2ae27e5d58981cd9bb038743cfdc8287a8f1827d19037  Shared/Models/TaskItem.swift
- fp:f07552f4d3e02a52bc9e52c8c1c9b56742aeb0ffb77b9537856f2c5a1ef1d265  Shared/Models/ViewRules.swift
- fp:a849b4a98db10064f14d69ec088a51424f2d694df306ca21df5ba194a5f1b1c4  Shared/Services/FieldCodec.swift
- fp:e3bda4f3851e0a935df53df10a32b535ce404e1281a2e00a6fe1bb746bdd1f10  Shared/Services/TaskActions.swift
- fp:e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855  Shared/Services/TranscriptCodec.swift
