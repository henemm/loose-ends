# Adversary Dialog — chore-1039-imac-speicher
Spec: docs/specs/ci/chore-1039-imac-speicher.md
Datum: 2026-12-02 10:45

## Checkliste
- [x] **AC-1:** `imac_runner.sh clean` führt `xcrun simctl delete unavailable` aus, gibt freien Platz vorher und nachher aus und bricht bei einem `simctl`-Fehler nicht ab, sondern meldet ihn (Tests 1, 5).
- [x] **AC-2:** `clean` ohne Flag lässt jeden DeviceSupport-Ordner stehen; `clean --device-support` löscht nur Unterordner erster Ebene von `iOS DeviceSupport` und `watchOS DeviceSupport` mit mtime über 90 Tage, je Ordner eine Ausgabezeile, auch bei Leerzeichen im Pfad (Tests 2, 3, 4).
- [x] **AC-3:** `clean` berührt nie Simulator-Laufzeiten, Schnappschüsse, DerivedData, Caches, Papierkorb oder Pfade außerhalb der beiden DeviceSupport-Ordner (Test 3, Kontrollordner bleiben).
- [x] **AC-4:** `status` zeigt die Zahl lokaler Time-Machine-Schnappschüsse und die letzte abgeschlossene Sicherung, bei Fehler „unbekannt“ (Test 6).
- [x] **AC-5:** In `upload` und `upload-mac` läuft `clean` (ohne `--device-support`) nur auf self-hosted vor dem unverändert gebliebenen 10-GiB-Wächter (Test 7).
- [x] **AC-6:** `docs/reference/testflight.md` beschreibt Aufräumen, den Schnappschuss-Befund und verweist auf `henemm-infra#577`.
- [x] **AC-7:** Alle Skripttests grün über `scripts/run_script_tests.py`, einschließlich der bestehenden Tests zu `testflight.yml`.

## Dialog

### Runde 1
**Adversary:** Ich greife AC-2/AC-3 an: Symlink als Unterordner von DeviceSupport (Ziel mit altem mtime), Symlink als `watchOS DeviceSupport` selbst, fehlender Ordner, Ordnername `-rf old` und mit Zeilenumbruch, Pfad mit Leerzeichen, unbekanntes Argument, bash 3.2.
**Implementierer:** Eigener Lauf mit `/bin/bash` 3.2.57, temporärem HOME, Attrappen-xcrun: Symlink-Unterordner `linkold` bleibt samt Ziel unberührt (`find -type d` folgt keinen Links; Code reference: scripts/imac_runner.sh:68-71). Symlink als `watchOS DeviceSupport`: `find` ohne -L liefert mit -mindepth 1 nichts, Ziel `real/old` bleibt. Fehlender Ordner: `[ -d ] || continue` (scripts/imac_runner.sh:67). `-rf old` und Ordner mit Newline werden per `rm -rf --` und `-print0` korrekt je einmal entfernt. `clean extra` gibt Exit 2 ohne simctl-Aufruf (scripts/imac_runner.sh:79-82). Ohne Flag bleibt DeviceSupport (Test test_clean_without_flag_keeps_device_support). Nur Bereiche unter `$HOME/Library/Developer/Xcode/{iOS,watchOS} DeviceSupport` werden angefasst; keine weitere rm-Stelle. AC-1: simctl-Fehler (Exit 1/127) wird gemeldet, Lauf geht weiter (scripts/imac_runner.sh:89-95), vorher/nachher-Platz via `df -Pk` (scripts/imac_runner.sh:64-66).

### Runde 2
**Adversary:** AC-4/AC-5 und Workflow: Was, wenn tmutil fehlt oder Rechte fehlen? Läuft `clean` mit falschem cwd? Wurde test_ci_xcode27.py abgeschwächt?
**Implementierer:** `status` mit PATH ohne tmutil: beide Zeilen „unbekannt“, Exit 0, kein set -e-Abbruch, weil die Aufrufe in `if`-Bedingungen stehen (Code reference: scripts/imac_runner.sh:49-60). Workflow: Schritt steht nach checkout, `bash scripts/imac_runner.sh clean` läuft im Workspace-Wurzelordner, `if: runner.environment == 'self-hosted'`, ohne Flag, vor dem unveränderten Wächter (Code reference: .github/workflows/testflight.yml:88-91, :492-495; Wächter-Text unverändert im Diff). test_ci_xcode27.py: Wächter wird per Name gesucht, `assertTrue(guard)` schlägt bei Fehlen fehl, `if`-Gleichheit, Cleanup steps[-1] und die Wächter-Läufe (run_guard) bleiben bestehen; nichts abgeschwächt, der Namens-Zugriff in run_guard hat sogar `next` ohne Default (StopIteration bei Fehlen) (Code reference: scripts/test_ci_xcode27.py:186-196). Docs: Abschnitte Wegwerfdaten und Schnappschuss-Befund mit `henemm-infra#577` (Code reference: docs/reference/testflight.md:457-470). Tests: `python3 scripts/run_script_tests.py` 61 Module, 0 rot; test_imac_runner 8 OK, test_ci_xcode27 40 OK (Code reference: scripts/test_imac_runner.py:60).
Restrisiko (Findings): der Clean-Schritt hat kein `continue-on-error`; ein unerwarteter Skriptfehler würde den Job rot machen (nur theoretisch erreichbar, simctl-Fehler sind abgefangen). mtime eines DeviceSupport-Ordners ändert sich nur bei neuen Einträgen; ein alter, aber genutzter Ordner wird beim Handlauf gelöscht und entsteht neu (laut Spec akzeptiert).


## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`). Geschriebene Stellen: einzige Löschstelle `rm -rf -- "$folder"` (scripts/imac_runner.sh:71); Bedingung davor: Flag `--device-support`, Unterordner erster Ebene, Typ Verzeichnis, mtime über 90 Tage; Test für diesen Weg: test_clean_with_flag_removes_only_old_subfolders und test_clean_without_flag_keeps_device_support.

## Findings
- {id: F001, severity: LOW, category: edge_case, description: Clean-Schritt ohne continue-on-error, ein unerwarteter Skriptfehler macht den Upload-Job rot, evidence: .github/workflows/testflight.yml:88-91, remediation: optional `continue-on-error: true` (Platz-Wächter fängt echten Platzmangel ohnehin ab)}
- {id: F002, severity: LOW, category: edge_case, description: Altersgrenze nutzt mtime des Ordners, der sich nur bei neuen Einträgen ändert; genutzter alter Ordner wird beim Handlauf gelöscht, evidence: scripts/imac_runner.sh:70, remediation: akzeptiert laut Spec, Ordner entstehen beim Anschließen neu}

## Geprüfte Dateien-Hinweis
Code reference: scripts/imac_runner.sh:64
Code reference: .github/workflows/testflight.yml:88
Code reference: docs/reference/testflight.md:457
Code reference: scripts/test_ci_xcode27.py:186
Code reference: scripts/test_imac_runner.py:60


## Verdict

VERDICT: VERIFIED

## Geprüfte Dateien

- sha256:27566c51c384b5fc10e8473a3ca4002b8fbbbd40bf31d606d507ff896b185a81  .github/workflows/testflight.yml
- sha256:3298d9afeec031d09424ae1b03a5226ec769ac7fa8ab414cae5f9d70dbcc3e2d  docs/reference/testflight.md
- sha256:1d772ab5f48bb00cfca76d599f93206a15860eaf05a589ef0eac48dca87c3513  scripts/imac_runner.sh
- sha256:3ec0ef6ba86ccfabae141acccc321da684277bfd96d9bfcc33676a6b2a2a8a42  scripts/test_ci_xcode27.py
- sha256:abdf0e6068d165a3f67681c31d347b560d8c4cd443c86a6ed915a431f1aa07f7  scripts/test_imac_runner.py

## Prüfbasis

- base: 8237c60ccd31aba7d7bf61d1a43fb77c46745410
- blob:1fdd2617a5b9a370cae412e81267c5bd566eac53  .github/workflows/testflight.yml
- blob:515075234c941bc2f4b852aadc8c4dad74e4c653  docs/reference/testflight.md
- blob:5a88e2df69eb2db548c1d87f94ac576663d2be8a  scripts/imac_runner.sh
- blob:1dc53af0f8598c7204c36ee95554ae5cb43daf89  scripts/test_ci_xcode27.py
- blob:584061fdc914e3171e7decc80a87a8e22b0b4885  scripts/test_imac_runner.py

## Geprüfte Dateien

- sha256:27566c51c384b5fc10e8473a3ca4002b8fbbbd40bf31d606d507ff896b185a81  .github/workflows/testflight.yml
- sha256:3298d9afeec031d09424ae1b03a5226ec769ac7fa8ab414cae5f9d70dbcc3e2d  docs/reference/testflight.md
- sha256:1d772ab5f48bb00cfca76d599f93206a15860eaf05a589ef0eac48dca87c3513  scripts/imac_runner.sh
- sha256:3ec0ef6ba86ccfabae141acccc321da684277bfd96d9bfcc33676a6b2a2a8a42  scripts/test_ci_xcode27.py
- sha256:abdf0e6068d165a3f67681c31d347b560d8c4cd443c86a6ed915a431f1aa07f7  scripts/test_imac_runner.py

## Prüfbasis

- base: 8237c60ccd31aba7d7bf61d1a43fb77c46745410
- blob:1fdd2617a5b9a370cae412e81267c5bd566eac53  .github/workflows/testflight.yml
- blob:515075234c941bc2f4b852aadc8c4dad74e4c653  docs/reference/testflight.md
- blob:5a88e2df69eb2db548c1d87f94ac576663d2be8a  scripts/imac_runner.sh
- blob:1dc53af0f8598c7204c36ee95554ae5cb43daf89  scripts/test_ci_xcode27.py
- blob:584061fdc914e3171e7decc80a87a8e22b0b4885  scripts/test_imac_runner.py
