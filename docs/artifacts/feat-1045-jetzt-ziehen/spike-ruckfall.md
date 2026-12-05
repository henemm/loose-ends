# Spike #1045: Rückfall-Bauart (`.onDrag`/`.draggable` statt `.onMove`) neben `.contextMenu`

Stand 2026-12-05, 13:30–14:15 Uhr MEZ, iPhone-17-Simulator (iOS 27.0), Seed `--ui-testing --ui-testing-now-order`,
Ausgangsfolge Zahnarzt, Anna anrufen, Telefonat, Steuerbescheid, Wäsche (Zahl 5).
Messgeste je Lauf (frischer App-Start): „Wäsche“ Mitte, `press(forDuration: X, thenDragTo: Anna-Zeile dy 0.2,
withVelocity: .slow, thenHoldForDuration: 0.5)`, 2 s warten, Folge über `frame.minY` der `nowRow_*`, Zahl `nowCount`.
Dazu „Halten 1,5 s ohne Bewegen öffnet das Menü“ (`menuDone` erscheint) und „Wischen nach rechts zeigt Erledigt“
(`swipeDone_*` erscheint). Messcode war Wegwerf-Code (eine UI-Testklasse plus Startargument-Weiche in
`NowBlock`/`previewRow`), er ist wieder entfernt; der Worktree steht byte-gleich auf dem onMove-Stand.

## Ergebnis

**Kein Kandidat trägt.** (a) und (b) lösen ab 0,7 s Halten denselben Menüeintrag aus wie `.onMove` („Park“, Zahl 4).
(c) mit eigener Vorschau löst nie einen Menüeintrag aus, verschiebt aber auch nie. Entscheidend: In dieser `List`
kommt ein Ablegen per `.onDrag`/`.draggable` **überhaupt nie** an, auch ganz ohne Kontextmenü (Kontrollarm „ohne
Menü“): `onDrag` wird gerufen (die Bewegung hebt die Zeile an), aber weder `onInsert` noch `dropDestination`
(an `ForEach` oder an der Zeile) wird je aufgerufen. Damit gibt es keine Rückfall-Bauart, die verschiebt.

## Messreihe

Ergebnis je Halten X: „nichts“ = Folge und Zahl unverändert; „Park“ = Wäsche verschwindet aus „Jetzt“, Zahl 4
(Bild `spike/a-hold-0.7.png`: „Parked 1“ im Inhaltsverzeichnis); „verschoben“ = Wäsche steht vor Anna.

| Kandidat | 0,5 s | 0,7 s | 1,0 s | 1,5 s | Halten ohne Bewegen → Menü | Wischen | Versuche |
|---|---|---|---|---|---|---|---|
| Basis `.onMove` (Vergleich, 1 Lauf) | nichts¹ | nichts, Menü bleibt offen | Park (4) | Park (4) | ja | ja | 1 |
| (a) `.onDrag` an der Zeile + `.onInsert` am `ForEach`, `.contextMenu` | nichts | Park (4) | Park (4) | Park (4) | ja | ja | 3 |
| (a) ohne `.contextMenu` (Kontrolle) | nichts | nichts | nichts | nichts | – (kein Menü) | ja | 3 |
| (b) `.draggable` + `.dropDestination` (`ForEach`; Versuch 3 zusätzlich je Zeile), `.contextMenu` | nichts | Park (4) | Park (4) | Park (4) | ja | ja | 3 |
| (b) ohne `.contextMenu` (Kontrolle) | nichts | nichts | nichts | nichts | – | ja | 2 |
| (c) = (a) + `.contextMenu(menuItems:preview:)` | nichts | nichts | nichts | nichts | ja | ja | 2 |
| (c) = (b) + `.contextMenu(menuItems:preview:)` | nichts | nichts | nichts | nichts | nicht messbar² | nicht messbar² | 2 |

¹ Im Auftrag gemessen verschob `.onMove` bei 0,5 s richtig; in diesem Lauf nicht. Die Synthetik ist bei 0,5 s also
grenzwertig, nicht verlässlich.
² Nach dem 1,5-s-Lauf von (c)+(b) wurde die App beim nächsten Start nie „idle“; der Testläufer brach ab und startete
neu (zweimal reproduziert). Ob eine hängende Drag-Sitzung zurückbleibt, ist offen; für die Bewertung unerheblich,
da (c)+(b) ohnehin nie verschiebt.

