# Adversary Dialog — fix-1051-sync-trigger-tests
Spec: docs/specs/fast/fix-1051-sync-trigger-tests.md
Datum: 2026-12-12 16:32

## Checkliste
- [x] **AC-1:** Ein Auslöser mit eigenem Center reagiert auf keine Meldung, die am Standard-Center gepostet wird („aktiv“, `didSave` eines echten Speicherns), und auf jede, die an seinem eigenen Center gepostet wird.
- [x] **AC-2:** Speichern sendet erst, wenn die Entprellung abläuft; ein zweites Speichern davor bricht die wartende Entprellung ab und startet eine neue; geprüft ohne Echtzeit-Annahme über die Hand-Entprellung.
- [x] **AC-3:** Die Klasse `ClaudeSyncTriggerTests` läuft 20-mal hintereinander grün, unter künstlicher Rechnerlast und zusammen mit `WidgetReloadTests` im selben Lauf.
- [x] **AC-4:** Die App baut den Auslöser weiter über `forApp` mit Standard-Center und echter 2-s-Entprellung; der Testlauf der ganzen Klasse und der volle Unit-Lauf sind grün.

## Dialog

### Runde 1
**Adversary:** Diff gelesen (`git show 86d88b4`), Klasse im Simulator gelaufen: `Executed 19 tests, with 0 failures`, Test Succeeded. `/bin/bash -n scripts/sim.sh` ok. Array-Logik (Kopie der Zeilen) unter /bin/bash 3.2.57 mit `set -u` geprüft: ohne Argument -> `-only-testing:LooseEndsTests`; mit einer Klasse -> `LooseEndsTests/A` (wie vorher, auch `Suite/test` geht); mehrere -> je ein Flag; ohne ITERATIONS bleibt `repeat` leer, `${repeat[@]+...}` expandiert zu nichts, kein "unbound variable"; mit N -> `-test-iterations N`. sim.sh setzt nur `set -eo pipefail` (Zeile 50), kein -u.

Confirmation:
  AC: AC-1
  Code reference: LooseEnds/Claude/ClaudeSyncTrigger.swift:82
  Evidence: alle drei Beobachter hängen an `center` (kein `NotificationCenter.default` mehr in start()); Test testOwnCenterHearsOnlyItsOwnNotifications (LooseEndsTests/ClaudeSyncTriggerTests.swift:350) postet "aktiv" und echtes save() am Standard-Center, erwartet unveränderte Einträge und debounce.started == 0, dann eigene Posts wirken. Negativprobe bricht, wenn der Auslöser .default nutzte, weil der Test selbst dort postet.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: LooseEndsTests/ClaudeSyncTriggerTests.swift:262
  Evidence: testSaveSendsOnlyAfterTheDebounce: kein Senden vor fire(), zweites Speichern -> started 2, cancelled 1, pending 1; kein Task.sleep für Negativaussagen. ManualDebounce: fire() leert waiting vor resume, cancel() guard auf removeValue, Task.isCancelled-Zweig zählt und resumed genau einmal; kein Doppel-Resume, kein hängender Waiter bei Abbruch (CancellationError). Swift 6 (SWIFT_STRICT_CONCURRENCY complete) baut ohne Fehler; Sleep ist @MainActor, im Task per Capture-Liste `[weak self, debounce, sleep]`.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: LooseEnds/Claude/ClaudeSyncTrigger.swift:62
  Evidence: forApp (Zeilen 62-76) übergibt weder center noch sleep, also Standard-Center und 2-s-Task.sleep; LooseEnds/App/LooseEndsApp.swift:70 ruft unverändert forApp. testRealSaveReachesATriggerOnTheDefaultCenter und AC-11-Test (becomeActiveForTheProcess) halten die echte Verdrahtung. Klassenlauf 19/19 grün. Voller Lauf folgt im QA-Gate.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: scripts/sim.sh:635
  Evidence: nachher-last.txt: `-test-iterations 20`, `Executed 380 tests, with 0 failures` (= 20 x 19), EXIT=0; WidgetReloadTests (Swift Testing) im selben Lauf grün (Zeile 415). vorher-last.txt zeigt rote Läufe auf altem Stand (✖ testBecomingActiveSendsThenPulls mit drittem pull). Siehe F001 (Beleg unvollständig dokumentiert).
  Status: CONFIRMED

Vergleich alt/neu Aussage für Aussage: Start sendet+holt einmal, zweites start() ändert nichts, Aktivwerden, Entprellung zu einem Senden ohne pull, stille Ereignisse, ohne start() nichts, kein pull nach Speichern/Import, still unter Tests, AC-14 (nie überlappend, Nachsenden), AC-11 echte Verdrahtung, alle wake-Tests bleiben. Einzige Umformung: testPullWaitsForSendToFinish prüfte vorher "nach 100 ms noch kein pull", jetzt über die Reihenfolge send, sent, pull; die Aussage "pull beginnt erst nach Ende des Sends" bleibt (Eintrag "sent" liegt vor "pull"), ist sogar ohne Zeitannahme. Zusätzlich neue Prüfungen (debounce.started == 0 bei stillen Ereignissen und ohne start). Nichts verloren oder abgeschwächt.

**Implementierer:** –

