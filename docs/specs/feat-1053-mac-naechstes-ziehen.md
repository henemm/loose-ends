---
entity_id: feat-1053-mac-naechstes-ziehen
type: feature
created: 2026-12-11
updated: 2026-12-11
status: superseded
workflow: feat-1053-mac-naechstes-ziehen
---

# Spec: #1053 (Epic #1042) Mac: Zeilen in „Als Nächstes“ mit der Maus ziehen

> **Überholt am 2026-12-11, vor dem Bauen:** Die Ursachenannahme ist widerlegt. Das Ziehen geht mit dem heutigen Code an jeden Platz
> (`docs/artifacts/feat-1053-mac-naechstes-ziehen/messung-ziehen.md`). Variante A wird nicht gebaut, kein App-Code ändert sich; geblieben
> sind die Tests dieser Spec (Mac-Ziehen, Klick, Listenwechsel, Tasten, „Neues Datum“, Zufallstest `moveNext`) als Absicherung.

## Approval

- [ ] Approved

Grundlage: Epic #1042; Kontext und Analyse (maßgeblich, Empfehlung Variante A): `docs/context/feat-1053-mac-naechstes-ziehen.md`.
Vorgänger: `docs/specs/feat-1042-s4-jetzt-mac.md` (#1047, dort Nicht-Ziel „Als Nächstes“ → #1053; Beleg: `docs/artifacts/feat-1047-mac-jetzt-verschieben/diagnose-ziehen.md`, Variante `nextup` 0/2),
`docs/specs/feat-480-schnitt-1-liste.md` (Klick öffnet und markiert, Tasten). Kein Entwurf nötig: keine neue Gestaltung, nur Verhalten.

## Purpose

Auf dem Mac lässt sich jede Zeile der Liste „Als Nächstes“ mit der Maus an einen anderen Platz ziehen, wie seit #1047 in „Jetzt“. Ein Klick öffnet die Aufgabe weiter, die Tasten aus #480
bleiben. Die Reihenfolge schreibt unverändert `TaskActions.moveNext`. iPhone und iPad bleiben unverändert.

**Rein regelbasiert, kein Modell.**

### Ursache (Annahme, nicht Beleg)

`openRow` umschließt jede Zeile mit einem `NavigationLink`. Auf dem Mac nimmt dieses Steuerelement den Mausdruck, bevor das `onMove` der `List` (`openRows`, schon für `.next` gesetzt) ihn bekommt:
derselbe Zug bewegt in „Als Nächstes“ nichts (0/2). In „Jetzt“ ist die Wirkung eines `Button` um die Zeile belegt (mit 0/2, ohne 2/2). Dass hier der `NavigationLink` die Ursache ist, ist eine begründete Annahme
und bis zum grünen Ziehtest kein Beleg. **Fällt der Ziehtest nach der Umsetzung nicht grün aus, wird nicht weiter probiert, sondern die Analyse neu geöffnet.**

## Source

- **File:** `LooseEnds/Views/TaskListView.swift`
- **Identifier:** `TaskListView.openRows`, `openRow`, `detail(_:)`, `keyed`, `isChosen`, `moveNext` (unverändert)

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `TaskActions.moveNext(_:from:to:)` | module | schreibt `nextRank` 1…n; bleibt unverändert, Speichern über `actions.save("reorder")` |
| `ViewRules.tasks(for: .next)` | module | Folge der Liste, Erwartung im Zufallstest |
| `ChosenRows`, `selectedID`, `keyed` (#480) | state | Markierung und Tasten; bleiben unverändert |
| `StartPage.macNowRow` (#1047) | Vorbild | Zeile ohne Steuerelement: `contentShape`, `onTapGesture`, `.isButton`, `accessibilityAction` |
| `ContentView` (Z. 75–100) | view | eine `NavigationStack { TaskListView(selection:tasks:) }`, dieselbe Instanz für jede Liste der Seitenleiste |
| `TaskDetailView` | view | zeigt schon `.navigationDestination` mit `TaskItem` (Teilaufgabe, übergeordnete Aufgabe): kein neues Muster |
| `--ui-testing-now-order`, `--ui-testing-now-passed` | test seed | „Als Nächstes“: Anna anrufen (Rang 1), Wäsche (Rang 2); mit `now-passed` zusätzlich Blumen gießen (Rang 3); Seitenleiste `viewRow_next` |
| `--ui-testing-leftovers` | test seed | „Altpapier …“ in „Als Nächstes“ mit verstrichener Frist und Knopf „Neues Datum“ |
| `MacUITestSupport.swift`, Job „Mac Gallery (macOS)“ | tests | Mac-UI-Belege nur aus der CI |

## Scope

### Affected Files

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `LooseEnds/Views/TaskListView.swift` | MODIFY: `@State opened: TaskItem?` (nur macOS); `openRow` verzweigt unter `#if os(macOS)` für `kind == .next` in eine Mac-Zeile nach `macNowRow`; `.navigationDestination(item: $opened) { detail($0) }` außerhalb der `List`; `onChange(of: selection)` setzt `opened = nil` | 35 |
| `LooseEndsUITests/MacGalleryTests.swift` | MODIFY: Ziehtest für „Als Nächstes“ (Geste aus `testNowRowDraggedWithTheMouse`) | zählt nicht |
| `LooseEndsUITests/MacKeyboardTests.swift` | MODIFY: Klick/Zurück, Listenwechsel, Tasten nach Zug, Knopf „Neues Datum“ | zählt nicht |
| `LooseEndsTests/ListPolishTests.swift` | MODIFY: Zufallstest `moveNext` | zählt nicht |
| `CLAUDE.md`, `docs/project/02-datenmodell-und-ansichten.md` | MODIFY: je ein Satz | 0 |
| `TaskActions.swift`, `StartPage.swift`, `ContentView.swift`, `RowKeyAction.swift` | unverändert | 0 |

### Estimated Changes

- Dateien: 4 (1 App-Code, 3 Test) und je ein Satz in 2 Dokumenten.
- LoC: etwa +35 App-Code.

## Implementation Details

Nur unter `#if os(macOS)` und nur für `kind == .next` wird die Zeile wie `macNowRow` gebaut: kein `NavigationLink`, `TaskRow` mit `contentShape(Rectangle())` und `.onTapGesture { opened = task }`,
`.accessibilityAddTraits(.isButton)` (dazu `.isSelected` wie heute über `isChosen`) und `.accessibilityAction { opened = task }`, dazu unverändert Wischaktionen, `contextMenu`, `paperRow`, `wideListRow(selected:)`
und `onNewDate: { redating = task }`. Alle anderen Listen, iPhone und iPad behalten den `NavigationLink`.

Das Detail öffnet aus Zustand: `.navigationDestination(item: $opened) { detail($0) }` steht außerhalb der `List` (Apples Doku zu `navigationDestination(item:destination:)`). `detail(_:)` setzt beim Erscheinen `selectedID`
(#480), also bleibt die Zeile nach „Zurück“ markiert. `onChange(of: selection)` setzt `opened = nil`, weil dieselbe View-Instanz für jede Liste der Seitenleiste dient und sonst das alte Detail offen bliebe.
Der Mac baut die Liste auf dem Rückweg neu auf (#480, `ChosenRows`): `opened` darf dabei nicht schon beim Öffnen verloren gehen, sonst schlösse sich das Detail sofort; das prüft der Klicktest mit 2 s Wartezeit.

`TaskActions.moveNext` bleibt unverändert. Es hat bisher nur einen Einzelbeispiel-Test; nach der Regel „generisch prüfen, nicht am Beispiel“ kommt ein Zufallstest dazu (siehe Test Plan).

## Alternativen

- **B: `NavigationLink` behalten, eigener Griff mit `draggable`/`dropDestination`:** ca. 80–120 Zeilen, 2 Dateien, schaltet `onMove` ab (Apple-Forum 732970), eigener Einfügestrich nötig, zwei Zieharten. Verworfen.
- **C: nur Tasten ⌥↑/⌥↓:** erfüllt die Definition of Done von #1053 (Maus) nicht. Verworfen.
- Recherche: kein dokumentierter Weg, `onMove` mit `NavigationLink`-Zeilen auf dem Mac zu retten (Apple-Foren 680228, 744173, 732970).

## Nicht-Ziele

- Kein ⌥↑/⌥↓ in „Als Nächstes“.
- Kein Ziehen in anderen Listen; keine Änderung an iPhone und iPad.
- Keine Gestaltungsänderung, kein neuer sichtbarer Text, keine Vorschau.
- Keine Änderung an `TaskActions.moveNext`, `RowKeyAction`, `StartPage`.
- Keine Geräteprüfung durch Henning.

## Test Plan

Mac-UI-Tests laufen nur im CI-Job „Mac Gallery (macOS)“ (Sandbox der echten App), nie auf Hennings Mac. Start mit `--ui-testing --ui-testing-now-order`, für drei Zeilen zusätzlich `--ui-testing-now-passed`;
Zugang zur Liste über `viewRow_next`.

### Automated Tests (TDD RED)

Rot vor der Umsetzung ist der Mac-Ziehtest (0/2 heute). Der Zufallstest für `moveNext` ist dagegen von Anfang an grün: er sichert die unveränderte Regel ab und ist kein RED.

- [ ] **Zufallstest `moveNext`** (`ListPolishTests`, fester Startwert, mindestens 500 Fälle): GIVEN beliebige Listenlänge, beliebige Quelle und beliebiges Ziel WHEN `TaskActions.moveNext` THEN entspricht die Reihenfolge dem Entfernen und Einsetzen
  derselben Zeile, die Ränge sind genau 1…n, `ViewRules.tasks(for: .next)` zeigt danach genau diese Folge, und es entsteht keine `Revision`.
- [ ] **Ziehtest, beide Richtungen** (`MacGalleryTests`, Geste wie `testNowRowDraggedWithTheMouse`, drei Zeilen): GIVEN Anna anrufen, Wäsche, Blumen gießen WHEN „Blumen gießen“ auf „Anna anrufen“ gezogen THEN steht sie nach `frame.minY` zuerst;
  Folge Blumen gießen, Anna anrufen, Wäsche; WHEN danach „Blumen gießen“ auf die untere Hälfte von „Wäsche“ gezogen THEN Folge Anna anrufen, Wäsche, Blumen gießen;
  WHEN danach „Anna anrufen“ auf die untere Hälfte von „Wäsche“ gezogen THEN Folge Wäsche, Anna anrufen, Blumen gießen; kein Zug öffnet das Detail; WHEN zu einer anderen Liste und zurück auf „Als Nächstes“ gewechselt THEN bleibt die Reihenfolge; Bilder vorher/nachher.
- [ ] **Klick öffnet und markiert** (`MacKeyboardTests`, nach `testClickOpensAndMarks` mit `goBack`): GIVEN „Als Nächstes“ WHEN auf eine Zeile geklickt THEN öffnet das Detail (`detailTitleField`), steht nach 2 s noch;
  WHEN „Zurück“ THEN führt es zur Liste, die Zeile trägt `selected`, die Reihenfolge ist unverändert.
- [ ] **Listenwechsel bei offenem Detail** (`MacKeyboardTests`): GIVEN offenes Detail aus „Als Nächstes“ WHEN in der Seitenleiste eine andere Liste gewählt THEN zeigt sie die neue Liste, nicht das Detail; WHEN zurück auf „Als Nächstes“ THEN die Liste, kein Detail.
- [ ] **Tasten bleiben** (`MacKeyboardTests`): GIVEN „Als Nächstes“, auch nach einem Zug mit der Maus WHEN Pfeile, Leertaste, Entf THEN wie in #480 (Pfeile wählen, Leertaste erledigt, Entf fragt).
- [ ] **VoiceOver-Merkmale** (im Klicktest): GIVEN eine Zeile in „Als Nächstes“ THEN trägt sie das Merkmal Taste; die Standardaktion öffnet; nach dem Öffnen und „Zurück“ trägt die Zeile weiter „ausgewählt“.
- [ ] **„Neues Datum“ bekommt seinen eigenen Klick** (`MacKeyboardTests`, Start mit `--ui-testing-leftovers`: „Altpapier …“ steht mit verstrichener Frist in „Als Nächstes“): WHEN auf den Knopf am Rand der Zeile geklickt
  THEN öffnet das Blatt für das neue Datum (`newDateTomorrow`), nicht das Detail.
- [ ] **Unverändert** (Diff-Prüfung, bestehende Tests): Wischen, Kontextmenü, Zeile im Erledigt-Fenster.

## Acceptance Criteria

- **AC-1:** GIVEN „Als Nächstes“ auf dem Mac WHEN eine Zeile mit der Maus nach oben oder nach unten auf einen anderen Platz gezogen wird THEN steht sie dort, und die Reihenfolge bleibt nach Wechsel der Liste und Rückkehr erhalten. Test: Ziehtest (CI), Bilder.
- **AC-2:** GIVEN eine Zeile in „Als Nächstes“ WHEN sie angeklickt wird THEN öffnet das Detail dieser Aufgabe und steht nach 2 s noch; „Zurück“ führt zur Liste, die Zeile ist markiert, die Reihenfolge unverändert. Test: Klicktest (CI).
- **AC-3:** GIVEN ein offenes Detail aus „Als Nächstes“ WHEN in der Seitenleiste eine andere Liste gewählt wird THEN zeigt sie die neue Liste; WHEN zurück auf „Als Nächstes“ THEN erscheint die Liste, kein Detail. Test: Listenwechsel-Test (CI).
- **AC-4:** GIVEN die Tasten aus #480 WHEN sie in „Als Nächstes“ gedrückt werden, auch nach einem Zug THEN verhalten sie sich unverändert. Test: Tasten-Test (CI).
- **AC-5:** GIVEN VoiceOver WHEN eine Zeile in „Als Nächstes“ angesagt wird THEN trägt sie die Rolle Taste, die Standardaktion öffnet, „ausgewählt“ bleibt. Test: Prüfung der Merkmale im Klicktest (CI). Das Vorlesen selbst ist nicht automatisch belegbar (Diff-Prüfung der Merkmale).
- **AC-6:** GIVEN „Neues Datum“-Knopf, Wischen, Kontextmenü und die Zeile im Erledigt-Fenster WHEN benutzt THEN wie bisher; der Knopf öffnet das Blatt, nicht das Detail. Test: Knopf-Test (CI), Erledigt-Fenster im Tasten-Test (CI), Wischen und Kontextmenü per Diff-Prüfung.
- **AC-7:** GIVEN alle anderen Mac-Listen, iPhone und iPad WHEN geöffnet THEN behalten sie den `NavigationLink`, unverändert. Test: bestehende Unit- und UI-Tests, Diff-Prüfung (Verzweigung nur `#if os(macOS)` und `kind == .next`).
- **AC-8:** GIVEN beliebige Länge, Quelle und Ziel WHEN `moveNext` läuft THEN gilt die generische Reihenfolgeregel (Entfernen und Einsetzen, Ränge 1…n, `ViewRules.tasks(for: .next)` zeigt die Folge, keine Revision). Test: Zufallstest `moveNext` (von Anfang an grün, Absicherung).
- **AC-9:** GIVEN die Änderung WHEN die Liste angesehen wird THEN gibt es keinen neuen sichtbaren Text und kein neues Katalogwort, das Aussehen ist gleich. Test: Bilder vorher/nachher aus der CI, `scripts/test_catalog_languages.py` unverändert grün.
- **AC-10:** GIVEN Mac-Belege WHEN sie erhoben werden THEN nur aus der CI (Job „Mac Gallery (macOS)“, Artefakt `MacGallery`), Bilder geöffnet und beschrieben, nichts von Hennings Mac.

## Definition of Done

- [ ] Alle ACs belegt; Zufallstest `moveNext`, voller Unit-Lauf und Skript-Tests grün
- [ ] CI-Job „Mac Gallery (macOS)“ grün mit Ziehtest, Klick-, Listenwechsel-, Tasten- und Knopf-Test; Bilder geöffnet und beschrieben. Bleibt der Ziehtest rot: Analyse neu öffnen, nicht weiter probieren
- [ ] Simulator-Stufe 2 für iOS: `./scripts/sim.sh build` und `./scripts/sim.sh test-proof StartNumberTests` unverändert grün (Regression, iPhone-Verhalten unberührt)
- [ ] Doku: je ein Satz in `CLAUDE.md` und `docs/project/02-datenmodell-und-ansichten.md` („Als Nächstes“ lässt sich auf dem Mac ziehen; Zeile ohne `NavigationLink`, Detail aus Zustand `opened`)
- [ ] PR mit `Closes #1053`, CI grün, gemergt

## Abnahme

Stufe 1: Zufallstest `moveNext`, voller Unit-Lauf, Skript-Tests. Stufe 2: Mac-Belege aus der CI (Job „Mac Gallery (macOS)“), iOS-Simulator für die Regression.
Stufe 3: **Kein Pfad der Geräteliste berührt.**
Henning bekommt keine Testpunkte.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine neue.
- **Rationale:** Die Änderung folgt dem bestehenden Muster aus #1047 (Zeile ohne Steuerelement) und dem vorhandenen `.navigationDestination(item:)`; keine neue Abhängigkeit, kein Modell, keine Schemaänderung,
  und #480 AC-7 (Klick öffnet und markiert) bleibt erfüllt.

## Changelog

- 2026-12-11: Initial spec created
- 2026-12-11: Überholt: Messung widerlegt die Annahme, nur die Tests bleiben