Protokoll der App (Wegwerf-Log): bei jeder Geste von (a) erscheint `onDrag start Wäsche` (teils auch für
Steuerbescheid/Anna, über die der Finger fährt), aber in keinem der 36 Läufe `onInsert`, `dropDestination` oder
`row drop`. Versuch 3 von (a) mit ausdrücklichem Typ `public.plain-text` und `loadItem` statt `loadObject`: unverändert.

## Recherche (ohne Websuche: in dieser Sitzung stand kein Websuch-Werkzeug zur Verfügung; Stand aus Apple-Doku)

- UIKit koordiniert `UIContextMenuInteraction` und `UIDragInteraction` an derselben Ansicht: Bewegt der Finger die
  angehobene Menüvorschau, schließt das Menü und eine Drag-Sitzung beginnt („lift from preview“; WWDC 2019,
  „Modernizing Your UI for iOS 13“, Abschnitt Context Menus; Doku `UIContextMenuInteraction`). Voraussetzung ist
  eine aktive Drag-Interaktion.
- Auf dem iPhone ist `UIDragInteraction.isEnabledByDefault` `false`, ebenso `UICollectionView/UITableView.dragInteractionEnabled`
  (Doku `UIDragInteraction.isEnabled`, `UITableView.dragInteractionEnabled`). SwiftUI-`List` liegt auf einer
  Collection View; ob `.onDrag`/`.draggable` in einer Listenzeile auf dem iPhone eine vollwertige Sitzung mit
  Ablegen in derselben Liste erzeugt, ist dort nicht zugesichert. Die Messung oben zeigt: hier nicht.
- Das Verhalten (b)/(a) „Menü gewinnt, Bewegung wählt einen Eintrag“ passt dazu: ohne laufende Drag-Sitzung bleibt
  die Bewegung beim Menü, und das Loslassen über einem Eintrag wählt ihn (Standard seit iOS 13).
- (c): Mit eigener Vorschau wählt die Bewegung keinen Eintrag; vermutlich, weil die eigene Vorschau den Finger nicht
  mehr über die Einträge führt. Ein Übergang in einen Drag findet trotzdem nicht statt (kein Ablegen).

## Grenzen

- XCUITest-Synthetik ist kein echter Finger: Tempo, Druck und Haltezeit sind fest. Ein echter Finger kann anders
  übergehen; belegt ist nur die Synthetik im Simulator. Nichts lief auf echten Geräten.
- Dass in der Kontrolle „ohne Menü“ auch die Synthetik nie ablegt, kann ein Simulator-/Synthetik-Effekt sein. Selbst
  dann wäre die Rückfall-Bauart im Simulator nicht belegbar (kein grüner UI-Test möglich), also für den Workflow
  unbrauchbar.
- Nicht erprobt (außerhalb des Auftrags): UIKit-Brücke (`UIViewRepresentable`/eigene Collection View mit
  `dragInteractionEnabled = true` und `UICollectionViewDropDelegate`), Ziehgriff (eigene Griff-Fläche nur für das
  Ziehen, Menü auf dem Rest der Zeile), Bearbeitungsmodus („Ordnen“-Knopf mit `EditButton`), Menü nur über den
  „…“-Knopf statt Langdruck in „Jetzt“.

## Bilder (`spike/`)

`onmove-hold-0.7.png` (Menü bleibt offen), `onmove-hold-1.0.png` (Park), `a-hold-0.5.png` (nichts),
`a-hold-0.7.png` (Park, Zahl 4), `a-menu.png` (Menü bei Halten ohne Bewegen), `a-swipe.png` (Wischen),
`a-nomenu-hold-1.0.png` (ohne Menü, nichts), `b-hold-0.7.png` (Park), `c-a-hold-1.0.png` (nichts, Zahl 5),
`c-a-menu.png` (Menü mit eigener Vorschau), `c-b-hold-1.5.png` (nichts, Zahl 5).
