---
entity_id: feat-1064-s2-loose-ends-ziehen
type: feature
created: 2026-12-12
updated: 2026-12-12
status: draft
workflow: feat-1066-loose-ends-ziehen
---

# Spec: #1066 (Epic #1064, Schnitt S2) In „Loose ends“ Aufgaben ohne Datum halten und ziehen (iPhone, iPad)

## Approval

- [ ] Approved

Grundlage: Epic #1064, Entwurf A „Halten und ziehen“, von Henning am 2026-12-12 freigegeben (Kommentar an #1065); Kontext, Analyse und Varianten: `docs/context/feat-1066-loose-ends-ziehen.md`. Festgelegt ist: **kein neuer sichtbarer Text, keine Griffe, keine neuen Zeichen.** Die Zeile hebt sich beim langen Drücken, die Einfügelinie in Akzentfarbe zeigt den Zielplatz (Verhalten der System-`List`, nichts Eigenes). Vorgänger: #1065 (Schnitt S1, PR 1068: Feld `TaskItem.looseSlot`, Regel `ViewRules.bySlotThenWeight`, Platz fällt bei neuem Datum, Parken, Erledigen, Löschen; **kein Schreiber des Platzes**). Vorbild für Form und Technik: `docs/specs/feat-1042-s2-jetzt-ziehen.md` (#1045). Der Mac folgt in #1067. **Bauen erst auf dem Stand mit #1065**; das Feld fehlt auf `main`.

## Purpose

Henning will in der Liste „Loose ends“ eine Aufgabe unter „Kein Datum“ mit dem Finger an eine andere Stelle bringen, und sie soll dort bleiben. S2 schreibt dafür beim Ablegen den passenden `looseSlot` der gezogenen Zeile (und, wo es nötig ist, einiger Nachbarn), damit `ViewRules.bySlotThenWeight` die Zeile genau dort zeigt, wo sie abgelegt wurde.

**Rein regelbasiert, kein Modell:** die Ablage ist eine Zahl zwischen den Nachbarn, dieselbe Platzwahl wie bei `moveNow`, nur ohne Anker.

**Was geschrieben wird:** die gezogene Zeile; dazu nur, wo nötig, damit sie genau an der Ablage steht, Zeilen ohne Platz über ihr (Schwanz-Nummerierung) oder Zeilen gleichen Platzes direkt unter ihr. **Keine Revision** (ADR-6: ein Platz ist keine Revision, wie `nowSlot` und `nextRank`). Ziehen zwei Geräte gleichzeitig, gewinnt wie bei `nextRank` der letzte Abgleich.

### PO-Entscheidung „Ziehen statt Menü“ (Henning, 2026-12-12)

