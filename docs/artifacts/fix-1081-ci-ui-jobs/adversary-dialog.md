# Adversary Dialog — fix-1081-ci-ui-jobs
Spec: docs/specs/ci/ci-1081-simulator-runtime.md
Datum: 2026-12-29 04:17

## Checkliste
- [x] **AC-1:** `runtime_for` liefert für jede Image-Version mit einem Präfix aus `BROKEN_IMAGES` die iOS-27.2-Kennung und für jede andere, leere oder fehlende die iOS-27.0-Kennung (Tests 1 und 2). — Beleg: Eigener Probelauf mit python3 -I
- [x] **AC-2:** Alle drei Wahlschritte (Composite-Action mit `iphone` und `ipad`, `ui-smoke-shard`, `speech-stress`) wählen ihr Gerät unter der Runtime des Skripts und keine fest eingetragene (Tests 3 und 4). — Beleg: gegen xcrun-Attrappe mit Geräten unter 27.0 und 27.2 ausgeführt
- [x] **AC-3:** Fehlt das Gerät unter der gewählten Runtime, endet jeder Wahlschritt mit `::error::`, nennt die Runtime und setzt kein `SIM_UDID` (Test 5). — Beleg: Exit 1, erste Zeile
- [x] **AC-4:** `scripts/test_ci_xcode27.py` und `scripts/test_ci_settle_sync.py` sind grün; Xcode-Wahl, Deployment-Target und `project.yml` sind unverändert. — Beleg: Ran 50 tests, OK

## Dialog

### Runde 1
**Adversary:** AC-1: Beweis, dass runtime_for Präfix-Regel korrekt, auch bei leer/fehlend/Sonderzeichen/Präfix-Grenzen.
**Implementierer:** Eigener Probelauf mit python3 -I: ImageVersion "" und ungesetzt -> iOS-27-0, Exit 0, stderr "image= runtime=..."; "20261216.0451" und "20261216.0451.1" -> iOS-27-2; "20261216.04", " 20261216.0451" (Leerzeichen), "x;rm -rf y", "20261217.1" -> iOS-27-0. Kein Injection-Pfad: der Wert wird nur gedruckt.
Code reference: scripts/ci_sim_runtime.py:17
**Adversary:** AC-4: Xcode/Deployment/project.yml unverändert, Skripttests grün?
**Implementierer:** git diff origin/main --stat -- project.yml .github/actions/select-xcode-27 leer. python3 -m unittest scripts.test_ci_xcode27 scripts.test_ci_settle_sync: Ran 50 tests, OK. Settle-Schritte nicht im Diff berührt.
Code reference: scripts/test_ci_xcode27.py:1

### Runde 2
**Adversary:** AC-2/AC-3: Shell-Verhalten in echter Ausführung, nicht nur Textvergleich. Composite-Step läuft mit bash -eo pipefail, Pfad scripts/ci_sim_runtime.py relativ.
**Implementierer:** Alle drei Pick-Schritte (YAML geparst) mit bash --noprofile --norc -eo pipefail im Repo-Wurzelverzeichnis gegen xcrun-Attrappe mit Geräten unter 27.0 und 27.2 ausgeführt: ImageVersion 20261216.0451.1 -> SIM_UDID der 27.2-Attrappe; 20261217.1 und leer -> 27.0. Ohne Gerät unter 27.2 (ipad bzw. iPhone): Exit 1, erste Zeile "::error::No ... simulator with com.apple.CoreSimulator.SimRuntime.iOS-27-2 on this image.", SIM_UDID-Datei leer. Checkout liegt vor den Wahlschritten (speech-stress.yml, ci.yml ui-smoke-shard; die Action wird nach checkout genutzt, ci.yml:450/516). stderr-Zeile des Skripts läuft in $(...) auf den Step-Log, sichtbar.
Code reference: .github/actions/prepare-ui-simulator/action.yml:21
Code reference: .github/workflows/ci.yml:181
Code reference: .github/workflows/speech-stress.yml:43
**Adversary:** Restmängel? Step-Namen sagen weiter "iOS 27.0 only" (action.yml:16, ci.yml:179, speech-stress.yml:41); Beschreibung der Action ebenfalls. Kosmetisch, irreführend im Log. Gesamt-Gate: qa_gate --run meldet "Tests FAILED: Zusammenfassung meldet Fehlschlaege".
**Implementierer:** Gate-Treffer stammt vom Regex _DE_RED_RE auf die vorbestehende Ausgabezeile "(nicht gemessen, nicht bestanden)" von scripts/sim-Skript; Ausgabe zeigt "Test Succeeded", "Unit-Tests bestanden", Executed 106 tests with 0 failures. Nicht durch den Diff verursacht, aber das Gate-Stempel-Problem bleibt zu klären.
Code reference: docs/reference/testflight.md:1