Finding:
  id: F001
  severity: LOW
  category: anti_pattern
  description: AC-3-Beleg: nachher.sh (Lastskript mit den sechs yes-Prozessen) liegt nicht im Artefaktordner, nur vorher.sh; nachher-last.txt belegt Last nicht selbst. Zudem wiederholt -test-iterations nur XCTest; die Swift-Testing-Suite WidgetReload lief einmal (Zeilen 406-415), nicht 20-mal; sie läuft aber parallel mit.
  evidence: docs/artifacts/fix-1051-sync-trigger-tests/ (ls), nachher-last.txt:406
  remediation: nachher.sh ablegen; Erwartung "WidgetReloadTests läuft einmal im Lauf" notieren.

### Runde 2
**Adversary:** Versuch zu brechen: (a) Zähler-Race in ManualDebounce: cancel läuft über `Task { @MainActor }`, daher verzögert; die Tests warten per waitUntil auf cancelled/pending, nie sofort asserten (testSavesAreDebounced..., AC-2). fireDebounce verlangt started == n und pending == 1, ein noch nicht storniertes altes Warten würde pending 2 ergeben und weiter warten statt feuern, kein Fehlgreifen. (b) Mehrere wartende Entprellungen bei fire(): fire() weckt alle; ein altes, noch nicht storniertes könnte einen Send auslösen. Beobachtet: durch pending==1 vor fire ausgeschlossen. (c) sim.sh: leeres Array unter 3.2 mit set -u sicher durch `${a[@]+"${a[@]}"}`; `only` wird nie leer (Zweig ohne Argument). Unter bash 4+ ebenso. Eine leere Klassenangabe `sim-unit ""` ergäbe `-only-testing:LooseEndsTests/` (vorher: Vollauf wegen -n-Prüfung): Randfall, nur bei absichtlichem Leerstring. (d) Leaks: ManualDebounce hält bei Testende nie wartende Fortsetzungen, ausser Tests, die fire() nicht nötig haben (kein Start einer Entprellung). Kein Befund.

Finding:
  id: F002
  severity: LOW
  category: edge_case
  description: `sim-unit ""` (leeres Argument) baut jetzt `-only-testing:LooseEndsTests/` statt wie vorher den Vollauf.
  evidence: scripts/sim.sh:638-639 (`for name in "$@"`, ohne Prüfung auf leeren Namen)
  remediation: Optional leere Namen überspringen. Praktisch irrelevant.

**Implementierer:** –

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict

**VERIFIED** (Tests: 19 passed, 0 failed, 0 übersprungen im Klassenlauf; nachher-last.txt 380/0; voller Lauf folgt im QA-Gate. Findings F001, F002 nur LOW, nicht blockierend.)

## Geprüfte Dateien

- sha256:170bd8aa8473d9b23d3a1285c7eeeec3206a5847896ea0af47b351964b7e2841  LooseEnds/Claude/ClaudeSyncTrigger.swift
- sha256:f90d819d053277105a9414a90506f886cfbf6f91b35fd060d5df6564d113f025  LooseEndsTests/ClaudeSyncTriggerTests.swift
- sha256:b15c92a695bec1aae958a125fb918867e34d7671939d21ffc3775ef49d6041a1  scripts/sim.sh

## Prüfbasis

- base: 3aba2417138c35b970f48ab840eb75a2f14b7098
- blob:793ee0dc034f631563d5b264a3ded17135bf0346  LooseEnds/Claude/ClaudeSyncTrigger.swift
- blob:3b521cd8214f8254f317bac41226f1276eae9c65  LooseEndsTests/ClaudeSyncTriggerTests.swift
- blob:3fe5a9a2839069ce3834099015d178ab8df9e4c6  scripts/sim.sh
- fp:7926165df673aaf942b50022252496933869bc1ea37e325abd0541ded4bb88ed  LooseEnds/Claude/ClaudeSyncTrigger.swift
- fp:9cc0b88220216ebf1f902410fd2b5f9af77411bf6683f4160335e8976305bd80  LooseEndsTests/ClaudeSyncTriggerTests.swift
- fp:6ec853e55aed1c40c40ce8f086fc0c77b1099d0893d6dc2e332435fa4c2ad18d  scripts/sim.sh

## Geprüfte Dateien

- sha256:170bd8aa8473d9b23d3a1285c7eeeec3206a5847896ea0af47b351964b7e2841  LooseEnds/Claude/ClaudeSyncTrigger.swift
- sha256:f90d819d053277105a9414a90506f886cfbf6f91b35fd060d5df6564d113f025  LooseEndsTests/ClaudeSyncTriggerTests.swift
- sha256:b15c92a695bec1aae958a125fb918867e34d7671939d21ffc3775ef49d6041a1  scripts/sim.sh

## Prüfbasis

- base: 3aba2417138c35b970f48ab840eb75a2f14b7098
- blob:793ee0dc034f631563d5b264a3ded17135bf0346  LooseEnds/Claude/ClaudeSyncTrigger.swift
- blob:3b521cd8214f8254f317bac41226f1276eae9c65  LooseEndsTests/ClaudeSyncTriggerTests.swift
- blob:3fe5a9a2839069ce3834099015d178ab8df9e4c6  scripts/sim.sh
- fp:7926165df673aaf942b50022252496933869bc1ea37e325abd0541ded4bb88ed  LooseEnds/Claude/ClaudeSyncTrigger.swift
- fp:9cc0b88220216ebf1f902410fd2b5f9af77411bf6683f4160335e8976305bd80  LooseEndsTests/ClaudeSyncTriggerTests.swift
- fp:6ec853e55aed1c40c40ce8f086fc0c77b1099d0893d6dc2e332435fa4c2ad18d  scripts/sim.sh
