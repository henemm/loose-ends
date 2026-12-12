# Kontext: #1066 — In „Loose ends“ Aufgaben ohne Datum halten und ziehen (iPhone, iPad)

Epic #1064, Teil 2. Vorbild #1045 („Jetzt“ ziehen). Entwurf A „Halten und ziehen“ freigegeben (Henning, 2026-12-12,
Kommentar in #1065): kein neuer Text, keine Griffe, keine neuen Zeichen; nur Zeilen unter „Kein Datum“ lassen sich lange
halten und ziehen (Zeile hebt sich, Einfügelinie in Akzentfarbe); „Heute“ und „Später“ nach Datum, „Geparkt“ am Ende.
Neue/nie verschobene Aufgabe ohne Datum steht unten in der alten Folge. Reihenfolge gilt überall gleich (Lose Enden, Quick
samt drei Startseitenzeilen, Tags, Projekte); gezogen wird zuerst nur in „Loose ends“. Platz fällt bei neuem Datum, Parken,
Erledigen, Löschen.

## Grundlage #1065 (PR 1068, noch offen, Prüfungen laufen)

- `TaskItem.looseSlot: Double?` (additiv, CloudKit `CD_looseSlot`).
- `ViewRules.bySlotThenWeight`: Block `.undated` sortiert Platz aufsteigend, Zeilen mit Platz vor solchen ohne, sonst
  Dringlichkeit → Wichtigkeit → Erfassung (`byUrgencyThenImportance`).
- Platz fällt in `FieldCodec` (neues Datum), `TaskActions` (Erledigen, Serienrunde, Parken, Löschen).
- **Kein Schreiber** des Platzes in S1: die Aktion (`TaskActions.moveLoose` o. ä.) und die Wahl der Zahl beim Ablegen
  gehören zu #1066/#1067.
- DoD von #1065: CloudKit-Deploy `CD_looseSlot` nach Production mit #1066 bündeln (Henning einmal anmelden).

## Betroffene Stellen

- `LooseEnds/Views/TaskListView.swift`
  - `looseEndsSections` (Z. ~401) → `stagedSections` (Z. ~411, generisch für Loose ends, Quick, Tag, Projekt; `ForEach`
    je Block in eigener `Section`). Ziehen nur im Block `.undated` und nur bei `kind == .open`.
  - `openRow` (Z. ~565): `NavigationLink` mit Wischaktionen und `.contextMenu { actions.menu(task) }`.
  - `row` → `pendingRow` für das Drei-Sekunden-Fenster nach dem Abhaken.
  - `openRows`: „Als Nächstes“ zieht schon per `.onMove` → `moveNext`.
- `Shared/Services/TaskActions.swift`: `moveNow` (Z. ~98) mit privatem `NowDrop` (Z. ~240): schreibt den Schlüssel, der die
  Zeile genau am Ablageort zeigt, nur wo nötig die Nachbarn; ohne Anker ist `NowDrop` allgemein (Schlüssel aufsteigend,
  ohne Schlüssel zuletzt) – dieselbe Form wie `bySlotThenWeight`. Keine Revision.
- `LooseEnds/Views/StartZones.swift`: `nowRowMenu` – auf iPhone/iPad kein Kontextmenü (langes Drücken = Ziehen), Mac behält
  es. Gleiches Problem hier: `.contextMenu` und `.onMove` vertragen sich nicht (#1045 Spike: ab ~0,7 s Halten wählte das
  Bewegen einen Menüeintrag).
