---
entity_id: feat-1042-s1-jetzt-reihenfolge
type: feature
created: 2026-12-05
updated: 2026-12-05
status: draft
workflow: feat-1042-jetzt-sortierbar
---

# Spec: #1044 (Epic #1042, Schnitt S1) Eigene Reihenfolge in „Jetzt“ — Regel und Feld

## Approval

- [ ] Approved

Grundlage: Epic #1042, Entwurf A „Halten und ziehen“, von Henning am 2026-12-05 freigegeben (Kontext, Varianten und
PO-Freigabe: `docs/context/feat-1042-jetzt-sortierbar.md`; Entwurfsseite `docs/artifacts/feat-1042-jetzt-sortierbar/entwurf.html`,
Bilder `entwurf-{light,dark}.png`, Issue-Kommentare in #1042). Dieser Schnitt baut **nur die Regel und das Feld**. Das Ziehen in der
Oberfläche ist #1045 (S2), die Reihenfolge für Claude #1046 (S3), die Mac-Tasten #1047 (S4). **Kein neuer sichtbarer Text, keine neue
Bedienung** in S1; sichtbar ändert sich nur die Standardfolge (siehe „Sichtbare Folge“).

## Purpose

Henning (#1042): Aufgaben mit Termin **mit Uhrzeit** sind feste Ankerpunkte in zeitlicher Folge; alle anderen Zeilen von „Jetzt“ sollen
sich davor, dazwischen und danach in eine eigene Reihenfolge bringen lassen, die bleibt. S1 legt dafür das Speicherfeld `nowSlot` an und
bringt `ViewRules.now` bei, Anker und frei platzierte Zeilen zu einer Folge zu mischen. Wer noch nie etwas verschoben hat, sieht die
Anker vorn in Zeitfolge und danach den Rest in der bisherigen Folge.

**Rein regelbasiert, kein Modell.** Ohne Modell geht es hier nicht nur, es braucht auch keins: Sortieren nach einer Zahl ist die
einfachste Regel.

## Source

- **File:** `Shared/Models/ViewRules.swift`
- **Identifier:** `ViewRules.now(in:now:calendar:)`, `ViewRules.NowTasks`
- **Feld:** `Shared/Models/TaskItem.swift` `var nowSlot: Double?`, `cloudkit/schema.ckdb` `CD_nowSlot DOUBLE`

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `ViewRules.now`, `NowTasks`, `nowCount`, `nowRows`, `dueToday`, `leftovers` (#368, #518, #637, #703) | module | Mitgliedschaft und Zahl bleiben unverändert; nur die Folge von `all` ändert sich |
| `TaskItem.dueHasTime` (#548) | field | Unterscheidet Termin mit Uhrzeit (Anker) von „heute ohne Uhrzeit“ |
| `TaskActions.complete/park/delete` | module | Löschen des Schlüssels |
| `FieldCodec.apply(.dueDate)`, `RevisionService.set` | module | Zentrale Stelle jeder Datumsänderung (siehe „Wo der Schlüssel fällt“) |
| `cloudkit/schema.ckdb`, `scripts/test_cloudkit_schema.py` | schema | Neues Feld additiv, Test hält Modell und Schema gleich |
| `docs/specs/feat-368-schnitt-1-regel-jetzt.md`, `fix-637-zahl-symbol-jetzt.md` | spec | Vorgänger; Zahl und Mitgliedschaft bleiben |

## Scope

### Affected Files

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `Shared/Models/TaskItem.swift` | MODIFY: `var nowSlot: Double?` samt Kommentar | 4 |
| `cloudkit/schema.ckdb` | MODIFY: Zeile `CD_nowSlot DOUBLE QUERYABLE SORTABLE` (kein Swift) | 1 |
| `Shared/Models/ViewRules.swift` | MODIFY: `NowTasks.all` wird gemischte Folge, Anker-/Freie-Mischung (zwei kleine Funktionen); `clock()` als Standard-`now` (feste Uhr nur unter `--ui-testing-now-order`) | 65 |
| `Shared/Services/TaskActions.swift` | MODIFY: `nowSlot = nil` in `complete` (beide Zweige), `park`, `delete` (`.removed`) | 6 |
| `Shared/Services/FieldCodec.swift` | MODIFY: `nowSlot = nil` in `case .dueDate` | 2 |
| `LooseEnds/App/LooseEndsApp.swift` | MODIFY: Startargument `--ui-testing-now-order` für den Simulator-Nachweis (nur In-Memory-Speicher), Zeiten von `ViewRules.clock()` | 30 |
| `docs/project/02-datenmodell-und-ansichten.md`, `03-design-briefing.md`, `00-entscheidungen.md`, `01-user-story.md`, `CLAUDE.md` | MODIFY (Doku) | zählt nicht |
| `LooseEndsTests/NowOrderTests.swift` | CREATE | zählt nicht |
| `LooseEndsTests/NowRuleTests.swift`, `TranscriptCodecTests.swift` | MODIFY nur falls eine bestehende Erwartung die Standardfolge prüft (siehe unten) | zählt nicht |
| `LooseEndsUITests/StartNumberTests.swift` | MODIFY: ein Test für die Standardfolge | zählt nicht |

### Estimated Changes

- Dateien: 5 App-Swift-Dateien (`TaskItem`, `ViewRules`, `TaskActions`, `FieldCodec`, `LooseEndsApp`) plus `schema.ckdb` und Doku; innerhalb 4–5 Dateien.
- LoC: etwa +110/−10 App-Code (Grenze 250). Ein Schnitt, ein Workflow. Tests zählen nicht.

## Implementation Details

### Feld

`TaskItem.nowSlot: Double?`: die Stelle, an die der Nutzer eine freie Zeile in „Jetzt“ gestellt hat, gemessen in **Minuten des Tages**
(Gleitkomma, vorgesehen 0…1440 wie die Anker). Die Regel verlangt keinen Bereich; sie sortiert jeden endlichen Wert (S2 darf am Rand
„erster − 1“ oder „letzter + 1“ schreiben). Additiv und optional, also ohne Migration; Standard nil. **Keine Revision** für das Feld: wie
`nextRank` in `TaskActions.moveNext` ist es ein Lage-Zustand, kein Inhalt einer Aufgabe. **`RevisedField` und `FieldCodec.encode` bleiben
unberührt:** `RevisedField` hat keinen Fall für `nowSlot`, `DetailFields` und `scripts/test_cloudkit_schema.py` brauchen nur die
Schema-Zeile (der Test liest die gespeicherten Eigenschaften der Modelle und sucht `CD_nowSlot` im Schema).

### Regel (`ViewRules.now`)

Mitgliedschaft und `count` bleiben **exakt** wie heute: `knaeuel`, `today`, `lined`, `waiting` werden wie bisher gebildet, mit
unverändertem Inhalt und unveränderter Folge je Gruppe; der Knäuel steht weiter in eigener Zeile vorn und nie in `all` (#703). Neu ist
nur `NowTasks.all` (heute `today + lined + waiting`), das eine gespeicherte, gemischte Folge wird:

1. **Anker** = Zeilen aus `today` mit `dueHasTime` und einem `dueDate` (ihre Frist liegt noch vor uns; eine heute verstrichene Uhrzeit
   macht die Aufgabe schon zur Liegengebliebenen und damit zu einer freien Zeile, #518). Schlüssel = Minute der Uhrzeit am Tag
   (`calendar`, Stunde mal 60 plus Minute). Mehrere Anker mit gleicher Minute stehen in der Folge von `byDueThenRank`.
2. **Freie Zeilen** = alle übrigen Zeilen von `today` (ohne Uhrzeit), alle `lined`, alle `waiting`.
3. Freie Zeilen **mit** `nowSlot` werden nach Schlüssel `nowSlot` zwischen die Anker einsortiert. Bei Gleichstand steht der Anker zuerst;
   freie Zeilen mit gleichem Schlüssel behalten ihre bisherige relative Folge (today ohne Zeit, dann lined, dann waiting, je Gruppe in der
   heutigen Sortierung).
4. Freie Zeilen **ohne** `nowSlot` stehen am **Ende** von „Jetzt“, in ihrer bisherigen relativen Folge: `today` ohne Uhrzeit nach
   `byDueThenRank`, dann `lined` nach Rang, dann `waiting`. (PO-Entscheidung 1: eine neue oder nie verschobene Aufgabe steht am Ende.)
5. Der Schlüssel einer freien Zeile ist nur ihre Stelle in der Folge, nie Mitgliedschaft: ein `nowSlot` an einer Aufgabe, die nicht in
   „Jetzt“ steht, bewirkt nichts; ein `nowSlot` an einem Anker wird ignoriert, solange er Anker ist.

Aufbau: `all` wird als gespeicherter Wert in `NowTasks` gehalten (einzige Erzeugung in `ViewRules.now`), gebildet aus einer kleinen reinen
Funktion `mix(anchors:free:calendar:)`; `today`, `lined`, `waiting` bleiben Felder mit altem Inhalt. `count`, `nowCount`, `nowRows`
bleiben, wie sie sind (`nowRows` = Knäuel plus `all`).

### Sichtbare Folge (Änderung der Standardfolge)

Ohne dass irgendjemand etwas verschiebt, ändert sich die Reihenfolge in „Jetzt“ sichtbar: Aufgaben mit Termin **mit Uhrzeit** rücken
**vor** die Aufgaben „heute fällig, ohne Uhrzeit“ (bisher stand die Tagesaufgabe ohne Zeit vor den Terminen mit Zeit, weil ein Datum ohne
Uhrzeit am Tagesanfang gespeichert ist). Danach folgen `today` ohne Uhrzeit, `lined`, `waiting` wie bisher. Das gilt auf iPhone, iPad, Mac,
Uhr und Widget gleichzeitig, weil alle aus `all`/`nowRows` lesen. Auch die Faltung bei fünf Zeilen (`NowBlock.limit`) zeigt dadurch
andere ersten fünf Zeilen. Die Zahl über „Jetzt“ und am Symbol bleibt gleich (#637).

### Wo der Schlüssel fällt

Er fällt, wenn die Aufgabe erledigt (auch eine Wiederholung, die weiterrollt), geparkt oder ihr Fälligkeitsdatum geändert wird. Alle Stellen:

- **Erledigen:** `TaskActions.complete` (Hauptweg für App, Widget `NextUpWidgetIntents`, Mitteilungsaktion `DueReminders`, `PendingCompletions`,
  Teilaufgaben, `OrderExecutor.complete`) mit zwei Zweigen: Wiederholung (rollt weiter, Status bleibt) und Erledigt.
- **Parken:** `TaskActions.park` (Wisch, Menü, `NewDateSheet`, `OrderExecutor.park`).
- **Löschen mit Teilaufgaben** (`status = .removed`): `TaskActions.delete`; ohne Teilaufgaben verschwindet die Zeile ganz.
- **Neues Datum:** jede Datumsänderung läuft über `RevisionService.set(.dueDate, …)` und damit über `FieldCodec.apply(.dueDate)`: `TaskActions.move`
  und `setDue` (Mitteilungen `DueReminders`/`CarryReminders`, `NewDateSheet`, `TaskInteractions`), der Feldeditor (`FieldEditorView.setDue`),
  `OrderExecutor` (`setDue` und `update` mit `dueDate`), der Zurücksetzen-Weg über die Verlaufsliste.

**Vorschlag, schlankste zentrale Stelle:** zwei Orte, nicht zehn. (1) `FieldCodec.apply`, Fall `.dueDate`, eine Zeile `task.nowSlot = nil`:
sie deckt jede Datumsänderung ab, weil es keinen anderen Schreibweg ins Datum gibt, und `RevisionService.set` ruft `apply` bei einem
unveränderten Wert gar nicht erst auf, ein Neuspeichern desselben Datums löscht den Schlüssel also nicht. (2) `TaskActions` in `complete`,
`park`, `delete`, die Stellen, die heute schon `nextRank = nil` setzen und denselben Charakter haben. Verworfen: eine Löschregel in jedem
Aufrufer (zu viele Stellen, die nächste vergisst es) und ein Aufräumen beim Lesen in `ViewRules` (die Regel soll lesen, nicht schreiben,
und ein Schlüssel an einem erledigten Eintrag wäre Altlast im Speicher).

**Bekannte Ränder, bewusst nicht behandelt:** (a) Wird nur die Uhrzeit entfernt oder gesetzt, ohne dass sich der gespeicherte Wert ändert
(Tagesdatum bleibt gleich), ruft `RevisionService` `apply` nicht auf; der Schlüssel bleibt, hat aber als Anker keine Wirkung und gilt nur,
falls die Zeile wieder frei wird. (b) „Neu analysieren“ setzt das Datum direkt (`EnrichmentCoordinator`) und löscht den Schlüssel nicht;
es läuft nur bei fehlendem Datum und damit meist ohne Schlüssel. (c) Zurückholen aus Erledigt: Schlüssel ist schon nil.

### Wer liest die Gruppen getrennt

| Leser | Liest | Folge in S1 |
|---|---|---|
| `StartZones.NowBlock` (`now.all`), `StartPage.macNowRow` (`.all`), `SidebarView` (`nowRows`) | `all` | neue Folge |
| `WatchNowView` (`nowRows`), Widget `NextUpWidgetIntents` (Knäuel + `.all`) | `all` | neue Folge |
| `StartHeadline`, `CarryReminders` (nur Zahl, `nowCount`) | `count` | unverändert |
| `TranscriptCodec` (`rows.today`, `rows.lined`, `rows.waiting`) | getrennte Gruppen | **unverändert, alte Folge** |

**Abweichung, ausdrücklich:** Bis S3 (#1046) steht die Abschrift für Claude (`Transcript.now.today/lined/waiting`, Server `get_now`,
`get_view`) in der **alten** Gruppenfolge, die App zeigt die neue. Claude liest „Jetzt“ also vorübergehend in anderer Folge als der Nutzer
sieht. Das ist in S1 hingenommen (Vertrag Version 1 und Server bleiben unberührt, S3 ergänzt eine eigene Liste `order`); `nowCount` und
Mitgliedschaft stimmen weiter überein.

## Alternativen

- **`nextRank` wiederverwenden (V1):** keine Schemaänderung, aber jede gezogene Zeile würde zu „Als nächstes“ (Stern mit Zahl in allen Listen,
  #509) und `moveNext` nummeriert alle Ränge 1…n neu (Konflikt bei zwei Geräten). Gekippt würde die Festlegung, dass „Als nächstes“ und
  „Jetzt“ zwei getrennte Dinge sind (ADR-17, `02-datenmodell` Punkt 4), und das Schema bliebe unberührt.
- **`nowRank` plus Anker-id (V2):** Position „nach Anker X“; zwei Felder, verwaiste Ids, wenn der Anker erledigt wird. Gekippt würde nichts
  Bestehendes, aber es ist brüchiger und größer (5–6 Dateien, ~260 LoC).
- **Nur im Speicher des Geräts (V4):** kein Schema, aber Uhr, Widget und Claude sähen die Reihenfolge nie und sie wäre nach dem Neustart weg;
  gekippt würde „eine Zahl, überall“ (#637) im Geist.
- **Verworfen vom PO:** Rückfall um Mitternacht (PO-Entscheidung 2: die Reihenfolge bleibt, bis neu geschoben, erledigt, geparkt oder neu
  datiert) und „am bisherigen Platz“ für neue Aufgaben (PO-Entscheidung 1: am Ende).

## Test Plan

### Automated Tests (TDD RED)

Neue Datei `LooseEndsTests/NowOrderTests.swift` (feste Uhr 12.3.2026, 10:00 Berlin wie `NowRuleTests`; Aufgaben mit `dueHasTime = true` für Anker):

- [ ] GIVEN zwei Anker um 14:00 und 09:30 (in dieser Folge angelegt, beide noch voraus, Uhr 08:00) WHEN `now` THEN `all` hat sie in Zeitfolge.
- [ ] GIVEN Anker 09:30 und 14:00 und eine freie Zeile mit `nowSlot` 600 (10:00) WHEN `now` THEN Folge Anker 09:30, freie Zeile, Anker 14:00.
- [ ] GIVEN eine freie Zeile mit `nowSlot` genau 840 und ein Anker 14:00 WHEN `now` THEN der Anker steht zuerst (Gleichstand).
- [ ] GIVEN ein Anker, eine „heute ohne Uhrzeit“-Zeile, eine `lined`- und eine `waiting`-Zeile, alle ohne `nowSlot` WHEN `now` THEN Anker, dann today ohne
  Zeit, dann lined, dann waiting (Standardfolge, PO-Entscheidung 1).
- [ ] GIVEN dieselbe Menge mit und ohne `nowSlot` an einer freien Zeile WHEN `now` THEN `count`, `nowCount` und die Menge der Ids in `all` sind gleich
  (Zahl unverändert, #637), und `today/lined/waiting` haben Inhalt und Folge wie vorher.
- [ ] GIVEN ein Knäuel mit Datum und `nowSlot` WHEN `now` THEN `knaeuel` ist gesetzt, `all` enthält es nicht, `count` zählt es.
- [ ] GIVEN eine Aufgabe mit Uhrzeit 09:00 bei Uhr 10:00 WHEN `now` THEN sie ist kein Anker, sondern frei (Liegengebliebene), mit `nowSlot` an ihrer Stelle,
  ohne `nowSlot` am Ende.
- [ ] GIVEN ein Anker mit gesetztem `nowSlot` WHEN `now` THEN der Anker steht an seiner Zeitstelle (sein `nowSlot` wirkt nicht).
- [ ] GIVEN eine Aufgabe mit `nowSlot` WHEN `TaskActions.complete` THEN `nowSlot` ist nil (Erledigen); dasselbe für eine Wiederholung, die weiterrollt
  (Status bleibt `active`, `nowSlot` nil).
- [ ] GIVEN eine Aufgabe mit `nowSlot` WHEN `TaskActions.park` THEN nil; WHEN `TaskActions.delete` einer Aufgabe mit Teilaufgaben THEN nil.
- [ ] GIVEN eine Aufgabe mit `nowSlot` WHEN `TaskActions.move` / `setDue` auf ein anderes Datum THEN nil; WHEN `RevisionService.set(.dueDate)` mit demselben
  Wert THEN `nowSlot` bleibt.
- [ ] GIVEN eine Aufgabe mit `nowSlot` WHEN `OrderExecutor` `complete`, `park` und `setDue` THEN nil.
- [ ] GIVEN `TranscriptCodec.transcript` für Aufgaben mit Slots WHEN gebaut THEN `now.today/lined/waiting` haben die alte Folge, `nowCount` stimmt
  (Abweichung bis S3 festgehalten).
- [ ] `scripts/test_cloudkit_schema.py`: GIVEN `nowSlot` im Modell WHEN Test THEN `CD_nowSlot` steht im Schema (erst rot ohne Schema-Zeile).

Bestehende Tests (`NowRuleTests`, `KnaeuelTests`, `DueTodayTests`, `StartScreenInteractionTests`, `MacKeyboardTests`, `StoreScreenshotsTests`, `TranscriptCodecTests`)
laufen unverändert; sie legen Fristen ohne `dueHasTime` an (also ohne Anker) und bleiben damit in der alten Folge. Fällt trotzdem eine Erwartung, die
Anker mit Uhrzeit voraussetzt, wird sie dort angepasst und im PR genannt.

### UI-Test, Stufe 2 (Simulator)

- [ ] `StartNumberTests.testDefaultOrderPutsTimedAppointmentsFirst`: GIVEN Start mit `--ui-testing --ui-testing-now-order` (Seed und feste Uhr, siehe
  unten) WHEN Startseite THEN die Zeilen `nowRow_*` stehen (nach Lage von oben) in der Folge Zahnarzt (09:30), Anna anrufen (Slot 10:00), Telefonat
  (14:00), Steuerbescheid (heute ohne Zeit), Wäsche (lined), und `nowCount` zeigt 5 gleich der Zeilenzahl; Screenshot angehängt. **Der Test prüft zu
  jeder Uhrzeit**, er überspringt sich nie.

**Feste Uhr statt Überspringen (Entscheidung in /40-tdd-red, PO-Hinweis 2026-12-05):** Der erste Entwurf legte die Anker auf 23:50/23:55 Ortszeit und
übersprang den Test nach 23:45. Ein Test, der zu bestimmten Zeiten nichts prüft, ist kein Nachweis. Deshalb: `ViewRules` bekommt eine Uhr
`ViewRules.clock()` als Standardwert des Parameters `now` von `now`, `nowRows`, `nowCount`, `badgeCount`, `dueToday` und `leftovers`. Sie liefert
`Date()`, außer unter `--ui-testing` **und** `--ui-testing-now-order`: dann einmal festgelegt heute 08:00 Ortszeit (Tagesbeginn plus acht Stunden,
`static let`, also beim ersten Lesen fest und für Seed und Ansicht gleich). Der Seed legt seine Zeiten auf denselben Tag. So liegen beide Anker zu
jeder Stunde, in der der Test läuft, noch voraus. Verworfen: (a) Zeiten relativ zu jetzt („in 30 und 60 Minuten“): kurz vor Mitternacht fallen sie
in den nächsten Tag; (b) eine Uhr durch alle Views reichen (Umgebungswert): viele Dateien über dem Limit für einen reinen Testzweck. Bekannter Rand:
Zeilen-Markierungen (rote Uhrzeit, Knopf „Neues Datum“) lesen weiter `Date()`; spät am Tag kann der Screenshot einen Anker rot zeigen, die geprüfte
Reihenfolge berührt das nicht. Produktverhalten ohne die beiden Startargumente: unverändert `Date()`.

Seed (`LooseEndsApp.swift`, nur `--ui-testing`, nur In-Memory): fünf Aufgaben, Zahnarzt und Telefonat mit `dueHasTime` heute 09:30 und 14:00,
„Anna anrufen“ mit `nowSlot = 600` und `nextRank = 1`, Steuerbescheid mit Datum heute ohne Uhrzeit, Wäsche mit `nextRank = 2`.

## Acceptance Criteria

- **AC-1:** `TaskItem` hat `nowSlot: Double?` (Standard nil), `cloudkit/schema.ckdb` hat `CD_nowSlot DOUBLE`; `scripts/test_cloudkit_schema.py` ist grün.
  Test: Skript-Test, `NowOrderTests`.
- **AC-2:** Mitgliedschaft und Zahl von „Jetzt“ sind unverändert: dieselben Aufgaben, `count`, `nowCount` und Symbolzahl mit und ohne `nowSlot`; Knäuel steht
  weiter vorn in eigener Zeile und nicht in `all`. Test: `NowOrderTests` (Zahl, Knäuel), bestehende `NowRuleTests`/`KnaeuelTests`.
- **AC-3:** Anker (heute fällig, Uhrzeit, Frist noch voraus) stehen in `all` nach der Minute der Uhrzeit; gleiche Minute in der Folge von `byDueThenRank`.
  Test: `NowOrderTests`.
- **AC-4:** Freie Zeilen mit `nowSlot` stehen nach Schlüssel zwischen den Ankern; bei Gleichstand der Anker zuerst, sonst die bisherige Folge.
  Test: `NowOrderTests`.
- **AC-5:** Freie Zeilen ohne `nowSlot` stehen am Ende in der bisherigen Folge (today ohne Zeit, lined, waiting). Test: `NowOrderTests`.
- **AC-6:** Eine Aufgabe, deren Uhrzeit heute verstrichen ist, ist kein Anker mehr, sondern eine freie Liegengebliebene. Test: `NowOrderTests`.
- **AC-7:** `nowSlot` wird nil bei Erledigen (auch weiterrollende Wiederholung), Parken, Löschen mit Teilaufgaben und jeder Änderung des Fälligkeitsdatums,
  über `OrderExecutor` ebenso; ein unveränderter Datumswert lässt ihn stehen. Test: `NowOrderTests`.
- **AC-8:** Alle Oberflächen beziehen die neue Folge aus `all`/`nowRows`: Startseite, Mac-Zeilen, Seitenleiste, Uhr, Widget. Test: `NowOrderTests`
  (`nowRows` = Knäuel plus `all`), UI-Test.
- **AC-9:** Die Abschrift für Claude bleibt in S1 unverändert in der alten Gruppenfolge; die Abweichung ist in dieser Spec festgehalten (Behebung S3, #1046).
  Test: `NowOrderTests` (`TranscriptCodec`), `TranscriptCodecTests` unverändert grün.
- **AC-10:** Die geänderte Standardfolge ist im Simulator belegt: Termine mit Uhrzeit stehen vor den Aufgaben ohne Uhrzeit, ein Slot sortiert dazwischen.
  Test: `StartNumberTests.testDefaultOrderPutsTimedAppointmentsFirst`, Beleg per `./scripts/sim.sh test-proof StartNumberTests`.
- **AC-11:** Keine neue Oberfläche, kein neuer sichtbarer Text, kein neues Katalogwort; `scripts/test_catalog_languages.py` unverändert grün.
  Test: Skript-Test in der CI.
- **AC-12:** Die Doku ist mitgezogen: `02-datenmodell-und-ansichten.md` Punkt 4 („Nur ‚Als nächstes‘ hat manuellen Zustand“), `03-design-briefing.md` Zeile
  „Nur ‚Als nächstes‘ ist manuell sortierbar“, `00-entscheidungen.md` ADR-17 (Nachtrag), `01-user-story.md` Zeile „Manuelle Sortierung nur in ‚Als nächstes‘“, und
  `CLAUDE.md` (ein Satz bei `ViewRules`: „Now“ mischt Anker und `nowSlot`). Test: Durchsicht im PR.

## Definition of Done

- [ ] Alle ACs belegt; `NowOrderTests`, bestehende Unit-Tests und der volle Unit-Lauf grün; `scripts/test_cloudkit_schema.py` grün
- [ ] Simulator-Beleg `./scripts/sim.sh test-proof StartNumberTests`, Screenshot geöffnet und beschrieben (Standardfolge, hell)
- [ ] Doku wie AC-12; PR mit `Closes #1044`, CI grün, gemergt
- [ ] **CloudKit-Feld nach Production (DoD, nicht AC):** vor dem nächsten TestFlight-Bau nach diesem Schnitt läuft der Schema-Import (`cloudkit-schema.yml`
  bei Merge), danach Deploy `CD_nowSlot` nach Production in der CloudKit-Konsole (Claude öffnet die Seite, Henning meldet sich nur an, Claude prüft die
  Änderung: nur ein Zusatz, und deployt); `schema-check` des TestFlight-Laufs bricht sonst ab. Mit S2 bündeln, damit Henning nur einmal gebraucht wird.

## Abnahme

Stufe 1: `NowOrderTests`, voller Unit-Lauf, Schema-Test. Stufe 2: Simulator, `./scripts/sim.sh test-proof StartNumberTests` samt Screenshot der neuen Standardfolge.
Stufe 3: Kein Pfad der Geräteliste berührt (`Shared/Models`, `Shared/Services`, `LooseEnds/App` und `cloudkit/schema.ckdb` stehen nicht in der Liste;
`Shared/Persistence/` bleibt unberührt). Henning bekommt in diesem Schnitt keine Testpunkte.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine neue; **Nachtrag zu ADR-17** (hebt „Als nächstes (manuell sortiert)“ als einzige manuell sortierbare Ansicht auf: seit #1042 ist auch
  „Jetzt“ in eigener Reihenfolge ordenbar, Anker mit Uhrzeit bleiben fest).
- **Rationale:** Die Festlegung „nur ‚Als nächstes‘ ist von Hand sortierbar“ fällt durch Hennings Auftrag #1042 (Entwurf A, 2026-12-05); die Technik folgt
  den bestehenden Mustern (optionales additives Feld wie `nextRank`/`knaeuelAt`, reine Regel in `ViewRules`, keine Revision), es gibt keine neue Abhängigkeit
  und kein Modell.

## Changelog

- 2026-12-05: Initial spec created
- 2026-12-05 (/40-tdd-red): UI-Test zeitunabhängig über feste Uhr `ViewRules.clock()` unter `--ui-testing-now-order`, statt sich nach 23:45 zu überspringen (PO-Hinweis)
