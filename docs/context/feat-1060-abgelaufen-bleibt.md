# Context: #1060 — „Jetzt“: Abgelaufene Uhrzeit bleibt heute an ihrem Platz (Epic #1042)

## Request Summary
PO-Entscheidung Henning, 2026-12-11: Verstreicht in „Jetzt“ eine heutige Uhrzeit, bleibt die Zeile für den Rest des Tages dort stehen, wo
sie war, zeigt „Neues Datum“ und lässt sich ab dann ziehen. Heute springt sie ans Ende und fällt bei mehr als fünf Zeilen hinter „N weitere“.

## Befund (belegt)
- `ViewRules.now` (`Shared/Models/ViewRules.swift:192-210`): eine verstrichene Uhrzeit kommt über `leftovers` in `waiting` (oder `lined` mit
  Rang), ist kein Anker und hat nach `nowKey` (`:228`) nur dann einen Schlüssel, wenn `nowSlot` gesetzt ist. `mix` (`:215`) hängt Zeilen ohne
  `nowSlot` ans Ende. So festgelegt in #1044 AC-6, Test `NowOrderTests.passedTimeIsFree`.
- Ziehen ist schon erlaubt: `moveDisabled` nur für `anchorIDs` (`StartZones.swift:190`); „Neues Datum“ zeigt `TaskRow` über `MarginMark.passed`,
  unabhängig vom Platz.
- `TaskActions.moveNow` (`:97`) und `NowDrop` rechnen mit denselben Schlüsseln (`nowKey`); ändert sich nur `mix`, landet ein Zug neben einer
  verstrichenen Zeile falsch.
- Aufrufer von `moveNow`: `StartZones.swift:208` (Ziehen), `StartPage.swift:299` (⌥↑/⌥↓), Tests.

## Dependents
Widget, Uhr, Symbolzahl (`nowRows`, `nowCount`) und die Abschrift an Claude (`now.order` aus `NowTasks.all`, #1046) lesen dieselbe Regel und folgen
ohne eigene Änderung. Kein neues Feld, kein CloudKit-Schema, kein Vertrag.

## Risks
- Gleichstand: Zeilen, die unter einem Anker gleichen Schlüssels stehen (zwei Anker derselben Minute, Grenze aus #1045), dürfen beim Verstreichen
  nicht vor ihn rutschen.
- Alter `nowSlot` an einem Anker: `FieldCodec.apply(.dueDate)` löscht ihn bei jeder Datumsänderung. Übrig bleibt: „Als Nächstes“ + Uhrzeit an einem
  **späteren** Tag, vorher in „Jetzt“ gezogen.
- UI-Test: Randmarke liest `Date()`, die Reihenfolge `ViewRules.clock()` (08:00). Die Testzeile braucht eine Uhrzeit, die nach beiden vorbei ist.

## Analysis

### Type
Feature (Regeländerung, keine neue Gestaltung, kein neuer Text; deshalb keine Vorschau).

### Affected Files
| File | Change Type | Description |
|---|---|---|
| `Shared/Models/ViewRules.swift` | MODIFY | `NowTasks.passedIDs`; `nowKey`/`mix`: verstrichene heutige Uhrzeit ohne `nowSlot` behält die Minute ihrer Uhrzeit und den Vorrang im Gleichstand |
| `Shared/Services/TaskActions.swift` | MODIFY | `moveNow` nimmt `NowTasks` statt Liste und Ankermenge, damit es dieselben Schlüssel hat |
| `LooseEnds/Views/StartZones.swift`, `LooseEnds/Views/StartPage.swift` | MODIFY | Aufruf |
| `LooseEnds/App/LooseEndsApp.swift` | MODIFY | Testsaat `--ui-testing-now-passed` |
| `LooseEndsTests/NowOrderTests.swift`, `NowMoveTests.swift`, `NowKeyMoveTests.swift`, `LooseEndsUITests/StartNumberTests.swift` | MODIFY | Tests |

### Scope Assessment
5 App-Dateien, etwa +45/−20 LoC App-Code. Risiko niedrig.

### Technical Approach (Empfehlung)
Reine Regel: Schlüssel = Anker → Minute; sonst `nowSlot`, falls gesetzt; sonst Minute der Uhrzeit, falls **heute** verstrichen; sonst keiner.
Am nächsten Tag entfällt der dritte Fall von selbst, die Zeile steht am Ende.

### Alternativen
- **Beim Verstreichen `nowSlot` schreiben:** braucht einen Auslöser zur Uhrzeit (App zu = kein Auslöser), schreibt aus der Anzeige und würde den Platz
  am nächsten Tag behalten. Verworfen.
- **Verstrichene Aufgabe nach oben:** vom PO verworfen.
- Kippende Entscheidung: #1044 AC-6, zweiter Halbsatz, und der Nachtrag 2026-12-05 in `docs/project/00-entscheidungen.md` („ohne `nowSlot` am Ende“).

### Benannte Grenze
Alter `nowSlot` aus der Zeit vor dem Fälligkeitstag (siehe Risks) gilt nach dem Verstreichen wieder: Den Platz hat der Nutzer selbst gesetzt. Ihn
vom frisch gezogenen zu unterscheiden, bräuchte ein weiteres Modellfeld; dafür ist der Fall zu selten.

### Dependencies
#1044, #1045, #1047 (gemergt).

### Open Questions
Keine.

### Gegenprüfung am Code (2026-12-11, Folgesitzung)
- Gleichstand: Anker und heute verstrichene Zeilen teilen den Rang 0, unter sich nach Fälligkeit (verstrichen liegt immer vor kommend), freie Zeilen
  mit `nowSlot` Rang 1. So ändert das Verstreichen an der Reihenfolge nichts.
- `NowDrop` braucht keine neue Verzweigung: `isFree` bleibt „kein Anker“, eine verstrichene Nachbarzeile gleichen Schlüssels bekommt bei Bedarf über
  `spread` einen eigenen `nowSlot`. `tail()` greift nur bei Zeilen ohne Schlüssel, also nie bei einer heute verstrichenen.
- Seit `HEAD` gibt es keine neuen Stände auf `origin/main`, kein offener PR berührt die Dateien.