- `LooseEnds/App/LooseEndsApp.swift`: Testsaat per Startargument (`seedNowOrderIfAsked` als Vorbild).
- UI-Test: Zieh-Helfer `drag` in `LooseEndsUITests/StartNumberTests.swift` (privat; Haltezeit 1,5 s, bis zu zwei
  Wiederholungen bei unveränderter Folge, #1050) – für einen zweiten Test herauslösen.

## Ähnliche Lösungen

- #1045 (`docs/specs/feat-1042-s2-jetzt-ziehen.md`): `onMove` ohne Bearbeiten-Modus, AC-10 kein Kontextmenü auf iPhone/iPad.
- #1053: „Als Nächstes“ auf dem Mac ziehbar mit `NavigationLink`-Zeilen.
- #1047: Mac-Tastatur ⌥↑/⌥↓ (`NowKeyMove`) – Vorbild für #1067.

## Risiken

- **Kontextmenü vs. Ziehen**: Zeilen im Block „Kein Datum“ verlieren auf iPhone/iPad das Menü auf langem Drücken (wie
  „Jetzt“). Produktentscheidung, nach Vorbild #1045 AC-10.
- `onMove` je `ForEach` in eigener `Section`: Ziehen über die Blockgrenze darf nicht gehen.
- Gefaltete/verschachtelte Listen: nur der Block `.undated` in „Loose ends“, nicht Quick, Tag, Projekt (dort später).
- Mac: `TaskListView` ist geteilt; ohne Sperre zöge der Mac schon in S2 ungetestet. Mac gehört zu #1067.
- Dateigrenze: TaskActions, TaskListView, StartZones (Menü), LooseEndsApp (Saat) + Tests ≈ 4 App-Dateien.
- Bauen erst auf dem Stand mit #1065 (Feld fehlt auf `main`).

## Analysis

### Verständnis (zwei Sätze)
Im Block „Kein Datum“ der Liste „Loose ends“ soll eine Zeile auf iPhone und iPad lang gehalten und an einen anderen Platz
gezogen werden können; der Zug schreibt `looseSlot` (Feld aus #1065), ohne Revision, minimal wie `moveNow`. Datierte,
geparkte und „neues Datum nötig“-Zeilen bleiben, wo sie sind; der Mac folgt in #1067.

### Varianten (Plan/Sonnet, 2026-12-12)

| Variante | App-Dateien | LoC App / Test | Risiko |
|---|---|---|---|
| **A** `moveLoose` über `NowDrop` ohne Anker (minimale Schreibvorgänge), nur iOS | 4 | ~160 / ~110 | mittel |
| B Block 1…n neu nummerieren wie `moveNext` | 3 | ~90 / ~80 | technisch niedrig, mehr CloudKit-Konflikte (jeder Zug schreibt n Records) |
| C nur Menüeinträge „nach oben/unten“ | 2 | ~70 | erfüllt #1066 und Entwurf A nicht |

**Empfehlung A.** `NowDrop` ist mit leerer Ankermenge schon die allgemeine Form von `bySlotThenWeight` (Schlüssel
aufsteigend, ohne Schlüssel zuletzt; `tail()` nummeriert nur die schlüssellosen Zeilen oberhalb des Ablageorts).
Alternative B fiele nur, wenn CloudKit-Konflikte nachrangig wären; keine ADR betroffen (ADR-6 Revisionen: kein Platz ist
eine Revision, wie `nowSlot`, `nextRank`).

### Plan
1. `TaskActions.moveLoose(_ block: [TaskItem], from:to:) -> Bool`: `NowDrop` von `private` auf intern, Ankermenge leer,
   Schlüssel = `looseSlot`; keine Revision; Ablage auf eigenem Platz → `false`.
2. `TaskListView.stagedSections`: optionaler Zug nur für `.undated` bei `kind == .open`, `#if os(iOS)` (Mac → #1067);
   Index bezieht sich auf `block` (genau das gerenderte, nach `bySlotThenWeight` sortierte Array).
3. Zeilen dieses Blocks auf iPhone/iPad ohne `.contextMenu` (Muster `nowRowMenu`, `pendingRow(inNow:)`), sonst wählt
   langes Halten einen Menüeintrag (#1045-Spike). Durchgestrichene Zeile im Drei-Sekunden-Fenster `.moveDisabled`.
4. Testsaat `--ui-testing-loose-order` in `LooseEndsApp` (Vorbild `seedNowOrderIfAsked`).
5. Tests: generischer Eigenschaftstest (Zufall mit festem Startwert: Zeile steht genau am Ablageort, übrige behalten ihre
   Folge, nur gezogene und nötige Nachbarn geschrieben, keine Revision); UI-Test mit herausgelöstem Zieh-Helfer (#1050).

### Risiken
- **Produkt:** Zeilen unter „Kein Datum“ verlieren auf iPhone/iPad das Menü auf langem Drücken. In #1045 AC-10 hat der PO
  das nur für „Jetzt“ entschieden („alle anderen Listen behalten das Menü“) → PO-Frage.
- Bauen erst auf dem Stand mit #1065 (PR offen, Prüfungen laufen).
- Dateien: TaskActions, TaskListView, TaskInteractions (Menü-Weiche der durchgestrichenen Zeile), LooseEndsApp = 4.

### PO-Entscheidung (Henning, 2026-12-12)
„Ziehen statt Menü“: Zeilen unter „Kein Datum“ in „Loose ends“ öffnen auf iPhone/iPad auf langes Drücken **kein** Menü
mehr, langes Drücken hebt die Zeile zum Ziehen (wie „Jetzt“, #1045 AC-10). Wischen und „…“ in der Aufgabe bleiben;
datierte und geparkte Zeilen sowie alle anderen Listen behalten das Menü; der Mac behält sein Menü (Rechtsklick).
