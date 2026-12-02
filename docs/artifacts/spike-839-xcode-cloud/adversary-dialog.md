# Adversary Dialog — spike-839-xcode-cloud
Spec: docs/specs/ci/ci-839-testflight-imac-runner.md
Datum: 2026-12-02 (zweiter Durchgang nach Fix von F001)

## Checkliste
- [x] **AC-1:** Ohne Eingabe und bei einem `v*`-Tag laufen `schema-check`, `upload`, `upload-mac` auf dem Label `imac-testflight`; mit `runner: github` auf `xcode-27`; `confirm`/`confirm-mac` immer auf `ubuntu-latest` (Tests 1, 2).
- [x] **AC-2:** Auf einem selbst betriebenen Runner ruft die Action weder `sudo` noch `xcode-select` auf und setzt `DEVELOPER_DIR` nur für den Lauf; auf GitHub-Runnern verhält sie sich unverändert (Tests 4, 7).
- [x] **AC-3:** Auf dem eigenen Runner wird jede Xcode-27-Version unter `/Applications/Xcode.app` angenommen, auch mit Buchstaben am Ende der Build-Version (Xcode 27.0 = `27A266a`); eine andere Hauptversion wird abgelehnt, eine Beta (`Xcode-beta.app`) nie gewählt (Tests 5, 6, 6a).
- [x] **AC-4:** Das Label des Runners steht nur in `testflight.yml` (Test 3).
- [x] **AC-5:** Vor dem Bau bricht ein Lauf mit weniger als 10 GiB freiem Platz mit Fehlermeldung ab; nach jedem Lauf (auch einem roten) ist `build/` samt DerivedData dieses Laufs entfernt, DerivedData anderer Sitzungen bleibt (Tests 8, 9).
- [x] **AC-6:** Alle Skripttests grün über `scripts/run_script_tests.py`.

## Dialog

### Runde 1
**Adversary:** Ich gehe davon aus, dass der Fix für F001 falsch ist, und prüfe jeden Punkt selbst.
`python3 scripts/test_ci_xcode27.py -v` läuft: 40 Tests, OK, 0 übersprungen. Darin stehen die drei neuen Tests
test_self_hosted_accepts_released_27 (mit "Xcode 27.0"/"27A266a"), test_self_hosted_rejects_other_major und
test_self_hosted_never_looks_at_xcode_beta. Der Lauf aller Skripttests in
docs/artifacts/spike-839-xcode-cloud/test-run-output.txt endet mit "59 Module, 0 rot". Ihn habe ich nicht neu gestartet.
Er passt zum Stand: die 40 Tests der Datei stimmen, und die Dateien sind seit dem Lauf nicht neuer geändert (nur diese Prüfung).

AC-1: Die drei Jobs tragen den Ausdruck `(inputs.runner || 'imac') == 'github' && 'xcode-27' || fromJSON('["self-hosted","imac-testflight"]')`,
ein `v*`-Tag hat keine Eingabe und geht damit auf den iMac. Die Eingabe `runner` ist choice, Optionen [imac, github], Standard imac (Diff gegen 560783a). Bleibt ein Problem: `inputs.runner` ist bei einem Tag leer, daher der Rückfall `'imac'`. Das ist gedeckt.
Code reference: .github/workflows/testflight.yml:45

AC-2: Der self-hosted-Zweig der Action enthält weder `sudo` noch `xcode-select`, er setzt `DEVELOPER_DIR` nur über `$GITHUB_ENV` (gilt für den Lauf).
Der GitHub-Zweig ist wortgleich zum alten Inline-Schritt (sudo xcode-select, genau "Xcode 27.0"). Die zwei Jobs `upload`/`upload-mac` nutzen jetzt die Action statt eigener Kopie.
Code reference: .github/actions/select-xcode-27/action.yml:15

AC-3, das eigentliche Ziel des Fixes: In der Action kommt keine Auswertung der Build-Version als Kriterium mehr vor (`build` wird nur in der Fehlermeldung gezeigt).
Zeile 21 prüft nur `^Xcode 27(\.[0-9]+)*$`. Ich habe die Action mit gefälschtem `xcodebuild` ausgeführt (bash -eo pipefail wie ein Composite-Schritt):
"Xcode 27" 0, "Xcode 27.10" 0, "Xcode 27.2" 0, "Xcode 27.0.1" 0, "Xcode 270" 1, "Xcode 27." 1, "Xcode 27.0 Beta" 1, leere erste Zeile 1, `xcodebuild` selbst scheitert 1.
Xcode 27.0 mit Build 27A266a wird damit angenommen (Test 5 deckt es), die Fehlerrichtung ist fail-closed.
Die Spec nennt "Xcode 27.10" nicht, die Regex nimmt es als gültige Version 27.N an: gewollt ("jede Xcode-27-Version").
Code reference: .github/actions/select-xcode-27/action.yml:21

