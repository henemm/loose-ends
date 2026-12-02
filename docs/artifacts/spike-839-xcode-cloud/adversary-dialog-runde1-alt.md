# Adversary Dialog — spike-839-xcode-cloud
Spec: docs/specs/ci/ci-839-testflight-imac-runner.md
Datum: 2026-12-02 06:22

## Checkliste
- [x] **AC-1:** Ohne Eingabe und bei einem `v*`-Tag laufen `schema-check`, `upload`, `upload-mac` auf dem Label `imac-testflight`; mit `runner: github` auf `xcode-27`; `confirm`/`confirm-mac` immer auf `ubuntu-latest` (Tests 1, 2).
- [x] **AC-2:** Auf einem selbst betriebenen Runner ruft die Action weder `sudo` noch `xcode-select` auf und setzt `DEVELOPER_DIR` nur für den Lauf; auf GitHub-Runnern verhält sie sich unverändert (Tests 4, 7).
- [x] **AC-3:** Auf dem eigenen Runner wird jede veröffentlichte Xcode-27-Version angenommen, eine Beta oder eine andere Hauptversion abgelehnt (Tests 5, 6). (mit Finding F001, MEDIUM, nicht blockierend)
- [x] **AC-4:** Das Label des Runners steht nur in `testflight.yml` (Test 3).
- [x] **AC-5:** Vor dem Bau bricht ein Lauf mit weniger als 10 GiB freiem Platz mit Fehlermeldung ab; nach jedem Lauf (auch einem roten) ist `build/` samt DerivedData dieses Laufs entfernt, DerivedData anderer Sitzungen bleibt (Tests 8, 9).
- [x] **AC-6:** Alle Skripttests grün über `scripts/run_script_tests.py`.

## Dialog

### Runde 1
**Adversary:** Beweis je AC, selbst beschafft. Nichts wird auf Zuruf akzeptiert.

- AC-1: Verlange den tatsächlichen `runs-on`-Ausdruck und seine Auswertung bei leerer Eingabe (Tag-Push).
  Code reference: .github/workflows/testflight.yml:45 (schema-check), :75 (upload), :462 (upload-mac) tragen alle
  `${{ (inputs.runner || 'imac') == 'github' && 'xcode-27' || fromJSON('["self-hosted","imac-testflight"]') }}`.
  Bei Tag-Push ist `inputs.runner` leer (falsy), es greift `'imac'`, also das Label-Array. Bei `github` gewinnt `'xcode-27'`
  (nichtleerer String, kein Durchfall in den `||`-Zweig). `confirm`/`confirm-mac`: `ubuntu-latest` (Zeilen 701, 724).
  Die Eingabe steht bei `workflow_dispatch` als `choice [imac, github]`, Standard `imac`.
  Code reference: scripts/test_ci_xcode27.py:139 (Klasse `TestFlightOnTheImac`; prüft Ausdruck, Eingabe, Rückfall, alle anderen Jobs).
**Implementierer:** `python3 scripts/test_ci_xcode27.py -v`: 39 Tests, OK. Die YAML parst (`yaml.safe_load` für Workflow und Action).
**Adversary:** Die Tests vergleichen den Ausdruck als String; ob GitHub ihn so auswertet, beweist nur ein echter Lauf (Beleg A
der Spec, bewusst kein AC). Das Muster `cond && 'x' || fromJSON(...)` für `runs-on` ist ein dokumentiertes Muster. Kein Befund.

- AC-2: Code reference: .github/actions/select-xcode-27/action.yml:13 (Zweig bis Zeile 24). Nur bei `RUNNER_ENVIRONMENT=self-hosted`:
  kein `sudo`, kein `xcode-select`, `DEVELOPER_DIR` nur per `$GITHUB_ENV` (gilt je Job, nicht maschinenweit). GitHub-Zweig
  (Zeilen 25-31) gegenüber 560783a unverändert (`git diff` zeigt nur Einfügungen davor).
  Code reference: scripts/test_ci_xcode27.py:102 (Fakes für `sudo`/`xcode-select` protokollieren Aufrufe; erwartet leeres Protokoll)
  plus der bestehende GitHub-Test mit `RUNNER_ENVIRONMENT=github-hosted`.