### Runde 3
**Adversary:** Nachprüfung F-LOW (Step-Namen): Diff, YAML, Tests, Jobnamen.
**Implementierer:** Diff ändert nur description und drei Step-Namen ("iOS runtime by image, #1081"); alle drei YAML laden, Jobnamen unverändert (keine name-Zeile eines Jobs im Diff); unittest test_ci_xcode27 + test_ci_settle_sync: Ran 50 tests, OK. Pick-Logik unverändert.
Code reference: .github/actions/prepare-ui-simulator/action.yml:16
Code reference: .github/workflows/ci.yml:179
Code reference: .github/workflows/speech-stress.yml:41

### Runde 4
**Adversary:** Nachprüfung Gate-Wortlaut: nur Text geändert? Gate-Muster getroffen? Alte Wortlaut-Reste?
**Implementierer:** Diff measurement_status.py: nur zwei Strings (Zeilen 83, 146) von "nicht bestanden" zu "zählt nicht als bestanden", Logik unverändert. Neuer Test GateWordingTests prüft "nicht gemessen" bleibt und GATE_RED trifft nicht. python3 scripts/test_measurement_status.py: 21 Tests OK; unittest test_ci_xcode27 + test_ci_settle_sync OK. validate_test_output auf Scratchpad-Kopie des Testlaufs mit neuer Zeile: (True, "Tests PASSED: 1398 tests, 0 failures"); Original-Ausgabe (alte Zeile) bleibt erwartungsgemäß rot, wird beim nächsten qa_gate --run neu erzeugt. Kein Rest des alten Wortlauts in scripts, .github, docs/reference. Spec-Abschnitt Klarstellungen vorhanden.
Code reference: scripts/measurement_status.py:83
Code reference: scripts/test_measurement_status.py:193

## Herkunft der Vorbedingungen

<!-- vom Prüfer auszufüllen, siehe `precondition_origins.py` -->

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict
**VERIFIED**

AC-1 bis AC-4 mit Probelauf belegt; nur LOW-Befunde (Step-Namen "iOS 27.0 only") und ein Gate-Falschtreffer durch vorbestehende Ausgabezeile.

## Geprüfte Dateien

- sha256:b26c02d76a52962f27d0f840ef226f3a1241bee904d71e26d85f511eb22130d9  .github/actions/prepare-ui-simulator/action.yml
- sha256:1a885c6b1d56ace74ce4d080f5637b53c5d8f200088bf3fa099223669c17a0d9  .github/workflows/ci.yml
- sha256:107b7d220b543f048e229fe08a7ea05f8d1516d5a61fd15d643906d6572c129a  .github/workflows/speech-stress.yml
- sha256:9736e0c6104e2b0e78c3d90db2c6a653bf026ebed63929da3b34ff832202ade4  docs/reference/testflight.md
- sha256:f185204f8d43835ac3ea483fe4c7fd5764dc6f37a68798516a78bbe06092c5ba  scripts/ci_sim_runtime.py
- sha256:317aa5e09a4681e4cfc70c627aa7574a9790abecd6fad1e6f52e10352968285e  scripts/test_ci_xcode27.py

## Prüfbasis

