# Context: #1065 (Epic #1064, S1) Eigene Reihenfolge ohne Datum in „Loose ends“ – Regel und Feld

## Request Summary

Henning, 2026-12-12 (Epic #1064): „Implementiere die gleiche Sortiermöglichkeit auch in der Ansicht Lose Enden für alle
Einträge ohne Datum.“ S1 baut das Speicherfeld und die Regel, nach der der Block „ohne Datum“ einen eigenen Platz beachtet.
Ziehen in der Oberfläche folgt in #1066 (iPhone/iPad) und #1067 (Mac).

## Related Files

| File | Relevance |
|------|-----------|
| `Shared/Models/ViewRules.swift:494-547` | `LooseEndsStage` (today, undated, later, parked), `looseEndsStage`, `byPressureThenWeight` (undated → `byUrgencyThenImportance`, Erfassungszeit als letzter Schlüssel) |
| `Shared/Models/ViewRules.swift:389-450` | `tasks(for:)`: `.open`, `.quick` sortieren mit `byPressureThenWeight`; ebenso `tasks(inContext:)`, `tasks(inProject:)` |
| `Shared/Models/ViewRules.swift:54` | `listedByDate`: Teilaufgaben stehen in „Loose ends“ nur mit eigenem Datum, also nie im Block „ohne Datum“ |
| `Shared/Models/TaskItem.swift:35-38` | Vorbild `nowSlot: Double?` (#1044): Lage-Zustand, keine Revision, additiv |
| `Shared/Services/TaskActions.swift` | `complete` (beide Zweige), `park`, `delete`(.removed) löschen `nowSlot`; `moveNext` nummeriert 1…n; `moveNow`/`NowDrop` schreibt nur nötige Schlüssel |
| `Shared/Services/FieldCodec.swift:54` | neue Fälligkeit löscht `nowSlot` (zentrale Stelle jeder Datumsänderung) |
| `cloudkit/schema.ckdb:204` | `CD_nowSlot DOUBLE QUERYABLE SORTABLE`; `scripts/test_cloudkit_schema.py` verlangt jede Modell-Eigenschaft im Schema |
| `LooseEnds/Views/TaskListView.swift:118-124, 373-435` | „Loose ends“ zeigt „Needs a new date“ + `stagedSections` (Köpfe je Block ab zwei Blöcken); „Quick“, Tag- und Projektlisten nutzen dieselben Blöcke |
| `Shared/Services/TranscriptCodec.swift:68` | Abschrift `views.open` = Ids in der Folge von `ViewRules.tasks(for: .open)` |
| `server/src/mcp.ts:60-64` | `get_view(open)` gibt die Zeilen in genau dieser Id-Folge aus → Claude sieht eine neue Folge ohne eigenen Schnitt |
| `LooseEndsTests/PressureOrderTests.swift` | bestehende Tests der Blockordnung, müssen grün bleiben |
| `docs/specs/feat-1042-s1-jetzt-reihenfolge.md`, `docs/context/feat-1042-jetzt-sortierbar.md` | Vorbild-Spec und Entwurfsablauf (#1044) |

## Existing Patterns

- **Lage-Feld ohne Revision** (`nextRank`, `nowSlot`): optional `Double`, additiv, keine `RevisedField`, fällt bei Erledigen,
  Parken, Löschen und neuem Datum.
- **Zeilen ohne Platz**: in „Jetzt“ stehen freie Zeilen ohne `nowSlot` hinter den platzierten in der bisherigen Folge
  (`ViewRules.now`, Zeile 236).
- **Eigenschaftstests** mit festem Startwert (#1045, CLAUDE.md „Generisch prüfen“): `NowOrderTests`.
- **UI-Testsaat** über Startargument (`--ui-testing-now-order` in `LooseEndsApp.swift:184`).

## Dependencies

- Upstream: `TaskItem`, `looseEndsStage`, `byUrgencyThenImportance`, `FieldCodec.apply(.dueDate)`, `TaskActions`.
- Downstream: alle Listen mit den Blöcken (Loose ends, Quick, Tag, Projekt), Abschrift `views.open`, Widgets lesen
  `.open` nicht (nur „Jetzt“). CloudKit-Schema (Production nach Merge, Hennings Anmeldung).

## Offene Produktfragen (Epic #1064, für die Analyse)

1. Wo steht eine Aufgabe ohne Platz (neu erfasst, nie gezogen): vor, hinter oder zwischen den platzierten?
2. Gilt der Platz nur in „Loose ends“ oder auch in „Quick“, Tag- und Projektlisten?
3. Fällt der Platz bei Datum, Parken, Erledigen?
4. Claude: Befund oben — die Folge geht ohne eigenen Schnitt an Claude, weil `views.open` die App-Folge trägt.

## Risks & Considerations

- **Modelländerung**: neues CloudKit-Feld, nur additiv; vor TestFlight Deploy nach Production (Hennings Passkey).
- **Ältere Builds** ignorieren das Feld; Geräte mit altem Stand ordnen weiter nach Dringlichkeit (harmlos).
- **Teilmengen**: ein gemeinsames Feld ergibt in Teil-Listen (Tag, Quick) die gleiche relative Folge; Ziehen in einer
  Teil-Liste müsste Schlüssel zwischen Nachbarn der Teilmenge wählen (S2-Frage).
- **Abschrift**: die Reihenfolge von `views.open` ändert sich sichtbar für Claude, Vertrag unverändert.
- `stagedSections` und die Blockköpfe bleiben unberührt; nur die Folge innerhalb von „ohne Datum“ ändert sich.

## Analysis

**Type:** Feature (S1 von Epic #1064; Vorbild #1044).

### Befunde
- Der Block „ohne Datum“ wird nur in `ViewRules.byPressureThenWeight` (`case .undated`) sortiert. Dieselbe Regel ordnet
  „Loose ends“, „Quick“, Tag- und Projektlisten (`tasks(for:)`, `tasks(inContext:)`, `tasks(inProject:)`); die rechte
  Spalte der Startseite zeigt `prefix(3)` von „Quick“ → eine geänderte Folge ändert dort die drei sichtbaren Aufgaben.
- Claude: `TranscriptCodec` schreibt `views.open` in der Folge von `tasks(for: .open)`, der Dienst gibt sie unverändert
  aus (`server/src/mcp.ts` `viewRows`) → Claude sieht die neue Folge ohne eigenen Schnitt (Epic-Frage 4 erledigt).
- Unberührt: Uhr, Widgets, „Jetzt“, „Als Nächstes“, Zählungen; `CarryReminders` sortiert neu nach Alter.
- Teilaufgaben stehen in „Loose ends“ nur mit eigenem Datum (`listedByDate`) → nie im Block „ohne Datum“.

### Varianten (Plan-Agent, Zahlen geschätzt)
| | **V1 neues Feld, ohne Platz unten** | V2 neues Feld, ohne Platz oben | V3 verzahnt (virtueller Schlüssel) | V4 `nowSlot`/`nextRank` wiederverwenden |
|---|---|---|---|---|
| App-Dateien | 5 (TaskItem, schema.ckdb, ViewRules, TaskActions, FieldCodec) | 5 | 5 | 4 |
| App-LoC | ~25 | ~25 | ~60+ | ~15 |
| Schema | 1 Feld | 1 Feld | 1 Feld | 0 |
| Risiko | Neues sinkt unter die geordneten (wie „Jetzt“) | eigene Folge rutscht bei jeder Erfassung nach unten; anders als „Jetzt“ | Schlüssel instabil in Teilmengen, strikte Ordnung schwer zu belegen | `nowSlot` würde „Jetzt“ verfälschen, `nextRank` zieht die Aufgabe nach „Als Nächstes“ → verworfen |

**Empfehlung V1** mit einem gemeinsamen Schlüssel für alle vier Listen. Alternative: V2 (fiele die #1044-Festlegung
„ohne Platz ans Ende“ für diese Liste). Regel im Zweig `.undated`: beide mit Platz → nach Platz, Gleichstand →
`byUrgencyThenImportance`; nur einer → der mit Platz zuerst; keiner → `byUrgencyThenImportance` (lexikografisch, strikt
schwache Ordnung). Feld z. B. `looseSlot: Double?` (Lage, keine Revision, additiv `CD_looseSlot DOUBLE QUERYABLE SORTABLE`).
Fällt bei Erledigen (beide Zweige), Parken, Löschen/Herauslösen und neuem Datum (`FieldCodec` `.dueDate`) — dieselben
Stellen wie `nowSlot`. Datum wieder weg → steht wie neu (ohne Platz).

### Tests
Eigenschaftstest mit festem Startwert (neue Datei nach `NowOrderTests`): Permutation, platzierte zuerst und aufsteigend,
unplatzierte in alter Gewichtsfolge, Unabhängigkeit von der Eingabefolge, Blöcke heute/später/geparkt unverändert,
Strenge (`comparatorIsStrict` erweitern). Dazu Tests fürs Wegfallen. S1 hat keine Oberfläche: ohne Schreiber eines
Platzes ändert sich sichtbar nichts (UI-Testsaat erst in S2).

### Entwurf
`docs/artifacts/feat-1065-loose-ends-ordnung/entwurf.html` + `entwurf-{light,dark}.png`, Heute-Bilder aus dem Simulator
`heute-{light,dark}.png`. A Halten und ziehen (wie #1042 A, Empfehlung), B Ordnen-Knopf mit Griffen; Frage neue Aufgabe
unten/oben.

### Open Questions (PO)
1. Neue Aufgabe ohne Platz: unten (Empfehlung) oder oben?
2. Gilt die Reihenfolge auch in „Quick“, Tag- und Projektlisten (Empfehlung: ja, eine Reihenfolge überall)?
3. Platz fällt bei Datum, Parken, Erledigen (Empfehlung: ja, wie „Jetzt“).
4. Entwurf A oder B.

### Risiken
Modelländerung → nach Merge Schema-Deploy nach Production (Hennings Anmeldung), dann TestFlight. Ältere Builds ignorieren
das Feld (harmlos). LoC klein, keine Teilung nötig.

### PO-Entscheidungen (Henning, 2026-12-12)
Entwurf A · Halten und ziehen (B verworfen); neue Aufgabe ohne Platz unten; Reihenfolge überall gleich (Lose Enden, Quick, Tags, Projekte); Platz fällt bei Datum, Parken, Erledigen, Löschen. → V1. Issue-Kommentar mit Wortlaut.
