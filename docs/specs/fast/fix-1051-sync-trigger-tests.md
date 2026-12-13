# Mini-Spec: fix-1051-sync-trigger-tests

Issue #1051. `ClaudeSyncTriggerTests` fallen im vollen Unit-Lauf und unter Rechnerlast zufällig rot
(QA-Gate am 2026-12-12 dreimal rot, zuletzt `testOnlyAFinishedImportSends` und
`testSaveDuringASendSendsOnceMoreAfterIt`).

## Ursache (belegt)

Jedes gemeldete Fehlbild enthält einen Durchgang, den der Test selbst nie auslöst:

- `testOnlyAFinishedImportSends`: `["send","sent","pull","send","sent","pull"]` statt `["send","sent","pull"]`
  im Teil mit stillen Ereignissen.
- `testSavesAreDebouncedToOneSendAndNeverPull`: ein zweites `pull`, obwohl der Test kein Aktivwerden meldet.
- `testSaveDuringASendSendsOnceMoreAfterIt`: im ersten Teil ein zusätzliches `pull`, im zweiten ein
  zusätzliches `send`.

Ein `pull` entsteht nur durch `start()`, `wake()` oder die Meldung „App wurde aktiv“
(`LooseEnds/Claude/ClaudeSyncTrigger.swift:74-76`, `115-118`). Diese Tests rufen `start()` einmal und
`wake()` nie; das zweite `pull` kommt also aus einer fremden „aktiv“-Meldung. Der Auslöser hört auf
`NotificationCenter.default` (`:73-94`): die Meldungen „aktiv“ und `ModelContext.didSave` des ganzen
Prozesses. Im selben Prozess laufen die Testhost-App (startet, wird aktiv, speichert ihren Speicher) und die
parallelen Swift-Testing-Suiten (z. B. `WidgetReloadTests` posten „aktiv“ von Hand, fast jede Suite speichert
einen `ModelContext`). Unter Last verschieben sich diese fremden Meldungen in das Zeitfenster eines Tests.
Zweiter, schwächerer Faktor: `testSaveSendsOnlyAfterTheDebounce` prüft „noch nicht gesendet“ nach 150 ms
echter Wartezeit bei 250 ms Entprellung; verschläft der Test unter Last > 100 ms, ist er falsch rot.

Messung vorher/nachher: `docs/artifacts/fix-1051-sync-trigger-tests/`.

## Scope

- `LooseEnds/Claude/ClaudeSyncTrigger.swift` (Naht, ~15 Zeilen), `LooseEndsTests/ClaudeSyncTriggerTests.swift`
  (Umbau), `scripts/sim.sh` (Messwerkzeug), Belege unter `docs/artifacts/fix-1051-sync-trigger-tests/`.

## Was ändert sich

- `ClaudeSyncTrigger.init` bekommt zwei Parameter mit den heutigen Werten als Vorgabe:
  `center: NotificationCenter = .default` (alle drei Beobachter hängen daran) und
  `sleep: @MainActor (Duration) async throws -> Void = { try await Task.sleep(for: $0) }` (die Entprellung).
  `forApp` und die App bleiben unverändert.
- Die Tests bauen jeden Auslöser mit einem eigenen `NotificationCenter` und posten „aktiv“, `didSave` und
  Spiegel-Ereignisse nur dort; fremde Meldungen des Prozesses erreichen sie nicht mehr.
- Die Entprellung wird in den Tests per Hand ausgelöst (`ManualDebounce`: zählt wartende Entprellungen,
  `fire()` lässt sie ablaufen, Abbruch wirkt wie bei `Task.sleep`), keine Prüfung hängt mehr an
  „nach X ms noch nicht“.
- Warten auf ein erwartetes Ereignis bleibt mit Frist (`waitUntil`), Frist 10 s statt 3 s.
- Ein Test belegt weiter, dass ein echtes `ModelContext.save()` am Standard-Center einen Auslöser mit
  Standard-Center erreicht (nur positiv geprüft: mindestens ein Senden, kein Abholen durch Speichern ist dort
  nicht prüfbar und bleibt den isolierten Tests).
- `scripts/sim.sh sim-unit` nimmt mehrere Klassen und `LOOSEENDS_TEST_ITERATIONS=N` (Messwerkzeug).

## Was darf sich nicht ändern

- Verhalten des Auslösers in der App: Start und Aktivwerden senden, dann holen; Speichern und fertiger Import
  senden entprellt (2 s), holen nie; nie zwei Sendungen oder zwei Abholungen zugleich; `wake()` wie bisher.
- Alle bisherigen Prüfungen der Klasse bleiben als Aussage erhalten (AC-1 bis AC-15 aus #795).

## Acceptance Criteria

- **AC-1:** Ein Auslöser mit eigenem Center reagiert auf keine Meldung, die am Standard-Center gepostet wird
  („aktiv“, `didSave` eines echten Speicherns), und auf jede, die an seinem eigenen Center gepostet wird.
- **AC-2:** Speichern sendet erst, wenn die Entprellung abläuft; ein zweites Speichern davor bricht die
  wartende Entprellung ab und startet eine neue; geprüft ohne Echtzeit-Annahme über die Hand-Entprellung.
- **AC-3:** Die Klasse `ClaudeSyncTriggerTests` läuft 20-mal hintereinander grün, unter künstlicher
  Rechnerlast und zusammen mit `WidgetReloadTests` im selben Lauf.
- **AC-4:** Die App baut den Auslöser weiter über `forApp` mit Standard-Center und echter 2-s-Entprellung;
  der Testlauf der ganzen Klasse und der volle Unit-Lauf sind grün.

## Alternative

- Nur die Fristen und Wartezeiten der Tests vergrößern. Verworfen: die fremden Meldungen kommen zu beliebigen
  Zeiten, längeres Warten vergrößert sogar das Fenster dafür. Keine ADR betroffen.
- Eine injizierte Uhr (`Clock`-Protokoll) statt einer Schlaf-Funktion. Verworfen: eine Test-Uhr braucht mehr
  Code für dieselbe Aussage; die Schlaf-Funktion ist die kleinste Naht.

## Test Plan

- Neue Tests für AC-1 und AC-2 zuerst rot (ohne Naht kompiliert der Test nicht), dann grün.
- `LOOSEENDS_TEST_ITERATIONS=20 ./scripts/sim.sh sim-unit ClaudeSyncTriggerTests WidgetReloadTests` unter Last
  (sechs `yes`-Prozesse), vorher auf dem alten Stand, nachher auf dem neuen.
- Voller Unit-Lauf über das QA-Gate.

## Definition of Done

- Ursache mit Fehlbildern und Vorher-Messung belegt, AC-1 bis AC-4 grün, Belege im Artefaktordner.
- Auf main ausgeliefert, Sitzung #1057 benachrichtigt, Issue geschlossen.

## Manuelle Test-Schritte
1. Keine. Nachweis über Wiederholungsläufe im Simulator.

## Abnahme
- Nur Tests und eine Naht im Auslöser ohne neues Verhalten; Henning sieht nichts. Kein Pfad der Geräteliste
  berührt (`LooseEnds/Claude/` steht nicht darauf). Endet nach Stufe 2 (Tests im Simulator).

## Inline-Test (wird während Implementierung geschrieben)
- [ ] AC-1: fremde Meldungen am Standard-Center lösen nichts aus, eigene schon
- [ ] AC-2: Hand-Entprellung: kein Senden vor `fire()`, zweites Speichern bricht ab
- [ ] AC-3: 20 Wiederholungen unter Last grün (Beleg im Artefaktordner)