- base: be45ce085fc781c562a28c4272749b7a4e06c151
- blob:df75823299bce3fd9d17012c084f04ff97082ddc  .github/actions/prepare-ui-simulator/action.yml
- blob:a54ea2786e8013163e99a87e482a7b0a85e8f327  .github/workflows/ci.yml
- blob:956c20f94f143d422a2480c8fd8dcd1b760fc6f5  .github/workflows/speech-stress.yml
- blob:0afcb33afde83311d68bd539560eba30d9554388  docs/reference/testflight.md
- blob:78e764bd3ee2ba60feaf207823fa4d5e898d7b6f  scripts/ci_sim_runtime.py
- blob:3c0c106b083d7a604c828a23a2fd76a3c90bf48d  scripts/test_ci_xcode27.py
- fp:b49898c9ea7b741a2134e21fd818f92ac602e04a2ee1c725e297adfb1e72d57e  .github/actions/prepare-ui-simulator/action.yml
- fp:f7d457441747719faaefff5f1f2b58eecce1c0039e55214f8f773dda5136f6db  .github/workflows/ci.yml
- fp:f7d457441747719faaefff5f1f2b58eecce1c0039e55214f8f773dda5136f6db  .github/workflows/speech-stress.yml
- fp:4b7180e5b64cb6f520b131fc3208d8b8edc84033f74546567a40c169da8427c1  docs/reference/testflight.md
- fp:959cbefcedc68460752192bc2bb8a95d097fc797da9905403519ef3d9ffae01e  scripts/ci_sim_runtime.py
- fp:8fe1792dd6f4451c2fb818f203f374304ce2d243d1812fa4acb04b6454681c0f  scripts/test_ci_xcode27.py

## Verdict
**VERIFIED**

Nachprüfung: F-LOW behoben, nur Namen/Beschreibung geändert, Tests grün.

## Geprüfte Dateien

- sha256:96fe4754f77f201d6af65ce834c6b2b171c33c52de61fa77bf99f9c9197ca64a  .github/actions/prepare-ui-simulator/action.yml
- sha256:8536ecd69c25780b3d897785b8f583005d53e81940b10537999f889ff8393ae2  .github/workflows/ci.yml
- sha256:88a400b9d371784e4b85d583c51cba3defb9fb6a2cdceb7f6d4ebbe504743d73  .github/workflows/speech-stress.yml
- sha256:9736e0c6104e2b0e78c3d90db2c6a653bf026ebed63929da3b34ff832202ade4  docs/reference/testflight.md
- sha256:f185204f8d43835ac3ea483fe4c7fd5764dc6f37a68798516a78bbe06092c5ba  scripts/ci_sim_runtime.py
- sha256:317aa5e09a4681e4cfc70c627aa7574a9790abecd6fad1e6f52e10352968285e  scripts/test_ci_xcode27.py

## Prüfbasis

- base: be45ce085fc781c562a28c4272749b7a4e06c151
- blob:58287c4ac30b7279d391818ecef39b6ec2b0b69f  .github/actions/prepare-ui-simulator/action.yml
- blob:92094e47babbbac647e5d0f18c195cfde46805b1  .github/workflows/ci.yml
- blob:6c03669b104f860bc8f1d7c72fc302292a6816b9  .github/workflows/speech-stress.yml
- blob:0afcb33afde83311d68bd539560eba30d9554388  docs/reference/testflight.md
- blob:78e764bd3ee2ba60feaf207823fa4d5e898d7b6f  scripts/ci_sim_runtime.py
- blob:3c0c106b083d7a604c828a23a2fd76a3c90bf48d  scripts/test_ci_xcode27.py
- fp:1b7a6637a16eb0b2ddb55110ee51bd6783c0bc7b67346478531cb51927eb0825  .github/actions/prepare-ui-simulator/action.yml
- fp:85db05518295fccd4a5d29d7138e611f58a67e6201441b0b32a00e7bc2354a81  .github/workflows/ci.yml
- fp:85db05518295fccd4a5d29d7138e611f58a67e6201441b0b32a00e7bc2354a81  .github/workflows/speech-stress.yml
- fp:4b7180e5b64cb6f520b131fc3208d8b8edc84033f74546567a40c169da8427c1  docs/reference/testflight.md
- fp:959cbefcedc68460752192bc2bb8a95d097fc797da9905403519ef3d9ffae01e  scripts/ci_sim_runtime.py
- fp:8fe1792dd6f4451c2fb818f203f374304ce2d243d1812fa4acb04b6454681c0f  scripts/test_ci_xcode27.py

