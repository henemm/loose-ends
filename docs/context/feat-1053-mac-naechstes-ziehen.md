# Context: #1053 (Epic #1042) Mac – Zeilen in „Als Nächstes“ mit der Maus ziehen

## Request Summary

In der Liste „Als Nächstes“ soll sich auf dem Mac eine Zeile mit der Maus an einen anderen Platz ziehen lassen, wie seit #1047 in
„Jetzt“. Ein Klick öffnet die Aufgabe weiterhin, die Tasten aus #480 bleiben. iPhone und iPad bleiben unverändert.

## Related Files

| Datei | Rolle |
|---|---|
| `LooseEnds/Views/TaskListView.swift` | `openRows` (Z. 438) trägt für `.next` schon `.onMove`; `openRow` (Z. 565) umschließt jede Zeile mit `NavigationLink`; `detail(_:)` (Z. 150) markiert beim Öffnen (`selectedID`); `keyed` (Tasten #480); `moveNext` speichert. |
| `LooseEnds/Views/StartPage.swift` | Vorbild `macNowRow` (Z. 172): Zeile ohne `Button`, `contentShape`, `onTapGesture`, `.isButton`, `accessibilityAction`. |
| `LooseEnds/App/ContentView.swift` | Z. 80: `NavigationStack { TaskListView(selection:tasks:) }`; dieselbe Instanz für jede Liste der Seitenleiste. |
| `LooseEnds/Views/CatalogPage.swift`, `TaskDetailView.swift` | Vorbilder für `.navigationDestination(item:)` mit eigenem Zustand. |
| `Shared/Services/TaskActions.swift` | `moveNext` (Z. 84) schreibt `nextRank` 1…n, unverändert wiederverwendet. |
| `LooseEnds/App/LooseEndsApp.swift` | Testdaten `--ui-testing-now-order`: „Anna anrufen“ und „Wäsche“ stehen in „Als Nächstes“. |
| `LooseEndsUITests/MacGalleryTests.swift`, `MacKeyboardTests.swift` | Mac-UI-Tests, laufen im CI-Job „Mac Gallery (macOS)“. |

## Existing Patterns

- Mac-Zeile, die gezogen wird: kein Steuerelement um die Zeile (#1047).
- Navigation aus Zustand: `.navigationDestination(item:)` außerhalb der `List`.
- Mac-Belege nur aus der CI, nie von Hennings Mac.

## Dependencies / Dependents

- Nach oben: `ViewRules.tasks(for: .next)`, `TaskActions.moveNext`, `ChosenRows`.
- Nach unten: `openRow` dient allen Listen; nur `.next` auf dem Mac darf sich ändern.

## Existing Specs

- `docs/specs/feat-1042-s4-jetzt-mac.md` (#1047, Nicht-Ziel „Als Nächstes“ → #1053), `docs/specs/feat-480-schnitt-1-liste.md` (Klick öffnet und markiert, Tasten).
- Beleg: `docs/artifacts/feat-1047-mac-jetzt-verschieben/diagnose-ziehen.md`, Variante `nextup` 0/2.

## Risks

1. Ohne `NavigationLink` muss der Klick das Detail auf demselben Stapel öffnen, „Zurück“ und die Markierung müssen bleiben.
2. Der neue Zustand „geöffnete Aufgabe“ überlebt einen Wechsel der Liste in der Seitenleiste (dieselbe View-Instanz) und hielte das Detail offen.
3. VoiceOver verliert die Rolle des Links, wenn sie nicht ersetzt wird.
4. Der Knopf „Neues Datum“ in der Zeile muss weiter eigene Klicks bekommen.

## Vorarbeit für die Analyse (Übergabe, 2026-12-11)

- Recherche: kein dokumentierter Weg, `onMove` mit `NavigationLink`-Zeilen auf dem Mac zu retten (Apple-Foren 680228, 744173, 732970);
  Apples Doku zu `navigationDestination(item:destination:)`: den Modifier nie in die `List` setzen, sondern außen an.
- Lösungsidee, noch nicht belegt: nur `#if os(macOS)` und nur `kind == .next` die Zeile wie `macNowRow` bauen, Klick setzt `@State opened: TaskItem?`,
  `.navigationDestination(item: $opened) { detail($0) }` außen; `opened = nil` bei `onChange(of: selection)` (Risiko 2). Andere Listen behalten `NavigationLink`.
- Alternative zum Abwägen: `NavigationLink` behalten und eigener Griff mit `draggable` (schaltet `onMove` ab, Forum 732970).
- Tests in der CI: Ziehen mit der Geste aus `testNowRowDraggedWithTheMouse` (Testdaten: „Anna anrufen“, „Wäsche“), Klick öffnet und markiert, „Zurück“,
  Wechsel der Liste bei offenem Detail, Tasten in „Als Nächstes“.
- Die ursprüngliche Vorgängersitzung w5D (#1060) ist geschlossen, das Board steht auf „In progress“.

## Analysis

**Typ:** Feature (Fortsetzung #1047), kein Rückschritt: Ziehen mit der Maus ging in „Als Nächstes“ auf dem Mac nie nachweislich.

**Problem:** Auf dem Mac fängt das Steuerelement um die Zeile den Mausdruck, bevor `onMove` der Liste ihn bekommt. In „Jetzt“ ist das mit
dem `Button` belegt (mit 0/2, ohne 2/2), in „Als Nächstes“ bewegt derselbe Zug mit `NavigationLink` nichts (0/2). Dass der Link die Ursache
ist, ist bis zum grünen Ziehtest eine begründete Annahme, kein Beleg.

**Allgemeine Aussage:** Jede Zeile von „Als Nächstes“ lässt sich auf dem Mac an jeden Platz ziehen; die Reihenfolge schreibt unverändert
`TaskActions.moveNext`. Alles andere (Klick, Tasten, Markierung, Wischen, Menü, „Neues Datum“) bleibt.

### Varianten

| | A: Zeile ohne Link, Navigation aus Zustand | B: Link behalten, `draggable`/`dropDestination` | C: nur Tasten ⌥↑/⌥↓ |
|---|---|---|---|
| Ziehen belegt | gleiche Zeilenform in „Jetzt“ 2/2 | nein, eigener Einfügestrich nötig | erfüllt die DoD nicht |
| App-Code | ca. 35 Zeilen, 1 Datei | ca. 80–120 Zeilen, 2 Dateien | ca. 25 Zeilen |
| Risiko | Detail auf demselben Stapel, Listenwechsel | zwei Zieharten, schaltet `onMove` ab | – |
| Kippende Entscheidung | keine ADR; #480 AC-7 bleibt erfüllt | Muster aus #1047 | DoD von #1053 |

**Empfehlung: A.** Nur unter `#if os(macOS)` und nur für `kind == .next`; alle anderen Listen, iPhone und iPad behalten `NavigationLink`.

### Umsetzung
- `TaskListView`: `@State opened: TaskItem?` (nur macOS); `openRow` verzweigt für `.next` in eine Mac-Zeile nach dem Muster `macNowRow`
  (contentShape, `.isButton`, `accessibilityAction`, Wischen, Menü, `paperRow`, `wideListRow`, `onTapGesture`).
- `.navigationDestination(item: $opened) { detail($0) }` außerhalb der `List`; `onChange(of: selection)` setzt `opened = nil`.
- `NavigationDestination` mit `TaskItem` gibt es schon zweimal in `TaskDetailView` (Teilaufgabe, übergeordnete Aufgabe), also kein neues Muster.

### Risiken und Prüfung
1. Der Mac baut die Liste auf dem Rückweg neu auf (#480, `ChosenRows`): geht `opened` schon beim Öffnen verloren, schlösse sich das Detail
   sofort. Prüfung: Klick öffnet, Detail steht nach 2 s noch, „Zurück“ führt zur Liste, Zeile ist markiert.
2. Listenwechsel in der Seitenleiste bei offenem Detail: die neue Liste muss erscheinen, nicht das alte Detail. Danach zurück auf
   „Als Nächstes“: Liste, kein Detail.
3. „Neues Datum“ in der Zeile bekommt seinen eigenen Klick (in „Jetzt“ dieselbe Verschachtelung).
4. Nach dem Ziehen bleiben Pfeiltasten und Leertaste wirksam.

### Umfang
1 App-Datei (ca. 35 Zeilen), 1–2 Testdateien, `CLAUDE.md`. Tests nur in der CI (Job „Mac Gallery (macOS)“). Keine Gestaltungsänderung: die Zeile
sieht aus wie heute, daher keine Vorschau. Kein Pfad der Geräteliste berührt.

**Nicht-Ziele:** ⌥↑/⌥↓ in „Als Nächstes“, Ziehen in anderen Listen, iPhone und iPad.

**Hinweis zum Verfahren:** Die drei Suchläufe und die Bewertung per Teilagent entfielen; betroffene Stellen, Specs und Abhängigkeiten standen
schon im Kontext und wurden direkt im Code gegengelesen.

**Offene Fragen an den PO:** keine.
