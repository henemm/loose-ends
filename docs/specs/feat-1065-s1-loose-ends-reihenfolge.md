---
entity_id: feat-1065-s1-loose-ends-reihenfolge
type: feature
created: 2026-12-12
updated: 2026-12-12
status: draft
workflow: feat-1065-loose-ends-ordnung
---

# Spec: #1065 (Epic #1064, Schnitt S1) Eigene Reihenfolge ohne Datum in „Loose ends“ — Regel und Feld

## Approval

- [ ] Approved

Grundlage: Epic #1064, Entwurf A „Halten und ziehen“ und die Entscheidungen von Henning vom 2026-12-12 (Variante V1; Kontext,
Varianten und PO-Entscheidungen: `docs/context/feat-1065-loose-ends-ordnung.md`; Entwurfsseite
`docs/artifacts/feat-1065-loose-ends-ordnung/entwurf.html`, Issue-Kommentare in #1064/#1065). Dieser Schnitt baut **nur die Regel und das
Feld**. Das Ziehen in der Oberfläche ist #1066 (iPhone/iPad) und #1067 (Mac). **Keine neue Bedienung, kein neuer sichtbarer Text** in S1; es
gibt außer Tests keinen Schreiber des Platzes, sichtbar ändert sich daher nichts (siehe Abnahme).

## Purpose