## Verdict
**VERIFIED**

Wortlautänderung ohne Verhaltensänderung, Gate-Muster trifft nicht mehr, Tests grün.

## Geprüfte Dateien

- sha256:96fe4754f77f201d6af65ce834c6b2b171c33c52de61fa77bf99f9c9197ca64a  .github/actions/prepare-ui-simulator/action.yml
- sha256:8536ecd69c25780b3d897785b8f583005d53e81940b10537999f889ff8393ae2  .github/workflows/ci.yml
- sha256:88a400b9d371784e4b85d583c51cba3defb9fb6a2cdceb7f6d4ebbe504743d73  .github/workflows/speech-stress.yml
- sha256:9736e0c6104e2b0e78c3d90db2c6a653bf026ebed63929da3b34ff832202ade4  docs/reference/testflight.md
- sha256:f185204f8d43835ac3ea483fe4c7fd5764dc6f37a68798516a78bbe06092c5ba  scripts/ci_sim_runtime.py
- sha256:9d39386691f17bdb5b38654777d297a42392a58bef641459175153ce67e6a677  scripts/measurement_status.py
- sha256:317aa5e09a4681e4cfc70c627aa7574a9790abecd6fad1e6f52e10352968285e  scripts/test_ci_xcode27.py
- sha256:4f74cb269818c7b36a7dd7b82d8654a8ccea186de741f17353f8bf32d7af5410  scripts/test_measurement_status.py

## Prüfbasis

- base: be45ce085fc781c562a28c4272749b7a4e06c151
- blob:58287c4ac30b7279d391818ecef39b6ec2b0b69f  .github/actions/prepare-ui-simulator/action.yml
- blob:92094e47babbbac647e5d0f18c195cfde46805b1  .github/workflows/ci.yml
- blob:6c03669b104f860bc8f1d7c72fc302292a6816b9  .github/workflows/speech-stress.yml
- blob:0afcb33afde83311d68bd539560eba30d9554388  docs/reference/testflight.md
- blob:78e764bd3ee2ba60feaf207823fa4d5e898d7b6f  scripts/ci_sim_runtime.py
- blob:a924b0181022e95c8947bda012445525402749c4  scripts/measurement_status.py
- blob:3c0c106b083d7a604c828a23a2fd76a3c90bf48d  scripts/test_ci_xcode27.py
- blob:829b426b860257a3565d9be185c4d3d54395fb47  scripts/test_measurement_status.py
- fp:1b7a6637a16eb0b2ddb55110ee51bd6783c0bc7b67346478531cb51927eb0825  .github/actions/prepare-ui-simulator/action.yml
- fp:85db05518295fccd4a5d29d7138e611f58a67e6201441b0b32a00e7bc2354a81  .github/workflows/ci.yml
- fp:85db05518295fccd4a5d29d7138e611f58a67e6201441b0b32a00e7bc2354a81  .github/workflows/speech-stress.yml
- fp:4b7180e5b64cb6f520b131fc3208d8b8edc84033f74546567a40c169da8427c1  docs/reference/testflight.md
- fp:959cbefcedc68460752192bc2bb8a95d097fc797da9905403519ef3d9ffae01e  scripts/ci_sim_runtime.py
- fp:e133b9d4572c239f8eb718b86ceb1363de57bf036101b282b0bd6c4fab736d33  scripts/measurement_status.py
- fp:8fe1792dd6f4451c2fb818f203f374304ce2d243d1812fa4acb04b6454681c0f  scripts/test_ci_xcode27.py
- fp:f4f8809d8cf3a1402affaeda89c7e5cad81c3cf874e31ab886c5cd885dd1812a  scripts/test_measurement_status.py