Zeilen unter „Kein Datum“ in „Loose ends“ öffnen auf iPhone und iPad auf langes Drücken **kein** Menü mehr; langes Drücken hebt die Zeile zum Ziehen (wie „Jetzt“, #1045 AC-10; dort belegt der Spike, dass `.contextMenu` und `.onMove` sich nicht vertragen: ab etwa 0,7 s Halten wählte das Bewegen einen Menüeintrag). Wischen und „…“ in der Aufgabe bleiben. Datierte und geparkte Zeilen, alle anderen Listen und der Mac behalten das Menü.

## Source

- **File:** `Shared/Services/TaskActions.swift`
- **Identifier:** `TaskActions.moveLoose(_:from:to:)`, `NowDrop` (von `private` auf intern, allgemein über einen Schlüsselpfad), `TaskListView.stagedSections`

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `TaskItem.looseSlot`, `ViewRules.bySlotThenWeight` (#1065) | module | Feld und Regel, die die Ablage in eine Folge übersetzen: Platz aufsteigend, Zeilen mit Platz vor solchen ohne, sonst Dringlichkeit, Wichtigkeit, Erfassung |
| `TaskActions.moveNow`, `NowDrop` (#1045, #1060) | module | Vorbild und Platzwahl; mit leerer Ankermenge ist `NowDrop` die allgemeine Form von `bySlotThenWeight` |
| `TaskActions.moveNext` (#509) | module | Vorbild: Liste umstellen, Lage-Zustand ohne Revision, danach `actions.save("reorder")` |
| `TaskListView.stagedSections`, `looseEndsSections`, `openRow`, `pendingRow` | view | Stelle des Ziehens und der Menü-Weiche |
| `TaskInteractions.pendingRow(_:_:inNow:)`, `StartZones.nowRowMenu` | view | Muster „auf iPhone/iPad kein Menü“ (#1045) |
| `LooseEndsApp.seedNowOrderIfAsked` | test seed | Vorbild der Testsaat `--ui-testing-loose-order` |
| `LooseEndsUITests/StartNumberTests.swift` (`drag`, #1050) | test | Zieh-Helfer, wird in eine gemeinsame Datei herausgelöst |
| `cloudkit/schema.ckdb` | schema | **Unberührt**: `CD_looseSlot` kam mit #1065; der Production-Deploy steht in der Definition of Done |

## Scope

### Affected Files

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `Shared/Services/TaskActions.swift` | MODIFY: `moveLoose(_:from:to:) -> Bool`; `NowDrop` intern und über einen Schlüsselpfad (`ReferenceWritableKeyPath<TaskItem, Double?>`) statt fest an `nowSlot` | 45 |
| `LooseEnds/Views/TaskListView.swift` | MODIFY: `stagedSections` bekommt einen optionalen Zug für den Block `.undated` (nur `kind == .open`, `#if os(iOS)`), Zeilen dieses Blocks ohne `.contextMenu`, durchgestrichene Zeile `.moveDisabled` | 70 |
| `LooseEnds/Views/TaskInteractions.swift` | MODIFY, falls nötig: Menü-Weiche der durchgestrichenen Zeile im Drei-Sekunden-Fenster (Muster `inNow`) | 15 |
| `LooseEnds/App/LooseEndsApp.swift` | MODIFY: Testsaat `--ui-testing-loose-order` | 40 |
| `LooseEnds/Views/StartZones.swift` | MODIFY nur, falls `nowRowMenu` für beide Fälle verallgemeinert wird (sonst unberührt) | 10 |
| `LooseEndsTests/LooseMoveTests.swift` | CREATE: Eigenschaftstest und Randfälle | zählt nicht (~120) |
| `LooseEndsUITests/LooseOrderTests.swift`, `LooseEndsUITests/ListDrag.swift` | CREATE: UI-Tests; gemeinsamer Zieh-Helfer | zählt nicht (~110) |
| `LooseEndsUITests/StartNumberTests.swift` | MODIFY: privaten `drag` durch den gemeinsamen Helfer ersetzen, verhaltensneutral | zählt nicht |
| `docs/project/02-datenmodell-und-ansichten.md`, `CLAUDE.md` | MODIFY (Doku, je ein Satz) | zählt nicht |

### Estimated Changes

- Dateien: 4 App-Swift-Dateien (`TaskActions`, `TaskListView`, `LooseEndsApp`, dazu `TaskInteractions` nur falls die Weiche dort sitzt), höchstens 5 mit `StartZones`; keine weitere.
- LoC: etwa 160 bis 180 App-Code (Grenze ±250), Tests etwa 230 und zählen nicht. Risiko mittel (Menü gegen Ziehen, Blockgrenze).

## Implementation Details

### `TaskActions.moveLoose`

Signatur: `@discardableResult static func moveLoose(_ block: [TaskItem], from source: IndexSet, to destination: Int) -> Bool`. `block` ist **genau das gerenderte Array** des Blocks `.undated` (nach `bySlotThenWeight` sortiert, ohne Zeilen anderer Blöcke); `from`/`to` zählen wie bei `onMove` (Zielindex vor dem Entfernen gezählt).

1. **Abwehr:** nicht genau eine Quelle, Index außerhalb, Ablage auf den eigenen Platz (`to == from` oder `to == from + 1`): nichts schreiben, `false`.
2. Liste umstellen, neue Stelle der gezogenen Zeile bestimmen, Schlüssel der Nachbarn = `looseSlot` (kein Schlüssel = `nil`). **Keine Anker**: die Ankermenge von `NowDrop` ist leer, alle Zeilen sind frei.
3. Platzwahl wie `NowDrop` (Spec #1045, Schritte 4 bis 6): zwischen zwei Schlüsseln `lo < hi` der Mittelwert; Gleichstand: gezogene und folgende Zeilen gleichen Schlüssels bekommen verteilte Schlüssel echt zwischen K und dem nächsten größeren (sonst K + 1); oberer Rand erster − 1, unterer Rand letzter + 1; Zeilen ohne Platz über der Ablage werden fortlaufend nummeriert (Schwanz, Variante b), die gezogene danach, die darunter bleiben ohne Platz; ganz platzlose Liste mit Ablage ganz oben: −1.
4. `NowDrop` wird dafür von `private` auf intern gehoben und liest/schreibt den Schlüssel über einen Schlüsselpfad (`\.nowSlot` für `moveNow`, `\.looseSlot` für `moveLoose`); das Verhalten von `moveNow` bleibt **verhaltensneutral** (`NowMoveTests`, `NowKeyMoveTests`, `NowOrderTests` laufen unverändert grün).
5. **Keine Revision.** Der Aufrufer ruft `actions.save("reorder")` **nur bei `true`**.

### Ansicht (`TaskListView`)

- `stagedSections` bekommt einen optionalen Parameter für den Zug; `looseEndsSections` setzt ihn nur für `.undated` und nur bei `kind == .open`. Der `.onMove` hängt am `ForEach` **innerhalb** der `Section` des Blocks; so kann eine Zeile nie über die Blockgrenze gezogen werden. „Heute“, „Später“, „Geparkt“ und „Neues Datum nötig“ haben keinen `.onMove`.
- `stagedSections` dient auch Quick, Tag und Projekt: dort bleibt der Parameter leer, das Ziehen dort kommt später.
- Alles unter `#if os(iOS)`; auf dem Mac bleibt die Ansicht wie vorher (Menü, kein Ziehen, #1067).
- Menü-Weiche: eine Zeile im Block `.undated` von „Loose ends“ wird auf iOS ohne `.contextMenu` gebaut (`openRow` bekommt ein Kennzeichen). Die durchgestrichene Zeile im Drei-Sekunden-Fenster (`pendingRow`) trägt dort ebenfalls kein Menü und ist `.moveDisabled(true)`. Datierte und geparkte Zeilen und alle anderen Listen behalten `.contextMenu { actions.menu(task) }`.
- Wischen (`swipeActions`) und „…“ im Detail bleiben unverändert; Erledigen, Parken, Verschieben sind darüber erreichbar.

### Testsaat

`--ui-testing-loose-order` in `LooseEndsApp` (Vorbild `seedNowOrderIfAsked`, mit `--ui-testing`): „Loose ends“ mit einem Block „Kein Datum“ aus mindestens vier Aufgaben (gemischt mit und ohne `looseSlot`, bekannte Titel), dazu eine datierte Aufgabe (Block „Heute“ oder „Später“) für die Menü-Prüfung.

## Alternativen

- **Variante B**, den Block bei jedem Zug 1 bis n neu nummerieren wie `moveNext`: technisch einfacher, aber jeder Zug schreibt n Datensätze und erzeugt CloudKit-Konflikte bei zwei Geräten. Verworfen.
- **Variante C**, nur Menüeinträge „nach oben/unten“: erfüllt weder #1066 noch Entwurf A. Verworfen.
- **Menü behalten:** nicht möglich ohne Ziehen zu verlieren (Spike #1045); vom PO entschieden („Ziehen statt Menü“).

## Test Plan

### Automated Tests (TDD RED)

Unit-Tests `LooseEndsTests/LooseMoveTests.swift` (geprüft wird die Folge nach `ViewRules.bySlotThenWeight`, nicht der Wert des Platzes):

- [ ] **Eigenschaftstest (generisch statt am Beispiel):** GIVEN zufällige Blöcke (fester Startwert, mindestens 500 Fälle, Länge 2 bis 12, Mischung aus Zeilen mit und ohne `looseSlot`, auch gleiche Plätze und gleiche Dringlichkeit) und zufällige Züge (alle Quellen, alle Ziele) WHEN `moveLoose` läuft und der Block mit `bySlotThenWeight` neu sortiert wird THEN steht die gezogene Zeile genau am Ablageort, die übrigen behalten ihre relative Folge, es entsteht keine `Revision`, und geschrieben wurden nur die gezogene Zeile und die Nachbarn, die die Platzwahl nennt (alle anderen Zeilen unverändert in `looseSlot`).
- [ ] Rückgabe: GIVEN derselbe Zufallslauf WHEN Ablage auf den eigenen Platz (`to == from`, `to == from + 1`) THEN `false` und kein `looseSlot` einer Zeile verändert; sonst `true`.
- [ ] GIVEN drei Zeilen ohne Platz X, Y, Z WHEN Z zwischen X und Y abgelegt THEN Folge X, Z, Y; X und Z haben Plätze, Y bleibt ohne Platz.
- [ ] GIVEN Zeilen mit den Plätzen 1, 2, 3 WHEN die letzte ganz nach oben gezogen THEN steht sie zuerst (erster Platz − 1) und die übrigen sind unverändert.
- [ ] GIVEN Zeilen mit den Plätzen 1, 2, 3 WHEN die erste ganz nach unten gezogen THEN steht sie zuletzt (letzter Platz + 1).
- [ ] GIVEN zwei Zeilen mit gleichem Platz 5 WHEN eine dritte dazwischen abgelegt THEN Folge stimmt (Gleichstandsregel), die untere bleibt unter ihr.
- [ ] GIVEN `moveNow` und `NowKeyMove` WHEN `NowDrop` verallgemeinert ist THEN laufen `NowMoveTests`, `NowKeyMoveTests`, `NowOrderTests` unverändert grün.

UI-Test, Stufe 2 (iPhone-Simulator), `LooseEndsUITests/LooseOrderTests.swift`, Start mit `--ui-testing --ui-testing-loose-order`; Zieh-Helfer aus `ListDrag.swift` (Haltezeit 1,5 s, bis zu zwei Wiederholungen bei unveränderter Folge, #1050, `LE_DRAG_EXTRA_ATTEMPT`):

- [ ] GIVEN „Loose ends“ mit dem Block „Kein Datum“ WHEN eine Zeile lang gehalten und über eine andere gezogen und abgelegt THEN steht sie danach dort (Folge über `frame.minY` geprüft) und bleibt nach Neuaufbau der Ansicht dort.
- [ ] GIVEN dieselbe Liste WHEN eine Zeile unter „Kein Datum“ 0,5 / 1,0 / 1,5 s gehalten wird, ohne und mit Bewegen THEN öffnet sich kein Menü und nichts wird ausgelöst (kein Parken, kein Löschen).
- [ ] GIVEN dieselbe Liste WHEN eine datierte Zeile lang gehalten wird THEN öffnet sich das Menü weiter.
- [ ] GIVEN eine Zeile unter „Kein Datum“ WHEN sie über die Blockgrenze in „Heute“ oder „Später“ gezogen wird THEN bleibt die Folge aller Blöcke unverändert.
- [ ] GIVEN eine per Wischen erledigte Zeile unter „Kein Datum“ im Drei-Sekunden-Fenster WHEN sie 1,0 / 3,0 s gehalten wird THEN kein Menü, „Undo“ geht weiter; Wischen erledigt weiter.
- [ ] Mac: kein Test, der Mac-Bau bleibt grün und verhält sich wie vorher (Menü, kein Ziehen).
- [ ] Screenshot der neuen Folge angehängt. Der Test überspringt sich nie; das Ziehen wird robust gebaut (lange Haltezeit, Folge über die Lage prüfen, nicht über Animation).

## Acceptance Criteria

- **AC-1:** GIVEN eine Zeile im Block „Kein Datum“ der Liste „Loose ends“ WHEN sie auf iPhone oder iPad lang gehalten und an eine andere Stelle desselben Blocks gezogen wird THEN steht sie nach dem Ablegen genau dort, und die Folge bleibt nach Neuaufbau der Ansicht gleich. Test: UI-Test `LooseOrderTests`, Eigenschaftstest.
- **AC-2:** GIVEN beliebige Blöcke mit und ohne `looseSlot` und ein beliebiger Zug WHEN `moveLoose` läuft und mit `bySlotThenWeight` sortiert wird THEN steht die gezogene Zeile genau am Ablageort und die übrigen behalten ihre relative Folge. Test: generischer Eigenschaftstest in `LooseMoveTests` (fester Startwert, mindestens 500 Fälle).
- **AC-3:** GIVEN ein Zug WHEN `moveLoose` schreibt THEN werden nur die gezogene Zeile und die für die Ablage nötigen Nachbarn verändert, und es entsteht keine `Revision` (ADR-6, wie `nowSlot`). Test: Eigenschaftstest in `LooseMoveTests`.
- **AC-4:** GIVEN eine Ablage auf den eigenen Platz WHEN `moveLoose` läuft THEN Rückgabe `false`, kein Feld geschrieben, der Host speichert nicht. Test: Randfälle in `LooseMoveTests`.
- **AC-5:** GIVEN die Randfälle Ablage ganz oben, ganz unten, zwischen zwei Zeilen ohne Platz und bei gleichem Platz WHEN abgelegt wird THEN stimmt die Folge (erster − 1, letzter + 1, Schwanz-Nummerierung, Gleichstandsregel). Test: benannte Fälle in `LooseMoveTests`.
- **AC-6:** GIVEN eine Zeile unter „Kein Datum“ WHEN man versucht, sie über die Blockgrenze in „Heute“, „Später“, „Geparkt“ oder „Neues Datum nötig“ zu ziehen THEN bleibt die Folge aller Blöcke unverändert; in diesen Blöcken, in Quick, in Tags und in Projekten lässt sich nichts ziehen. Test: UI-Test, Quelltext-Prüfung des einzigen `.onMove` im Block `.undated`.
- **AC-7:** GIVEN eine Zeile unter „Kein Datum“ in „Loose ends“ WHEN sie auf iPhone oder iPad lang gedrückt wird (gleich wie lange, mit oder ohne Bewegen) THEN öffnet sich **kein** Kontextmenü und kein Menüeintrag wird ausgelöst; mit Bewegen wird gezogen (PO-Entscheidung „Ziehen statt Menü“, 2026-12-12). Test: UI-Test mit Haltezeiten 0,5 / 1,0 / 1,5 s.
- **AC-8:** GIVEN die durchgestrichene Zeile im Drei-Sekunden-Fenster unter „Kein Datum“ WHEN sie lang gedrückt wird THEN öffnet sich kein Menü, sie lässt sich nicht ziehen (`.moveDisabled`), „Undo“ geht weiter; Wischen erledigt weiter und „…“ im Detail bleibt. Test: UI-Test.
- **AC-9:** GIVEN eine datierte oder geparkte Zeile in „Loose ends“, eine Zeile in jeder anderen Liste oder der Mac WHEN lang gedrückt (Mac: Rechtsklick) THEN öffnet sich das Kontextmenü wie bisher. Test: UI-Test für die datierte Zeile, Mac-Bau grün.
- **AC-10:** GIVEN der Mac WHEN „Loose ends“ angezeigt wird THEN ist das Ziehen nicht angeschlossen (`#if os(iOS)`), der Mac verhält sich wie vor #1066; er folgt in #1067. Test: Mac-Bau grün, Quelltext-Prüfung.
- **AC-11:** Kein neuer sichtbarer Text, kein neues Katalogwort, kein Griff, kein neues Zeichen; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- **AC-12:** GIVEN die Verallgemeinerung von `NowDrop` WHEN `moveNow` und die Mac-Tasten laufen THEN ist ihr Verhalten unverändert. Test: `NowMoveTests`, `NowKeyMoveTests`, `NowOrderTests` unverändert grün.
- **AC-13:** GIVEN der herausgelöste Zieh-Helfer WHEN `StartNumberTests` und `LooseOrderTests` laufen THEN nutzen beide denselben Helfer (Haltezeit 1,5 s, Wiederholung bei unveränderter Folge, #1050). Test: `./scripts/sim.sh test-proof StartNumberTests` und `LooseOrderTests`, Screenshot geöffnet und beschrieben.

## Definition of Done

- [ ] Alle ACs belegt; `LooseMoveTests`, bestehende Unit-Tests und der volle Unit-Lauf grün; Skript-Tests grün
- [ ] Simulator-Beleg `./scripts/sim.sh test-proof LooseOrderTests`, Screenshot geöffnet und beschrieben; die Zeile wurde im Simulator wirklich gezogen
- [ ] Doku: ein Satz in `docs/project/02-datenmodell-und-ansichten.md` und `CLAUDE.md` („Loose ends“ unter „Kein Datum“ lässt sich auf iPhone/iPad ziehen, `moveLoose`, kein Menü auf langem Drücken dort)
- [ ] PR mit `Closes #1066`, CI grün, gemergt, nach #1065 (PR 1068)
- [ ] **CloudKit-Feld nach Production (aus #1065, hier gebündelt):** vor dem nächsten TestFlight-Bau Deploy `CD_looseSlot` in der CloudKit-Konsole (Claude öffnet die Seite, Henning meldet sich nur an, Claude prüft: nur ein Zusatz, und deployt). S2 ist der erste Schnitt, der das Feld von Hand schreibt; in einem Zug erledigen, damit Henning nur einmal gebraucht wird.

## Abnahme

Stufe 1: `LooseMoveTests`, voller Unit-Lauf, Skript-Tests. Stufe 2: Simulator (`./scripts/sim.sh build`, `launch`, `screenshot`, `./scripts/sim.sh test-proof LooseOrderTests`), das geänderte Ziehen wird durchgespielt und belegt. Stufe 3: **Kein Pfad der Geräteliste berührt** (`Shared/Services`, `LooseEnds/Views`, `LooseEnds/App/LooseEndsApp.swift` stehen nicht in der Liste; `Shared/Persistence/`, `project.yml`, Entitlements und `Info.plist` bleiben unberührt). Der Schnitt endet nach Stufe 2; Henning bekommt keine Testpunkte.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Keine ADR betroffen. ADR-6 (Revisionen) bleibt gewahrt: ein Platz ist keine Revision, wie `nowSlot` und `nextRank`. S2 folgt den bestehenden Mustern (`onMove`, reine Funktion in `TaskActions`, keine neue Abhängigkeit, kein Modell). Alternative B (Block neu nummerieren) ist wegen der CloudKit-Konflikte bei jedem Zug verworfen.

## Changelog

- 2026-12-12: Initial spec created (Variante A, PO-Entscheidung „Ziehen statt Menü“)