**Implementierer:** Test grün. RED-Beleg: Code reference: docs/artifacts/spike-839-xcode-cloud/test-red-output.txt:80 zeigt
`test_self_hosted_never_uses_sudo_or_xcode_select` vor der Umsetzung rot; die Tests prüfen Verhalten, nicht nur Strings.
**Adversary:** Akzeptiert. Der Test führt das Skript in echter Bash mit Fake-Binaries im PATH aus.

- AC-3: Code reference: .github/actions/select-xcode-27/action.yml:19. Versionszeile `^Xcode 27(\.[0-9]+)*$`, Build-Version muss auf
  eine Ziffer enden. Angenommen: 27.2/27B52, 27.0/27A266, 27; abgelehnt mit `::error::`: 27.3/27C5021e, 26.6, 28.0, 270.1
  (Code reference: scripts/test_ci_xcode27.py:130). Fehlt Xcode oder ist es unbenutzbar, bricht `-eo pipefail` ab, Exit ungleich 0.
**Implementierer:** Test grün.
**Adversary:** Siehe F001 (Heuristik „Build endet auf Ziffer“) in Runde 2.

- AC-4: Code reference: scripts/test_ci_xcode27.py:167 (`test_label_only_in_testflight`, durchsucht alle Dateien unter `.github/`).
  Eigener Gegencheck: `imac-testflight` steht nur in `testflight.yml`; `self-hosted` nur dort und in der Action.
- AC-5: Code reference: .github/workflows/testflight.yml:84 und :471 (Platz-Wächter: `df -Pk`, Grenze 10 GiB, `::error::`, Exit 1, nur
  `runner.environment == 'self-hosted'`, direkt nach `checkout`). Aufräumschritt :450 und :692,
  `if: always() && runner.environment == 'self-hosted'`, `rm -rf "${GITHUB_WORKSPACE:-.}/build"`, letzter Schritt beider Jobs.
  Archive laufen mit `-derivedDataPath build/DerivedData` (:145, :512); `-exportPath` liegt ebenfalls unter `build/` (:411, :659).
  Code reference: scripts/test_ci_xcode27.py:203 (Wächter mit gefälschtem `df`: 9 GiB Exit 1, 11 GiB Exit 0) und :211 (Aufräumen in
  Temp-Arbeitsordner mit gefälschtem `HOME`: `build/` weg, `LooseEnds-session-x` und `project.yml` bleiben).
- AC-6: `python3 scripts/run_script_tests.py`: 59 Module, 0 rot, Exit 0 (u. a. `test_ci_xcode27`).

### Runde 2
**Adversary:** Randfälle.

1. Erkennung „selbst betriebener Runner“: `RUNNER_ENVIRONMENT` bzw. `runner.environment`, von GitHub gesetzt (`github-hosted`/`self-hosted`),
   die offizielle Unterscheidung. Bei `runner: github` greift sie nicht, der alte Pfad mit `sudo xcode-select` bleibt.
2. Kein Xcode 27 oder nur Beta auf dem iMac: die Action bricht mit `::error::` (Beta/andere Hauptversion) bzw. am `xcodebuild`-Fehler ab,
   Fehlertext verweist auf `docs/reference/testflight.md`. Fail-safe, kein Bau mit falscher Toolchain.
3. Abbruch/Cancel: der Aufräumschritt hat `always()` und läuft bei rotem Lauf, Cancel und Timeout (Post-Schritte mit `always()`). Harter Absturz
   (iMac aus): `build/` steht in `.gitignore`, aber `actions/checkout` fährt standardmäßig `git clean -ffdx` (löscht auch Ignoriertes), und der
   Platz-Wächter läuft erst nach dem Checkout. Das heilt sich beim nächsten Lauf selbst. Kein Befund.
4. Löschumfang: `rm -rf "${GITHUB_WORKSPACE:-.}/build"`. Bei leerer Variable wird `./build` im Arbeitsordner des Schritts gelöscht, nie `/build`
   oder `$HOME`. Nichts fasst `~/Library/Developer/Xcode/DerivedData` an; Test 9 belegt es im echten Bash-Lauf.
5. Platz-Wächter: nur `upload` und `upload-mac` (bauen), nicht `schema-check` (kein Bau, nur `cktool`). Das entspricht der Spec („vor dem Bau“).
   `df -Pk` auf dem Arbeitsordner, Spalte 4 = Available in KiB; auf APFS konservativ.
