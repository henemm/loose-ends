# Kontext: fix-1050-ziehtest-stabil (#1050)

## Auftrag
`StartNumberTests.testDraggedRowStaysWhereItWasDropped` fiel einmal im CI-Job `ui-smoke-lang (de)` aus
(Lauf 47572145128, Versuch 1, Job 145837854716): „After the drag: expected Wäsche here, found Anna anrufen“.
DoD: Ursache belegt mit Wiederholungsläufen (Rate vorher/nachher), Test robust ohne schwächere Aussage, 0 Ausfälle in ≥ 20 Wiederholungen.

## Befund aus vorhandenen Läufen (2026-12-04 bis 06, Werkzeug: Actions-API, Logs Versuch 1)
- 47572145128 Versuch 1, `ui-smoke-lang (de)`: Ziehtest rot (Fehler oben). Versuch 2 grün, `en` im selben Lauf grün.
- 47633799468 Versuch 1 (#1047), `ui-smoke-lang (de)`: **anderer** Test rot: `testStruckThroughRowInNowOpensNoMenu`
  (StartNumberTests.swift:375 „Held 1.5 s: the struck-through row …“). Gleicher Job, gleiche Klasse, ebenfalls Zeitverhalten.
- Ältere Fehlläufe auf `feat-1045-jetzt-ziehen` stammen aus der Entwicklung (Menü-Tests vor dem Umbau), nicht aus dem fertigen Stand.
- Die Ziehtests laufen außerdem in den UI-Smoke-Teilen (Shards); dort seit dem Merge kein Ausfall gefunden.

## Schrittprotokoll des Ausfalls (Artefakt `ui-smoke-de` 15955967416, `ui-smoke.log` Zeile 6875 ff.)
- t=21.64 s `Press nowRow_…(Wäsche) StaticText[0.5,0.5] for 0.5 seconds, then drag to nowRow_…(Anna) StaticText`
- t=21.65 → 24.07 s „Find“ der Quelle (2,4 s: Runner sehr langsam), 24.99 s „Synthesize event“, Ende 28.22 s.
- Danach Reihenfolge unverändert: das Ereignis wurde gesendet, die Zeile hat sich nicht bewegt.
- Auffällig: die Zeilen werden teils als `StaticText`, teils als `Button` gefunden (Kennung `nowRow_…` liegt nicht immer auf demselben Element).

## Betroffener Code
- `LooseEndsUITests/StartNumberTests.swift:128` `drag(_:onto:in:)`: `press(forDuration: 0.5, thenDragTo:…, withVelocity: .slow, thenHoldForDuration: 0.5)`;
  dieselbe Haltedauer 0,5 s direkt in `testMiddleRowDraggedToTheEnd` (Z. 164); `testMiddleRowDraggedToTheMiddle` nutzt `drag`.
- `testPressAndDragOpensNoMenu` (Z. 307 ff.) zieht mit eigener Haltedauer `hold`.
- App: `LooseEnds/Views/StartZones.swift:187–210` — `ForEach … .moveDisabled(anchor) … .onMove` in der `List` (kein Bearbeitungsmodus);
  das Abheben macht UIKits Ziehinteraktion der Liste nach ihrer Hebeverzögerung (`UIDragInteraction.liftBehavior .default`, Zahl nicht dokumentiert).

## Ähnliche Lösungen im Repo
- `CaptureSmokeTests.openMenu` (Z. 69 ff.): gestaffelte Haltedauer `[1.2, 1.5, 2.0]`, vorher auf `isHittable` warten, Erfolg prüfen, sonst länger (#114, #165).
- `mac-panel-repeat.yml` (#978): eigener Wiederholungs-Workflow mit `-test-iterations N` und Zählung je Arm — Vorbild für die Messung hier.

## Recherche
- Apple-Doku `press(forDuration:thenDragTo:withVelocity:thenHoldForDuration:)`: Drücken, Halten, Ziehen; Beispiel Tabellenzellen umsortieren.
  https://developer.apple.com/documentation/xcuiautomation/xcuielement/press(forduration:thendragto:withvelocity:thenholdforduration:)
- `UIDragInteraction.liftBehavior`: Standard nutzt die Standard-Hebeverzögerung, Zahl nicht dokumentiert.
  https://developer.apple.com/documentation/uikit/uidraginteraction/liftbehavior-swift.property
- Forum: Halten am Ende wirkt nicht immer wie erwartet (https://developer.apple.com/forums/thread/705304);
  `onMove` im Simulator unruhig (https://developer.apple.com/forums/thread/747456). Kein direkter Bericht zum Flackern.

## Risiken / offene Punkte für die Analyse
- Hypothese H1 (Issue): 0,5 s Halten liegt an der Hebeschwelle; auf langsamem Runner kein Abheben. Noch nicht belegt.
- H2: Ziel-Koordinate auf einem StaticText, der sich während der Ruhephase verschiebt.
- H3: Das Ziehen kommt an, aber die Ablage (`onMove`) wird verworfen.
- Wiederholungsmessung nur im CI möglich (lokal grün); dafür ein Wiederholungs-Workflow nach Muster #978.
- Nebenbefund `testStruckThroughRowInNowOpensNoMenu`: gleiche Klasse, gleicher Job, eigenes Ziel → eigenes Issue, nicht hier.

## Analysis

### Ursache (belegt am Fehllauf, Rate noch offen)
- Bildschirmaufnahme des Fehllaufs (Artefakt `ui-smoke-de` 15955967416): die **ganze Seite** samt Kopf rutscht hoch und federt zurück,
  keine Zeile hebt ab, keine Lücke. Die Geste wurde als **Scrollen (Pan)** gelesen, nicht als Ziehen. Ablage fand nie statt.
- Mechanismus: `press(forDuration: 0.5, …)` hält 0,5 s, dann sofort Bewegung. Die Hebeverzögerung der Ziehinteraktion ist bei Apple
  nicht als Zahl dokumentiert (Berichte nennen bis ~1 s). Auf dem überlasteten Runner (Find 2,4 s) erkennt die App das Abheben zu spät,
  die Bewegung geht an die Scrollansicht.
- Ausgeschlossen: H3 (Ablage verworfen; `TaskActions.moveNow` schreibt für Ziel Index 1, Unit-Tests `NowMoveTests`), H4 (Lesezeitpunkt:
  Fehler erst nach Leerlauf der App und erneutem Lesen), H2 (dy 0,2 ergibt „vor Anna“ = „nach Zahnarzt“, gleiches Ergebnis;
  StaticText/Button-Wechsel ändert nur Koordinaten).
- Gleiches Muster (0,5 s, sofort ziehen): `testDraggedRowStaysWhereItWasDropped`, `testMiddleRowDraggedToTheEnd` (eigener Aufruf),
  `testMiddleRowDraggedToTheMiddle` (über `drag`). `testPressAndDragOpensNoMenu` prüft keine Ablage (Nebenbefund, nicht hier).

### Recherche
- Apple: `press(forDuration:thenDragTo:withVelocity:thenHoldForDuration:)` ist der vorgesehene Weg zum Umsortieren von Zellen.
  https://developer.apple.com/documentation/xcuiautomation/xcuielement/press(forduration:thendragto:withvelocity:thenholdforduration:)
- `UIDragInteraction.liftBehavior` `.default`: „Standard-Zeitwerte“, keine Zahl; `.extended` hat längere Hebeverzögerung.
  https://developer.apple.com/documentation/uikit/uidraginteraction/liftbehavior-swift.property
- Stack Overflow (Anekdote): UIDragInteraction braucht „mindestens etwa eine Sekunde“ Druck.
  https://kiwix.lema.org/stackoverflow.com_en_all_2023-11/questions/51721091/how-to-start-drag-immediately-using-uidraginteraction

### Varianten
| | Aufwand | Maskierung echter Fehler | Wirkung |
|---|---|---|---|
| A Haltedauer fest erhöhen (Wert aus Messung, voraussichtlich 1,5 s) | gering, nur Testcode | keine, Aussage unverändert | hoch, falls Messung 0/20 zeigt |
| B Gestaffelt wiederholen nur bei Pan-Signatur (Reihenfolge exakt unverändert) | mittel | gering, aber eine Wiederholung bleibt eine Wiederholung | sehr hoch |
| C App meldet Abheben unter `--ui-testing` | hoch, App-Code | keine | `List.onMove` hat keinen Haken fürs Abheben → verworfen |
| D Druck/Bewegung/Loslassen getrennt | – | – | nur über private API → verworfen |

### Empfehlung
1. **Messung zuerst** (Ursache belegen, Rate vorher): neuer Wiederholungs-Workflow `now-drag-repeat.yml` nach Muster `mac-panel-repeat.yml`,
   nur die drei Ziehtests, Sprache de, `-test-iterations 20`, **ohne** Wiederholung bei Fehler, Arme Haltedauer 0,5 / 1,0 / 1,5 s
   (per `TEST_RUNNER_LE_DRAG_HOLD`, Standard im Test = gewählter Wert). Auswertung je Arm (Skript nach `mac_panel_repeat_summary.py`).
   Zeigt 0,5 s in CI keine Ausfälle: Arm unter CPU-Last (lokal und/oder CI) bzw. N erhöhen, bis die Rate vorher > 0 belegt ist.
2. **Fix A**: ein gemeinsamer Ziehhelfer für alle drei Tests mit der gemessenen Haltedauer; `testMiddleRowDraggedToTheEnd` nutzt ihn mit.
3. **Nachweis**: Nachher-Arm ≥ 20 Wiederholungen, 0 Ausfälle. B nur, wenn A das nicht schafft.
- Alternative mit gekippter Annahme: Ziehtests aus `ui-smoke-lang` herausnehmen (dort nur Zahl/Sprache prüfen) und die Ablage nur in den
  Smoke-Teilen halten — senkt die Last, behebt die Ursache aber nicht; verworfen.

### Umfang
Nur Testcode, ein Workflow und ein Auswerteskript; kein App-Code, kein Pfad der Geräteliste. Abnahme endet nach Stufe 2.

### Zweite Analyse (2026-12-07, Issue-Kommentar 7473872850)

**Allgemeine Aussage:** Ein Ziehen misslingt, wenn die Bewegung des Fingers endet, bevor das System die Ziehsitzung übernommen hat. Die Zeile hebt ab und erreicht das Ziel, die Liste macht aber keinen Platz; beim Loslassen fliegt die Zeile zurück, die Reihenfolge ist exakt die von vorher. Die Haltedauer ist dafür nicht die Ursache.

- Bildfolgen der drei Fehlfälle aus Lauf 47740673490 (1,5 s Wdh. 1 und 14, 0,5 s Wdh. 1): in keinem das frühere Bild „Seite scrollt“. Gestendatei der 1,5-s-Fälle identisch mit gelungenen Läufen (1,5 s halten, 144 pt in 0,576 s, 0,5 s halten).
- Lage: erste Wiederholung des ersten Arms in 7 von 10 Läufen ausgefallen (auch mit 1,5 s), sonst 5 in rund 600; die beiden anderen Ziehtests 0 von 1020, sie sind nie das erste Ziehen nach dem Simulatorstart.
- Summen ohne Last für `testDraggedRowStaysWhereItWasDropped`: 0,5 s 8/140, 1,0 s 1/140, 1,5 s 3/230. Der scheinbare Vorteil längerer Haltedauer kommt daher, dass 0,5 s immer der erste Arm war.
- Lokal nicht nachstellbar (3 von 3 grün, auch als erstes Ziehen nach Simulatorstart).
- 1,5 s bleibt richtig gegen das erste Bild unter Last (Zeile hebt nicht ab; 0,5 s 62/84, 1,5 s 0/55).

**Entscheidung:** Rückfall B der Spec wird gebaut (vom Issue-DoD gedeckt: staffeln wie die Menü-Tests). Nach dem Ziehen prüft der Helfer die Reihenfolge; ist sie exakt unverändert, höchstens zwei Zusatzversuche mit langsamerer Bewegung (100, dann 50 pt/s statt 250). Jeder Zusatzversuch wird im Protokoll gezählt und von der Auswertung je Arm und Test ausgewiesen, damit die Rate sichtbar bleibt.

**Alternativen:** nur langsamer ziehen ohne Zusatzversuch (Annahme mit 20 Wiederholungen bei rund 1,3 % nicht belegbar); Aufwärm-Ziehen (deckt nur den Kaltstart); länger am Ziel halten (Liste rückte in 0,6 s nicht um). Keine ADR betroffen.

**Messworkflow:** der `pull_request`-Auslöser von `now-drag-repeat.yml` entfällt; jeder Push startete einen langen Messlauf und hielt einen macOS-Runner rund 1,5 h.