Henning (#1064): Aufgaben **ohne Datum** in „Loose ends“ sollen sich wie in „Jetzt“ in eine eigene Reihenfolge bringen lassen, die bleibt.
S1 legt dafür das Speicherfeld `looseSlot` an und bringt der Ordnung `ViewRules.byPressureThenWeight` bei, im Block „ohne Datum“ einen
gesetzten Platz vor der Gewichtung zu beachten. Wer noch nie etwas verschoben hat, sieht die Folge unverändert; wer einen Platz hat, steht
vor den Aufgaben ohne Platz, aufsteigend nach Platz.

**Rein regelbasiert, kein Modell.** Sortieren nach einer Zahl ist die einfachste Regel; ein Modell wäre hier kein Gewinn.

## Source

- **File:** `Shared/Models/ViewRules.swift`
- **Identifier:** `ViewRules.byPressureThenWeight(now:calendar:)`, Zweig `case .undated`
- **Feld:** `Shared/Models/TaskItem.swift` `var looseSlot: Double?`, `cloudkit/schema.ckdb` `CD_looseSlot DOUBLE QUERYABLE SORTABLE`

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `ViewRules.byPressureThenWeight`, `looseEndsStage`, `LooseEndsStage` (#545, #657) | module | Blöcke heute/ohne Datum/später/geparkt bleiben; nur die Folge im Block „ohne Datum“ ändert sich |
| `ViewRules.byUrgencyThenImportance` | module | Rückfall bei Gleichstand des Platzes und für Aufgaben ohne Platz (bisherige Folge) |
| `ViewRules.tasks(for:)` (`.open`, `.quick`), `tasks(inContext:)`, `tasks(inProject:)` | module | Vier Aufrufer der Ordnung; Menge jeder Liste bleibt, nur die Folge im Block „ohne Datum“ ändert sich |
| `TranscriptCodec` (`views.open`), `server/src/mcp.ts` (`get_view`) | module | Abschrift trägt die Id-Folge von `tasks(for: .open)` ohne eigenen Schnitt; Server und Vertrag unverändert |
| `TaskActions.complete/park/delete` | module | Löschen des Platzes, dieselben Stellen wie `nowSlot` |
| `FieldCodec.apply(.dueDate)` | module | Zentrale Stelle jeder Datumsänderung, löscht den Platz an derselben Stelle wie `nowSlot` |
| `TaskItem.nowSlot` (#1044) | field | Vorbild: Lage-Zustand, keine Revision, additiv; bleibt unberührt |
| `cloudkit/schema.ckdb`, `scripts/test_cloudkit_schema.py` | schema | Neues Feld additiv, Test hält Modell und Schema gleich |
| `docs/specs/feat-1042-s1-jetzt-reihenfolge.md` | spec | Vorgänger gleicher Art |

## Scope

### Affected Files

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `Shared/Models/TaskItem.swift` | MODIFY: `var looseSlot: Double?` samt Kommentar | 4 |
| `cloudkit/schema.ckdb` | MODIFY: Zeile `CD_looseSlot DOUBLE QUERYABLE SORTABLE` (kein Swift) | 1 |
| `Shared/Models/ViewRules.swift` | MODIFY: Zweig `.undated` von `byPressureThenWeight` beachtet `looseSlot` | 12 |
| `Shared/Services/TaskActions.swift` | MODIFY: `looseSlot = nil` in `complete` (beide Zweige), `park`, `delete` (`.removed`) | 6 |
| `Shared/Services/FieldCodec.swift` | MODIFY: `looseSlot = nil` in `case .dueDate` | 1 |
| `LooseEndsTests/LooseOrderTests.swift` | CREATE: Eigenschaftstests nach Muster `NowOrderTests`, Tests fürs Wegfallen | zählt nicht |
| `LooseEndsTests/PressureOrderTests.swift` | unverändert (muss grün bleiben); `comparatorIsStrict` wird nicht verändert, Strenge mit Platz steht in `LooseOrderTests` | zählt nicht |

### Estimated Changes

- Dateien: 5 App-Dateien (`TaskItem`, `schema.ckdb`, `ViewRules`, `TaskActions`, `FieldCodec`), innerhalb der Grenze von 4–5.
- LoC: etwa +25 bis +40 App-Code (Grenze 250). Ein Schnitt, ein Workflow. `Shared/Persistence/` wird nicht berührt.

## Implementation Details

### Feld

`TaskItem.looseSlot: Double?`: der Platz, den der Nutzer einer Aufgabe im Block „ohne Datum“ gegeben hat. Die Regel verlangt keinen
Bereich; sie sortiert jeden endlichen Wert (die Wahl der Zahl beim Ziehen gehört zu #1066/#1067). Additiv und optional, also ohne Migration;
Standard nil. **Keine Revision** für das Feld: wie `nextRank` und `nowSlot` ist es ein Lage-Zustand, kein Inhalt einer Aufgabe.
`RevisedField` und `FieldCodec.encode` bleiben unberührt; `scripts/test_cloudkit_schema.py` braucht nur die Schema-Zeile.

### Regel (`byPressureThenWeight`, Zweig `.undated`)

Allgemein: Im Block „ohne Datum“ steht eine Aufgabe mit Platz vor jeder ohne Platz; Aufgaben mit Platz stehen nach Platz aufsteigend; wo der
Platz fehlt oder gleich ist, entscheidet wie bisher `byUrgencyThenImportance` (samt Erfassungszeit als letztem Schlüssel).

1. Beide mit `looseSlot`: kleinerer Platz zuerst; bei gleichem Platz `byUrgencyThenImportance`.
2. Nur eine mit `looseSlot`: sie steht zuerst.
3. Keine mit `looseSlot`: `byUrgencyThenImportance`, also die Folge von heute.

Das ist ein lexikografischer Schlüssel (hat Platz, Platz, Dringlichkeit, Wichtigkeit, Erfassungszeit) und damit eine strikt schwache Ordnung.
Die Stufen `.today`, `.later` und `.parked` und der Vergleich zwischen den Stufen bleiben **unverändert**; ein `looseSlot` an einer Aufgabe, die
nicht im Block „ohne Datum“ steht, bewirkt nichts. Die Menge jeder Liste (Mitgliedschaft, Zählungen, Blockköpfe in `stagedSections`) bleibt
gleich.

### Wo die Regel wirkt

Dieselbe Ordnung ordnet „Loose ends“, „Quick“, die Tagesliste (Kontext) und die Projektliste; die rechte Spalte der Startseite zeigt die ersten
drei Zeilen von „Quick“ und ändert sich damit mit. Die Abschrift `views.open` trägt die Id-Folge von `tasks(for: .open)`, Claude sieht also
dieselbe Folge wie die App ohne eigenen Schnitt; Vertrag und Server bleiben unverändert. Unberührt sind Uhr, Widgets, „Jetzt“, „Als Nächstes“
und Zählungen. Teilaufgaben stehen in „Loose ends“ nur mit eigenem Datum (`listedByDate`), nie im Block „ohne Datum“.

### Wo der Platz fällt

Der Platz fällt (wird nil) bei neuem oder geändertem Datum, Parken, Erledigen (Wiederholung, die weiterrollt, und Erledigt) und Löschen mit
Herauslösen der Teilaufgaben (`.removed`; ohne Teilaufgaben verschwindet die Zeile ganz). Es sind **dieselben Stellen wie bei `nowSlot`**:

- `FieldCodec.apply`, Fall `.dueDate`: jede Datumsänderung läuft über `RevisionService.set(.dueDate, …)` und damit hierher; ein unveränderter Wert
  ruft `apply` nicht auf und lässt den Platz stehen.
- `TaskActions.complete` (beide Zweige), `park`, `delete`.

Fällt das Datum wieder weg, steht die Aufgabe ohne Platz im Block (unten, wie neu). Bekannte Ränder wie bei `nowSlot` bleiben: direkte Datumsschreiber
ohne `FieldCodec` (etwa „Neu analysieren“ bei fehlendem Datum) löschen den Platz nicht; dort ist er meist ohnehin nil. Ein Platz an einer datierten
Aufgabe (zum Beispiel von einem älteren Gerät) hat ohne Block „ohne Datum“ keine Wirkung.

### Sichtbare Folge

In S1 schreibt nichts außer Tests einen Platz; ohne Platz ist die Folge exakt die bisherige. Sichtbar ändert sich nichts, auch nicht für Claude.
Ältere Builds ignorieren das Feld und ordnen weiter nach Dringlichkeit (harmlos).

## Alternativen

- **V2, neues Feld, ohne Platz oben:** Aufgaben ohne Platz stünden vor den geordneten. Das kippte die Festlegung aus #1044 „ohne Platz ans Ende“ und
  ließe die eigene Folge bei jeder Erfassung nach unten rutschen; verworfen (PO: neue Aufgabe unten).
- **V3, verzahnt über einen virtuellen Schlüssel:** instabiler Schlüssel in Teilmengen (Quick, Tag, Projekt), strikte Ordnung schwer zu belegen,
  etwa 60 LoC; verworfen.
- **V4, `nowSlot` oder `nextRank` wiederverwenden:** `nowSlot` verfälschte „Jetzt“, `nextRank` zöge die Aufgabe nach „Als Nächstes“ (ADR-17, #509);
  verworfen.
- **Reihenfolge nur in „Loose ends“:** verworfen; PO-Entscheidung: eine Reihenfolge überall, wo die Ordnung wirkt.

## Test Plan

### Automated Tests (TDD RED)

Neue Datei `LooseEndsTests/LooseOrderTests.swift` (feste Uhr und Kalender wie `PressureOrderTests`; Eigenschaftstests mit festem Startwert nach Muster
`NowOrderTests`, Generator nach dem Muster `Seeded: RandomNumberGenerator` aus `NowMoveTests` mit festem Startwert):

- [ ] GIVEN zufällige Listen aus Aufgaben ohne Datum, teils mit `looseSlot`, teils ohne (fester Startwert, viele Durchläufe) WHEN sortiert mit
  `byPressureThenWeight` THEN die Ausgabe ist eine Permutation der Eingabe (nichts verloren, nichts doppelt).
- [ ] GIVEN dieselben Listen WHEN sortiert THEN alle Aufgaben mit Platz stehen vor allen ohne Platz, und die mit Platz stehen nach Platz aufsteigend;
  bei gleichem Platz entscheidet `byUrgencyThenImportance`.
- [ ] GIVEN dieselben Listen WHEN sortiert THEN die Aufgaben ohne Platz stehen in der Folge von `byUrgencyThenImportance`, also wie ohne die Änderung.
- [ ] GIVEN dieselbe Menge in mehreren zufälligen Eingabefolgen WHEN sortiert THEN die Ausgabe ist immer dieselbe (Unabhängigkeit von der Eingabefolge).
- [ ] GIVEN gemischte Listen mit heute fälligen, späteren, geparkten und undatierten Aufgaben, auch mit `looseSlot` an Aufgaben außerhalb des
  Blocks WHEN sortiert THEN die Blockfolge heute, ohne Datum, später, geparkt gilt, und die Folge in heute, später und geparkt ist unverändert gegenüber
  derselben Menge ohne `looseSlot`.
- [ ] GIVEN eine Menge von Aufgaben mit und ohne Platz WHEN `order(a, a)` und `order(a, b)` gegen `order(b, a)` für alle Paare THEN nie beide Richtungen
  wahr, keine Aufgabe vor sich selbst, und Gleichheit ist transitiv (Strenge, Muster `PressureOrderTests.comparatorIsStrict`).
- [ ] GIVEN Aufgaben mit Platz WHEN `ViewRules.tasks(for: .open)`, `.quick`, `tasks(inContext:)`, `tasks(inProject:)` THEN jede Liste enthält dieselbe
  Menge wie ohne Platz und zeigt den Block „ohne Datum“ nach der Regel.
- [ ] GIVEN eine Aufgabe mit `looseSlot` WHEN `TaskActions.complete` THEN `looseSlot` ist nil; dasselbe für eine Wiederholung, die weiterrollt (Status
  bleibt `active`).
- [ ] GIVEN eine Aufgabe mit `looseSlot` WHEN `TaskActions.park` THEN nil; WHEN `TaskActions.delete` einer Aufgabe mit Teilaufgaben THEN nil.
- [ ] GIVEN eine Aufgabe mit `looseSlot` WHEN ein neues Datum über `RevisionService.set(.dueDate)` gesetzt wird THEN nil; WHEN dasselbe Datum erneut
  gesetzt wird THEN der Platz bleibt; WHEN das Datum wieder entfernt wird THEN die Aufgabe steht ohne Platz.
- [ ] GIVEN `TranscriptCodec.transcript` für undatierte Aufgaben mit Plätzen WHEN gebaut THEN `views.open` trägt die Folge von `tasks(for: .open)`
  (Platz zuerst, aufsteigend).
- [ ] `scripts/test_cloudkit_schema.py`: GIVEN `looseSlot` im Modell WHEN Test THEN `CD_looseSlot` steht im Schema (erst rot ohne Schema-Zeile).

Bestehende Tests (`PressureOrderTests` samt `comparatorIsStrict`, `TranscriptCodecTests`, `NowOrderTests`) laufen unverändert grün; sie setzen
`looseSlot` nie und bleiben damit in der alten Folge.

## Acceptance Criteria

- **AC-1:** `TaskItem` hat `looseSlot: Double?` (Standard nil), `cloudkit/schema.ckdb` hat `CD_looseSlot DOUBLE QUERYABLE SORTABLE`;
  `scripts/test_cloudkit_schema.py` ist grün. Test: Skript-Test, `LooseOrderTests`.
- **AC-2:** Im Block „ohne Datum“ stehen Aufgaben mit Platz vor denen ohne Platz und nach Platz aufsteigend; bei gleichem Platz entscheidet
  `byUrgencyThenImportance`. Test: `LooseOrderTests` (Eigenschaftstest).
- **AC-3:** Aufgaben ohne Platz stehen in der bisherigen Folge von `byUrgencyThenImportance`; ohne jeden Platz ist die ganze Liste identisch zu heute.
  Test: `LooseOrderTests`, bestehende `PressureOrderTests`.
- **AC-4:** Die Ordnung ist eine strikt schwache Ordnung und unabhängig von der Eingabefolge; die Ausgabe ist eine Permutation der Eingabe.
  Test: `LooseOrderTests` (Strenge, Eingabefolge, Permutation).
- **AC-5:** Die Blöcke heute, später und geparkt und die Menge jeder Liste sind unverändert; die Blockfolge heute, ohne Datum, später, geparkt gilt
  weiter. Test: `LooseOrderTests`, bestehende `PressureOrderTests`.
- **AC-6:** Die Regel wirkt in „Loose ends“, „Quick“ (damit in den drei Zeilen der Startseite), Tag- und Projektlisten; die Abschrift `views.open` trägt
  dieselbe Folge, Server und Vertrag bleiben unverändert. Test: `LooseOrderTests` (vier Listen, `TranscriptCodec`).
- **AC-7:** `looseSlot` wird nil bei Erledigen (auch weiterrollende Wiederholung), Parken, Löschen mit Teilaufgaben und jeder Änderung des Datums über
  `FieldCodec`; ein unveränderter Datumswert lässt ihn stehen; ohne Datum steht die Aufgabe ohne Platz. Test: `LooseOrderTests`.
- **AC-8:** Keine neue Oberfläche, kein neuer sichtbarer Text, kein neues Katalogwort; `scripts/test_catalog_languages.py` bleibt grün und
  `Shared/Persistence/` ist nicht berührt. Test: Skript-Test in der CI, Durchsicht des Diffs.

## Definition of Done

- [ ] Alle ACs belegt; `LooseOrderTests`, `PressureOrderTests`, bestehende Unit-Tests und der volle Unit-Lauf grün; `scripts/test_cloudkit_schema.py` grün
- [ ] PR mit `Closes #1065`, CI grün, gemergt
- [ ] **CloudKit-Feld nach Production (DoD, nicht AC):** Modelländerung in `Shared/Models` und `cloudkit/schema.ckdb`. Nach dem Merge läuft der Schema-Import
  (`cloudkit-schema.yml`), danach Deploy `CD_looseSlot` nach Production in der CloudKit-Konsole (Claude öffnet die Seite, Henning meldet sich nur an,
  Claude prüft die Änderung: nur ein Zusatz, und deployt); `schema-check` des TestFlight-Laufs bricht sonst ab. Mit #1066 bündeln, damit Henning nur
  einmal gebraucht wird.

## Abnahme

Stufe 1: `LooseOrderTests`, `PressureOrderTests`, voller Unit-Lauf, Schema-Test. Stufe 2: S1 hat keine Oberfläche und keinen Schreiber des Platzes außer
Tests; sichtbar ändert sich nichts, ein Simulator-Beleg hätte kein Bild, das sich vom heutigen unterscheidet. Die Stufe entfällt mit dieser
Begründung; der Beleg der Oberfläche folgt in #1066 samt UI-Testsaat. Stufe 3: Kein Pfad der Geräteliste berührt (`Shared/Models`, `Shared/Services`
und `cloudkit/schema.ckdb`; `Shared/Persistence/` bleibt unberührt). Henning bekommt in diesem Schnitt keine Testpunkte.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine neue; **Nachtrag zu ADR-17** (nach dem Nachtrag von #1042: auch der Block „ohne Datum“ in „Loose ends“ ist seit #1064 in eigener
  Reihenfolge ordenbar; Aufgaben ohne Platz stehen unten, Blöcke und Mengen bleiben).
- **Rationale:** Die Festlegung „nur ‚Als nächstes‘ (und seit #1042 ‚Jetzt‘) ist von Hand sortierbar“ fällt durch Hennings Auftrag #1064; die Technik folgt
  den bestehenden Mustern (optionales additives Feld wie `nextRank`/`nowSlot`, reine Regel in `ViewRules`, keine Revision), es gibt keine neue Abhängigkeit
  und kein Modell. Variante V2 (ohne Platz oben) würde die Festlegung „ohne Platz ans Ende“ aus #1044 kippen und V4 (`nowSlot` wiederverwenden)
  „Jetzt“ verfälschen; beide verworfen.

## Changelog

- 2026-12-12: Initial spec created
