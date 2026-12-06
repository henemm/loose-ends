# Adversary Dialog — feat-1047-mac-jetzt-verschieben
Spec: docs/specs/feat-1042-s4-jetzt-mac.md
Datum: 2026-12-06 10:36

## Checkliste
- [x] **AC-1:** GIVEN eine freie Zeile in „Jetzt“ auf der Mac-Startseite WHEN sie mit der Maus auf einen anderen Platz gezogen und abgelegt wird THEN steht sie dort, bleibt nach Neuaufbau dort, und die Folge folgt `moveNow` wie auf iPhone/iPad. Test: `testNowRowDraggedWithTheMouse` (CI), Bilder.
- [x] **AC-2:** GIVEN eine Zeile mit Uhrzeit (Anker) WHEN sie gezogen wird oder ⌥↑/⌥↓ bei ihr gedrückt wird THEN bewegt sie sich nicht und nichts wird geschrieben. Test: `NowKeyMoveTests`, ⌥-Test (CI).
- [x] **AC-3:** GIVEN eine gewählte freie Zeile WHEN ⌥↓ oder ⌥↑ (nur die Wahltaste) gedrückt wird THEN verschiebt sie sich um genau einen Platz in der gezeigten Folge; ist der Nachbar ein Anker, steht sie in demselben Schritt auf dessen anderer Seite. Test: Zufallstest mit `moveNow`, ⌥-Test (CI).
- [x] **AC-4:** GIVEN die gewählte Zeile steht am oberen oder unteren Rand der gezeigten Zeilen (gefaltet: fünf) WHEN ⌥ in Randrichtung THEN passiert nichts, auch kein Zug in die versteckte Zeile und kein Aufklappen. Test: Zufallstest, Randfälle.
- [x] **AC-5:** GIVEN keine Auswahl, ein Anker gewählt oder die Schreibzeile hat Fokus WHEN ⌥↑/⌥↓ THEN wird die Taste nicht angenommen (`nil`, `.ignored`), nichts geschrieben. Test: Zufallstest.
- [x] **AC-6:** GIVEN ein Zug per Taste WHEN ausgeführt THEN bleibt die Auswahl auf der bewegten Zeile, gespeichert wird nur bei `true` über `actions.save("reorder")`, es entsteht keine `Revision`; Zahl über „Jetzt“, Symbolzahl, Mitgliedschaft und Knäuel bleiben unverändert (#637). Test: Zufallstest mit `moveNow`, ⌥-Test.
- [x] **AC-7:** GIVEN die Zeile ohne `Button` WHEN sie angeklickt wird THEN öffnet sie wie bisher das Detail und markiert sich (#480); die Zeile trägt `.isButton` und eine Standardaktion „öffnen“ für VoiceOver. Test: Klick-Test (CI), Prüfung des Merkmals im selben Test.
- [x] **AC-8:** GIVEN bare Pfeiltasten, Leertaste, Entf und alle anderen Modifikator-Kombinationen WHEN gedrückt THEN verhalten sie sich wie vor diesem Schnitt (Pfeile wählen, Leertaste erledigt, Entf fragt; ⌘, ⇧, ⌃ und ⌥ mit weiteren Modifikatoren ignoriert). Test: bestehende `MacKeyboardTests`.
- [x] **AC-9:** iPhone und iPad bleiben unverändert (Haltegeste, kein Menü, `NowBlock` wie in #1045); `RowKeyAction`, `TaskListView` und `TaskActions` sind in diesem Schnitt nicht geändert; Mac-Listen außer „Jetzt“ verschieben nicht. Test: bestehende Unit- und UI-Tests, Diff-Prüfung.
- [x] **AC-10:** Kein neuer sichtbarer Text und kein neues Katalogwort; `scripts/test_catalog_languages.py` unverändert grün. Test: Skript-Test in der CI.
- [x] **AC-11:** Das Maus-Ziehen und die Tasten sind auf dem Mac belegt: Belege nur aus der CI (Job „Mac Gallery (macOS)“, Artefakt `MacGallery`), Bilder geöffnet und beschrieben, nichts von Hennings Mac.

## Dialog

### Runde 1
**Adversary:** Angriffsversuche gegen Diff e20645a1..4540c023 (nur StartPage.swift, NowKeyMove.swift; RowKeyAction, TaskListView, TaskActions unberuehrt).
1. Doppelzug: nimmt `onKeyPress` die Taste an (`.handled`), koennte `onMoveCommand` zusaetzlich `moveChosen` rufen und zwei Plaetze ziehen. Code: Code reference: LooseEnds/Views/StartPage.swift:224 (onKeyPress) und :238 (onMoveCommand mit optionOnly). Beide Wege rufen dieselbe `moveChosen`. Beweis gegen Doppelzug: CI-Test testStartOptionArrowsMoveOnePlace (Mac Gallery, gruen) verlangt nach EINEM Druck exakt die Folge Zahnarzt, Telefonat, Anna, Steuerbescheid, Waesche; ein Doppelzug ergaebe Anna hinter Steuerbescheid. Bild mac-gallery-1047-option-down zeigt Anna genau einen Platz weiter, ueber den Anker. Kein Befund.
2. Modifikatorerkennung: `intersection([.command,.shift,.option,.control]) == .option` statt `== [.option]` (Pfeile tragen .numericPad/.function). Code reference: LooseEnds/Views/StartPage.swift:224. Spec-Absicht ("nur die Wahltaste, ⌘ ⇧ ⌃ und ⌥ mit weiteren ignoriert") erfuellt: jede Zusatztaste aus den vier Modifikatoren ergibt != .option. CI: testStartOptionArrowsLeaveAnchorsAndEdges prueft ⌥⇧ und ⌥⌘ (nichts bewegt). ⌃⌥ nicht per UI-Test belegt, aber durch dieselbe Mengenlogik ausgeschlossen (siehe F001, LOW). Abweichung vom Spezwortlaut "exakt [.option]" ist semantisch gleich (.numericPad/.function/capsLock zaehlen nicht), AMBIGUOUS nur im Wortlaut, nicht im Verhalten.
3. Randfaelle der Regel: Code reference: Shared/Models/NowKeyMove.swift:15-25. Index 0 up -> nil, letzter gezeigter down -> nil (gefaltet: shown = erste fuenf, also kein Zug in die versteckte Zeile, kein Aufklappen, da nowExpanded nie beruehrt wird), Anker/keine Auswahl/Schreibzeile -> nil, down to = index+2 <= shown.count <= all.count. Lokal: `./scripts/sim.sh sim-unit NowKeyMoveTests` und `NowKeyMoveAnyListTests` gruen (adv-unit-raw.txt): 7 Randfaelle + anyKey (2000 Runden, Startwert 1047) + anyTakenKeyMovesOnePlace (300 Startwerte, echte moveNow/ViewRules.now, Revisionen unveraendert, Anker/Zahl/Knaeuel gleich).
4. Sind die Zufallstests trivial? anyKey vergleicht gegen `expected`, das die Regel fast wortgleich nachschreibt (schwach als Gegenprobe, aber aus der Spec abgeleitet; Eingaben variieren Laenge 1..12, Anker, Faltung, fremde/keine Auswahl, Fokus). Der zweite Test ist unabhaengig: Tauschbehauptung gegen echte Folge nach moveNow, 300 Startwerte x 12 Schritte, Anker bleiben, Zahl und Knaeuel gleich. Nicht trivial. Schwaeche: Anker nur mit verschiedenen Minuten (Spec schliesst Ties aus).
5. Maus (AC-1): Button entfernt, Code reference: LooseEnds/Views/StartPage.swift:172-192. CI Mac Gallery gruen (36m8s) inkl. testNowRowDraggedWithTheMouse. Bilder geoeffnet: before-drag zeigt Jetzt 5: Zahnarzt, Anna anrufen, Telefonat (2:00 PM, grau hinterlegt = Mauszeiger), Steuerbescheid, Waesche; dragged zeigt Zahnarzt, Waesche, Anna anrufen, Telefonat, Steuerbescheid, Zahl weiter 5, Anker Zahnarzt oben und Telefonat unveraendert relativ. option-down zeigt Anna nach Telefonat, Zeile gruen-grau markiert (Auswahl bleibt).
**Implementierer:** (nicht beteiligt, Kontextisolation; Antworten aus Code und CI-Belegen)

### Runde 2
**Adversary:**
1. Regression iOS: macNowRow, keyed, moveChosen, optionOnly liegen in `#if os(macOS)` (StartPage.swift:170-180, :216ff, :293ff); iOS-Zweig (Button in StartPage.swift:153) unveraendert. CI: Build (iOS Simulator), UI iPad, Unit Tests (macOS destination) gruen. ABER: `ui-smoke-lang (de)` ROT: StartNumberTests.testStructThroughRowInNowOpensNoMenu (LooseEndsUITests/StartNumberTests.swift:375) "Held 1.5 s: the struck-through row is gone 8.4 s into its 20 s window". Test iOS-only, Datei nicht im Diff dieses Schnitts, im Kommentar derselben Datei (Zeile 360-361) ist die Laufzeit-Empfindlichkeit auf dem Runner schon dokumentiert (Lauf 2026-12-05). Wahrscheinlich Runner-Flake, nicht bewiesen; UI Smoke part 1-6 und ui-smoke-lang (en) waren zum Berichtszeitpunkt noch nicht fertig (queued/pending). Siehe F002.
2. Zuruecksetzen/Speichern: moveChosen speichert nur bei true (StartPage.swift:295-302, `guard ... moveNow(...) else .ignored`, dann actions.save("reorder")); selectedID wird nicht angefasst; Zufallstest bestaetigt keine Revision.
3. AC-7: Code reference: LooseEnds/Views/StartPage.swift:182 (.isButton + .accessibilityAction). CI testStartClickOpensAndMarks gruen (Typ Button oder Button-Treffer, Klick oeffnet, Zeile markiert, Reihenfolge unveraendert).
4. AC-10: `python3 scripts/test_catalog_languages.py`: 9 Tests OK (adv-catalog.txt); Diff enthaelt kein neues Textliteral.
5. Offene Randfaelle ohne Beleg: (a) ⌥-Pfeil bei gefalteter Liste mit gewaehlter fuenfter Zeile nur per Unit-Test belegt, nicht per UI; (b) gewaehlte Zeile im Done-Fenster (pending, durchgestrichen) ist in rowIDs enthalten und koennte per ⌥ bewegt werden; nicht geprueft, ob moveNow dann sinnvoll reagiert (siehe F003, LOW).
**Implementierer:** (nicht beteiligt)

## Herkunft der Vorbedingungen

Kein Sprachprofil konfiguriert (`precondition_origins.default_lang`); keine Tabelle angehaengt. Geschriebenes Feld: `nowSlot` (nur ueber TaskActions.moveNow, Schreibstellen unveraendert). Bedingung davor: nur wenn `NowKeyMove.resolve` einen Move liefert und `moveNow` true meldet (Code reference: LooseEnds/Views/StartPage.swift:295). Test fuer diesen Weg: NowKeyMoveAnyListTests.anyTakenKeyMovesOnePlace und CI testStartOptionArrowsMoveOnePlace.

## Findings

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: LooseEnds/Views/StartPage.swift:224
  Description: Modifikatorpruefung per Schnittmenge mit den vier Modifikatoren statt exakt [.option]; ⌃⌥ und ⌥ mit ⇧/⌘ sind ausgeschlossen, aber nur ⌥⇧ und ⌥⌘ haben einen UI-Test, ⌃⌥ nicht.
  Spec requirement: AC-8 — ⌥ mit weiteren Modifikatoren ignoriert
  Conflict: Kein Verhaltensfehler gefunden; nur Beweisluecke fuer ⌃⌥.
  Remediation: Optional ⌃⌥ in testStartOptionArrowsLeaveAnchorsAndEdges ergaenzen.

Finding:
  ID: F002
  Severity: LOW
  Category: regression
  Code reference: LooseEnds/Views/StartPage.swift:153
  Description: CI-Job ui-smoke-lang (de) rot wegen StartNumberTests.testStruckThroughRowInNowOpensNoMenu (iOS-Pfad, im Diff nicht beruehrt; iOS-Zweig StartPage.swift:153 unveraendert). Vermutlich Laufzeit-Flake auf dem Runner (Test dokumentiert das selbst), aber unbewiesen; UI Smoke 1-6 und ui-smoke-lang (en) standen noch aus.
  Spec requirement: AC-9 — iPhone und iPad bleiben unveraendert, bestehende UI-Tests gruen
  Conflict: Ein roter CI-Job blockiert die Freigabe, bis Wiederholung gruen ist oder die Ursache anderweitig belegt ist.
  Remediation: ERLEDIGT: Rerun --failed gruen (ui-smoke-lang de pass), alle Smoke-Teile gruen, StartNumberTests auf main gruen; als Flake geschlossen.

Finding:
  ID: F003
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Models/NowKeyMove.swift:15
  Description: `shown` kommt aus ViewRules.now(...).all (StartPage.swift rowIDs) und enthaelt auch Zeilen im Done-Fenster (durchgestrichen); fuer diese liefert resolve einen Move, dessen Wirkung keine Spec-Aussage und kein Test abdeckt.
  Spec requirement: AC-3 — Zug nur freier Zeilen in der gezeigten Folge
  Conflict: Unspezifiziert, kein Beleg fuer Fehlverhalten.
  Remediation: Testfall ergaenzen oder pending-Zeilen in moveChosen ausschliessen.

## Confirmations

Confirmation:
  AC: AC-1
  Code reference: LooseEnds/Views/StartPage.swift:182
  Evidence: Button entfernt; CI Mac Gallery gruen, Bilder now-before-drag/-dragged zeigen Waesche vor Anna anrufen, Zahl 5, Anker stabil.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: Shared/Models/NowKeyMove.swift:17
  Evidence: guard !anchors.contains(selection) -> nil; Unit anyTakenKey/edges, CI testStartOptionArrowsLeaveAnchorsAndEdges (Zahnarzt unveraendert).
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: Shared/Models/NowKeyMove.swift:21
  Evidence: up from-1, down from+2 (onMove-Semantik); anyTakenKeyMovesOnePlace 300 Startwerte; CI Bild option-down (ueber Anker Telefonat).
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: Shared/Models/NowKeyMove.swift:21
  Evidence: index>0 und index<shown.count-1; Randfall foldedFifthDown, anyKey 2000 Runden; CI letzte Zeile unveraendert.
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: Shared/Models/NowKeyMove.swift:17
  Evidence: guard !textFocused, selection, Index; moveChosen gibt .ignored (StartPage.swift:295-300) ohne Schreiben.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: LooseEnds/Views/StartPage.swift:301
  Evidence: save nur nach true von moveNow; selectedID unberuehrt; Test Revisionen unveraendert, Auswahl in CI (selectedNowRows == [anna]).
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: LooseEnds/Views/StartPage.swift:182
  Evidence: .isButton + .accessibilityAction { open(task) } + onTapGesture; CI testStartClickOpensAndMarks gruen.
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: LooseEnds/Views/StartPage.swift:224
  Evidence: bare-Pfad unveraendert (guard isDisjoint); bestehende MacKeyboardTests im gruenen Mac-Gallery-Job.
  Status: CONFIRMED

Confirmation:
  AC: AC-9
  Code reference: LooseEnds/Views/StartPage.swift:153
  Evidence: Diff nur in #if os(macOS); RowKeyAction/TaskListView/TaskActions nicht im Diff. iOS-CI nach Rerun (Lauf 47633799468, Versuch 2): alle 16 Jobs gruen (Build, UI iPad, Unit, UI Smoke 1-6, ui-smoke-lang de/en, Mac Gallery); main-Laeufe #1044/#1045/#1046 mit demselben Test gruen, F002 war ein Runner-Flake.
  Status: CONFIRMED

Confirmation:
  AC: AC-10
  Code reference: Shared/Models/NowKeyMove.swift:1
  Evidence: kein Textliteral im Diff; test_catalog_languages.py 9 Tests OK.
  Status: CONFIRMED

Confirmation:
  AC: AC-11
  Code reference: LooseEnds/Views/StartPage.swift:172
  Evidence: Belege nur aus CI-Artefakt MacGallery (Lauf 47633799468), Bilder geoeffnet; adversary-screenshot.png = mac-gallery-now-dragged.

  Status: CONFIRMED

## Verdict

VERDICT: VERIFIED
Alle 16 CI-Jobs gruen (Rerun 2 des Laufs 47633799468, selbst geprueft), Mac Gallery gruen mit Bildern. F002 war ein Runner-Flake (Test auf main gruen, nach Rerun gruen). Lokal Unit-Tests gruen, Katalogtest OK. Checklist: 11/11 points proven. Verbleibend nur LOW-Hinweise F001 (Ctrl+Option ohne UI-Test), F003 (Done-Fenster-Zeile nicht spezifiziert).

## Geprüfte Dateien

- sha256:1e5686c4727d0a493dcebfbf4fec19623c114ad596fb23b39111690568e32d87  LooseEnds/Views/StartPage.swift
- sha256:f70a93a93988cb97f3bb134ffce10bd3c6f2de20e15ab546aa4f78d383401e26  Shared/Models/NowKeyMove.swift

## Prüfbasis

- base: df675ef16f6957574ec8402c60161ffde79875ad
- blob:80a74b86697d193a344aa2baa63c144086c9fbf3  LooseEnds/Views/StartPage.swift
- blob:10c0f314c9cd30b31ba52baa7e63389242cf632c  Shared/Models/NowKeyMove.swift
- fp:873d1ff9eebfc25906dfce6f7043d01f110178439f3504db4e6ec7c061cf5fd6  LooseEnds/Views/StartPage.swift
- fp:b25843ec1a1cc762283f30e5891e4ef8befef2e88b8cdec8886f54791728babb  Shared/Models/NowKeyMove.swift
