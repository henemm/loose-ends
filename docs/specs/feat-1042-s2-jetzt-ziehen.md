---
entity_id: feat-1042-s2-jetzt-ziehen
type: feature
created: 2026-12-05
updated: 2026-12-05
status: draft
workflow: feat-1045-jetzt-ziehen
---

# Spec: #1045 (Epic #1042, Schnitt S2) In „Jetzt“ halten und ziehen (iPhone, iPad, Mac)

## Approval

- [ ] Approved

Grundlage: Epic #1042, Entwurf A „Halten und ziehen“, von Henning am 2026-12-05 freigegeben (Kommentar an #1042; Kontext und Analyse:
`docs/context/feat-1045-jetzt-ziehen.md`). Festgelegt ist: **kein neuer sichtbarer Text, keine Griffe.** Die Zeile hebt sich beim langen
Drücken, eine Einfügelinie in Akzentfarbe zeigt den Zielplatz (Verhalten der System-`List`, nichts Eigenes). Zeilen mit Uhrzeit (Anker: heute
fällig, Uhrzeit noch voraus) lassen sich nicht ziehen. Das Knäuel steht zuoberst und lässt sich nicht ziehen. Die neue Reihenfolge bleibt, bis
die Zeile neu geschoben, erledigt, geparkt oder neu datiert wird (das Nullen von `nowSlot` erledigt S1, #1044). Vorgänger: `docs/specs/feat-1042-s1-jetzt-reihenfolge.md`
(Feld `TaskItem.nowSlot`, Regel `ViewRules.now`/`mix`). Dieser Schnitt baut **nur das Ziehen**; die Reihenfolge für Claude ist #1046 (S3), die Mac-Tasten #1047 (S4).

## Purpose

Henning will in „Jetzt“ eine freie Zeile mit dem Finger oder der Maus an eine andere Stelle bringen, und sie soll dort bleiben. S2 schreibt dafür
beim Ablegen den passenden `nowSlot` der gezogenen Zeile (und, wo es nötig ist, der slotlosen Zeilen darüber), damit die Regel aus S1 die Zeile genau
dort zeigt, wo sie abgelegt wurde.

**Rein regelbasiert, kein Modell.** Ohne Modell geht es hier nicht nur, es braucht auch keins: Die Ablage ist eine Zahl zwischen den Nachbarn.


**Was geschrieben wird:** die gezogene Zeile; dazu, nur wo nötig, damit sie genau an der Ablage steht, slotlose Zeilen über ihr (Schritt 6) oder freie Zeilen gleichen Schlüssels direkt unter ihr (Schritt 4). Kein Revisionseintrag. Ziehen zwei Geräte gleichzeitig, gewinnt wie bei `nextRank` der letzte Abgleich.

## Befund (korrigiert die erste Annahme)

„Jetzt“ steht auf zwei Wegen auf dem Bildschirm, beide über denselben Baustein `NowBlock` (`LooseEnds/Views/StartZones.swift`):

- **iPhone und schmales iPad:** `SidebarView`, Zweig `isCompact` (`List(selection:)`, Zeilen `previewRow`, Kennung `nowRow_`).
- **Mac und breites iPad:** `StartPage` (Zeilen `nowRow`/`macNowRow`, Kennung `startNowRow_`; die Seitenleiste dort ist ebenfalls `SidebarView`).

Beide Hosts müssen das Ziehen anschließen; `NowBlock` ist die gemeinsame Stelle.

## Source

- **File:** `Shared/Services/TaskActions.swift`
- **Identifier:** `TaskActions.moveNow(_:anchors:from:to:calendar:)`, `NowTasks.anchorIDs`, `ViewRules.nowKey`, `NowBlock(onReorder:)`

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `TaskItem.nowSlot`, `ViewRules.now`, `ViewRules.mix` (S1, #1044) | module | Feld und Regel, die die Ablage in eine Folge übersetzen; Tests lesen `ViewRules.now(...).all` |
| `TaskActions.moveNext` (#509) | module | Vorbild: Liste umstellen, Lage-Zustand ohne Revision, danach `actions.save("reorder")` |
| `TaskListView` `.onMove` für `.next` | view | Bestehendes Ziehmuster derselben Bibliothek |
| `StartZones.NowBlock`, `StartPage`, `SidebarView` | view | Hosts des Ziehens |
| `--ui-testing-now-order`, `ViewRules.clock()` (S1) | test seed | Seed mit fester Uhr 08:00 für den UI-Test |
| `cloudkit/schema.ckdb` | schema | **Unberührt**: `CD_nowSlot` kam mit S1 |

## Scope

### Affected Files

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `Shared/Services/TaskActions.swift` | MODIFY: `moveNow(_:anchors:from:to:calendar:) -> Bool` samt Helfer für den Schlüssel der Ablage | 68 |
| `Shared/Models/ViewRules.swift` | MODIFY: neu `ViewRules.nowKey` (aus `mix` herausgezogen, verhaltensneutral) und neu `NowTasks.anchorIDs` (die Anker, wie `now` sie schon bildet) | 19 |
| `LooseEnds/Views/StartZones.swift` | MODIFY: `NowBlock` bekommt `onReorder`, ruft in `.onMove` selbst `moveNow`, `.moveDisabled(true)` für Anker; AC-14: auf iOS zeichnen die gezeigten Zeilen ihre Trennlinie selbst (`NowRowLine`, `hasLine`, `lineUnderLast`) | 70 |
| `LooseEnds/Views/SidebarView.swift` | MODIFY: übergibt `onReorder: { actions.save("reorder") }` (NowBlock ruft `moveNow`, meldet nur bei `true`) | 14 |
| `LooseEnds/Views/StartPage.swift` | MODIFY: dasselbe; AC-14: gibt `lineUnderLast` mit (keine Perlenreihe darunter) | 24 |
| `LooseEnds/Views/TaskInteractions.swift` | MODIFY (PO-Freigabe 2026-12-05, sechste Datei): `pendingRow(inNow:)`, in „Jetzt“ auf iPhone/iPad ohne Menü | 11 |
| `LooseEnds/Views/Beads.swift` | MODIFY (PO-Freigabe 2026-12-05, siebte Datei, AC-14): die bestehende Bedingung „Perlenreihe zeigt etwas“ als `WeekStringRows.inUse` herausgezogen, verhaltensneutral | 8 |
| `LooseEndsTests/NowMoveTests.swift` (neu; oder Erweiterung von `NowOrderTests.swift`) | CREATE: Unit-Tests | zählt nicht (~120) |
| `LooseEndsUITests/StartNumberTests.swift` | MODIFY: UI-Test Ziehen | zählt nicht (~50) |
| `docs/project/02-datenmodell-und-ansichten.md`, `CLAUDE.md` | MODIFY (Doku, je ein Satz) | zählt nicht |

### Estimated Changes

- Dateien: **7 App-Swift-Dateien**; die sechste (`TaskInteractions.swift`, etwa 7 Zeilen) und die siebte (`Beads.swift`, etwa 6 Zeilen, für AC-14) hat der PO am 2026-12-05 freigegeben (Issue #1045). Kein weiterer Eintrag darf dazukommen.
- LoC: etwa 215 App-Code, Hinzufügungen und Löschungen zusammen wie in der Tabelle (68+19+70+14+24+11+8 = 214; Grenze ±250). Tests zählen nicht.

## Implementation Details

### Schritt 0 (zuerst, vor jedem anderen Code): Belegen im Simulator

Das Hauptrisiko ist belegt nur durch Berichte: Apple-Forum (Thread 757659) sagt, `onMove` zieht ohne Bearbeiten-Modus per langem Drücken; Thread 714612 nennt
`moveDisabled`-Fehler; **neben `.contextMenu` und `.swipeActions` ist es unbelegt.** Deshalb ist der erste Schritt in /50: einen Wegwerf-Aufbau (nur `.onMove` im `NowBlock`, ohne
`moveNow`) im iOS-27-Simulator zeigen mit zwei Aussagen: (1) langes Drücken **und Bewegen** zieht die Zeile; (2) langes Drücken **ohne Bewegen** öffnet weiter das
Kontextmenü. Tritt eine der beiden nicht ein, gilt der Rückfall (siehe Alternativen) und der Umfang wird vor dem Weiterbauen neu geschätzt.
**Ergebnis 2026-12-05:** Aussage (2) vertrug sich nicht mit (1) (ab etwa 0,7 s Halten wählte das Bewegen „Park“ aus dem Menü), der Rückfall trug nicht (Spike). Der PO hat entschieden: in „Jetzt“ kein Menü auf langem Drücken (AC-10); Aussage (2) gilt damit nicht mehr.
Mac: Ziehen in `List` ist nativ; zu prüfen ist, dass `Button`/`onTapGesture` in `macNowRow` den Zug nicht schlucken.

### `TaskActions.moveNow`

Signatur: `@discardableResult static func moveNow(_ rows: [TaskItem], anchors: Set<UUID>, from: IndexSet, to: Int, calendar: Calendar = .current) -> Bool`. Die Ankermenge kommt aus `NowTasks.anchorIDs`, die `ViewRules.now` ohnehin bildet (Uhr dort, `ViewRules.clock()`); so braucht `moveNow` keine eigene Uhr, und eine heute verstrichene Uhrzeit (freie Zeile, S1) ist kein Anker. Dieselbe Menge steuert `.moveDisabled` in `NowBlock`.
`rows` ist die **ganze** Folge `now.all`, auch wenn nur fünf Zeilen sichtbar sind: die Indizes der sichtbaren Vorderfolge sind dieselben wie in `all`, eine Ablage hinter
der fünften sichtbaren Zeile liegt vor `all[5]`. Gemeint ist die Semantik von `onMove` (Zielindex vor dem Entfernen gezählt). Liste umstellen, neue Stelle `i` der gezogenen Zeile, dann:

1. **Anker gezogen** (Id in `anchors`): nichts schreiben, `false` (Abwehr; `.moveDisabled` verhindert es schon in der Ansicht).
2. **Folge unverändert** (Ablage auf den eigenen Platz; bei `onMove` zählt der Zielindex vor dem Entfernen, also `to == from` oder `to == from + 1`): nichts schreiben, `false`, kein Speichern.
3. **Schlüssel der Nachbarn** (`ViewRules.nowKey`, gemeinsam mit `mix`, verhaltensneutral herausgezogen): Anker (Id in `anchors`) = Minute der Uhrzeit wie in `mix` (Stunde × 60 + Minute, übergebener Kalender), freie Zeile = `nowSlot`, ohne Slot = keiner.
4. **Oben und unten verschlüsselt** (`lo` darüber, `hi` darunter): bei `lo < hi` der Mittelwert `(lo + hi) / 2`.
   **Gleichstand (`lo == hi` = K)** entsteht, wo S1 Gleichstände zulässt: Anker und freie Zeile gleicher Minute (Anker zuerst), zwei freie
   Zeilen gleichen Slots (Folge nach Gruppe, nicht nach Lage), zwei Anker gleicher Minute. Regel:
   - **unterer Nachbar frei:** die gezogene Zeile und die direkt darunter folgenden freien Zeilen mit Schlüssel K (in ihrer sichtbaren Folge)
     bekommen gleichmäßig verteilte Schlüssel echt zwischen K und dem nächsten größeren Schlüssel der Liste (gibt es keinen: K + 1). So steht die
     gezogene Zeile genau an der Ablage, die folgenden behalten ihre sichtbare Folge; Zeilen darüber (Anker oder frei mit K) bleiben davor.
   - **unterer Nachbar Anker** (dann ist auch der obere ein Anker gleicher Minute, weil Anker den Gleichstand gewinnen): die Zeile bekommt K und
     steht hinter beiden Ankern; kein Wert passt dazwischen. Benannte Grenze, im Test festgehalten.
   **Benachbarte Gleitkommawerte** (`lo < hi`, aber kein Wert echt dazwischen; erst nach rund 50 Halbierungen in dieselbe Lücke) werden wie ein
   Gleichstand mit freiem unteren Nachbarn behandelt; ist der untere Nachbar dort ein Anker, bekommt die Zeile `lo` (benannte Grenze, kein Test).
5. **Oberer Rand** (über der Ablage keine Zeile mit Schlüssel, darunter eine mit Schlüssel `hi`): `hi − 1`. **Unterer Rand** (darunter keine
   Zeile mehr, darüber eine mit Schlüssel `lo`, keine slotlose dazwischen): `lo + 1`. **Liste ganz ohne Schlüssel, Ablage ganz oben:** die gezogene
   Zeile bekommt −1. **Liste ganz ohne Schlüssel, Ablage weiter unten:** Schritt 6 mit Basis 0 (die k slotlosen Zeilen darüber 1 … k, die gezogene
   k + 1). Schlüssel dürfen den Bereich 0…1440 verlassen (−1, über 1440); S1 sortiert jeden endlichen Wert.
6. **Variante (b), Schwanz ohne Slot** (technische Entscheidung des Tech Lead, für den Nutzer unsichtbar: er sieht nur, dass die Zeile dort bleibt, wo er sie ablegt; im PO-Briefing zur Freigabe am 2026-12-05 als unsichtbare Abweichung vom Ticket-Wortlaut genannt, Ampel grün) (slotlose freie Zeilen stehen nach S1 immer zusammenhängend am Ende, unter einer slotlosen Zeile folgt also nie eine mit Schlüssel): steht über der Ablage eine Zeile ohne Slot, bekommen die slotlosen Zeilen **oberhalb** der Ablage fortlaufend `letzter Schlüssel + 1 … + k`, die gezogene
   Zeile `+ k + 1`. Die darunter bleiben ohne Slot und folgen in alter Folge. So bleibt die Zeile genau, wo sie abgelegt wurde. Das weicht vom Issue-Wortlaut „nur die gezogene Zeile bekommt einen Slot“
   ab; der Satz war ein technischer Hinweis, Hennings Vorgabe ist „bleibt, wo ich sie hinschiebe“.
   Ganz slotlose Liste: Ablage am Ende = alle Zeilen darüber `1 … k` (Basis: Schlüssel 0 bzw. letzter vorhandener), gezogene `k + 1`.
7. **Keine Revision** für `nowSlot` (Lage-Zustand wie `nextRank`). Der Host ruft danach `actions.save("reorder")` **nur bei `true`**.

Funktion bleibt ≤ 50 LoC (Helfer für Nachbarschlüssel und Schwanz-Nummerierung ausgelagert).

### Ansicht

- `NowBlock(onReorder: (() -> Void)?)`: `NowBlock` besitzt `now` (wie heute) und ruft in `.onMove` selbst
  `TaskActions.moveNow(now.all, anchors: now.anchorIDs, from:, to:)` auf; nur bei `true` ruft es `onReorder()`, und der Host speichert dort
  (`actions.save("reorder")`). `.onMove` hängt nur am `ForEach`, wenn `onReorder` gesetzt ist; Anker-Zeilen (Id in `now.anchorIDs`)
  `.moveDisabled(true)`. Knäuel-Zeile und „N more“ stehen außerhalb des `ForEach`.
- `SidebarView` (Zweig `isCompact`, iPhone/schmales iPad) und `StartPage` (Mac/breites iPad) übergeben `onReorder`: `onReorder: { actions.save("reorder") }`.
- Mac: `macNowRow`/`keyed` (Pfeiltasten, Auswahl, #480) bleiben unverändert; die Mac-Tasten zum Verschieben sind #1047.

### Sichtbare Wirkung

Nur das neue Ziehen. Zahl über „Jetzt“, Symbolzahl, Mitgliedschaft und Knäuel bleiben unverändert (#637). Uhr, Widget und Startseite lesen die neue Folge schon aus `all`/`nowRows` (S1).
Die Abschrift für Claude folgt in #1046 (bis dahin die in S1 festgehaltene Abweichung).

## Alternativen

- **Technisch (Rückfall):** `.draggable`/`.dropDestination` statt `.onMove` (etwa +40 LoC App-Code, eigene Einfügelinie nötig). Nur, wenn Schritt 0 zeigt, dass `onMove` neben `.contextMenu` nicht
  startet oder das Menü verdrängt. Das wäre mit großer Wahrscheinlichkeit der Anlass, den Schnitt zu teilen (5. Datei am Limit). Keine ADR betroffen.
- **Variante (a)**, nur die gezogene Zeile bekommt einen Slot: falsch, wenn zwischen zwei nie verschobene (slotlose) Zeilen abgelegt wird; die Zeile springt vor den ganzen Schwanz nach oben. Verworfen.
- **Variante (c)**, alle freien Zeilen neu durchnummerieren: hält auch Zeilen fest, die sonst nach Rang oder Datum mitwandern würden, und schreibt bei jedem Zug an viele Aufgaben (Konflikt bei zwei Geräten). Verworfen.
- **Produkt:** Ordnen-Modus (Variante B) und Zeitschiene (Variante C) hat Henning am 2026-12-05 verworfen; Entwurf A gilt. Eine ADR ist nicht betroffen (ADR-17-Nachtrag steht in S1).

## Test Plan

### Automated Tests (TDD RED)

Unit-Tests `LooseEndsTests/NowMoveTests.swift` (feste Uhr wie `NowOrderTests`; geprüft wird die Folge `ViewRules.now(...).all` **nach** `moveNow`, nicht der Slot-Wert):

- [ ] GIVEN Anker 09:30, freie Zeilen A (Slot 600) und B (Slot 700), Anker 14:00 WHEN B vor A gezogen THEN `all` = Anker, B, A, Anker; B hat einen Slot echt zwischen 570 und 600.
- [ ] GIVEN zwei freie Zeilen mit Slots 600 und 601 WHEN eine dritte dazwischen THEN Folge stimmt (Mittelwert).
- [ ] GIVEN die erste Zeile von `all` ist ein Anker WHEN eine freie Zeile davor gezogen THEN sie steht zuerst (oberer Rand, erster Schlüssel − 1).
- [ ] GIVEN letzte Zeile hat Slot WHEN eine Zeile ans Ende gezogen THEN sie steht zuletzt (letzter + 1).
- [ ] GIVEN eine freie Zeile mit Slot 840 und ein Anker 14:00 (Gleichstand) WHEN eine Zeile ganz oben vor den Anker gezogen THEN sie steht vor dem Anker (oberer Rand, 839).
- [ ] GIVEN Anker 14:00 und darunter eine freie Zeile mit Slot 840 (Gleichstand) WHEN eine Zeile zwischen beide gezogen THEN Folge Anker, gezogene Zeile, freie Zeile; beide freien Schlüssel echt zwischen 840 und dem nächsten größeren.
- [ ] GIVEN zwei freie Zeilen mit Slot 700, eine aus `today` (oben) und eine aus `lined` WHEN eine dritte zwischen beide gezogen THEN sie steht zwischen ihnen, die untere bleibt darunter.
- [ ] GIVEN zwei Anker derselben Minute WHEN eine Zeile dazwischen abgelegt THEN sie steht hinter beiden (festgehaltene Grenze).
- [ ] GIVEN drei slotlose Zeilen X, Y, Z WHEN Z zwischen X und Y abgelegt (Variante b) THEN Folge X, Z, Y; X und Z haben Slots, Y bleibt slotlos.
- [ ] GIVEN eine ganz slotlose Liste WHEN die erste Zeile ans Ende gezogen THEN sie steht zuletzt und die übrigen Zeilen behalten ihre Folge.
- [ ] GIVEN eine Zeile WHEN sie auf den eigenen Platz abgelegt THEN Rückgabe `false` und kein `nowSlot` verändert.
- [ ] GIVEN ein Anker WHEN er gezogen wird THEN Rückgabe `false` und nichts geschrieben.
- [ ] GIVEN mehr als fünf Zeilen (gefaltet) WHEN eine der ersten vier (Index 0…3) an Index 5 der ganzen Liste gezogen THEN sie steht hinter der fünften, vor der sechsten Zeile.
- [ ] GIVEN ein Zug WHEN ausgeführt THEN `nowCount`, `count`, Menge der Ids in `all` und `knaeuel` sind unverändert und es entsteht keine `Revision`.

UI-Test, Stufe 2 (iPhone-Simulator), `LooseEndsUITests/StartNumberTests.swift`, Start mit `--ui-testing --ui-testing-now-order` (Seed S1: Zahnarzt 09:30 Anker, Anna Slot 600, Telefonat 14:00 Anker, Steuerbescheid heute ohne Zeit, Wäsche lined; feste Uhr 08:00):

- [ ] GIVEN Startseite mit der Standardfolge WHEN „Wäsche“ lang gehalten und über „Anna anrufen“ abgelegt THEN die Zeilen `nowRow_*` stehen nach `frame.minY` in der Folge Zahnarzt, Wäsche, Anna, Telefonat, Steuerbescheid, und `nowCount` zeigt weiter 5.
- [ ] GIVEN dieselbe Startseite WHEN „Zahnarzt“ (Anker) lang gehalten und gezogen THEN die Folge bleibt unverändert.
- [ ] GIVEN dieselbe Startseite WHEN eine freie Zeile, ein Anker oder die Knäuel-Zeile 0,5 / 1,0 / 1,5 s gehalten wird, ohne und mit Bewegen THEN öffnet sich kein Menü, die Zahl über „Jetzt“ bleibt 5 (nie 4), nichts ist geparkt (AC-10; `testLongPressWithoutMovingOpensNoMenu`, `testPressAndDragOpensNoMenu`).
- [ ] GIVEN eine per Wischen erledigte Zeile in „Jetzt“ im Abhak-Fenster WHEN sie 1,0 / 1,5 / 3,0 s gehalten wird THEN kein Menü, „Undo“ geht weiter (`testStruckThroughRowInNowOpensNoMenu`); Wischen erledigt weiter (`testSwipeStillCompletesInNow`).
- [ ] Mac: kein Test in diesem Schnitt (PO 2026-12-05, Ziehen mit der Maus samt `testNowRowDraggedWithTheMouse` wandert zu #1047); der Mac-Bau bleibt grün.
- [ ] Screenshot der neuen Folge angehängt. **Der Test prüft zu jeder Uhrzeit und überspringt sich nie** (feste Uhr). Das Ziehen wird robust gebaut: lange Haltezeit, Folge über die Lage prüfen, nicht über Animation.

Trennlinien (AC-14):

- [ ] GIVEN beliebige Zeilenzahl, Faltung und `lineUnderLast` (Zufall, fester Startwert) WHEN `NowBlock.hasLine` für jeden gezeigten Platz gefragt wird THEN hat jede gezeigte Zeile ausser der letzten eine Linie, die letzte genau dann, wenn `lineUnderLast` gilt und alle Zeilen gezeigt sind ohne Falt-Knopf (`NowMoveTests`).
- [ ] GIVEN die Startseite WHEN eine Zeile von unten in die Mitte, aus der Mitte ans Ende und von Mitte zu Mitte gezogen wird THEN Bild nach 2 s Ruhe, geöffnet und Zeile für Zeile beschrieben (`StartNumberTests`).
- [ ] GIVEN mehr als fünf Zeilen WHEN gefaltet THEN fünf Zeilen und der Falt-Knopf, Bild `now-folded` (`testMoreThanFiveRowsFolded`).
- [ ] Einmaliger Pixelvergleich der ungezogenen Liste gegen die Linie des Systems, 0 abweichende Pixel im App-Inhalt, Fälle wie in AC-14 (c).

Mac-Ziehen mit der Maus und Mac-Tasten sind #1047.

## Acceptance Criteria

- **AC-1:** GIVEN eine freie Zeile in „Jetzt“ WHEN sie auf iPhone oder schmalem iPad (`SidebarView`, `nowRow_`) lang gehalten und an eine andere Stelle gezogen wird THEN steht sie nach dem Ablegen genau dort, und die Folge bleibt nach Neuaufbau der Ansicht gleich. Test: UI-Test, `NowMoveTests`.
- **AC-2:** (geändert 2026-12-05, PO-Entscheidung „Mac zu #1047“) GIVEN ein breites iPad (`StartPage`, `startNowRow_`) WHEN dasselbe geschieht THEN gilt dasselbe; beide Hosts nutzen dieselbe `moveNow`. Der Mac ist nicht Teil dieses Schnitts: Das Ziehen mit der Maus war im ersten CI-Lauf nicht belegbar (die Zeile blieb an ihrem Platz) und wandert samt Test zu #1047; der Mac verhält sich wie vor #1045 und behält sein Kontextmenü. Test: `NowMoveTests` (gemeinsame Logik), Bildbelege iPad `d-ipad-ans-ende.png`, `d-ipad-in-die-mitte.png`.
- **AC-3:** GIVEN eine Zeile mit Uhrzeit (Anker) WHEN man versucht, sie zu ziehen THEN bewegt sie sich nicht und nichts wird geschrieben (`.moveDisabled`, `moveNow` gibt `false`). Andere Zeilen dürfen vor, zwischen und hinter Ankern abgelegt werden. Test: UI-Test, `NowMoveTests`.
- **AC-4:** GIVEN das Knäuel WHEN „Jetzt“ angezeigt wird THEN steht es weiter zuoberst und lässt sich nicht ziehen; es ist nicht Teil von `moveNow`. Test: `NowMoveTests` (`knaeuel` unverändert), Screenshot.
- **AC-5:** GIVEN Nachbarn mit Schlüsseln WHEN abgelegt wird THEN bei `lo < hi` der Mittelwert; bei Gleichstand K mit freiem unteren Nachbarn bekommen die gezogene und die folgenden freien Zeilen mit K verteilte Schlüssel echt zwischen K und dem nächsten größeren Schlüssel (sonst K + 1), die Zeile steht genau an der Ablage; bei zwei Ankern gleicher Minute steht sie hinter beiden; am oberen Rand erster − 1, am unteren letzter + 1. Test: `NowMoveTests`.
- **AC-6:** GIVEN slotlose Zeilen über der Ablage WHEN abgelegt wird THEN werden sie (Variante b) fortlaufend nummeriert, die gezogene Zeile erhält den Schlüssel danach, die darunter bleiben slotlos; die gezogene Zeile springt nicht. Test: `NowMoveTests`.
- **AC-7:** GIVEN eine Ablage auf den eigenen Platz oder ein gezogener Anker WHEN `moveNow` läuft THEN Rückgabe `false`, kein Feld geschrieben, der Host speichert nicht. Test: `NowMoveTests`.
- **AC-8:** GIVEN eine gefaltete Liste (fünf von mehr Zeilen sichtbar) WHEN eine Zeile an die Stelle hinter der fünften gezogen wird THEN wirkt `moveNow` auf der ganzen Folge `all` (kein Versatz durch die Faltung). Test: `NowMoveTests`.
- **AC-9:** GIVEN ein Zug WHEN ausgeführt THEN sind Zahl über „Jetzt“, Symbolzahl, Mitgliedschaft und Knäuel unverändert und es entsteht keine Revision (#637, ADR-17). Test: `NowMoveTests`, `StartNumberTests`.
- **AC-10:** (geändert 2026-12-05, PO-Entscheidung nach F001 und Spike `docs/artifacts/feat-1045-jetzt-ziehen/spike-ruckfall.md`) GIVEN eine Zeile in „Jetzt“ WHEN sie lang gedrückt wird (gleich wie lange, mit oder ohne Bewegen) THEN öffnet sich **kein** Kontextmenü und kein Menüeintrag wird ausgelöst; mit Bewegen wird gezogen. Die Zeilen in „Jetzt“ (freie Zeilen, Anker, Knäuel-Zeile und die durchgestrichene Zeile im Drei-Sekunden-Fenster nach dem Abhaken, `pendingRow(inNow:)`) tragen auf iPhone und iPad kein `.contextMenu` mehr; der Mac behält es (Rechtsklick, kein Konflikt mit dem Ziehen; `nowRowMenu`, Beleg: Mac-Bau und `MacGalleryTests.testNowRowDraggedWithTheMouse` in der CI); Erledigen, Parken, Verschieben usw. bleiben per Wischen und über „…“ in der Detailansicht (`TaskInteractions.menu`) erreichbar. Alle anderen Listen behalten das Menü auf langem Drücken. Test: UI-Test mit Haltezeiten 0,5 / 1,0 / 1,5 s (nie Zahl 4, nie „Parked“), Wischen geht weiter.
- **AC-11:** Kein neuer sichtbarer Text, kein neues Katalogwort, kein Griff; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- **AC-12:** Der Schlüssel-Helfer aus `ViewRules.mix` ist verhaltensneutral: `NowOrderTests` und `NowRuleTests` laufen unverändert grün. Test: bestehende Unit-Tests.
- **AC-13:** Das Ziehen ist im Simulator belegt: Folge vorher/nachher, Screenshot geöffnet und beschrieben. Test: `./scripts/sim.sh test-proof StartNumberTests`.
- **AC-14:** (neu 2026-12-05, Befund der Validierung: die Liste des Systems stellt die Trennlinie unter einer abgelegten Zeile nicht wieder her) Auf iPhone und iPad zeichnen die gezeigten Zeilen von „Jetzt“ ihre untere Trennlinie selbst; keine hängt an der Linie des Systems. Ob eine Zeile eine Linie hat, ist eine reine Funktion ihres Platzes (`NowBlock.hasLine(at:shown:total:lineUnderLast:)`): jede gezeigte Zeile ausser der letzten hat eine; die letzte nur, wenn der Aufrufer `lineUnderLast` setzt (breite iPad-Startseite ohne Perlenreihe darunter) und kein „N more“/„Show less“ folgt. Weil die Funktion keinen Zustand und keine Vorgeschichte kennt, stehen die Linien nach jeder Folge von Zügen wie in einer frisch aufgebauten Liste derselben Reihenfolge. Tests: (a) Unit-Test über beliebige Eingaben mit festem Startwert (`NowMoveTests`, Zufallswerte für Zeilenzahl, Faltung, `lineUnderLast`): genau die genannte Eigenschaft, dazu benannte Randfälle (eine Zeile, genau fünf, sechs gefaltet). (b) Bildbelege nach dem Zug aus `StartNumberTests`: `now-dragged-settled`, `now-dragged-to-end`, `now-dragged-middle`, `now-folded`. (c) Die ungezogene Liste ist pixelgleich zur Linie des Systems, Toleranz 0 abweichende Pixel im App-Inhalt (ohne Statusleiste und Home-Balken): Referenzbild `<fall>-system.png` mit ausgeschalteter eigener Linie, Vergleichsbild `<fall>-eigen.png` mit ihr, beide unter `docs/artifacts/feat-1045-jetzt-ziehen/linien-vergleich/`, Fälle `a-gefaltet`, `a-aufgeklappt`, `b-dunkel`, `c-knaeuel`, `d-ipad-hochformat`; dazu `now-default-order` gegen das Bild vor der Korrektur. Der Pixelvergleich ist ein einmaliger Beleg dieses Tickets, kein Dauertest. Ausgenommen und hingenommen: Während eine Wischaktion offen steht, bleiben die Linien sichtbar und die Linie unter der gewischten Zeile wandert mit ihr (Beleg `e-wischen-*`). Der Mac ist unverändert: alle Linienteile stehen unter `#if os(iOS)`, `lineUnderLast` wirkt dort nicht.

## Definition of Done

- [ ] Alle ACs belegt; `NowMoveTests`, bestehende Unit-Tests und der volle Unit-Lauf grün; Skript-Tests grün
- [ ] Simulator-Beleg `./scripts/sim.sh test-proof StartNumberTests`, Screenshot geöffnet und beschrieben; die Zeile wurde im Simulator wirklich gezogen (Schritt 0 und UI-Test)
- [ ] Doku: ein Satz in `docs/project/02-datenmodell-und-ansichten.md` und `CLAUDE.md` (bei `ViewRules`/`TaskActions`: „Jetzt“ lässt sich ziehen, `moveNow`)
- [ ] PR mit `Closes #1045`, CI grün, gemergt
- [ ] **CloudKit-Feld nach Production (aus S1, hier gebündelt):** vor dem nächsten TestFlight-Bau Deploy `CD_nowSlot` in der CloudKit-Konsole (Claude öffnet die Seite, Henning meldet sich nur an,
  Claude prüft: nur ein Zusatz, und deployt). Das Feld kam mit #1044, S2 ist der erste Schnitt, der es von Hand schreibt; in einem Zug erledigen, damit Henning nur einmal gebraucht wird.

## Abnahme

Stufe 1: `NowMoveTests`, voller Unit-Lauf, Skript-Tests. Stufe 2: Simulator (`./scripts/sim.sh build`, `launch`, `screenshot`, `./scripts/sim.sh test-proof StartNumberTests`), das geänderte Ziehen wird durchgespielt und belegt.
Stufe 3: **Kein Pfad der Geräteliste berührt.** (`Shared/Services`, `Shared/Models`, `LooseEnds/Views` stehen nicht in der Liste; `Shared/Persistence/`, `project.yml`, Entitlements und `Info.plist` bleiben unberührt.) Henning bekommt in diesem Schnitt keine Testpunkte.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine neue.
- **Rationale:** Der Nachtrag zu ADR-17 („Jetzt“ ist von Hand ordenbar, Anker bleiben fest) steht schon in S1. S2 folgt den bestehenden Mustern (`.onMove` wie in „Als nächstes“, reine Funktion in `TaskActions`, keine Revision),
  ohne neue Abhängigkeit und ohne Modell.

## Changelog

- 2026-12-05: Initial spec created
- 2026-12-05: AC-10 geändert (PO): in „Jetzt“ kein Kontextmenü auf langem Drücken, langes Drücken = Ziehen; Rückfall `.draggable`/`.onInsert` erprobt und verworfen (Spike).
- 2026-12-05: AC-10 präzisiert (PO): der Mac behält das Kontextmenü; auch die durchgestrichene Zeile im Abhak-Fenster ist in „Jetzt“ auf iPhone/iPad ohne Menü, dafür sechste Datei `TaskInteractions.swift` freigegeben; Mac-Ziehtest für die CI-Galerie ergänzt.
- 2026-12-05: AC-14 neu (Befund der Validierung): eigene Trennlinien unter den Zeilen von „Jetzt“ auf iOS, weil die Linie des Systems nach einem Zug fehlte; siebte Datei `Beads.swift` (PO-Freigabe „In einem Stück“).
- 2026-12-05: AC-2 geändert (PO „Mac zu #1047“): der Mac ist nicht Teil dieses Schnitts, das Ziehen mit der Maus und sein Test wandern zu #1047. AC-14 präzisiert: reine Funktion `hasLine`, Zufallstest, Pixelverfahren, Mac unverändert; `nowStruckRow` für die freie durchgestrichene Zeile (Befunde F001/F004 der Gegenprüfung).