AC-4: `imac-testflight` steht in .github nur in testflight.yml; `self-hosted` zusätzlich in der Action als Vergleichswert. Test test_label_only_in_testflight ist grün.
Code reference: scripts/test_ci_xcode27.py:27

AC-5: Der Platz-Wächter steht in beiden Jobs direkt nach `checkout`, `if: runner.environment == 'self-hosted'`, bricht mit `::error::` unter 10 GiB ab (df -Pk, Spalte 4, Vergleich in KiB). Der Aufräumschritt ist der letzte Schritt, `always() && runner.environment == 'self-hosted'`, und löscht nur `$GITHUB_WORKSPACE/build`; beide Archiv-Schritte tragen `-derivedDataPath build/DerivedData`.
Code reference: .github/workflows/testflight.yml:84
Code reference: .github/workflows/testflight.yml:450

AC-6: 59 Module, 0 rot im gespeicherten Lauf.
Code reference: docs/artifacts/spike-839-xcode-cloud/test-run-output.txt:1

**Implementierer:** (nicht beteiligt; Kontext-Isolation) Der Fix steht im Diff und in der Spec-Nachbesserung vom 2026-12-02.

### Runde 2
**Adversary:** Randfälle des Fixes und Konsistenz.
1. Version-Regex: siehe Runde 1, alle Sonderfälle bestehen fail-closed. Fehlendes `Xcode.app`: `xcodebuild -version` scheitert, der Schritt bricht unter `-e` ab (Exit 1), kein stiller Erfolg. Die Fehlermeldung nennt dann nur die Ausgabe von xcodebuild, aber das Ergebnis ist ein roter Lauf.
2. Konsistenz Beta-Regel: `grep -rniE "endet auf|letter|Buchstabe"` über .github, docs/reference, CLAUDE.md, scripts: Treffer nur in der Action (Zeile 9: "versions often end in a letter ... only for diagnosis") und im Testkommentar. Nirgends wird "Build endet auf Buchstaben" noch als Beta-Regel behauptet. Doku und Spec nennen übereinstimmend: fester Pfad, Build-Version nur Diagnose.
Code reference: docs/reference/testflight.md:434
Code reference: CLAUDE.md:319
3. Einrichtungsskript: `bash -n` ok, `shellcheck` ohne Befund, YAML beider Dateien lädt. Der Token bleibt in einer Variablen und wird nicht ausgegeben (`unset token`); `config.sh` bekommt ihn als Argument (kurzlebig, in der Prozessliste kurz sichtbar: auf einem Ein-Nutzer-iMac hingenommen). Zweiter Aufruf von `install` ist idempotent (`.runner` vorhanden, `|| echo`).
Code reference: scripts/imac_runner.sh:61
4. Abgrenzung F002 (Token/Zertifikate im Schlüsselbund des iMac) ist laut Spec bewusst angenommen, kein neuer Befund.
5. Belegdateien vorhanden: Kontext, Briefing und RED-Ausgabe.
Code reference: docs/context/spike-839-xcode-cloud.md:1
Code reference: docs/briefings/spike-839-xcode-cloud.md:1
Code reference: docs/artifacts/spike-839-xcode-cloud/test-red-output.txt:1
Code reference: docs/specs/ci/ci-839-testflight-imac-runner.md:129

Finding:
  ID: F003
  Severity: LOW
  Category: anti_pattern
  Code reference: .github/workflows/testflight.yml:112
  Description: Der Schrittname lautet auf dem iMac weiter "Select Xcode 27.0" (auch Zeile 483), dort wird aber jede Xcode-27-Version angenommen, auch 27.2.
  Spec requirement: AC-3 — jede Xcode-27-Version wird angenommen
  Conflict: Nur der Name im Log irreführt; Verhalten stimmt mit der Spec überein. Die Spec verlangt keinen Namen.
  Remediation: Schritt in "Select Xcode 27" umbenennen (optional, kein Blocker).

