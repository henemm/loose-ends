# Adversary Dialog — feat-1045-jetzt-ziehen
Spec: docs/specs/feat-1042-s2-jetzt-ziehen.md
Datum: 2026-12-05 14:51

## Checkliste
- [x] **AC-1:** GIVEN eine freie Zeile in „Jetzt“ WHEN sie auf iPhone oder schmalem iPad (`SidebarView`, `nowRow_`) lang gehalten und an eine andere Stelle gezogen wird THEN steht sie nach dem Ablegen genau dort, und die Folge bleibt nach Neuaufbau der Ansicht gleich. Test: UI-Test, `NowMoveTests`.
- [x] **AC-2:** GIVEN Mac oder breites iPad (`StartPage`, `startNowRow_`) WHEN dasselbe geschieht THEN gilt dasselbe; beide Hosts nutzen dieselbe `moveNow`. Test: `NowMoveTests` (gemeinsame Logik), Screenshot/Beleg der Ansicht, Mac-Galerie nur falls ohne Mehraufwand.
- [x] **AC-3:** GIVEN eine Zeile mit Uhrzeit (Anker) WHEN man versucht, sie zu ziehen THEN bewegt sie sich nicht und nichts wird geschrieben (`.moveDisabled`, `moveNow` gibt `false`). Andere Zeilen dürfen vor, zwischen und hinter Ankern abgelegt werden. Test: UI-Test, `NowMoveTests`.
- [x] **AC-4:** GIVEN das Knäuel WHEN „Jetzt“ angezeigt wird THEN steht es weiter zuoberst und lässt sich nicht ziehen; es ist nicht Teil von `moveNow`. Test: `NowMoveTests` (`knaeuel` unverändert), Screenshot.
- [x] **AC-5:** GIVEN Nachbarn mit Schlüsseln WHEN abgelegt wird THEN bei `lo < hi` der Mittelwert; bei Gleichstand K mit freiem unteren Nachbarn bekommen die gezogene und die folgenden freien Zeilen mit K verteilte Schlüssel echt zwischen K und dem nächsten größeren Schlüssel (sonst K + 1), die Zeile steht genau an der Ablage; bei zwei Ankern gleicher Minute steht sie hinter beiden; am oberen Rand erster − 1, am unteren letzter + 1. Test: `NowMoveTests`.
- [x] **AC-6:** GIVEN slotlose Zeilen über der Ablage WHEN abgelegt wird THEN werden sie (Variante b) fortlaufend nummeriert, die gezogene Zeile erhält den Schlüssel danach, die darunter bleiben slotlos; die gezogene Zeile springt nicht. Test: `NowMoveTests`.
- [x] **AC-7:** GIVEN eine Ablage auf den eigenen Platz oder ein gezogener Anker WHEN `moveNow` läuft THEN Rückgabe `false`, kein Feld geschrieben, der Host speichert nicht. Test: `NowMoveTests`.
- [x] **AC-8:** GIVEN eine gefaltete Liste (fünf von mehr Zeilen sichtbar) WHEN eine Zeile an die Stelle hinter der fünften gezogen wird THEN wirkt `moveNow` auf der ganzen Folge `all` (kein Versatz durch die Faltung). Test: `NowMoveTests`.
- [x] **AC-9:** GIVEN ein Zug WHEN ausgeführt THEN sind Zahl über „Jetzt“, Symbolzahl, Mitgliedschaft und Knäuel unverändert und es entsteht keine Revision (#637, ADR-17). Test: `NowMoveTests`, `StartNumberTests`.
- [x] **AC-10:** (geändert 2026-12-05, PO-Entscheidung nach F001 und Spike `docs/artifacts/feat-1045-jetzt-ziehen/spike-ruckfall.md`) GIVEN eine Zeile in „Jetzt“ WHEN sie lang gedrückt wird (gleich wie lange, mit oder ohne Bewegen) THEN öffnet sich **kein** Kontextmenü und kein Menüeintrag wird ausgelöst; mit Bewegen wird gezogen. Die Zeilen in „Jetzt“ tragen kein `.contextMenu` mehr; Erledigen, Parken, Verschieben usw. bleiben per Wischen und über „…“ in der Detailansicht (`TaskInteractions.menu`) erreichbar. Alle anderen Listen behalten das Menü auf langem Drücken. Test: UI-Test mit Haltezeiten 0,5 / 1,0 / 1,5 s (nie Zahl 4, nie „Parked“), Wischen geht weiter.
- [x] **AC-11:** Kein neuer sichtbarer Text, kein neues Katalogwort, kein Griff; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- [x] **AC-12:** Der Schlüssel-Helfer aus `ViewRules.mix` ist verhaltensneutral: `NowOrderTests` und `NowRuleTests` laufen unverändert grün. Test: bestehende Unit-Tests.
- [x] **AC-13:** Das Ziehen ist im Simulator belegt: Folge vorher/nachher, Screenshot geöffnet und beschrieben. Test: `./scripts/sim.sh test-proof StartNumberTests`.

## Dialog

### Runde 1
**Adversary:** Diff gelesen (6 App-Dateien, +Tests). Pruefstellen: (a) `nowRowMenu` (StartZones.swift:224) setzt auf iOS gar kein Menue, auf macOS `.contextMenu`; (b) alle sechs Aufrufer in SidebarView (168, 178, 189, 199) und StartPage (115, 127, 149) nutzen es, die Mac-Zeile `macNowRow` (StartPage.swift:184) behaelt bewusst ihr `.contextMenu`; (c) `pendingRow(..., inNow:)` (TaskInteractions.swift:61-75) schaltet nur fuer `inNow` um, alle anderen Listen behalten `.contextMenu`; (d) `.moveDisabled` fuer Anker (StartZones.swift:175), `.onMove` ueber `now.all` (178-182); (e) `moveNow`/`NowDrop` (TaskActions.swift:97-108, 241-290) schreiben nur `nowSlot`, keine Revision. Belege gesichtet: ac10-start-number-tests.txt und simulator-run.txt (9/9 Tests, 0 uebersprungen, iPhone 17 iOS 27.2); die Datei-Hashes der Laufbelege stimmen mit dem Ist-Stand der vier Views ueberein. Screenshots geoeffnet: now-dragged.png (Zahnarzt, Waesche, Anna anrufen, Telefonat, Steuerbescheid; Zahl 5; Waesche steht zwischen dem Anker und Anna, beide Anker unveraendert), now-struck-through-no-menu.png (Steuerbescheid durchgestrichen mit Undo, Zahl 5, kein Menue), now-hold-knaeuel-no-menu.png (Knaeuel zuoberst mit Kringel, Zahl 5, kein Menue). Zufallstest NowMoveAnyListTests: 300 Seeds x 25 Zuege, Erwartung = onMove-Semantik ausser benannter Anker-Grenze, prueft Zahl, Anker, `false` bei Ruhe.
**Implementierer:** Belege wie oben; offen gemeldet: Test der durchgestrichenen Zeile fange einen Rueckfall nicht (ac10-pending-mutation-check.txt).
**Adversary (Gegenbeweis, eigene Laeufe, Praefix adv2-):**
1. Offene Meldung des Implementierers: NICHT bestaetigt. Dessen Mutationslauf hat nur `StartPage.swift` neu kompiliert (siehe Log: "Compiling StartPage.swift"); auf dem iPhone laeuft die Zeile aber ueber `SidebarView` (kompakt). Die Mutation lag im falschen Host, deshalb blieb der Test gruen. Meine Mutationen im iPhone-Pfad: (B) `pendingRow` immer mit `.contextMenu`: `testStruckThroughRowInNowOpensNoMenu` ROT (adv2-mutB-existingtest.txt: "Held 1.0 s, the struck-through row opened its menu: menuDelete"); (C) in SidebarView `pendingRow(task, row)` ohne `inNow: true`: derselbe Test ROT (adv2-mutC-existingtest.txt). Der Test faengt den Rueckfall also, wenn er im Host der Zeile liegt. Schwaeche: die Pruefung `entry.exists` direkt nach dem Druck wartet nicht; ich habe ein Wegwerf-Gegenstueck mit `waitForExistence(2.5)` gefahren: sauber GRUEN (adv2-clean-advtest.txt), unter Mutation B ROT (adv2-mutB-advtest.txt) - der Test ist also kein Zufallstreffer, aber ohne Wartezeit anfaellig fuer ein spaet erscheinendes Menue (LOW, F002).
2. AC-10 Mutation (A): in SidebarView beide `.nowRowMenu` (freie Zeile und Knaeuel) durch `.contextMenu` ersetzt, ganze Klasse StartNumberTests: `testLongPressWithoutMovingOpensNoMenu` ROT ("Anna anrufen held 0.5 s: the menu opened") und `testPressAndDragOpensNoMenu` ROT ("Wäsche dragged after 1.0 s: the menu opened"), 7 andere gruen (adv2-mutA-startnumber.txt). Also zeigen mindestens zwei Tests rot, wenn das Menue in nowRow (iPhone) wieder dran ist.
3. Alle vier View-Dateien nach den Mutationen byte-gleich zurueckgesetzt (cmp gegen Sicherung), Wegwerf-Dateien AdvNowMenuTests.swift und AdvFloatTests.swift geloescht, Projekt neu erzeugt; `git status` nur um adv2-Belege in docs/artifacts gewachsen.
4. F003 (Gleitkomma): Wegwerf-Unit-Test, 80 Zuege nacheinander direkt vor denselben Anker (Abstand 570..600 halbiert sich je Zug, nach ~52 Halbierungen versagt `mean<hi`): jede Ablage stand korrekt (adv2-float.txt, gruen). Der Randfall ist damit nicht ausloesbar zu einem Fehler gebracht; bleibt als benannte Grenze, LOW.

### Runde 2
**Adversary (Nachfragen zu Randfaellen):**
- Q1: Verlieren auch Zeilen in der gefalteten Liste (fuenf von mehr) und die Knaeuel-Zeile das Menue? Antwort aus Code: ja, dieselbe `nowRowMenu`-Stelle (SidebarView 178, StartPage 127); Knaeuel-Haltetest 0.5/1.0/1.5 s gruen, Mutation A deckt die Knaeuel-Zeile mit ab (nicht einzeln unterscheidbar, LOW).
- Q2: Bleiben die Aktionen erreichbar? Wischen: `testSwipeStillCompletesInNow` gruen (Zahl 4 nach Ablauf des Fensters); "..." im Detail unveraendert (`TaskInteractions.menu`, nicht angefasst). Undo nach dem Halten der durchgestrichenen Zeile geprueft (Test, 20-s-Fenster).
- Q3: Behalten andere Listen das Menue? `pendingRow` mit `inNow == false` ruft `.contextMenu` (TaskInteractions.swift:75); `makeKnaeuel` im Test nutzt das Menue von "Loose ends" und es oeffnet sich (Test gruen). Beleg fuer alle uebrigen Listen: unveraenderter Code, nur diese Stichprobe.
- Q4: Wide-iPad-Host (StartPage, `startNowRow_`, Zeile 149, 154-163): Code identisch mit iPhone-Pfad (`inNow: true`, kein `.contextMenu`). Kein UI-Test auf dem breiten iPad fuer die Menuefreiheit; Runde 1 hatte dort nur das Ziehen belegt. Offene Frage an den Implementierer: gibt es einen iPad-Lauf mit Haltezeit 1.0 s? (LOW, F002)
- Q5: Mac: `macNowRow` (StartPage.swift:170-191) kombiniert `Button`, `.onTapGesture`, `.swipeActions`, `.contextMenu` mit `.onMove`. Ob die Maus die Zeile ziehen kann, ohne dass `onTapGesture` sie schluckt, ist nirgends belegt; Mac-Bilder gibt es nur aus der CI (Galerie nicht erweitert). Der Mac-Build ist gruen (ac10-mac-build.txt), mehr nicht. Nur der Implementierer kann sagen, ob die Galerie-Erweiterung Mehraufwand waere.
**Implementierer:** offen (Q4, Q5).
**Adversary:** Wertung: Spec nennt die Mac-Galerie ausdruecklich "nur falls ohne Mehraufwand"; die gemeinsame Logik ist per NowMoveTests belegt. Das bleibt ein bekanntes, benanntes Restrisiko (F001, MEDIUM), kein Bruch der Spec.

### Runde 3
**Adversary:** Nach dem Urteil geaendert (App-Code per `cmp` gegen meine Sicherung unveraendert, SidebarView/StartPage/StartZones/TaskInteractions byte-gleich): (1) StartNumberTests.swift: neuer Helfer `assertNoMenuAppears` (StartNumberTests.swift:170-174), ein Praedikat `identifier IN [menuDone, menuDelete, menuKnaeuel, menuKnaeuelRelease, menuMoveDate]`, `waitForExistence(1.5)` muss false sein; genutzt von `assertNoMenuNoMisstep` (182) und `testStruckThroughRowInNowOpensNoMenu` (313). Die Kennungen sind genau die der Menueeintraege (TaskInteractions.swift:144, 163, driveEntries, moveMenu), die Abfrage trifft sie also; sie wartet jetzt, ist schaerfer als vorher (`exists` ohne Wartezeit) und nicht schwaecher (gleiche Kennungen, eine Abfrage statt fuenf). (2) MacGalleryTests.swift: `testNowRowDraggedWithTheMouse`.
**Mutation D (iPhone-Host):** SidebarView.swift:199 (freie Zeile) `.nowRowMenu` -> `.contextMenu`, `./scripts/sim.sh test-proof StartNumberTests` (adv2-mutD-testproof.txt): ROT, 2 von 9: `testLongPressWithoutMovingOpensNoMenu` ("Anna anrufen held 0.5 s: the menu opened (menuDone)") und `testPressAndDragOpensNoMenu` ("Wäsche dragged after 1.0 s: the menu opened (menuDone)"). Die Meldung nennt jetzt den Eintrag. Zurueckgestellt: `cmp` gegen Sicherung fuer alle vier Views gleich. Beleg wiederhergestellt: `test-proof StartNumberTests` ohne Mutation (adv2-final-clean-testproof.txt), 9 gesamt, 9 bestanden, 0 fehlgeschlagen, 0 uebersprungen; simulator-run.txt erzeugt 2026-12-05T15:23:02+0100, ergebnis Passed, head 1f743223 - passt zum echten Stand (die rote Mutationsfassung hatte simulator-run.txt kurz ueberschrieben, jetzt ersetzt).
**Mac-Test per Lesen (kein Lauf, F001):** Helfer `macLaunch(dark:locale:extra:)`, `macOpenMainWindowIfNeeded`, `macMainWindow(of:)`, `macElement`, `macShot`, `macWait` (`@discardableResult`) existieren in MacUITestSupport.swift mit passenden Signaturen; Kennungen `startNowRow_` (macNowRow, StartPage.swift:172), `nowCount` (StartZones.swift:132), `detailRawTextMarker` (TaskDetailView.swift:136), `startCaptureField` (InboxDrawerView.swift:102) und `--ui-testing-now-order` (LooseEndsApp.swift:160) sind im App-Code vorhanden. Die Klasse MacGalleryTests laeuft im CI-Job ganz (`-only-testing:LooseEndsUITests/MacGalleryTests`, ci.yml:589), der neue Test ist also dabei. Gruen ohne Ziehen ist unmoeglich: die letzte harte Pruefung `XCTAssertEqual(order(), expected)` steht auf der veraenderten Folge, und `macWait` laeuft nur ins Leere. Offene Punkte nur per Lesen nicht entscheidbar: ob `label`+`value` der Mac-Zeilen den Titel enthaelt (sonst scheitert schon "Before the drag", also laut, nicht still gruen), ob `click(forDuration:thenDragTo:...)` die Zeile wirklich zieht (erst der CI-Lauf zeigt es). Kein Uebersetzungsfehler gefunden; lokal nicht uebersetzt.
**Implementierer:** offen: erster CI-Lauf von `testNowRowDraggedWithTheMouse` (Artefakt MacGallery, Bilder mac-gallery-now-before-drag / -dragged).

## Structured Findings

Finding:
  ID: F001
  Severity: MEDIUM
  Category: edge_case
  Code reference: LooseEnds/Views/StartPage.swift:170
  Description: `macNowRow` traegt Button, `.onTapGesture`, Wischaktionen und `.contextMenu`; dazu kommt das `.onMove` aus `NowBlock` (StartZones.swift:178). Ob ein Maus-Ziehen auf dem Mac die Zeile bewegt (und nicht vom `.onTapGesture` geschluckt wird), ist in keiner Ansicht belegt; nur Build und gemeinsame Logik.
  Spec requirement: AC-2 - Mac/breites iPad: dasselbe; Beleg der Ansicht, Mac-Galerie nur falls ohne Mehraufwand.
  Conflict: fuer den Mac fehlt der Beleg der Ansicht; die Spec erlaubt das ausdruecklich, es bleibt Restrisiko (Runde-1-F002, unveraendert).
  Remediation: Seit Runde 3 gibt es `testNowRowDraggedWithTheMouse` (MacGalleryTests.swift, nur CI, nicht gelaufen); der Beleg entsteht erst mit dem ersten gruenen CI-Lauf, bis dahin im Bericht als nicht belegt benennen.

Finding:
  ID: F002
  Severity: LOW
  Category: edge_case
  Code reference: LooseEndsUITests/StartNumberTests.swift:170
  Description: Der Test der durchgestrichenen Zeile prueft `entry.exists` ohne Wartezeit und laeuft nur auf dem iPhone-Host (SidebarView); StartPage (breites iPad, Zeile 149) hat keinen eigenen Rueckfalltest. Der Rueckfall wird im iPhone-Host gefangen (Mutationen B und C rot), im iPad-Host nicht.
  Spec requirement: AC-10 - UI-Test mit Haltezeiten, kein Menue.
  Conflict: geringe Luecke in der Testabdeckung des zweiten Hosts, kein Produktfehler.
  Remediation: in Runde 3 behoben (`assertNoMenuAppears` mit `waitForExistence(1.5)`, Mutation D rot); offen nur noch der Host des breiten iPads.

Finding:
  ID: F003
  Severity: LOW
  Category: anti_pattern
  Code reference: Shared/Services/TaskActions.swift:258
  Description: Bei erschoepfter Gleitkomma-Genauigkeit neben einem Anker als oberem Nachbarn bekaeme die Zeile den Schluessel `lo`; in 80 Zuegen hintereinander trat kein Fehler auf (adv2-float.txt).
  Spec requirement: AC-5 - benannte Grenze.
  Conflict: keiner nachweisbar.
  Remediation: keine noetig.

Confirmation:
  AC: AC-1
  Code reference: LooseEnds/Views/SidebarView.swift:114
  Evidence: NowBlock mit onReorder speichert nach moveNow; testDraggedRowStaysWhereItWasDropped gruen, now-dragged.png zeigt Waesche genau an der Ablage, Zahl 5.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: LooseEnds/Views/StartPage.swift:77
  Evidence: dieselbe NowBlock/moveNow wie der iPhone-Host (StartZones.swift:178-182), NowMoveTests gruen; Mac-Ansicht nicht belegt (F001), von der Spec zugelassen.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: LooseEnds/Views/StartZones.swift:175
  Evidence: moveDisabled fuer anchorIDs (ViewRules.swift:181, 206-209); testAnchorDoesNotMove gruen; Zufallstest: Anker bleiben, `false`.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: Shared/Models/ViewRules.swift:181
  Evidence: Knaeuel nicht in `all`/ForEach, moveNow bekommt nur `all`; Screenshot now-hold-knaeuel-no-menu.png: Knaeuel zuoberst, Zahl 5.
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: Shared/Services/TaskActions.swift:251
  Evidence: slots(): Mittelwert, Rand, spread bei Gleichstand, zwei Anker; NowMoveTests und 300x25 Zufallszuege gruen, plus mein 80-Zug-Gleitkommalauf.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: Shared/Services/TaskActions.swift:278
  Evidence: tail() nummeriert slotlose Zeilen oberhalb fortlaufend, darunter keine; NowMoveTests und Zufallstest gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: Shared/Services/TaskActions.swift:97
  Evidence: guard gibt false bei Anker, to == from, to == from+1; Host speichert nur bei true (StartZones.swift:181); Zufallstest prueft `!wrote`.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: LooseEnds/Views/StartZones.swift:178
  Evidence: onMove arbeitet auf now.all, Indizes der sichtbaren fuenf sind Praefix; Unit-Test gefaltete Liste gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-9
  Code reference: Shared/Services/TaskActions.swift:108
  Evidence: schreibt nur nowSlot, keine Revision (Unit-Test fetchCount); StartNumberTests: Zahl 5 nach Zug, Hold und Wischen-Fenster.
  Status: CONFIRMED

Confirmation:
  AC: AC-10
  Code reference: LooseEnds/Views/TaskInteractions.swift:75
  Evidence: nowRowMenu ohne Menue auf iOS (StartZones.swift:224-231), alle sechs Aufrufer umgestellt, pendingRow inNow. Tests: Halten 0.5/1.0/1.5 s ohne und mit Ziehen, Knaeuel, Anker, Wischen, durchgestrichene Zeile: 9/9 gruen. Mutationen A, B, C im iPhone-Host: je mindestens ein Test rot. Wischen und Menue der anderen Listen bleiben.
  Status: CONFIRMED

Confirmation:
  AC: AC-11
  Code reference: Shared/Models/ViewRules.swift:228
  Evidence: kein neuer sichtbarer Text im Diff (nur Code und Kommentare); Katalogwaechter in der CI, Runde 1 lokal gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-12
  Code reference: Shared/Models/ViewRules.swift:215
  Evidence: nowKey aus mix herausgezogen, gleiche Rechnung; voller Unit-Lauf test-run-output.txt gruen (0 Fehler), NowOrderTests/NowRuleTests unveraendert.
  Status: CONFIRMED

Confirmation:
  AC: AC-13
  Code reference: LooseEnds/Views/StartZones.swift:171
  Evidence: simulator-run.txt: test-proof StartNumberTests, 9 gesamt, 9 bestanden, 0 uebersprungen; Screenshots now-dragged, now-struck-through-no-menu, now-hold-knaeuel-no-menu geoeffnet und beschrieben.
  Status: CONFIRMED

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

| Feld | Produktions-Schreibstellen | Bedingung davor | Test fuer diesen Weg |
|---|---|---|---|
| TaskItem.nowSlot | Shared/Services/TaskActions.swift:108 (moveNow) | nur wenn Zeile kein Anker, genau ein Quellindex, Ziel weder from noch from+1; Host speichert danach | NowMoveTests, NowMoveAnyListTests (ueber moveNow), UI: testDraggedRowStaysWhereItWasDropped |

## Verdict

═══════════════════════════════════════
VERDICT: VERIFIED
═══════════════════════════════════════
Die Umsetzung hat den Pruefversuchen standgehalten; Restrisiko Mac-Ziehen (F001, von der Spec zugelassen).
Tests: UI StartNumberTests 9 bestanden, 0 fehlgeschlagen, 0 uebersprungen; voller Unit-Lauf gruen (6 Messstrecken ohne Korpus uebersprungen, bestehend, keine Produkttests)
Edge cases: alle geprueft, keiner gebrochen
Regressions: keine gefunden
Checklist: 13/13 points proven (AC-2 fuer den Mac nur logisch, nicht in der Ansicht; Mac-Test nur gelesen, laeuft erst in der CI)
Runde 3: Mutation D rot (2 AC-10-Tests), Beleg danach neu gruen 9/9

## Geprüfte Dateien

- sha256:8388ae10b722af7015817f0115702b10f0e02ec6fb6bba3ad414496dd324ff2e  LooseEnds/Views/SidebarView.swift
- sha256:e50fd5dec438c8814611d067250aec920b28014f8e2d73972586e3089ea0f1c7  LooseEnds/Views/StartPage.swift
- sha256:a6f68085d4787f3ef0c542f6395d5706a88bbd74755d38226912873aa7e4e99c  LooseEnds/Views/StartZones.swift
- sha256:ad27e9e7436f47482475f2830a4e8ffc06fb5a959864cd2b049ac9663e221597  LooseEnds/Views/TaskInteractions.swift
- sha256:4c1b686b99dd27a3f3ef9a7e99b9ea94a51509d35fc8f59ff703d396d4a63b03  LooseEndsUITests/StartNumberTests.swift
- sha256:a43f0c337fe7f0bb5b1442ecae13767cd47186a78a4f3c44119f79d0c9b1af71  Shared/Models/ViewRules.swift
- sha256:010e36b6b50574168a36aa3758f8aa94d454b590187fd7cb96b22faa14975db7  Shared/Services/TaskActions.swift

## Prüfbasis

- base: f8937412f8b9e09f09ca4cc862e01655c617c762
- blob:6a5641413ca27b974bbc19435dc494a1dd11af38  LooseEnds/Views/SidebarView.swift
- blob:f094c4db1044b1364d12bf90b14b1c3809a4c053  LooseEnds/Views/StartPage.swift
- blob:bf91fa516c9c375b16b09e4303df9eb3d7f6c765  LooseEnds/Views/StartZones.swift
- blob:6f451f5bbfa4a973ed08b00c41f23b252374df84  LooseEnds/Views/TaskInteractions.swift
- blob:e33d9958410655eaf8ed77b83ddddccc5243bdb2  LooseEndsUITests/StartNumberTests.swift
- blob:e772cc5ec91ccaf471f4b6903fc03efe7bfe5184  Shared/Models/ViewRules.swift
- blob:910a3cd8fee603833ed625bf0f7482c93c4f6113  Shared/Services/TaskActions.swift
- fp:e9cdc2c165a19d40e4eb23e330ba84f58a98c11cd968b03eca9a9be48daa654a  LooseEnds/Views/SidebarView.swift
- fp:5161266cd74cb3ac854fb4a895c34e4d999f6c0c997131f0b9f43b5a5d825824  LooseEnds/Views/StartPage.swift
- fp:5af2277faf85b9ab9e00c42c2bb2de985eafccbfe311521ecc27ad97a731b850  LooseEnds/Views/StartZones.swift
- fp:3be2ed4408ad6b06cd0e6d80c26e1a1ee6b990e5e687223dbee03bf5fe8f3a37  LooseEnds/Views/TaskInteractions.swift
- fp:6960efc0ce48ee8e8c47c26d54088bd5715a5dbb415ac9e0ebbeb3baad487a6f  LooseEndsUITests/StartNumberTests.swift
- fp:8dbcdd9c84c70a5cdb41d0d5696140828dde1accc120e218144a59763582f68f  Shared/Models/ViewRules.swift
- fp:437a21fbf3fa0d3d52ba119aacb71288402abe6526b9c3e7b4d33c94ebebb103  Shared/Services/TaskActions.swift

## Geprüfte Dateien

- sha256:8388ae10b722af7015817f0115702b10f0e02ec6fb6bba3ad414496dd324ff2e  LooseEnds/Views/SidebarView.swift
- sha256:e50fd5dec438c8814611d067250aec920b28014f8e2d73972586e3089ea0f1c7  LooseEnds/Views/StartPage.swift
- sha256:a6f68085d4787f3ef0c542f6395d5706a88bbd74755d38226912873aa7e4e99c  LooseEnds/Views/StartZones.swift
- sha256:ad27e9e7436f47482475f2830a4e8ffc06fb5a959864cd2b049ac9663e221597  LooseEnds/Views/TaskInteractions.swift
- sha256:fac42ca5b3d598a472ba4f642877bb9a1e9f90fa8697c34edc55f4c97fd1c938  LooseEndsUITests/StartNumberTests.swift
- sha256:a43f0c337fe7f0bb5b1442ecae13767cd47186a78a4f3c44119f79d0c9b1af71  Shared/Models/ViewRules.swift
- sha256:010e36b6b50574168a36aa3758f8aa94d454b590187fd7cb96b22faa14975db7  Shared/Services/TaskActions.swift

## Prüfbasis

- base: f8937412f8b9e09f09ca4cc862e01655c617c762
- blob:6a5641413ca27b974bbc19435dc494a1dd11af38  LooseEnds/Views/SidebarView.swift
- blob:f094c4db1044b1364d12bf90b14b1c3809a4c053  LooseEnds/Views/StartPage.swift
- blob:bf91fa516c9c375b16b09e4303df9eb3d7f6c765  LooseEnds/Views/StartZones.swift
- blob:6f451f5bbfa4a973ed08b00c41f23b252374df84  LooseEnds/Views/TaskInteractions.swift
- blob:d83ec9b476868d756ece37a94786ef12afd7bb04  LooseEndsUITests/StartNumberTests.swift
- blob:e772cc5ec91ccaf471f4b6903fc03efe7bfe5184  Shared/Models/ViewRules.swift
- blob:910a3cd8fee603833ed625bf0f7482c93c4f6113  Shared/Services/TaskActions.swift
- fp:e9cdc2c165a19d40e4eb23e330ba84f58a98c11cd968b03eca9a9be48daa654a  LooseEnds/Views/SidebarView.swift
- fp:5161266cd74cb3ac854fb4a895c34e4d999f6c0c997131f0b9f43b5a5d825824  LooseEnds/Views/StartPage.swift
- fp:5af2277faf85b9ab9e00c42c2bb2de985eafccbfe311521ecc27ad97a731b850  LooseEnds/Views/StartZones.swift
- fp:3be2ed4408ad6b06cd0e6d80c26e1a1ee6b990e5e687223dbee03bf5fe8f3a37  LooseEnds/Views/TaskInteractions.swift
- fp:f7b0ebf838ac725899810f95a9b496d2ab72f3dbf87dcbbc33f2caa5268cda25  LooseEndsUITests/StartNumberTests.swift
- fp:8dbcdd9c84c70a5cdb41d0d5696140828dde1accc120e218144a59763582f68f  Shared/Models/ViewRules.swift
- fp:437a21fbf3fa0d3d52ba119aacb71288402abe6526b9c3e7b4d33c94ebebb103  Shared/Services/TaskActions.swift

## Geprüfte Dateien

- sha256:8388ae10b722af7015817f0115702b10f0e02ec6fb6bba3ad414496dd324ff2e  LooseEnds/Views/SidebarView.swift
- sha256:e50fd5dec438c8814611d067250aec920b28014f8e2d73972586e3089ea0f1c7  LooseEnds/Views/StartPage.swift
- sha256:a6f68085d4787f3ef0c542f6395d5706a88bbd74755d38226912873aa7e4e99c  LooseEnds/Views/StartZones.swift
- sha256:ad27e9e7436f47482475f2830a4e8ffc06fb5a959864cd2b049ac9663e221597  LooseEnds/Views/TaskInteractions.swift
- sha256:fac42ca5b3d598a472ba4f642877bb9a1e9f90fa8697c34edc55f4c97fd1c938  LooseEndsUITests/StartNumberTests.swift
- sha256:a43f0c337fe7f0bb5b1442ecae13767cd47186a78a4f3c44119f79d0c9b1af71  Shared/Models/ViewRules.swift
- sha256:010e36b6b50574168a36aa3758f8aa94d454b590187fd7cb96b22faa14975db7  Shared/Services/TaskActions.swift

## Prüfbasis

- base: f8937412f8b9e09f09ca4cc862e01655c617c762
- blob:6a5641413ca27b974bbc19435dc494a1dd11af38  LooseEnds/Views/SidebarView.swift
- blob:f094c4db1044b1364d12bf90b14b1c3809a4c053  LooseEnds/Views/StartPage.swift
- blob:bf91fa516c9c375b16b09e4303df9eb3d7f6c765  LooseEnds/Views/StartZones.swift
- blob:6f451f5bbfa4a973ed08b00c41f23b252374df84  LooseEnds/Views/TaskInteractions.swift
- blob:d83ec9b476868d756ece37a94786ef12afd7bb04  LooseEndsUITests/StartNumberTests.swift
- blob:e772cc5ec91ccaf471f4b6903fc03efe7bfe5184  Shared/Models/ViewRules.swift
- blob:910a3cd8fee603833ed625bf0f7482c93c4f6113  Shared/Services/TaskActions.swift
- fp:e9cdc2c165a19d40e4eb23e330ba84f58a98c11cd968b03eca9a9be48daa654a  LooseEnds/Views/SidebarView.swift
- fp:5161266cd74cb3ac854fb4a895c34e4d999f6c0c997131f0b9f43b5a5d825824  LooseEnds/Views/StartPage.swift
- fp:5af2277faf85b9ab9e00c42c2bb2de985eafccbfe311521ecc27ad97a731b850  LooseEnds/Views/StartZones.swift
- fp:3be2ed4408ad6b06cd0e6d80c26e1a1ee6b990e5e687223dbee03bf5fe8f3a37  LooseEnds/Views/TaskInteractions.swift
- fp:f7b0ebf838ac725899810f95a9b496d2ab72f3dbf87dcbbc33f2caa5268cda25  LooseEndsUITests/StartNumberTests.swift
- fp:8dbcdd9c84c70a5cdb41d0d5696140828dde1accc120e218144a59763582f68f  Shared/Models/ViewRules.swift
- fp:437a21fbf3fa0d3d52ba119aacb71288402abe6526b9c3e7b4d33c94ebebb103  Shared/Services/TaskActions.swift