6. `scripts/imac_runner.sh`: `bash -n` ok, `shellcheck` ohne Meldung. Kein Geheimnis im Skript: Token nur aus `RUNNER_TOKEN` oder `gh api`, in einer
   Variable, nie ausgegeben, danach `unset`. `set -euo pipefail`; `install` wiederholbar (`.runner` vorhanden: keine neue Registrierung).
   Code reference: scripts/imac_runner.sh:61
7. Tests prüfen Verhalten: Action, Wächter und Aufräumen laufen in echter Bash mit Fakes; Workflow-Struktur aus geparstem YAML.
   RED-Lauf belegt es (Code reference: docs/artifacts/spike-839-xcode-cloud/test-red-output.txt:92).

**Implementierer:** Keine Änderung nötig.

**Adversary:** Befunde.

Finding:
  ID: F001
  Severity: MEDIUM
  Category: edge_case
  Code reference: .github/actions/select-xcode-27/action.yml:19
  Description: Beta wird daran erkannt, dass die Build-Version nicht auf eine Ziffer endet (`grep -Eq '[0-9]$'`).
  Spec requirement: AC-3 — Auf dem eigenen Runner wird jede veröffentlichte Xcode-27-Version angenommen
  Conflict: Nach meiner Erinnerung tragen manche veröffentlichten Xcode-Builds einen Buchstaben-Suffix (z. B. 14.3.1 = 14E300c, 15.4 = 15F31d;
    in dieser Umgebung nicht nachgeprüft). Käme so eine Xcode-27-Version auf den iMac, würde der Lauf fälschlich abgelehnt. Die Fehlrichtung ist sicher
    (kein Bau mit Beta), der Rückfall `runner=github` steht bereit; die Tests decken nur Builds wie 27B52 und 27A266 ab.
  Remediation: Tritt es auf, die Erkennung anpassen (andere Beta-Kennzeichnung); der Fehlertext könnte auf `runner=github` hinweisen. Nicht blockierend.

Finding:
  ID: F002
  Severity: LOW
  Category: security
  Code reference: .github/workflows/testflight.yml:61
  Description: `xcrun cktool save-token` legt den Management-Token im Schlüsselbund des iMac ab und entfernt ihn nicht. Auch die von
    `xcodebuild -allowProvisioningUpdates` angelegten Entwicklungszertifikate samt Schlüssel (Schritt ab Zeile 436 widerruft sie nur bei Apple) bleiben im
    Schlüsselbund des iMac-Nutzers; auf GitHub-Runnern verschwand das mit dem Runner.
  Spec requirement: Implementation Details — Token im Schlüsselbund des iMac ist bewusst akzeptiert
  Conflict: Kein Spec-Verstoß; Restrisiko (Schlüsselbund wächst, Token verbleibt). Beobachten bei Beleg C.
  Remediation: Optional ein `if: always()`-Schritt, der Token und Zertifikate dieses Laufs aus dem Schlüsselbund entfernt. Nicht blockierend.

Confirmation:
  AC: AC-1
  Code reference: .github/workflows/testflight.yml:45
  Evidence: gleicher Ausdruck in drei Jobs; Tests 1 und 2 grün; confirm-Jobs ubuntu-latest.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: .github/actions/select-xcode-27/action.yml:13
  Evidence: self-hosted-Zweig ohne sudo/xcode-select, DEVELOPER_DIR nur per GITHUB_ENV; GitHub-Zweig unverändert.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: .github/actions/select-xcode-27/action.yml:19
  Evidence: Releases 27/27.0/27.2 angenommen, Beta und fremde Hauptversionen abgelehnt (Einschränkung F001).
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: scripts/test_ci_xcode27.py:167
  Evidence: Label nur in testflight.yml; Test grün, Gegencheck per Suche bestätigt.
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: .github/workflows/testflight.yml:84
  Evidence: Wächter 10 GiB mit Fehler, Aufräumen mit always() nur im Arbeitsordner; Tests 8, 9 mit echtem Bash grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: scripts/test_ci_xcode27.py:102
  Evidence: `run_script_tests.py`: 59 Module, 0 rot, Exit 0.
  Status: CONFIRMED