Confirmation:
  AC: AC-1
  Code reference: .github/workflows/testflight.yml:45
  Evidence: Ausdruck mit Rückfall xcode-27 in allen drei Jobs, Eingabe runner choice imac/github.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: .github/actions/select-xcode-27/action.yml:16
  Evidence: self-hosted-Zweig setzt nur DEVELOPER_DIR über GITHUB_ENV, kein sudo, kein xcode-select.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: .github/actions/select-xcode-27/action.yml:21
  Evidence: Regex ohne Build-Kriterium; Probe mit gefälschtem xcodebuild: 27, 27.2, 27.10, 27.0.1 angenommen; 270, "27.", Beta-Zusatz, leer, xcodebuild-Fehler abgelehnt.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: scripts/test_ci_xcode27.py:27
  Evidence: test_label_only_in_testflight grün (40/40).
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: .github/workflows/testflight.yml:84
  Evidence: Wächter nach checkout, Aufräumschritt (Zeile 450 und 692) always() nur self-hosted, nur build/ im Workspace.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: docs/artifacts/spike-839-xcode-cloud/test-run-output.txt:1
  Evidence: 59 Module, 0 rot; Testdatei selbst 40 Tests OK im eigenen Lauf.
  Status: CONFIRMED

**Implementierer:** (nicht beteiligt) Keine Gegenrede zu F003.

Code reference: scripts/imac_runner.sh:11

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`) Der Fix schreibt kein Datenfeld; die einzige Vorbedingung ist `RUNNER_ENVIRONMENT=self-hosted`, das GitHub selbst setzt (Test dafür: test_self_hosted_never_uses_sudo_or_xcode_select, Zweig-Probe in Runde 1).

## Verdict
VERDICT: VERIFIED — alle sechs ACs mit Code und Probe belegt, 40/40 Tests der Datei und 59 Module 0 rot, F001 behoben und nirgends als Regel wiederholt; nur ein LOW (F003, Schrittname).

## Geprüfte Dateien

- sha256:33c8e5d673d1e25c4a73a4f1e80ff222e0ebfdd9f363639fdf5f80b779636bde  .github/actions/select-xcode-27/action.yml
- sha256:57312e9d3aa5486ee953deb58d4b3fb78ecfa9a6caf30ced8dcb61dd1758972b  .github/workflows/testflight.yml
- sha256:74a4ec710562f24e1314184853a83f569e60825e777e6a6134c7b87b3a69ffee  CLAUDE.md
- sha256:96212e1600307ac38629db147692cfabb66e8f0723d55dd20e60088e02ac8ff8  docs/artifacts/spike-839-xcode-cloud/test-red-output.txt
- sha256:1568c4610d30e453cbe341c4c7645e0fa903d0dac60f90060236d1332b910fa9  docs/artifacts/spike-839-xcode-cloud/test-run-output.txt
- sha256:7ce21501c6efcd7bb728a1d0152116dfd2bebc056bf7ac5396c55e59c06a24b4  docs/briefings/spike-839-xcode-cloud.md
- sha256:c6599f1afc923e0f9ec3deeb631534df196d5e7e582c9d3e7f86e3b43c297e69  docs/context/spike-839-xcode-cloud.md
- sha256:3ed1eba8d837a5bff4115a4482ab2db1319fb93eb93626bad77815a084d73abd  docs/reference/testflight.md
- sha256:c81a256244523dcf83669aecb3dd791f4fd7da6918ae8044139e55cd0748d7b1  docs/specs/ci/ci-839-testflight-imac-runner.md
- sha256:41efdf5b16b994cdcb090a54cff285d99e9cd26e1f9eef034dc769088d24d12b  scripts/imac_runner.sh
- sha256:471397b8636ff74f8e24025218b82926a71e1a354b1440bb7ce64b7aa2022aa8  scripts/test_ci_xcode27.py

## Prüfbasis

- base: 560783afdfe3fb49e468f7089c97c20732afc27b
- blob:5b750098e0c497739b9920954bfe53032660cfcb  .github/actions/select-xcode-27/action.yml
- blob:b63ed94dbf4d47453da22d4594df75bfa71c4464  .github/workflows/testflight.yml
- blob:90d8acfa5ad8a8f20832ddec183b899f13195a8f  CLAUDE.md
- blob:dbb4c042af4ffa58dcfa51332e00901d421bc5a2  docs/artifacts/spike-839-xcode-cloud/test-red-output.txt
- blob:e6be1c7b2ec032773d4b4e3c981533ff0cd3a647  docs/artifacts/spike-839-xcode-cloud/test-run-output.txt
- blob:f8757b293795580c523c23b93ad95fdd59c97160  docs/briefings/spike-839-xcode-cloud.md
- blob:89ecce2c91259987dfca9acdd176d0181d443b1e  docs/context/spike-839-xcode-cloud.md
- blob:b834928f423558c28e6331923cc4e790b34c5ab8  docs/reference/testflight.md
- blob:af9a6aabda40aa33411a2876e1efad5cc5489141  docs/specs/ci/ci-839-testflight-imac-runner.md
- blob:bbbdac47a14a9aec14f42a6a76b02fc9e05fb67d  scripts/imac_runner.sh
- blob:9fcd616609cf168758fdd25cb68532052a0ce641  scripts/test_ci_xcode27.py
