---
entity_id: feat-1042-s3-jetzt-an-claude
type: feature
created: 2026-12-06
updated: 2026-12-06
status: draft
workflow: feat-1046-jetzt-an-claude
---

# Spec: #1046 (Epic #1042, Schnitt S3) Eigene „Jetzt“-Reihenfolge an Claude

## Approval

- [ ] Approved

Grundlage: `docs/context/feat-1046-jetzt-an-claude.md` (Befund mit Fundstellen, Variante A, verworfene Varianten B bis E). Vorgänger:
`docs/specs/feat-1042-s1-jetzt-reihenfolge.md` (Feld `nowSlot`, `NowTasks.all` als gemischte Folge; dort als Abweichung bis S3 festgehalten, AC-9).
**Keine sichtbare App-Änderung, kein neuer Text, keine neue Bedienung.**

## Purpose

Seit #1044/#1045 zeigt die App „Jetzt“ in eigener Folge (Anker und gezogene Zeilen gemischt, `ViewRules.now(...).all`). Die Abschrift für Claude
gibt nur die drei Gruppen `today`, `lined`, `waiting` weiter, und der Dienst setzt sie als Knäuel, today, lined, waiting zusammen. Nach einem Ziehen über
Gruppengrenzen liest Claude eine andere Folge als die App. Dieser Schnitt gibt die Folge der App als eigene Liste `now.order` mit, und der Dienst liest
sie. Regelbasiert, kein Modell: die App reicht ihre fertige Liste durch, der Dienst rechnet nie nach.

## Source