Weitere gelesene Dateien, keine Widersprüche zum Code:
Code reference: CLAUDE.md:319
Code reference: docs/reference/testflight.md:434
Code reference: scripts/imac_runner.sh:11
Code reference: docs/specs/ci/ci-839-testflight-imac-runner.md:119
Code reference: docs/context/spike-839-xcode-cloud.md:1
Code reference: docs/briefings/spike-839-xcode-cloud.md:1
Code reference: docs/artifacts/spike-839-xcode-cloud/test-red-output.txt:1

## Herkunft der Vorbedingungen

Kein Sprachprofil konfiguriert (`precondition_origins.default_lang`); keine Tabelle angehängt, keine verdächtigen Zeilen. Der Change
schreibt keine Datenfelder, nur CI-Konfiguration.

## Verdict
VERDICT: VERIFIED — alle sechs ACs mit Code und Testlauf belegt; 39 Tests in `test_ci_xcode27.py` und 59 Skriptmodule grün; zwei nicht blockierende
Befunde (F001 MEDIUM, F002 LOW). Der echte Nachweis (`runs-on` bei Tag-Push, Wartezeit, Schlüsselbund auf dem iMac) bleibt Beleg A–C der Spec im echten Lauf.

## Geprüfte Dateien

- sha256:6ee0ee7b055f64be2b026d5b9e28bff8c460ff548d78f21bde5c3432d25b057c  .github/actions/select-xcode-27/action.yml
- sha256:57312e9d3aa5486ee953deb58d4b3fb78ecfa9a6caf30ced8dcb61dd1758972b  .github/workflows/testflight.yml
- sha256:74a4ec710562f24e1314184853a83f569e60825e777e6a6134c7b87b3a69ffee  CLAUDE.md
- sha256:abaa520b5af4adf908f45dcce8c908eae4272e4b48518069db5ad6bfe591132a  docs/artifacts/spike-839-xcode-cloud/test-red-output.txt
- sha256:40054f07bb34a462bd1ecd71951a1d2d9886351357c4b940186e9f0ab6bbe90c  docs/briefings/spike-839-xcode-cloud.md
- sha256:c6599f1afc923e0f9ec3deeb631534df196d5e7e582c9d3e7f86e3b43c297e69  docs/context/spike-839-xcode-cloud.md
- sha256:8661078003b0bc4a39fb86d37289a9efd777833d1fdfa313d1689e47bb55a896  docs/reference/testflight.md
- sha256:1b8b2e0cb2d98ee223c86d1d60dded3d1980b61f2fa24c634eb8027084cbf6f5  docs/specs/ci/ci-839-testflight-imac-runner.md
- sha256:41efdf5b16b994cdcb090a54cff285d99e9cd26e1f9eef034dc769088d24d12b  scripts/imac_runner.sh
- sha256:f30b66beeecf71fdfe3a271ec946fc9f66c56062f2cbee4b64f2bbd51ec05ae9  scripts/test_ci_xcode27.py

## Prüfbasis

- base: 560783afdfe3fb49e468f7089c97c20732afc27b
- blob:f3e8ab42ec83c159c2c6a3140660ad0cb6e2758e  .github/actions/select-xcode-27/action.yml
- blob:b63ed94dbf4d47453da22d4594df75bfa71c4464  .github/workflows/testflight.yml
- blob:90d8acfa5ad8a8f20832ddec183b899f13195a8f  CLAUDE.md
- blob:b1e49b44cd08d09b39c43c045a2abed949ce387e  docs/artifacts/spike-839-xcode-cloud/test-red-output.txt
- blob:b509594043e9e841ad8fe62161b08357b44307d6  docs/briefings/spike-839-xcode-cloud.md
- blob:89ecce2c91259987dfca9acdd176d0181d443b1e  docs/context/spike-839-xcode-cloud.md
- blob:740777108ec7851dc2ea55c972bc309d8086ba70  docs/reference/testflight.md
- blob:248b478902e0f2c487247893b846edb6bb17b4e5  docs/specs/ci/ci-839-testflight-imac-runner.md
- blob:bbbdac47a14a9aec14f42a6a76b02fc9e05fb67d  scripts/imac_runner.sh
- blob:cebc1b6ff0371ae75ae8f02a475843b3bbc83e26  scripts/test_ci_xcode27.py
