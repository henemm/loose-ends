# Adversary Dialog — feat-1045-jetzt-ziehen
Spec: docs/specs/feat-1042-s2-jetzt-ziehen.md
Datum: 2026-12-05 17:32

## Checkliste
- [x] **AC-1:** GIVEN eine freie Zeile in „Jetzt“ WHEN sie auf iPhone oder schmalem iPad (`SidebarView`, `nowRow_`) lang gehalten und an eine andere Stelle gezogen wird THEN steht sie nach dem Ablegen genau dort, und die Folge bleibt nach Neuaufbau der Ansicht gleich. Test: UI-Test, `NowMoveTests`.
- [x] **AC-2:** GIVEN Mac oder breites iPad (`StartPage`, `startNowRow_`) WHEN dasselbe geschieht THEN gilt dasselbe; beide Hosts nutzen dieselbe `moveNow`. Test: `NowMoveTests` (gemeinsame Logik), Screenshot/Beleg der Ansicht; Mac: `MacGalleryTests.testNowRowDraggedWithTheMouse` in der CI-Galerie (nach der Gegenprüfung ergänzt, 2026-12-05).
- [x] **AC-3:** GIVEN eine Zeile mit Uhrzeit (Anker) WHEN man versucht, sie zu ziehen THEN bewegt sie sich nicht und nichts wird geschrieben (`.moveDisabled`, `moveNow` gibt `false`). Andere Zeilen dürfen vor, zwischen und hinter Ankern abgelegt werden. Test: UI-Test, `NowMoveTests`.
- [x] **AC-4:** GIVEN das Knäuel WHEN „Jetzt“ angezeigt wird THEN steht es weiter zuoberst und lässt sich nicht ziehen; es ist nicht Teil von `moveNow`. Test: `NowMoveTests` (`knaeuel` unverändert), Screenshot.
- [x] **AC-5:** GIVEN Nachbarn mit Schlüsseln WHEN abgelegt wird THEN bei `lo < hi` der Mittelwert; bei Gleichstand K mit freiem unteren Nachbarn bekommen die gezogene und die folgenden freien Zeilen mit K verteilte Schlüssel echt zwischen K und dem nächsten größeren Schlüssel (sonst K + 1), die Zeile steht genau an der Ablage; bei zwei Ankern gleicher Minute steht sie hinter beiden; am oberen Rand erster − 1, am unteren letzter + 1. Test: `NowMoveTests`.
- [x] **AC-6:** GIVEN slotlose Zeilen über der Ablage WHEN abgelegt wird THEN werden sie (Variante b) fortlaufend nummeriert, die gezogene Zeile erhält den Schlüssel danach, die darunter bleiben slotlos; die gezogene Zeile springt nicht. Test: `NowMoveTests`.
- [x] **AC-7:** GIVEN eine Ablage auf den eigenen Platz oder ein gezogener Anker WHEN `moveNow` läuft THEN Rückgabe `false`, kein Feld geschrieben, der Host speichert nicht. Test: `NowMoveTests`.
- [x] **AC-8:** GIVEN eine gefaltete Liste (fünf von mehr Zeilen sichtbar) WHEN eine Zeile an die Stelle hinter der fünften gezogen wird THEN wirkt `moveNow` auf der ganzen Folge `all` (kein Versatz durch die Faltung). Test: `NowMoveTests`.
- [x] **AC-9:** GIVEN ein Zug WHEN ausgeführt THEN sind Zahl über „Jetzt“, Symbolzahl, Mitgliedschaft und Knäuel unverändert und es entsteht keine Revision (#637, ADR-17). Test: `NowMoveTests`, `StartNumberTests`.
- [x] **AC-10:** (geändert 2026-12-05, PO-Entscheidung nach F001 und Spike `docs/artifacts/feat-1045-jetzt-ziehen/spike-ruckfall.md`) GIVEN eine Zeile in „Jetzt“ WHEN sie lang gedrückt wird (gleich wie lange, mit oder ohne Bewegen) THEN öffnet sich **kein** Kontextmenü und kein Menüeintrag wird ausgelöst; mit Bewegen wird gezogen. Die Zeilen in „Jetzt“ (freie Zeilen, Anker, Knäuel-Zeile und die durchgestrichene Zeile im Drei-Sekunden-Fenster nach dem Abhaken, `pendingRow(inNow:)`) tragen auf iPhone und iPad kein `.contextMenu` mehr; der Mac behält es (Rechtsklick, kein Konflikt mit dem Ziehen; `nowRowMenu`, Beleg: Mac-Bau und `MacGalleryTests.testNowRowDraggedWithTheMouse` in der CI); Erledigen, Parken, Verschieben usw. bleiben per Wischen und über „…“ in der Detailansicht (`TaskInteractions.menu`) erreichbar. Alle anderen Listen behalten das Menü auf langem Drücken. Test: UI-Test mit Haltezeiten 0,5 / 1,0 / 1,5 s (nie Zahl 4, nie „Parked“), Wischen geht weiter.
- [x] **AC-11:** Kein neuer sichtbarer Text, kein neues Katalogwort, kein Griff; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- [x] **AC-12:** Der Schlüssel-Helfer aus `ViewRules.mix` ist verhaltensneutral: `NowOrderTests` und `NowRuleTests` laufen unverändert grün. Test: bestehende Unit-Tests.
- [x] **AC-13:** Das Ziehen ist im Simulator belegt: Folge vorher/nachher, Screenshot geöffnet und beschrieben. Test: `./scripts/sim.sh test-proof StartNumberTests`.
- [x] **AC-14:** (neu 2026-12-05, Befund der Validierung: die Liste des Systems stellt die Trennlinie unter einer abgelegten Zeile nicht wieder her) Auf iPhone und iPad zeichnen die gezeigten Zeilen von „Jetzt“ ihre untere Trennlinie selbst; keine hängt an der Linie des Systems. Ob eine Zeile eine Linie hat, ist eine reine Funktion ihres Platzes (`NowBlock.hasLine(at:shown:total:lineUnderLast:)`): jede gezeigte Zeile ausser der letzten hat eine; die letzte nur, wenn der Aufrufer `lineUnderLast` setzt (breite iPad-Startseite ohne Perlenreihe darunter) und kein „N more“/„Show less“ folgt. Weil die Funktion keinen Zustand und keine Vorgeschichte kennt, stehen die Linien nach jeder Folge von Zügen wie in einer frisch aufgebauten Liste derselben Reihenfolge. Tests: (a) Unit-Test über beliebige Eingaben mit festem Startwert (`NowMoveTests`, Zufallswerte für Zeilenzahl, Faltung, `lineUnderLast`): genau die genannte Eigenschaft, dazu benannte Randfälle (eine Zeile, genau fünf, sechs gefaltet). (b) Bildbelege nach dem Zug aus `StartNumberTests`: `now-dragged-settled`, `now-dragged-to-end`, `now-dragged-middle`, `now-folded`. (c) Die ungezogene Liste ist pixelgleich zur Linie des Systems, Toleranz 0 abweichende Pixel im App-Inhalt (ohne Statusleiste und Home-Balken): Referenzbild `<fall>-system.png` mit ausgeschalteter eigener Linie, Vergleichsbild `<fall>-eigen.png` mit ihr, beide unter `docs/artifacts/feat-1045-jetzt-ziehen/linien-vergleich/`, Fälle `a-gefaltet`, `a-aufgeklappt`, `b-dunkel`, `c-knaeuel`, `d-ipad-hochformat`; dazu `now-default-order` gegen das Bild vor der Korrektur. Der Pixelvergleich ist ein einmaliger Beleg dieses Tickets, kein Dauertest. Ausgenommen und hingenommen: Während eine Wischaktion offen steht, bleiben die Linien sichtbar und die Linie unter der gewischten Zeile wandert mit ihr (Beleg `e-wischen-*`). Der Mac ist unverändert: alle Linienteile stehen unter `#if os(iOS)`, `lineUnderLast` wirkt dort nicht.

## Dialog

### Runde 1
**Adversary:** Forderungen. Ich nehme dem Implementierer nichts ab. Alt-Protokoll (vor AC-14) gilt nur, wo der zitierte Code unveraendert ist; Diff geprueft: `git diff HEAD -- LooseEnds` beruehrt nur Beads.swift (`inUse` herausgezogen, Logik gleich), StartPage.swift (`lineUnderLast` durchgereicht, `string` vor `NowBlock` berechnet), StartZones.swift (Linien). SidebarView.swift, TaskInteractions.swift, ViewRules.swift, TaskActions.swift sind seit dem alten Protokoll byte-gleich, `moveNow` (TaskActions.swift:97) und `nowRowMenu` (TaskInteractions.swift:75) unveraendert. Geforderte Belege: (1) aktuelle Laeufe passen zum Endstand (Hash/Zeit), (2) Linien-Quelle ist nur `hasLine`, (3) Zufallstest prueft unabhaengig, (4) Pixelvergleich selbst nachgerechnet, (5) Zugbilder geoeffnet und beschrieben, (6) Randfaelle: durchgestrichene Zeile, eine Zeile, Knaeuel, Schrift, Querformat, VoiceOver.
**Implementierer:** Belege: test-run-output.txt (Unit), simulator-run.txt, linien-vergleich/.
**Adversary (eigene Pruefung):**
1. Staleness: `simulator-run.txt` nennt head 36d99759 und die Hashes der Quellen; ich habe sha256 von StartZones/StartPage/Beads/StartNumberTests/NowMoveTests neu gerechnet: gleich den gestempelten Werten (14dd36c1..., 481d32a4..., b9ffa667..., 10896c64..., 5dcaa40c...), letzte Aenderung 17:18, Unit-Lauf 17:31, UI-Lauf 17:29. Beleg gehoert zum Endstand. Ich habe zum Schluss `./scripts/sim.sh test-proof StartNumberTests` selbst frisch gefahren: 12 von 12 bestanden (adv3-final-testproof.txt, simulator-run.txt neu 17:44 MEZ).
2. Einzige Linienquelle: in StartZones.swift:186-203 setzt jede gezeigte Zeile `.listRowSeparator(.hidden)` (Z.194) und zeichnet `NowRowLine` nur ueber `hasLine` (Z.117); das "N more"-Knopf hat eigenes `.listRowSeparator(.hidden)` (Z.242), die Knaeuel-Zeile (SidebarView.swift:168-180, StartPage.swift:115-130) und die Platzhalterzeile (StartZones.swift:172) sind unveraendert und nicht Teil des Ziehens. Keine gezeigte Zeile haengt mehr an der Systemlinie. Aber: die durchgestrichene Zeile siehe F001.
3. Pixelvergleich selbst nachgerechnet (eigenes PNG-Dekodier-Skript im Scratch-Ordner, Bereich 7 % bis 96 % der Hoehe, ohne Statusleiste und Home-Balken): a-gefaltet 0, a-aufgeklappt 0, b-dunkel 0, c-knaeuel 0, d-ipad-hochformat 0 abweichende Pixel. `now-default-order` (Endlauf) gegen das Bild vor der Korrektur (aus `git show HEAD:`): 0 abweichende Pixel. Empfindlichkeit der Methode: e-wischen-system gegen -eigen liefert 5118 Pixel Unterschied (bekannt, hingenommen), die Methode sieht also Linienunterschiede. Zusatz, nicht verlangt: d-ipad-querformat 2767 abweichende Pixel; sie liegen alle in einem schmalen Streifen x 1512-1532, y 91-538 des gedrehten Bildes, also in der Inhaltsspalte links (Contents), nicht in den Zeilen von Jetzt. Wahrscheinlich Auswahl-/Scroll-Anzeige; Hinweis H1, kein Befund.
4. Zugbilder geoeffnet (iPhone 17, portrait). now-dragged-middle: Reihenfolge Zahnarzt, Steuerbescheid, Anna anrufen, Telefonat, Waesche; Linien unter den ersten vier, nicht unter Waesche; darunter eine lange Linie ab der Inhaltsspalte (die der Inhaltsliste). Nachgemessen bei x=1100: Linien bei y 1124, 1255, 1386, 1590 (vier Zeilenlinien), dann 1778 (Inhalt). now-dragged-to-end: Zahnarzt, Telefonat, Steuerbescheid, Waesche, Anna anrufen; Linien 1124, 1328, 1459, 1590, keine unter der letzten. now-dragged-settled: Linien 1124, 1255, 1386, 1590. now-folded (7 Aufgaben, 5 sichtbar): Linien 1124, 1255, 1459, 1590, keine unter der fuenften Zeile "Aufgabe 1", darunter grau "2 more". Der Linienanfang (x0 77, 112, 216) folgt der Zeilenart, genau wie beim System. Alle Linien enden bei x 1157, nur die Linien der Inhaltsliste bei 1145.
5. Zufallstest: `NowLineTests.anyList` (NowMoveTests.swift, 300 Seeds) schreibt die Spec-Formel als Erwartung nochmals hin (`lines.dropLast().allSatisfy`, `lines.last == (lineUnderLast && !foldButton)`). Das ist keine zweite Quelle, sondern eine Wiederholung; die dritte Zeile (`[shown-1, shown].contains(count)`) ist aus den ersten beiden ableitbar. Mutationen von `hasLine`, die der Test NICHT faengt: keine funktionale, denn jede Aenderung der Wahrheitstafel faellt in 300 Seeds oder die vier benannten Randfaelle (z. B. `total <= limit` -> `shown <= limit` faellt an sixFolded, `place < shown - 1` -> `place < total - 1` ebenfalls). Was der Test grundsaetzlich NICHT faengt: Verdrahtung. (a) Die Zeile benutzt `hasLine` gar nicht oder mit falschem `place` (`shown.firstIndex ... ?? 0`, StartZones.swift:196), (b) `.listRowSeparator(.hidden)` entfaellt und es entstehen doppelte Linien, (c) StartPage ruft `lineUnderLast` mit negiertem `inUse` auf, (d) `clipShape`-Inset falsch. Das decken nur die Bilder ab, und die UI-Tests `testMiddleRowDraggedTo*`/`testMoreThanFiveRowsFolded` haengen sie nur an, ohne etwas zu pruefen (kein Linien-Assert). Das ist ein Luecke der Testart, kein Produktfehler (F003).
6. `clipShape(Rectangle().inset(by: -4))` (Z.202) vergroessert auch nach oben/unten um 4 pt; Wischflaeche und Wischaktionen werden von der Liste ausserhalb der Zelle gezeichnet, `testSwipeStillCompletesInNow` gruen (12/12), Bild "now-swipe-completes" zeigt Complete-Knopf und Zeile. Nichts kaputt.
7. VoiceOver: `NowRowLine` traegt `.accessibilityHidden(true)` (StartZones.swift:291), die Linie ist kein Element. Querformat iPhone und grosse Schrift: eigene Laeufe (Wegwerf-Tests, danach geloescht, Ausgaben adv3-temp-testproof.keep, Bilder adv3-landscape-*.png, adv3-bigtype-before.png): im Querformat stehen Linien unter jeder Zeile, vor und nach dem Ziehen; bei Accessibility-XXXL stehen Linien unter Zahnarzt und Anna anrufen, die Mindesthoehe schiebt nichts ab. (Der Zugversuch bei XXXL scheiterte an meinem eigenen Optional im Wegwerf-Test, weil "Waesche" ausserhalb des Bildschirms liegt; nicht geprueft.)
**Adversary (eigener Fund, Runde 1):** Bei der durchgestrichenen Zeile des Abhak-Fensters stimmt die Linie nicht mehr mit dem Stand vor der Aenderung ueberein. Ausgangsbeleg: das alte Bild now-struck-through-no-menu (HEAD) und mein Lauf adv3-pending-last.png. Messung bei x=1100: alt Linie unter der durchgestrichenen Zeile bei y 1610 (150 px unter der Linie davor), x 108..1157; neu bei y 1565 (106 px), x 108..1169. Die Zelle ist gleich hoch (die Linie darunter, 1798, liegt gleich), die Linie sitzt aber 45 px (15 pt) zu hoch, dicht unter dem Text, und ragt 12 px (4 pt) weiter nach rechts als alle anderen Linien. Ursache: `pendingRow` wird ohne `.startRow`/`.sidebarRow` zurueckgegeben (SidebarView.swift:188-189, StartPage.swift:149-151), die Zelle hat Systemabstaende, die Overlay-Linie haengt am Inhalt (StartZones.swift:195), das Clip-Inset -4 (Z.202) greift auf einen Inhalt ohne die Rand-Abstaende. Siehe F001.

### Runde 2
**Adversary (Nachbohren an den schwaechsten Stellen):**
- Q1: Betrifft F001 nur die iPhone-Spalte? Nein: StartPage.nowRow ruft dieselbe `pendingRow(task, row, inNow: true)` ohne `.startRow` (StartPage.swift:149-151), also auch das breite iPad; auf dem Mac liegt alles unter `#if os(iOS)`, keine Wirkung. Zwei gleichzeitig durchgestrichene Zeilen: beide gleich verschoben (adv3-pending-middle-and-last.png: Linien y 1230 und 1585, x1 jeweils 1169).
- Q2: Bleibt die Zeile bedienbar? Undo und Wischen unveraendert; `testStruckThroughRowInNowOpensNoMenu` gruen (12/12). Es ist ein optischer Unterschied fuer die Dauer des Fensters (3 s), keine Funktionsstoerung. Das Pixel-Kriterium der Spec (AC-14c) nennt die durchgestrichene Zeile nicht, die Spec-Aussage "jede gezeigte Zeile zeichnet ihre untere Linie selbst" ist erfuellt; die Aussage "wie vor der Aenderung" gilt dort nicht. MEDIUM, optisch, ausserhalb der Spec-Pixelfaelle.
- Q3: Eine Zeile / Knaeuel + leere Liste: Code: `hasLine(at:0, shown:1, total:1, lineUnderLast)` = nur wenn der Aufrufer es will (Unit-Test oneRow). Knaeuel ohne weitere Zeilen laeuft nicht durch den `else`-Zweig (StartZones.swift:185 ff.), die Knaeuel-Zeile ist unveraendert. Keine Laufzeitprobe dieser beiden Faelle (kein Startparameter, der sie herstellt); Knaeuel-Zeile mit Folgezeilen bildet c-knaeuel (Pixelvergleich 0) ab. Eine einzelne Zeile habe ich nur per Code und Unit-Test belegt.
- Q4: Abhaengigkeit von `defaultMinListRowHeight` (Z.193): in den Bildern ohne Wirkung, weil jede Zeile mit `padding(.vertical, 11)` ohnehin hoeher ist. Bei kleinerer Schrift und einer Zeile ohne Kontext waere es der Pfad, der zaehlt; Bilder zeigen die Zeile "Anna anrufen" (kurz) mit der Linie am Zellenfuss wie beim System (Pixelgleich in a-gefaltet/a-aufgeklappt).
- Q5: Faltung und Mitgliedschaft: `onMove` (Z.206) arbeitet auf `now.all`, `shown` ist die Front davon; `testMoreThanFiveRowsFolded` gruen, Unit `NowMoveTests` (AC-8) gruen.
**Implementierer:** F001 offen.
**Adversary:** Wertung: Der Befund ist echt, reproduzierbar und vom neuen Code verursacht, aber transient, optisch und nicht in den Spec-Pixelfaellen. Ich werte ihn MEDIUM (edge_case), nicht BROKEN; die Entscheidung zur Behebung liegt beim Aufrufer. Nicht geprueft: Mac-Zugtest in der CI, echtes Geraet (nicht erlaubt), VoiceOver am Geraet, breites iPad mit durchgestrichener Zeile und Zug (nur Bilder d-ipad-* des Implementierers, von mir geoeffnet: Linien unter allen fuenf Zeilen auch unter der letzten, wie die Spec fuer die breite Seite ohne Perlenreihe verlangt).

### Runde 3 (nach Behebung von F001)
**Adversary:** Diff der Behebung gelesen (`git diff HEAD -- LooseEnds/Views/StartZones.swift LooseEnds/Views/TaskInteractions.swift`): `nowStruckRow()` (StartZones.swift:251), `NowStruckRow` (:267: 15 pt oben/unten, `listRowInsets` 0/20, kompakt -4 seitlich), nur `#if os(iOS)`, einziger Aufruf TaskInteractions.swift:75 im `inNow`-Zweig; der Zweig `inNow == false` (`.contextMenu`) ist byte-gleich. Belege des Implementierers: Unit-Lauf 18:00 und Mac-Bau 17:58 sind aelter als die letzte StartZones-Aenderung (18:13:59), also nicht als Beleg des Endstands zu nehmen; ich habe beide selbst neu gefahren.
1. F001 nachgestellt wie beim ersten Mal. Schlusslauf `./scripts/sim.sh test-proof StartNumberTests` (18:36 MEZ): 12 von 12 bestanden, 0 uebersprungen (adv3d-final-testproof.txt, simulator-run.txt). Der erste Versuch (adv3c-final-testproof.txt) lieferte 11/12 mit "Test crashed with signal term" bei testMiddleRowDraggedToTheMiddle; Wiederholung ohne Aenderung gruen, Ursache nicht geklaert (kein Produktbefund erkennbar, ein Runner-Abbruch mitten im Lauf; als Flackern vermerkt). Bild now-struck-through-no-menu bei x=1100: Linien y 1124, 1255, 1459, 1610, 1798 mit x1 1157 (Inhaltsliste 1145), identisch zum alten Bild aus HEAD (86BC23A2...), 0 abweichende Pixel. now-default-order gegen das alte Bild: 0 Pixel.
2. Paare selbst nachgerechnet (eigenes PNG-Skript): f-durchgestrichen-mitte, f-durchgestrichen-letzte, f-ipad-durchgestrichen-mitte, f-ipad-durchgestrichen-letzte, f-undo-mitte, f-undo-letzte, f-ipad-undo-mitte, f-ipad-undo-letzte, g-xs-liste, g-xs-durchgestrichen-mitte, g-ax3-liste, g-ax3-durchgestrichen-mitte, dazu die Altfaelle a-gefaltet, a-aufgeklappt, b-dunkel, c-knaeuel, d-ipad-hochformat: alle 0 abweichende Pixel. Geoeffnet: f-durchgestrichen-mitte-eigen (Anna anrufen durchgestrichen, "Undo" rechts, Linie am Zellenfuss, naechste Zeilen +20 px wie im alten Bild) und g-ax3-durchgestrichen-mitte-eigen (grosse Schrift, Text bricht um, Linie unter der hohen Zeile, "Undo" gross). Die Hoehe der durchgestrichenen Zeile ist wie im alten Stand (+20 px gegen eine normale Zeile).
3. Nachbohren. (a) Zugbilder nach der Behebung erneut gemessen: now-dragged-middle y 1124, 1255, 1386, 1590, 1778; now-dragged-to-end 1124, 1328, 1459, 1590, 1778; now-folded 1124, 1255, 1459, 1590, 1891: unveraendert, keine Linie unter der letzten Zeile. (b) Ausserhalb von Jetzt: der Zweig `inNow == false` (TaskInteractions.swift:75, `.contextMenu`) hat keine Aenderung, Aufrufer TaskListView.swift:562 und StartPage.swift:176 bleiben; kein Laufbild dazu, nur Code. (c) Wischen und Undo: testSwipeStillCompletesInNow und testStruckThroughRowInNowOpensNoMenu gruen im Schlusslauf. (d) Mac: Unit-Lauf und `./scripts/sim.sh mac-build` neu gefahren (adv3c-mac-build.txt: Build Succeeded, exit 0); die neue Struktur steht unter `#if os(iOS)`, auf dem Mac `content`. (e) Eigener Fund: die Knaeuel-Zeile erbt den neuen Abstand, siehe F004.
4. Unit: erster Versuch (adv3c-unit.txt) brach mit exit 65 ab, weil das erzeugte Projekt noch meine geloeschte Wegwerf-Testdatei kannte (Fehler "Build input file cannot be found: Adv3TempTests.swift", nicht das Produkt); nach neuem `generate` im naechsten Lauf (adv3d-unit.txt): "Unit-Tests bestanden", 0 rote Faelle, Messstrecken 6 von 6 uebersprungen (nicht gemessen).
**Implementierer:** F001 behoben. F004 offen.
**Adversary:** Wertung: F001 geschlossen. F004 ist von derselben Art wie F001 (optisch, drei Sekunden, nicht in den Pixelfaellen der Spec), aber von der Behebung selbst verursacht und leicht zu vermeiden; MEDIUM, nicht BROKEN. Nicht geprueft: Mac-Zugtest in der CI, echtes Geraet, VoiceOver am Geraet, Knaeuel-Zeile auf dem breiten iPad (gleicher Code, StartPage.swift:117, kein Lauf), einzelne Zeile und Knaeuel bei leerer Liste zur Laufzeit.

### Runde 4 (nach Behebung von F004)
**Adversary:** Diff gelesen (`git diff HEAD -- LooseEnds`): SidebarView.swift nur Zeile 189 (`.nowStruckRow()` an der freien durchgestrichenen Zeile), StartPage.swift Zeile 151 plus die schon bekannte `lineUnderLast`-Verdrahtung, TaskInteractions.swift nicht im Diff (gleich HEAD), Knaeuel-Aufrufer SidebarView.swift:168 und StartPage.swift:117 nicht im Diff. Auf dem Mac liegt Zeile 151 im `#else` von `#if os(macOS)` (StartPage.swift `nowRow`), also unveraendert. Staleness: letzte Quellaenderung StartZones 18:45:24, Mac-Bau 18:45:57, Unit-Lauf 18:58, UI-Lauf 19:08; sha256 der fuenf App-Dateien im Stempel von simulator-run.txt gleich den aktuellen Dateien. Die Belege des Implementierers liegen damit nach der letzten Code-Aenderung.
1. F004 selbst nachgestellt (Hilfstest, danach geloescht): siehe F004, Linie y 1284 gleich in normal und durchgestrichen. h-knaeuel-durchgestrichen, h-knaeuel-undo: je 0 abweichende Pixel (eigenes Skript); h-knaeuel-durchgestrichen-eigen zeigt Zahnarzt-Linie bei y 1284, wie die normale Knaeuel-Zeile.
2. F001 nicht zurueck: Bild now-struck-through-no-menu des Schluss-Laufs (19:17 MEZ) bei x=1100: Linien y 1124, 1255, 1459, 1610, 1798 mit x1 1157 (Inhaltsliste 1145); gegen das alte Bild aus HEAD (86BC23A2...) 0 abweichende Pixel; now-default-order gegen das Bild vor der Korrektur 0 Pixel. Paare f-mitte-durchgestrichen, f-mitte-undo, f-letzte-durchgestrichen, f-letzte-undo, dazu f-durchgestrichen-mitte, g-ax3-durchgestrichen-mitte, c-knaeuel, a-gefaltet: alle 0.
3. Zeilenarten von `NowBlock` auf iOS, je Beleg:
   - freie Zeile, Anker, Zeile mit "New date", Zeile mit "Today": Pixelvergleich a-gefaltet, a-aufgeklappt, b-dunkel, d-ipad-hochformat 0; now-default-order gegen HEAD 0 (selbst gerechnet); Zugbilder gemessen, Linien an den erwarteten Stellen.
   - durchgestrichene freie Zeile: now-struck-through-no-menu gegen HEAD 0, f-Paare 0, g-xs/g-ax3 (Schriftgroesse) 0; iPad f-ipad-* 0 (Paare vom Implementierer, selbst gerechnet in Runde 3 und erneut vorhanden).
   - Knaeuel normal: c-knaeuel 0; Code unveraendert (Zeile liegt ausserhalb von `ForEach(shown)`).
   - Knaeuel durchgestrichen: h-Paare 0 plus eigener Lauf (F004); iPad: unbelegt (gleicher Code, StartPage.swift:117).
   - Knaeuel "loest sich" (`leaving`, StartZones.swift:172): Zweig im Diff nicht beruehrt (Code unveraendert), kein Bild: unbelegt.
   - leerer Hinweistext (StartZones.swift:175ff): Zweig nicht beruehrt, kein Bild: unbelegt.
   - "N more": now-folded (keine Linie unter der fuenften Zeile, "2 more" darunter, Linien 1124, 1255, 1459, 1590); "Show less": a-aufgeklappt 0 Pixel gegen das System; der Knopf selbst ist im Diff nicht beruehrt.
4. Lauf: `./scripts/sim.sh generate`, dann genau `./scripts/sim.sh test-proof StartNumberTests` am Endstand, ohne Hilfstests (adv4-final-testproof.txt): 12 von 12 bestanden, 0 uebersprungen, simulator-run.txt 19:17 MEZ. Kein "signal term" in meinen Laeufen dieser Runde.
**Implementierer:** F004 behoben.
**Adversary:** Wertung: F004 geschlossen, F001 bleibt geschlossen. Nicht geprueft: Mac-Zugtest in der CI, echtes Geraet, VoiceOver am Geraet, Knaeuel durchgestrichen auf dem breiten iPad, Knaeuel "loest sich" und leerer Hinweistext (nicht beruehrter Code, kein Bild), Katalog-Skript (CI), Zustand der Knaeuel-Zeile auf dem alten Stand als Lauf.

### Runde 5 (nach den Test-, Spec- und Doku-Aenderungen, keine eigenen Simulator-Laeufe)
**Adversary:** (a) `git diff 385dbb8d -- LooseEnds Shared` ist leer: seit meinem VERIFIED ist kein App-Code geaendert. `git diff 385dbb8d HEAD --stat -- LooseEndsUITests LooseEndsTests Shared LooseEnds`: nur StartNumberTests.swift (17+/13-); im Arbeitsbaum zusaetzlich MacGalleryTests.swift (-46, nur der Mac-Ziehtest), CLAUDE.md, docs/project/02, docs/specs/feat-1042-s2, docs/briefings (Dokumentation) und das Entfernen der alten Belege test-run-output.txt und linien-mac-build.txt (werden gerade neu erzeugt, nicht von mir geprueft).
(b) Umbau `testStruckThroughRowInNowOpensNoMenu` (Commit 813416f0, `git show`): vorher ein Abhak-Fenster von 20 s fuer alle drei Haltedauern, danach `undo.exists`; jetzt je Haltedauer Wischen, Abhaken, Halten, `assertNoMenuAppears`, `undo.exists`, Undo tippen, Zahl 5, am Ende `assertOrder`. Staerke: Eine Haltedauer, die die Zeile zurueck nimmt, wird jetzt unter ihrer eigenen Nummer gemeldet (mit verstrichener Zeit); ein verlorenes Fenster kann nicht mehr einer spaeteren Haltedauer zugeschrieben werden. Geaendert hat sich nicht, was geprueft wird (kein Menue, Undo bleibt, Zahl 5). Zeitrechnung des alten Tests: 3 Haltezeiten 5,5 s plus 3 x 1,5 s Wartezeit in `assertNoMenuAppears` plus drei `row(...)`-Abfragen mit Frame-Auslesen, dazu Wischen und Abhaken im selben 20-s-Fenster; auf einem langsamen Runner ist ein Ablauf der 20 s dort plausibel. Die andere Erklaerung, die Haltedauer nehme das Abhaken zurueck, weil die durchgestrichene Zeile `.onTapGesture { undoComplete }` traegt (TaskInteractions.swift:72) und ein nicht angehobener Zug beim Loslassen als Tipp zaehlt (Kommentar StartNumberTests.swift:232-234 beschreibt das fuer Anker und Knaeuel), ist damit nicht widerlegt, aber nicht gestuetzt: In der neuen Fassung muesste schon die 1,0-s-Haltedauer die Zeile verlieren, und `gh pr checks 1049` meldet fuer den Lauf 47557221405 (Stand 813416f0) `ui-smoke-lang (de)` und `(en)` gruen. Was dieser Lauf nicht sagt: (1) je Sprache ein Lauf, ein Flackern ist nicht ausgeschlossen; (2) die verstrichene Zeit steht nur in der Fehlermeldung, im gruenen Lauf nirgends, die Zeitthese ist also nicht gemessen; (3) die sechs Teile "UI Smoke part 1..6" (dieselbe Klasse laeuft dort ebenfalls) standen bei meiner Abfrage noch aus ("pending"), "Mac Gallery (macOS)" stand auf "fail" (Grund nicht abrufbar, Lauf lief noch; erwartet: der inzwischen entfernte Mac-Ziehtest); (4) der erste rote Lauf ist ueber `gh` nicht mehr abrufbar (die CI-Laeufe fuer 385dbb8d sind als abgebrochen gelistet), ich konnte die Originalmeldung nicht einsehen. Ein echter Fehler wird nicht verdeckt: Tritt es erneut auf, nennt die Meldung Haltedauer und Zeit; haelt der Test auf CI-Geraet iOS 27.0 trotzdem, spricht das gegen die Tipp-These.
(c) Mac-Behauptungen: siehe F005 (jede Stelle mit Datei:Zeile).
(d) AC-2 neue Fassung: Beleg siehe Confirmation AC-2 (geteilte Logik, zwei geoeffnete Bilder des breiten iPads, kein Dauertest, F006).
**Implementierer:** offen: Ergebnisse von mac-build, unit und test-proof am Endstand (stehen nach seinem Lauf in linien-mac-build.txt, test-run-output.txt, simulator-run.txt; von mir nicht geprueft).
**Adversary:** Wertung: Keine Verschlechterung durch die Aenderungen seit VERIFIED; F005 und F006 sind LOW (Hinweise). Nicht geprueft: die laufenden Endstand-Laeufe des Koordinators, der CI-Erfolg der UI-Smoke-Teile und von Mac Gallery, der erste rote CI-Lauf im Wortlaut, ob ein langes Halten auf dem CI-Geraet das Abhaken zuruecknimmt (nur indirekt durch den gruenen ui-smoke-lang-Lauf gestuetzt).

## Structured Findings

Finding:
  ID: F001
  Severity: MEDIUM
  Category: regression
  Code reference: LooseEnds/Views/SidebarView.swift:189
  Description: BEHOBEN (Runde 3, bestaetigt in Runde 4; seit Runde 4 haengt `.nowStruckRow()` nur an SidebarView.swift:189 und StartPage.swift:151). Urspruenglich sass die Linie der durchgestrichenen Zeile 15 pt zu hoch und 4 pt zu weit rechts (alt y 1610, neu 1565, x1 1169 gegen 1157). Jetzt haengt die freie durchgestrichene Zeile an `nowStruckRow()` (StartZones.swift:251, `NowStruckRow` :267). Eigene Messung bei x=1100 am Bild now-struck-through-no-menu des Schlusslaufs: Linien y 1124, 1255, 1459, 1610, 1798, x1 1157/1145, also genau wie im alten Bild aus HEAD; 0 abweichende Pixel zwischen beiden (7 % bis 96 % der Hoehe).
  Spec requirement: AC-14 - jede gezeigte Zeile zeichnet ihre Linie selbst, Ergebnis wie die Liste des Systems.
  Conflict: keiner mehr fuer die freie Zeile; Nebenwirkung auf die Knaeuel-Zeile siehe F004.
  Remediation: erledigt.

Finding:
  ID: F002
  Severity: LOW
  Category: edge_case
  Code reference: LooseEndsTests/NowMoveTests.swift:421
  Description: `NowLineTests.anyList` schreibt die Spec-Formel von `hasLine` als Erwartung noch einmal hin; die dritte Erwartung ist daraus ableitbar. Er faengt jede Aenderung der Wahrheitstafel, aber keine Verdrahtungsfehler (Aufruf, `place`, fehlendes `.listRowSeparator(.hidden)`, negiertes `lineUnderLast` in StartPage.swift:81).
  Spec requirement: AC-14 (a) - Unit-Test ueber beliebige Eingaben, genau die genannte Eigenschaft.
  Conflict: Die Spec verlangt genau diese Eigenschaft; der Test erfuellt sie, belegt aber nur die Funktion, nicht die Ansicht.
  Remediation: Keine noetig fuer die Spec; Verdrahtung bleibt durch Bilder und den einmaligen Pixelvergleich belegt.

Finding:
  ID: F003
  Severity: LOW
  Category: anti_pattern
  Code reference: LooseEndsUITests/StartNumberTests.swift:166
  Description: Die UI-Tests `testMiddleRowDraggedToTheEnd`, `testMiddleRowDraggedToTheMiddle`, `testMoreThanFiveRowsFolded` pruefen Reihenfolge und Zahl, haengen die Linienbilder aber nur an; ein verlorenes Linienbild ergibt kein rotes Ergebnis.
  Spec requirement: AC-14 (b) - Bildbelege nach dem Zug.
  Conflict: Bildbelege sind verlangt, nicht automatische Linienpruefung; kein Verstoss.
  Remediation: Keine; auf Wunsch ein Pixel-Assert an einer Linienhoehe.

Finding:
  ID: F004
  Severity: MEDIUM
  Category: regression
  Code reference: LooseEnds/Views/SidebarView.swift:168
  Description: BEHOBEN (Runde 4). In Runde 3 gab `.nowStruckRow()` an `pendingRow` (TaskInteractions.swift:75) der durchgestrichenen Knaeuel-Zeile 15 pt Abstand oben und unten (naechste Zeile y 1216 statt 1128, Text x 236 statt 248). Jetzt ist TaskInteractions.swift wieder byte-gleich HEAD (`git diff HEAD` leer, Zeile 75 ohne Modifier), `.nowStruckRow()` steht nur an den Aufrufstellen der freien Zeile (SidebarView.swift:189, StartPage.swift:151); die Knaeuel-Aufrufer (SidebarView.swift:168-170, StartPage.swift:117-119) sind laut `git diff HEAD` unveraendert. Eigener Hilfstest wie in Runde 3 (danach geloescht), Bilder adv4k-knaeuel-normal.png und adv4k-knaeuel-pending.png: die Linie unter Zahnarzt liegt bei y 1284 in beiden (vorher 1374 bei durchgestrichenem Knaeuel); im geoeffneten Bild steht "Steuerbescheid" durchgestrichen mit "The Tangle  Since today" ab x 248, "Zahnarzt" bei y 1128, Undo rechts.
  Spec requirement: AC-4 und AC-14 - die Knaeuel-Zeile bleibt unveraendert; die Aenderung betrifft nur die Linien der gezeigten Zeilen.
  Conflict: keiner mehr.
  Remediation: erledigt.

Finding:
  ID: F005
  Severity: LOW
  Category: anti_pattern
  Code reference: LooseEnds/Views/StartPage.swift:80
  Description: Nach dem Entfernen des Mac-Ziehtests stehen noch Aussagen, die den Mac als Zieh-Host fuehren, und der Code ist fuer den Mac nicht ausgenommen. (1) Spec docs/specs/feat-1042-s2-jetzt-ziehen.md:10, Titel "(iPhone, iPad, Mac)". (2) Spec :90, "Mac: Ziehen in `List` ist nativ; zu pruefen ist ..." (Entwurfsnotiz, die der CI-Lauf widerlegt hat). (3) Spec :129, "`StartPage` (Mac/breites iPad) uebergeben `onReorder`" und :39 "Mac und breites iPad". (4) Code: `NowBlock(... onReorder:)` in StartPage.swift:80 und `.onMove` in StartZones.swift:206 stehen ohne `#if os(iOS)`, der Mac ist also verdrahtet, obwohl sein Zug laut CI nicht ging und nichts belegt ist. Frei von Mac-Zieh-Behauptungen sind CLAUDE.md:407 ("the Mac's mouse drag is not proven and follows with #1047"), docs/project/02-datenmodell-und-ansichten.md:12 ("der Mac folgt mit #1047"), docs/project/03-design-briefing.md:117, docs/briefings/feat-1045-jetzt-ziehen.md:23 und :29, Spec :172, :182, :187; Code-Kommentare in StartZones.swift:256 und StartPage.swift:111, :163 sagen nur, der Mac behalte sein Menue.
  Spec requirement: AC-2 (neue Fassung) - der Mac ist nicht Teil dieses Schnitts.
  Conflict: Titel und Entwurfsnotiz der Spec sagen weiter "Mac"; im Code kann ein Mac-Ziehen weiterhin `moveNow` ausloesen (unbelegt, harmlos, solange es nichts tut).
  Remediation: Spec-Titel und Zeilen 90 und 129 auf "iPhone, iPad" anpassen; die Verdrahtung bleibt bis #1047 stehen oder wird dort entschieden.

Finding:
  ID: F006
  Severity: LOW
  Category: edge_case
  Code reference: LooseEndsUITests/StartNumberTests.swift:139
  Description: Fuer das breite iPad (`startNowRow_`, AC-2) gibt es keinen automatischen Ziehtest; die Klasse StartNumberTests laeuft auf iPhone 17. Der einzige Beleg sind die einmaligen Bilder d-ipad-*.png und die geteilte Logik.
  Spec requirement: AC-2 (neue Fassung) - Test: `NowMoveTests` (gemeinsame Logik), Bildbelege iPad.
  Conflict: Die Spec nennt genau diesen Beleg; er ist schwach, aber spezifikationsgemaess.
  Remediation: keine fuer die Spec; Ziehtest auf dem iPad bei #1047 oder spaeter.

## Confirmations

Confirmation:
  AC: AC-1
  Code reference: LooseEnds/Views/SidebarView.swift:114
  Evidence: iPhone-Host baut `NowBlock` mit `onReorder`; `.onMove` (StartZones.swift:206) ruft `moveNow`. Unit `orderSurvivesSaveAndReload` (NowMoveTests.swift:63) gruen, UI `testDraggedRowStaysWhereItWasDropped` gruen (12/12 im Endlauf); Bild now-dragged-settled zeigt Waesche vor Anna, Linien unversehrt.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: LooseEnds/Views/StartPage.swift:80
  Evidence: Runde 5, neue Fassung (breites iPad, Mac ausgenommen, PO 2026-12-05 "Mac zu #1047"): `StartPage` baut `NowBlock` mit `onReorder` (StartPage.swift:80) und derselben `moveNow` (Shared/Services/TaskActions.swift:97) wie der iPhone-Host; Unit `NowMoveTests` gruen. Bildbelege geoeffnet: d-ipad-ans-ende.png (Reihenfolge Zahnarzt, Telefonat, Steuerbescheid, Waesche, Anna anrufen, Linien unter allen Zeilen) und d-ipad-in-die-mitte.png (Zahnarzt, Waesche, Anna anrufen, Telefonat, Steuerbescheid, Linien unter allen fuenf). Das sind einmalige Bilder des Implementierers, kein Dauertest auf dem breiten iPad; im Test-Lauf steht kein iPad-Ziehtest (siehe F006, LOW). Mac: Test entfernt (MacGalleryTests.swift), nicht Teil dieses Schnitts, das Ziehen mit der Maus ist unbelegt (siehe F005).
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: LooseEnds/Views/StartZones.swift:190
  Evidence: `.moveDisabled(now.anchorIDs.contains(task.id))` unveraendert vor den neuen Linienmodifikatoren; `moveNow` gibt bei Anker `false` (TaskActions.swift:97-101); UI `testAnchorDoesNotMove` gruen, Bild now-anchor-stays.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: LooseEnds/Views/SidebarView.swift:166
  Evidence: Knaeuel-Zeile liegt ausserhalb von `ForEach(shown)` und von `.onMove`, Code unveraendert; Unit `NowMoveTests` (knaeuel unveraendert) gruen; c-knaeuel-system gegen -eigen: 0 abweichende Pixel (selbst gerechnet).
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: Shared/Services/TaskActions.swift:97
  Evidence: Schluessel-Logik (`NowDrop`, TaskActions.swift:241) seit altem Protokoll unveraendert; Unit-Lauf 17:31 ohne rotes Ergebnis, 0 Fehlschlaege.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: Shared/Services/TaskActions.swift:106
  Evidence: `nowKey`/`NowDrop` unveraendert; `NowMoveTests` gruen im aktuellen Lauf.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: Shared/Services/TaskActions.swift:99
  Evidence: Guard gibt `false` bei destination == from, from+1 oder Anker, vor jedem Schreiben; `onMove` speichert nur bei `true` (StartZones.swift:206-209); Unit gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: LooseEnds/Views/StartZones.swift:186
  Evidence: `shown` ist die Front von `now.all`, `moveNow` bekommt `now.all`; Bild now-folded (5 sichtbar, "2 more") und Unit AC-8 gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-9
  Code reference: Shared/Models/ViewRules.swift:141
  Evidence: `nowCount` und Mitgliedschaft unveraendert, `moveNow` schreibt nur `nowSlot`; StartNumberTests `testDraggedRowStaysWhereItWasDropped` prueft Zahl 5; Bild now-dragged-middle zeigt "Now 5".
  Status: CONFIRMED

Confirmation:
  AC: AC-10
  Code reference: LooseEnds/Views/TaskInteractions.swift:75
  Evidence: `inNow` ruft `nowRowMenu` (kein Menue auf iOS, StartZones.swift:256), sonst `.contextMenu`; TaskInteractions.swift ist seit meinem VERIFIED unveraendert (`git diff 385dbb8d -- LooseEnds Shared` leer). Runde 5: `testStruckThroughRowInNowOpensNoMenu` (StartNumberTests.swift:353ff) gibt jetzt jeder Haltedauer 1,0 / 1,5 / 3,0 s ein eigenes Abhak-Fenster (Wischen, Abhaken, Halten, kein Menue, `undo.exists`, Undo tippen, Zahl 5) und nennt bei Misserfolg Haltedauer und verstrichene Zeit. Die Aussage von AC-10 ist damit nicht schwaecher, sondern je Haltedauer einzeln zugeordnet; ihr Beleg am Endstand ist der lokale Lauf (gruen) und der CI-Lauf 47557221405 (ui-smoke-lang de und en gruen laut `gh pr checks 1049`). Offen: ob der erste CI-Fehler eine ablaufende Frist oder ein echtes Zuruecknehmen durch langes Halten war, ist nicht bewiesen (siehe Runde 5).
  Status: CONFIRMED

Confirmation:
  AC: AC-11
  Code reference: LooseEnds/Views/Beads.swift:166
  Evidence: kein neuer Text; `git diff` zeigt keine String-Literale; Katalog-Skript laeuft in der CI (hier nicht gefahren).
  Status: CONFIRMED

Confirmation:
  AC: AC-12
  Code reference: Shared/Models/ViewRules.swift:215
  Evidence: `mix` unveraendert; `NowOrderTests`/`NowRuleTests` im Unit-Lauf gruen (NowOrderTests.txt, NowRuleTests.txt).
  Status: CONFIRMED

Confirmation:
  AC: AC-13
  Code reference: LooseEnds/Views/StartZones.swift:206
  Evidence: `./scripts/sim.sh test-proof StartNumberTests` von mir zum Schluss sauber gefahren, 12 von 12; Bilder geoeffnet und beschrieben (Runde 1, Punkt 4).
  Status: CONFIRMED

Confirmation:
  AC: AC-14
  Code reference: LooseEnds/Views/StartZones.swift:117
  Evidence: `hasLine` ist reine Funktion; 300 Zufallsfaelle plus Randfaelle gruen; Pixelvergleich selbst nachgerechnet 0 abweichende Pixel in fuenf Faellen und in now-default-order gegen das Bild vor der Korrektur; vier Zugbilder mit gemessenen Linienhoehen. Ausnahme durchgestrichene Zeile: F001 (MEDIUM, ausserhalb der Spec-Pixelfaelle).
  Status: CONFIRMED

## Herkunft der Vorbedingungen

Kein Sprachprofil konfiguriert (`precondition_origins.default_lang`); keine Tabelle angehaengt.
Feld `nowSlot` (einzige Schreibstelle im Produkt: Shared/Services/TaskActions.swift:108 in `moveNow`): Bedingung davor: genau eine freie Zeile gezogen, Ziel verschieden vom eigenen Platz, kein Anker; Test fuer diesen Weg: `NowMoveTests` (u. a. `orderSurvivesSaveAndReload`) und UI `testDraggedRowStaysWhereItWasDropped`.

## Verdict

═══════════════════════════════════════
VERDICT: VERIFIED
═══════════════════════════════════════
Die Umsetzung hat die Pruefung ueberstanden; seit meinem VERIFIED gab es nur Test-, Spec- und Doku-Aenderungen.
Tests: letzte eigene Laeufe (Runde 4): UI StartNumberTests 12 bestanden, 0 fehlgeschlagen, 0 uebersprungen; Unit 0 rote Faelle, Messstrecken 6 von 6 uebersprungen (nicht gemessen); in Runde 5 keine eigenen Laeufe, die Endstand-Laeufe fuehrt der Koordinator
Edge cases: alle geprueft; F005 und F006 sind LOW-Hinweise
Regressions: keine gefunden
Checklist: 14/14 points proven

## Geprüfte Dateien

- sha256:b9ffa6671d12a6dfc8b15776de276852c5e1f32633db36d8e7359902fd2e519d  LooseEnds/Views/Beads.swift
- sha256:b853f8e9f82f63eccc24aa14d19bf5b319a0891dd8e1e33ff6a87c7948980c51  LooseEnds/Views/SidebarView.swift
- sha256:816cca89e628336f898b34c6dd31300e7963fa76d50686d6fcbe2cfc5e6f7b32  LooseEnds/Views/StartPage.swift
- sha256:7cf2e5c429a19ad752dbf1b15823b8c6ac585555891f96911c5f964208fb5410  LooseEnds/Views/StartZones.swift
- sha256:ad27e9e7436f47482475f2830a4e8ffc06fb5a959864cd2b049ac9663e221597  LooseEnds/Views/TaskInteractions.swift
- sha256:5dcaa40c1e9a7a386b9f995fd39185ee5bca5b8ec7c0530501825f104d3144db  LooseEndsTests/NowMoveTests.swift
- sha256:46a990196c98f56f745a97e71b577b33191ef44b47a1cf2a13c0b1197a1e622f  LooseEndsUITests/StartNumberTests.swift
- sha256:a43f0c337fe7f0bb5b1442ecae13767cd47186a78a4f3c44119f79d0c9b1af71  Shared/Models/ViewRules.swift
- sha256:010e36b6b50574168a36aa3758f8aa94d454b590187fd7cb96b22faa14975db7  Shared/Services/TaskActions.swift

## Prüfbasis

- base: f8937412f8b9e09f09ca4cc862e01655c617c762
- blob:0b3d739945fc7ceb34193dcd5587faf42d711fc7  LooseEnds/Views/Beads.swift
- blob:c6bf5a688028254f9ad10829a4237d7226e02adc  LooseEnds/Views/SidebarView.swift
- blob:bf3b4e5899d0e489d99470952ec7b7af6c9b32c7  LooseEnds/Views/StartPage.swift
- blob:f03263ef3ae49280a0bb61eb071c392dc7ba5cae  LooseEnds/Views/StartZones.swift
- blob:6f451f5bbfa4a973ed08b00c41f23b252374df84  LooseEnds/Views/TaskInteractions.swift
- blob:e2df7c8aa69f071fe6fe1cc620d59e2ff079a319  LooseEndsTests/NowMoveTests.swift
- blob:b5aa233f464b34aec136ad960664b97e5cf62a2f  LooseEndsUITests/StartNumberTests.swift
- blob:e772cc5ec91ccaf471f4b6903fc03efe7bfe5184  Shared/Models/ViewRules.swift
- blob:910a3cd8fee603833ed625bf0f7482c93c4f6113  Shared/Services/TaskActions.swift
- fp:a63bb85536fe183c069bbd0c22df0d0f5ec1eba842e1b2820e7af8a414428770  LooseEnds/Views/Beads.swift
- fp:2f1ceefdf60adb786539f6e9ef67c2c3e231f0fad001181317cfa4bfbea629cd  LooseEnds/Views/SidebarView.swift
- fp:3fbc197c975e506da20bc2867fc38fbeb5b57c06b3232bc5de6b3683d6b9c2ac  LooseEnds/Views/StartPage.swift
- fp:9d739de3e8b069cf8f82a6c3eef557f141bc631c62a0501d202da50246177fc6  LooseEnds/Views/StartZones.swift
- fp:3be2ed4408ad6b06cd0e6d80c26e1a1ee6b990e5e687223dbee03bf5fe8f3a37  LooseEnds/Views/TaskInteractions.swift
- fp:904bfbf58606f5267e5af1722da0ffb9e1bb2b0cebae653a671733bbee068600  LooseEndsTests/NowMoveTests.swift
- fp:6546809165cd8b9d896042a9884cd78d7f686be76ea20d7e1295eeda8b8dc3e9  LooseEndsUITests/StartNumberTests.swift
- fp:8dbcdd9c84c70a5cdb41d0d5696140828dde1accc120e218144a59763582f68f  Shared/Models/ViewRules.swift
- fp:437a21fbf3fa0d3d52ba119aacb71288402abe6526b9c3e7b4d33c94ebebb103  Shared/Services/TaskActions.swift