- **File:** `Shared/Services/TranscriptCodec.swift`, `server/src/mcp.ts`
- **Identifier:** `Transcript.Now`, `transcript(of:now:calendar:)`, `nowRows(doc)`, `checkTranscript`

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `ViewRules.now(...).all` (#1044) | module | Quelle der Folge (Zeilen unter dem Knäuel, in App-Folge) |
| `checkTranscript`/`shape` in `server/src/transcripts.ts` | module | lehnt unbekannte Schlüssel ab; `now.order` muss dort erlaubt sein |
| `views` (#621) | Muster | optionales Vertragsfeld ohne Versionssprung, App liefert, Dienst rechnet nicht nach |
| `app-ui.ts` (Randmarke aus `group`) | module | braucht weiter `group` je Zeile |
| `docs/reference/claude-abschrift-vertrag.md` | doc | Vertrag Version 1, festes Beispiel wird von `TranscriptCodecTests` (AC-10) wörtlich geprüft |
| `scripts/deploy-loose-ends.sh` (`henemm-infra`), `rennwienix` | ops | Dienst-Rollout vor dem App-Bau |

## Scope

### Affected Files

| Datei | Change | ~LoC App/Dienst |
|---|---|---|
| `Shared/Services/TranscriptCodec.swift` | MODIFY: `Transcript.Now.order: [UUID]?`, gefüllt mit `rows.all.map(\.id)`; nil lässt den Schlüssel weg | 3 |
| `server/src/transcripts.ts` | MODIFY: Typ `now.order?: string[]`, Formprüfung (Liste von ids, gleiche Id-Prüfung wie bei den anderen Listen) | 3 |
| `server/src/mcp.ts` | MODIFY: `nowRows` folgt `order`, wenn vorhanden | 12 |
| `docs/reference/claude-abschrift-vertrag.md` | MODIFY: ein Satz zu `order`; festes Beispiel bleibt unverändert | Doku |
| `LooseEndsTests/TranscriptCodecTests.swift` (oder `TranscriptOrderTests.swift`), `server/test/mcp.test.ts`, `server/test/transcripts.test.ts` | MODIFY/CREATE | zählt nicht |

### Estimated Changes

- Dateien: 3 Code-Dateien plus Vertragsdoku, Tests getrennt (innerhalb 4–5).
- LoC: etwa +20 App-/Dienst-Code (Grenze 250).

## Implementation Details

**App.** `Transcript.Now` bekommt `order: [UUID]?`, gesetzt aus den ids von `ViewRules.now(...).all` (die Zeilen unter dem Knäuel in der Folge der App).
Der Knäuel bleibt eigenes Feld `knaeuel` und steht nie in `order`. `today`, `lined`, `waiting` bleiben unverändert (Randmarke `group`, Rückfall für ältere
Dienststände). Vertragsversion bleibt 1. Ein nil-Wert lässt den Schlüssel weg (optional codiert wie `views`), damit das feste Beispiel im Vertrag
byte-gleich bleibt (bestehender AC-10-Test).

**Dienst, Formprüfung.** `checkTranscript` akzeptiert optional `now.order` als Liste von ids mit derselben Id-Prüfung wie die übrigen Listen. Alles andere
darin (kein Array, Nicht-Zeichenkette, ungültige id) wird wie andere fehlerhafte Felder abgelehnt. **Keine Permutationsprüfung:** der Dienst vertraut der App
wie bei `nowCount` und `views`.

**Dienst, `nowRows`** (genutzt von `get_now` und `get_view` mit `now`). Ohne `order`: Verhalten exakt wie heute. Mit `order`:
1. Knäuel zuerst (falls gesetzt, `group: "knaeuel"`).
2. Dann die ids aus `order` in dieser Folge, Doppelte verworfen (die erste gilt); eine id, die auch der Knäuel ist, wird verworfen.
3. Dann die ids der Gruppen `today`, `lined`, `waiting`, die in `order` fehlen, in Gruppenfolge angehängt (keine Zeile geht verloren).
4. `group` je Zeile wird aus den Gruppenlisten nachgeschlagen. Steht eine id in keiner Gruppe, hat die Zeile **kein `group`** (Wert fehlt), und die Randmarke im
   Fenster (`app-ui.ts`) ist leer. Entscheidung: nichts erfinden, kein Raten einer Gruppe.
Zeilen ohne Aufgabe in `tasks` bleiben wie heute `{ id, group }` (bzw. `{ id }`).

`get_task` („steht in now“) bleibt unverändert: dort zählt die Menge, nicht die Folge.

**Vertragsdoku.** Ein Satz: `now.order` (optional) listet die Zeilen von „Jetzt“ unter dem Knäuel in der Folge der App; fehlt er, gilt die Gruppenfolge
today, lined, waiting. Das feste Beispiel bleibt unverändert.

**Auslieferung (Reihenfolge ist Teil der Spec).** `shape` lehnt unbekannte Schlüssel ab: eine neue App gegen den alten Dienst bekäme 400 auf
`/app/transcript`, die Abschrift fehlte. Deshalb Dienst zuerst, dann TestFlight-Bau mit dem App-Teil. Ältere Apps ohne `order` laufen gegen den neuen
Dienst unverändert (Rückfall). Verworfen: Lockerung von `shape` für unbekannte Schlüssel (schwächt die Strenge aller Felder, Datenschutzprüfung #625).

## Alternativen

- B `views.now`: zweiter Ort für dieselbe Ansicht, `now` ist schon Pflichtfeld. C Gruppen durch `order` und Gruppenkarte ersetzen: bricht das feste Beispiel und
  den Rückfall alter Apps (kippte die Gruppen des Vertrags Version 1). D Vertrag Version 2: zwei Versionen parallel ohne Mehrwert. E `shape` lockern: siehe oben.
  Keine ADR fällt. Details: Kontextdatei.

## Test Plan

### Automated Tests (TDD RED)

- [ ] GIVEN Aufgaben mit Slots, die die Folge über Gruppengrenzen mischen WHEN `transcript(...)` THEN `now.order` ist die Liste der ids von `ViewRules.now(...).all` und `today/lined/waiting` haben Inhalt und Folge wie vorher.
- [ ] GIVEN ein Knäuel WHEN `transcript(...)` THEN `knaeuel` ist gesetzt und seine id steht nicht in `order`.
- [ ] GIVEN das feste Beispiel des Vertrags (Fixture ohne gesetztes `order`) WHEN codiert THEN der Schlüssel `order` fehlt und das Ergebnis ist byte-gleich zum Beispiel (bestehender AC-10-Test bleibt grün).
- [ ] GIVEN `now.order` mit gültigen ids WHEN `checkTranscript` THEN angenommen; GIVEN `order` kein Array, ein Element keine gültige id THEN abgelehnt wie andere fehlerhafte Felder.
- [ ] GIVEN eine Abschrift ohne `order` WHEN `get_now` THEN Folge Knäuel, today, lined, waiting wie bisher (Rückfall).
- [ ] GIVEN `order` mit einer Folge, die Gruppen mischt WHEN `get_now` und `get_view` mit `now` THEN die Zeilen stehen Knäuel zuerst, dann in `order`-Folge, jede mit ihrem `group`.
- [ ] GIVEN `order` mit Doppelten und mit Lücken (eine Gruppen-id fehlt) WHEN `get_now` THEN Doppelte nur einmal, die fehlende id am Ende in Gruppenfolge angehängt.
- [ ] GIVEN eine id in `order`, die in keiner Gruppe steht WHEN `get_now` THEN die Zeile hat kein `group`.

### Eigenschaftstests (generisch, nicht am Beispiel)

- [ ] **App:** GIVEN zufällige Aufgabenmengen (fester Startwert, viele Fälle) mit zufälligen `nowSlot`-Werten, Ankern, lined, waiting und Knäuel WHEN `transcript(...)` THEN `transcript.now.order == ViewRules.now(...).all.map(\.id)` in jedem Fall.
- [ ] **Dienst, Gleichheit:** GIVEN dieselben zufälligen Mengen als Abschrift (`order` aus der App-Regel) WHEN `get_now` THEN die Zeilen-ids nach dem Knäuel sind gleich `order`.
- [ ] **Dienst, Permutationen:** GIVEN zufällige Permutationen von `order` und der Gruppen (fester Startwert, viele Fälle, auch Teilmengen und Doppelte) WHEN `get_now` THEN jede id der Gruppen kommt genau einmal vor, und die ids aus `order` stehen in der Folge von `order`.

## Acceptance Criteria

- **AC-1:** `Transcript.Now.order` enthält die ids von `ViewRules.now(...).all` in dieser Folge; der Knäuel steht nicht darin; `today/lined/waiting` unverändert. Test: Codec-Test.
- **AC-2:** Das feste Beispiel in `claude-abschrift-vertrag.md` bleibt byte-gleich (`order` nil lässt den Schlüssel weg), Vertragsversion bleibt 1. Test: bestehender AC-10-Test.
- **AC-3:** `checkTranscript` nimmt `now.order` als Liste gültiger ids an und lehnt jede andere Form ab wie andere fehlerhafte Felder. Test: `transcripts.test.ts`.
- **AC-4:** `get_now` und `get_view` (`now`) liefern mit `order`: Knäuel zuerst, dann `order` ohne Doppelte, dann fehlende Gruppen-ids in Gruppenfolge; ohne `order` exakt wie heute; id in keiner Gruppe: Zeile ohne `group`. Test: `mcp.test.ts`.
- **AC-5:** Eigenschaft App: für zufällige Mengen gilt `transcript.now.order == ViewRules.now(...).all.map(\.id)`; Eigenschaft Dienst: die Zeilen-ids von `get_now` nach dem Knäuel gleich `order`. Test: Eigenschaftstests (fester Startwert).
- **AC-6:** Eigenschaft Permutationen: für zufällige `order`-/Gruppen-Permutationen liefert `get_now` jede Gruppen-id genau einmal und die ids aus `order` in `order`-Folge. Test: Dienst-Eigenschaftstest.
- **AC-7:** `get_task` („steht in now“) ist unverändert. Test: bestehende Tests grün.
- **AC-8:** Der Vertrag nennt `now.order` in einem Satz; das Beispiel steht unverändert. Test: Durchsicht im PR.
- **AC-9:** Rollout: der Dienst mit `order` läuft auf `rennwienix`, **bevor** ein TestFlight-Bau mit dem App-Teil entsteht (Deploy mit `scripts/deploy-loose-ends.sh` in `henemm-infra` bei festem `LE_COMMIT`). Beleg: `/health` 200 nach dem Deploy und eine `get_now`-Antwort (Form der Zeilen, nur Form, keine Aufgabentexte) nach einer Abschrift mit `order`.

## Definition of Done

- [ ] Alle ACs belegt; Server-Tests (`./server/scripts/test-local.sh`) und voller Unit-Lauf grün; PR mit `Closes #1046`, CI grün, gemergt
- [ ] Dienst auf `rennwienix` ausgerollt (AC-9) vor jedem TestFlight-Bau mit dem App-Teil; Beleg im Issue
- [ ] Doku: Vertrag (AC-8), `CLAUDE.md` bei `TranscriptCodec` ein Satz zu `order`

## Abnahme

Stufe 1: Unit- und Dienst-Tests samt Eigenschaftstests. Stufe 2: Unit-Tests im Simulator (`./scripts/sim.sh unit`); keine sichtbare App-Änderung, daher kein
UI-Test über die Unit-Tests hinaus. Stufe 3: Kein Pfad der Geräteliste berührt (`Shared/Services`, `server/`, Doku). Henning bekommt keine Testpunkte.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Optionales additives Vertragsfeld nach dem Muster von `views` (#621), Vertrag Version 1 bleibt; keine neue Abhängigkeit, kein Modell. Kein bestehendes ADR fällt (Variante C, die die Gruppen kippen würde, ist verworfen).

## Changelog

- 2026-12-06: Initial spec created
