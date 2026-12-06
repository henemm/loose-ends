# Context: #1046 — Eigene „Jetzt“-Reihenfolge an Claude (Epic #1042 S3)

## Request Summary
Seit #1044 (Feld `nowSlot`, Regel `ViewRules.mix`) und #1045 (Ziehen auf iPhone/iPad) hat „Jetzt“ eine eigene
Reihenfolge: Anker (heute fällig mit Uhrzeit) und Zeilen mit `nowSlot` gemischt nach Minute des Tages, dann die Zeilen
ohne Platz. Die Abschrift an Claude gibt „Jetzt“ aber weiter nur in den drei Gruppen `today`, `lined`, `waiting` weiter,
und der Dienst setzt sie als Knäuel + today + lined + waiting zusammen. Nach einem Ziehen über Gruppengrenzen liest
Claude damit eine andere Folge als die App zeigt. Ziel: Claude liest „Jetzt“ in genau der Folge der App.

## Befund (Root Cause, belegt)
- `Shared/Services/TranscriptCodec.swift:49-60` baut `now` aus `rows.today/lined/waiting`, nie aus `rows.all`
  (`ViewRules.swift:207-209`, `NowTasks.all` = gemischte Folge seit #1044).
- `server/src/mcp.ts:21-33` `nowRows` verkettet die Gruppen; `get_now` und `get_view now` (über `viewRows`) lesen das.
- `server/src/mcp.ts:282` (`get_task` „steht in now“) verkettet ebenso — Menge, nicht Folge, daher nicht betroffen.

## Related Files
- `Shared/Services/TranscriptCodec.swift` — `Transcript.Now`, `transcript(of:now:calendar:)`
- `Shared/Models/ViewRules.swift:167-225` — `NowTasks.all`, `mix`
- `server/src/transcripts.ts:19,109` — Typ und Formprüfung von `now` (Vertrag Version 1, `shape` mit optionalen Feldern)
- `server/src/mcp.ts:21-33` — `nowRows` (Folge und `group` je Zeile; `group` treibt die Randmarke in `app-ui.ts:27-31`)
- `docs/reference/claude-abschrift-vertrag.md:22-35` — Vertrag; das feste Beispiel wird wörtlich von
  `TranscriptCodecTests` (AC-10) geprüft und bleibt unverändert
- Tests: `LooseEndsTests/TranscriptCodecTests.swift` (Swift Testing, `fixture`), `LooseEndsTests/NowOrderTests.swift`
  (Regel #1044), `server/test/mcp.test.ts`, `server/test/transcripts.test.ts`

## Existing Patterns
- Optionale Vertragsfelder ohne Versionssprung: `views` (#621) — optional in Swift (nil = Schlüssel fehlt, festes Beispiel
  bleibt), optional in `checkTranscript`, der Dienst fällt bei altem Stand zurück („ältere Abschrift ohne …“).
- Der Dienst rechnet nie nach: er übernimmt Listen der App (`views.due/next/open`).

## Dependencies / Dependents
- Abhängig von #1044 (gemergt) — `NowTasks.all`.
- Ältere App-Stände (TestFlight/Store) schicken das neue Feld nicht → Dienst muss die Gruppen-Folge als Rückfall behalten.
- Alter Dienst + neue App: zusätzlicher Schlüssel in `now` — `shape` muss unbekannte Schlüssel tolerieren oder Rollout
  „Dienst zuerst“; zu prüfen in der Analyse (`transcripts.ts:81` `shape`).
- `app-ui.ts` braucht je Zeile weiterhin `group` für die Randmarke.

## Risks
- Bestätigt (`transcripts.ts:84-86`): `shape` lehnt unbekannte Schlüssel ab („unbekannter Schlüssel“) → neue App gegen alten Dienst = 400 auf `/app/transcript`. Reihenfolge
  der Auslieferung (Dienst-Deploy auf `rennwienix` vor TestFlight) festlegen.
- Kein Pfad der Geräteliste (Stufe 3) berührt: `Shared/Services/`, `server/`, Doku.

## Analysis

**Type:** Feature (Vertragserweiterung Abschrift, Folge von #1044)

**Affected Files (Change Type)**
- `Shared/Services/TranscriptCodec.swift` — MODIFY: `Transcript.Now.order: [UUID]?`, gefüllt mit `rows.all` (~3 LoC)
- `server/src/transcripts.ts` — MODIFY: `now.order` optional (Liste von ids), Typ erweitert (~3 LoC)
- `server/src/mcp.ts` — MODIFY: `nowRows` folgt `order`, wenn vorhanden (~12 LoC)
- `docs/reference/claude-abschrift-vertrag.md` — MODIFY: eine Zeile zu `order`; festes Beispiel bleibt
- Tests: `LooseEndsTests/TranscriptCodecTests.swift`, `server/test/mcp.test.ts`, `server/test/transcripts.test.ts`

**Scope/Risk:** 4 Dateien, ~20 LoC App/Dienst. Risiko gering; einziges echtes Risiko ist die Auslieferungsfolge:
`shape` lehnt unbekannte Schlüssel ab → neue App gegen alten Dienst = 400, Abschrift fehlt. Daher Dienst auf
`rennwienix` vor dem nächsten TestFlight-Bau mit dieser App ausrollen. Kein Pfad der Geräteliste berührt.

**Technical Approach (Variante A, Empfehlung)**
- App: `order` = ids von `NowTasks.all` (Zeilen unter dem Knäuel in der Folge der App); Knäuel bleibt eigenes Feld.
  Gruppen `today/lined/waiting` bleiben unverändert (Randmarke `group`, Rückfall). Version bleibt 1.
- Dienst: nur Formprüfung (Liste von ids), keine Permutationsprüfung — er vertraut der App wie bei `nowCount`/`views`.
  `nowRows`: Knäuel zuerst, dann `order` (Doppelte verworfen), dann Gruppen-ids, die in `order` fehlen, in Gruppenfolge
  angehängt (keine Zeile geht verloren); `group` je Zeile aus den Gruppenlisten (id in keiner Gruppe → kein `group`-Wert
  bzw. leere Marke). Ohne `order` (ältere App) wie bisher.
- `get_task` (Menge „steht in now“) unverändert.

**Alternativen (verworfen)**
| Variante | App | Dienst | Risiko | Grund |
|---|---|---|---|---|
| B: `views.now` | ~5 | ~12 | gering | `now` ist schon Pflichtfeld; zweiter Ort für dieselbe Ansicht |
| C: Gruppen durch `order` + Gruppenkarte ersetzen | ~15 | ~25 | hoch | bricht festes Beispiel (AC-10) und Rückfall alter Apps |
| D: Vertrag Version 2 | ~15 | ~30 | hoch | zwei Versionen parallel, ohne Mehrwert |
| E: `shape` für unbekannte Schlüssel lockern | 0 | ~2 | mittel | weicht die Strenge für alle Felder auf (Datenschutzprüfung #625) |
Keine ADR fällt; Variante C würde die Gruppen des Vertrags Version 1 kippen.

**Dependencies:** #1044 (gemergt). Auslieferung: Dienst-Deploy (`scripts/deploy-loose-ends.sh`, `LE_COMMIT`) vor TestFlight.

**Open Questions:** keine Produktfrage (keine sichtbare Änderung in der App; Claude zeigt dieselbe Folge wie die App).
