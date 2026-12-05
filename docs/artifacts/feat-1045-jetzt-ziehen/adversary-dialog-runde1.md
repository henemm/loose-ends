# Adversary Dialog — feat-1045-jetzt-ziehen
Spec: docs/specs/feat-1042-s2-jetzt-ziehen.md
Datum: 2026-12-05 13:12

## Checkliste
- [x] **AC-1:** GIVEN eine freie Zeile in „Jetzt“ WHEN sie auf iPhone oder schmalem iPad (`SidebarView`, `nowRow_`) lang gehalten und an eine andere Stelle gezogen wird THEN steht sie nach dem Ablegen genau dort, und die Folge bleibt nach Neuaufbau der Ansicht gleich. Test: UI-Test, `NowMoveTests`.
- [ ] **AC-2:** GIVEN Mac oder breites iPad (`StartPage`, `startNowRow_`) WHEN dasselbe geschieht THEN gilt dasselbe; beide Hosts nutzen dieselbe `moveNow`. Test: `NowMoveTests` (gemeinsame Logik), Screenshot/Beleg der Ansicht, Mac-Galerie nur falls ohne Mehraufwand.
- [x] **AC-3:** GIVEN eine Zeile mit Uhrzeit (Anker) WHEN man versucht, sie zu ziehen THEN bewegt sie sich nicht und nichts wird geschrieben (`.moveDisabled`, `moveNow` gibt `false`). Andere Zeilen dürfen vor, zwischen und hinter Ankern abgelegt werden. Test: UI-Test, `NowMoveTests`.
- [x] **AC-4:** GIVEN das Knäuel WHEN „Jetzt“ angezeigt wird THEN steht es weiter zuoberst und lässt sich nicht ziehen; es ist nicht Teil von `moveNow`. Test: `NowMoveTests` (`knaeuel` unverändert), Screenshot.
- [x] **AC-5:** GIVEN Nachbarn mit Schlüsseln WHEN abgelegt wird THEN bei `lo < hi` der Mittelwert; bei Gleichstand K mit freiem unteren Nachbarn bekommen die gezogene und die folgenden freien Zeilen mit K verteilte Schlüssel echt zwischen K und dem nächsten größeren Schlüssel (sonst K + 1), die Zeile steht genau an der Ablage; bei zwei Ankern gleicher Minute steht sie hinter beiden; am oberen Rand erster − 1, am unteren letzter + 1. Test: `NowMoveTests`.
- [x] **AC-6:** GIVEN slotlose Zeilen über der Ablage WHEN abgelegt wird THEN werden sie (Variante b) fortlaufend nummeriert, die gezogene Zeile erhält den Schlüssel danach, die darunter bleiben slotlos; die gezogene Zeile springt nicht. Test: `NowMoveTests`.
- [x] **AC-7:** GIVEN eine Ablage auf den eigenen Platz oder ein gezogener Anker WHEN `moveNow` läuft THEN Rückgabe `false`, kein Feld geschrieben, der Host speichert nicht. Test: `NowMoveTests`.
- [x] **AC-8:** GIVEN eine gefaltete Liste (fünf von mehr Zeilen sichtbar) WHEN eine Zeile an die Stelle hinter der fünften gezogen wird THEN wirkt `moveNow` auf der ganzen Folge `all` (kein Versatz durch die Faltung). Test: `NowMoveTests`.
- [x] **AC-9:** GIVEN ein Zug WHEN ausgeführt THEN sind Zahl über „Jetzt“, Symbolzahl, Mitgliedschaft und Knäuel unverändert und es entsteht keine Revision (#637, ADR-17). Test: `NowMoveTests`, `StartNumberTests`.
- [ ] **AC-10:** GIVEN langes Drücken ohne Bewegen WHEN auf einer Zeile THEN öffnet das Kontextmenü weiter, Wischaktionen funktionieren weiter. Belegt in Schritt 0 und im UI-Test; fällt dieser Beleg, gilt der Rückfall (Alternativen). Test: UI-Test, Simulator-Beleg.
- [x] **AC-11:** Kein neuer sichtbarer Text, kein neues Katalogwort, kein Griff; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- [x] **AC-12:** Der Schlüssel-Helfer aus `ViewRules.mix` ist verhaltensneutral: `NowOrderTests` und `NowRuleTests` laufen unverändert grün. Test: bestehende Unit-Tests.
- [x] **AC-13:** Das Ziehen ist im Simulator belegt: Folge vorher/nachher, Screenshot geöffnet und beschrieben. Test: `./scripts/sim.sh test-proof StartNumberTests`.

## Dialog

### Runde 1
**Adversary:** Generator von NowMoveAnyListTests gelesen (LooseEndsTests/NowMoveTests.swift:304-389). Er erzeugt: Anker auf 4 Minuten (Gleichstand 840 doppelt), "Heute"-Zeilen und "Reihe"-Zeilen (alle MIT Rang, also nur lined), Slots aus 10 festen Werten (nil, 500..1000), 1-9 Zeilen, 25 Zuege je Liste, 300 Seeds, Uhr fest 08:00. Er erzeugt NICHT: wartende Zeilen (verstrichen, ohne Rang), verbliebene Zeilen mit Rang, Knaeuel, verstrichene Anker (Uhr 10:00), negative/fraktionale/>1440 Slots, Listen > 9, gezielte Zuege in dieselbe Luecke (Gleitkomma-Erschoepfung). Die Erwartung (`expected`, Zeile 341) ist die richtige Eigenschaft (Zeile steht wie bei onMove, ausser der benannten Anker-Grenze), prueft zusaetzlich Zahl, Anker-Menge, `false` bei Ruhe. Schwaeche: Erwartung bei Anker-Gleichstand ist eine Kopie der Regel (benannte Grenze), und Slot-Werte werden nie auf Endlichkeit geprueft.
**Implementierer:** (Belege) test-run-output.txt, now-move-tests.txt, now-move-any-list-tests.txt, mutation-check.txt.
**Adversary (Gegenbeweis):** Wegwerf-Test ZZAdversaryTmpTests (danach geloescht): 400 Seeds x 40 Zuege mit allen oben fehlenden Faellen plus 120 Zuege in dieselbe Luecke zwischen 600 und 601 (nach ~50 Halbierungen muss spread() greifen), Uhr abwechselnd 08:00/10:00. Ergebnis: Suite passed, 0 Verstoesse (adv-probe-results.txt). Die Logik in TaskActions.swift:241-290 haelt; die Gleitkomma-Rueckfallstufe (spread ab place+1) funktioniert in der Praxis. Nicht abgedeckt und nur im Code gelesen: Gleitkomma-Nachbarn mit Anker als hi (Zeile 258-260: gezogene Zeile bekommt `lo` und kann bei Gruppenwechsel vor die lo-Zeile sortieren) - Spec nennt das benannte Grenze, praktisch unerreichbar (verlangt ~50 Zuege neben einem Anker).

### Runde 2
**Adversary:** UI: StartNumberTests.swift:128-135 hat die Haltezeit von der Spec ("lange Haltezeit") auf 0.5 s gekuerzt. Eigene Messung (Wegwerf-UI-Test, iPhone 17, iOS 27.2, nowRow_): Halten 0.5 s dann Ziehen: Wäsche steht richtig, Zahl 5. Halten 0.7 / 1.0 / 1.5 s dann Ziehen: Wäsche verschwindet aus "Jetzt", Zahl 4 - das Kontextmenue steht schon, die Bewegung waehlt beim Loslassen einen Eintrag (Park). Die Zeile wird also nicht umsortiert, sondern aus Versehen geparkt. iPad breit (StartPage, startNowRow_, iPad Pro 13" M5): Halten 0.7 s dann Ziehen sortiert richtig um, Zahl 5; Anna -> Ende ebenfalls korrekt. Damit ist AC-2 fuer den iOS-Weg der StartPage belegt (bisher nur Code-Gleichheit), fuer den Mac (macNowRow mit Button + onTapGesture, StartPage.swift:170-190) bleibt es unbelegt.
**Implementierer:** Haltezeit 0.5 s bewusst gewaehlt, Menue-Entwurf ist iOS-Standard.
**Adversary:** Standard-iOS erklaert das Menue-Abstreifen, aber die Spec-Pruefstelle (Schritt 0 Aussage 1: "langes Druecken und Bewegen zieht") gilt nur in einem schmalen Zeitfenster auf dem iPhone (0.5 s ja, 0.7 s nein). Eine Hand, die 0.7 s haelt, bevor sie zieht, parkt die Aufgabe (rueckholbar, aber unbeabsichtigt, und das Gegenteil des PO-Wunsches). AC-10 selbst (Halten ohne Bewegen oeffnet das Menue) ist erfuellt (now-menu-still-opens.png). Wischaktionen wurden weder vom Bau noch von mir im UI geprueft (Code unveraendert: .swipeActions an previewRow/nowRow). Nebenwirkungen: moveNow (TaskActions.swift:97-110) schreibt nur nowSlot, keine Revision (Test keepsNumberMembersKnaeuel, grep: kein Revision-Aufruf); Zahl ueber "Jetzt" unveraendert (nowCount 5 im UI, `count` im Unit-Test). Funktionen <= 50 LoC (laengste: slots() 14, moveNow 14 Zeilen). 5 App-Dateien, +~108 App-LoC (Diff: 4+4+13+19+68 ohne Struktur-Zaehlung) unter 250.

## Structured Findings

Finding:
  ID: F001
  Severity: HIGH
  Category: edge_case
  Code reference: LooseEnds/Views/StartZones.swift:171-182
  Description: `.onMove` neben `.contextMenu` (previewRow in SidebarView.swift:114 / nowRow in StartPage.swift:151-162). Auf dem iPhone zieht nur ein Halten von etwa 0.5 s die Zeile; ab 0.7 s steht das Kontextmenue, und die Bewegung waehlt beim Loslassen einen Eintrag. Gemessen: Halten 0.7/1.0/1.5 s dann Ziehen von "Wäsche" auf "Anna": Zeile verlaesst Jetzt, Zahl 4 statt 5 (adv-probe-results.txt).
  Spec requirement: AC-1 / Schritt 0 Aussage 1 - langes Halten und Ziehen zieht die Zeile; AC-10 - Menue und Wischaktionen bleiben.
  Conflict: Der Beleg im Bau deckt nur 0.5 s ab; die Spec verlangte "lange Haltezeit" im UI-Test, der Test wurde auf 0.5 s gekuerzt (StartNumberTests.swift:128-135) und weicht damit den Beleg auf. Im Nutzungsfall wird eine Aufgabe aus Versehen geparkt.
  Remediation: Entscheidung noetig: (a) Rueckfall der Spec (.draggable/.dropDestination oder eigener Ziehgriff) oder (b) das Risiko bewusst annehmen und im UI-Test beide Zeiten (0.5 s zieht, >= 0.7 s: kein Datenverlust) festhalten. Bis dahin Beleg fuer echte Fingerhaltezeit fehlt.

Finding:
  ID: F002
  Severity: MEDIUM
  Category: spec_violation
  Code reference: LooseEnds/Views/StartPage.swift:170-190
  Description: macNowRow (Button, onTapGesture, swipeActions, contextMenu) mit dem neuen `.onMove` ist nicht in der Ansicht belegt; die Mac-Galerie-CI wurde nicht erweitert. Der iOS-Weg der StartPage ist von mir auf dem iPad belegt, der Mac nicht.
  Spec requirement: AC-2 - Mac/breites iPad: dasselbe; Screenshot/Beleg der Ansicht (Mac-Galerie nur falls ohne Mehraufwand).
  Conflict: Fuer den Mac gibt es nur die gemeinsame Logik (NowMoveTests), keinen Beleg, dass die Maus die Zeile ziehen kann, ohne dass onTapGesture sie schluckt (Spec Schritt 0 nennt genau dieses Risiko).
  Remediation: Mac-Ziehen im Galerie-Test der CI nachholen (nur dort, nie auf Hennings Mac) oder AC-2 ausdruecklich auf iOS begrenzen.

Finding:
  ID: F003
  Severity: LOW
  Category: anti_pattern
  Code reference: Shared/Services/TaskActions.swift:258-260
  Description: Bei benachbarten Gleitkommawerten mit Anker als unterem Nachbarn (`lo < hi`, hi Anker) bekommt die Zeile `lo`; sie gleicht dann dem Schluessel der Zeile darueber, und die Gruppenfolge (today/lined/waiting) statt der Ablage entscheidet. Spec nennt es "benannte Grenze, kein Test".
  Spec requirement: AC-5.
  Conflict: Keiner zur Spec; nur dokumentiert, nicht erreichbar ohne ~50 Zuege neben demselben Anker.
  Remediation: Keine noetig; optional ein Test.

## Confirmations

Confirmation:
  AC: AC-1
  Code reference: LooseEnds/Views/SidebarView.swift:114
  Evidence: iPhone: NowBlock bekommt onReorder; UI-Test testDraggedRowStaysWhereItWasDropped (0.5 s) und mein Wegwerf-Lauf belegen Folge nach dem Ziehen und Zahl 5; Einschraenkung F001 (Haltezeit).
  Status: CONFIRMED (mit F001)

Confirmation:
  AC: AC-2
  Code reference: LooseEnds/Views/StartPage.swift:77
  Evidence: iPad breit: eigener Lauf, Wäsche -> Anna und Anna -> Ende korrekt, Zahl 5. Mac nicht belegt (F002).
  Status: AMBIGUOUS

Confirmation:
  AC: AC-3
  Code reference: LooseEnds/Views/StartZones.swift:175
  Evidence: moveDisabled fuer Anker-Ids; moveNow Zeile 99-101 gibt false; testAnchorDoesNotMove und Unit-Tests gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: Shared/Models/ViewRules.swift:181
  Evidence: Knaeuel ausserhalb von all/ForEach (StartZones.swift:161-165), keepsNumberMembersKnaeuel und mein Zufallslauf mit Knaeuel (je dritter Seed) unveraendert.
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: Shared/Services/TaskActions.swift:251-265
  Evidence: Mittelwert, Rand, Gleichstand (spread), zwei Anker: Unit-Tests und 400 breite Seeds gruen, auch Gleitkomma-Erschoepfung (120 Zuege).
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: Shared/Services/TaskActions.swift:278-284
  Evidence: tail() nummeriert slotlose Zeilen oberhalb; Unit-Test (X, Z, Y) und Zufallslaeufe mit slotlosen/wartenden Zeilen gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: Shared/Services/TaskActions.swift:99-101
  Evidence: guard gibt false bei Anker oder to == from / from+1; Host speichert nur bei true (StartZones.swift:178-182); Zufallstest prueft `!wrote` und unveraenderte Slots.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: LooseEnds/Views/StartZones.swift:176-181
  Evidence: moveNow bekommt now.all; foldedList-Test und Zufallslisten bis 14 Zeilen gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-9
  Code reference: Shared/Services/TaskActions.swift:109
  Evidence: nur nowSlot geschrieben, keine Revision (Test, fetchCount gleich); Zahl 5 vor/nach im UI.
  Status: CONFIRMED

Confirmation:
  AC: AC-10
  Code reference: LooseEnds/Views/StartZones.swift:171
  Evidence: Halten ohne Bewegen oeffnet das Menue (testLongPressWithoutMovingOpensTheMenu, now-menu-still-opens.png). Wischaktionen unveraendert im Code, nicht im UI geprueft; Halten + Ziehen >= 0.7 s waehlt Menueeintrag (F001).
  Status: AMBIGUOUS

Confirmation:
  AC: AC-11
  Code reference: Shared/Models/ViewRules.swift:228
  Evidence: kein neuer Text im Diff; test_catalog_languages.py OK (9 Tests).
  Status: CONFIRMED

Confirmation:
  AC: AC-12
  Code reference: Shared/Models/ViewRules.swift:214-224
  Evidence: nowKey verhaltensneutral aus mix; voller Unit-Lauf gruen (adv-unit-full.txt), NowOrderTests/NowRuleTests unveraendert.
  Status: CONFIRMED

Confirmation:
  AC: AC-13
  Code reference: LooseEnds/Views/StartZones.swift:178
  Evidence: simulator-run.txt: 6/6 Tests bestanden, Screenshots now-dragged.png u.a.; ich habe das Ziehen zusaetzlich auf iPhone und iPad selbst durchgespielt.
  Status: CONFIRMED

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

Verdaechtige Schreibstelle: `nowSlot` (Produktionsschreibstellen: TaskActions.moveNow, S1-Nullung).
| Feld | Produktions-Schreibstellen | Bedingung davor | Test fuer diesen Weg |
|---|---|---|---|
| TaskItem.nowSlot | Shared/Services/TaskActions.swift:109 (moveNow) | nur wenn Zeile kein Anker, Zug ändert die Folge (to != from, from+1), Quelle genau 1 Index | NowMoveTests (Randfaelle) und NowMoveAnyListTests, jeweils ueber `moveNow`, dazu UI-Test testDraggedRowStaysWhereItWasDropped |

## Verdict
AMBIGUOUS

═══════════════════════════════════════
VERDICT: AMBIGUOUS
═══════════════════════════════════════
Ambiguous findings (require human review):
  F001: Halten >= 0.7 s dann Ziehen parkt die Zeile statt sie umzusortieren (iPhone, gemessen); Test auf 0.5 s gekuerzt.
  F002: Mac-Ziehen (AC-2) nicht belegt.

Proven points: 11/13 (AC-2 und AC-10 teilweise)
Tests: voller Unit-Lauf gruen, 0 failed, 0 uebersprungene Produkttests (6 Messstrecken-Klassen ohne Korpus uebersprungen, bestehend); UI StartNumberTests 6/6
Recommendation: Entscheidung zu F001 (Rueckfall draggable oder Risiko annehmen) und F002 (Mac-Galerie-Test) vor dem Commit.

## Geprüfte Dateien

- sha256:28d3a46c731936e3a58ba2436f77aed00280d637f579358b93c9712596889b80  LooseEnds/Views/SidebarView.swift
- sha256:2b0b71722150370f3dddeef050b1f9026d9711606de971bc51b0a4a5a181f029  LooseEnds/Views/StartPage.swift
- sha256:f887c935215a396e67570053fc4ee6fc0e3132730341bdf503e7e53bf086bb32  LooseEnds/Views/StartZones.swift
- sha256:a43f0c337fe7f0bb5b1442ecae13767cd47186a78a4f3c44119f79d0c9b1af71  Shared/Models/ViewRules.swift
- sha256:010e36b6b50574168a36aa3758f8aa94d454b590187fd7cb96b22faa14975db7  Shared/Services/TaskActions.swift

## Prüfbasis

- base: f8937412f8b9e09f09ca4cc862e01655c617c762
- blob:d4e618bbeefe90bbcbc1c9478e71235bc38953e3  LooseEnds/Views/SidebarView.swift
- blob:8e54f4b6238c76201c2e040118821258a5903d72  LooseEnds/Views/StartPage.swift
- blob:fa339078bbaa02fe0a9a887166ad697112cc1770  LooseEnds/Views/StartZones.swift
- blob:e772cc5ec91ccaf471f4b6903fc03efe7bfe5184  Shared/Models/ViewRules.swift
- blob:910a3cd8fee603833ed625bf0f7482c93c4f6113  Shared/Services/TaskActions.swift
- fp:49013bbdc654c8994fd24fb3310065cc3c7c48edd4da1cb4cad739d56544da72  LooseEnds/Views/SidebarView.swift
- fp:f699c3e9f4b799709fb59369640eefa57cba5e8d4d38ea9422f8641a8e5c8e70  LooseEnds/Views/StartPage.swift
- fp:7bc41f2b45c1616bbfa42db992dc7d84e2979a2ba085683abecc342ac8cddc6f  LooseEnds/Views/StartZones.swift
- fp:8dbcdd9c84c70a5cdb41d0d5696140828dde1accc120e218144a59763582f68f  Shared/Models/ViewRules.swift
- fp:437a21fbf3fa0d3d52ba119aacb71288402abe6526b9c3e7b4d33c94ebebb103  Shared/Services/TaskActions.swift
