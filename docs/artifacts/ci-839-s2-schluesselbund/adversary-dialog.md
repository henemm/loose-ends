# Adversary Dialog — ci-839-s2-schluesselbund
Spec: docs/specs/ci/ci-839-s2-schluesselbund.md
Datum: 2026-12-02 08:29

## Checkliste
- [x] **AC-1:** `schema-check` braucht keinen Schlüsselbund: kein `save-token`, Export mit `--token` und `--environment production` (Test 10).
- [x] **AC-2:** Der ASC-Schlüssel liegt nie unter `$HOME`, sondern in `$RUNNER_TEMP` mit `umask 077`, und wird in jedem Lauf durch „Remove the key“ entfernt (Tests 11, 12).
- [x] **AC-3:** Der Job-Schlüsselbund entsteht nur auf self-hosted Runnern; der Anmelde-Schlüsselbund wird nie geändert, entsperrt oder beschrieben (Tests 3, 4, 9, 13).
- [x] **AC-4:** Nach jedem Lauf, auch einem roten, sind Standard-Schlüsselbund und Suchliste gleich dem Zustand davor und kein `le-job-*` bleibt übrig (Tests 5, 7, 13).
- [x] **AC-5:** Nach einem abgebrochenen Lauf stellt `heal` am Beginn des nächsten Jobs den Ausgangszustand her (Tests 1, 2, 6).
- [x] **AC-6:** Auf GitHub-Runnern ändert sich außer Schlüsselpfad und `--token` nichts; Passwort und Token erscheinen im Log nur maskiert (Tests 8, 13).
- [x] **AC-7:** Alle Skripttests grün über `scripts/run_script_tests.py`, einschließlich der bestehenden Tests zu Schrittnamen und Reihenfolge (Test 14).

## Dialog

### Runde 1
**Adversary:** Spec, Skript und Workflow-Diff gelesen. Eigener Fake-security im Scratchpad (Zustand in Dateien, Pfade mit Leerzeichen, Ausgabe eingerückt und in Anführungszeichen), kein echter Aufruf. Fälle: prepare, Abbruch und heal, prepare und restore, Leerzeichen im Pfad, leerer RUNNER_TEMP, Standard unter fremdem Runner-_work/_temp, Liste nur mit le-job-*, Standard = anderer Schlüsselbund, veraltete Sicherung.
**Implementierer:** 16 neue Tests grün, 60 Module 0 rot (test-run-output.txt).

Confirmation:
  AC: AC-1
  Code reference: .github/workflows/testflight.yml:69
  Evidence: kein save-Aufruf (einziger Treffer ist ein Kommentar Zeile 53), Export mit --token und --environment production Zeile 68/69, kein set -x; test_check_cloudkit_production grün.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: .github/workflows/testflight.yml:130
  Evidence: umask 077, Datei unter RUNNER_TEMP, ASC_KEY_FILE über GITHUB_ENV (133, 516); kein Pfad unter HOME mehr; "Remove the key" Zeilen 462 und 715 mit if: always().
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: scripts/ci_job_keychain.sh:32
  Evidence: angefasst wird nur le-job-*.keychain-db (is_job_keychain; delete-keychain nur in der Schleife 91-95); kein unlock oder set-keychain-settings auf den Anmelde-Schlüsselbund; Schritte nur mit runner.environment == 'self-hosted' (Workflow 145-146, 523).
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: scripts/ci_job_keychain.sh:79
  Evidence: Fake-Lauf prepare und restore: Standard und Liste exakt wie vorher, Temp-Ordner leer. Restore-Schritt Workflow 458-460 und 711-713 mit always() und self-hosted, vor "Remove the key"; "Remove the build folder" bleibt letzter Schritt (always()).
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: scripts/ci_job_keychain.sh:44
  Evidence: Fake: nach Abbruch setzt heal den Standard auf den Anmelde-Schlüsselbund und entfernt le-job aus der Liste, System.keychain bleibt; auch bei fremdem Runner-_work/_temp und fehlender Datei, Leerzeichen ok.
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: scripts/ci_job_keychain.sh:69
  Evidence: Das Zufallsgeheimnis wird vor jedem Gebrauch mit add-mask maskiert, nie per echo oder -x ausgegeben; der Management-Wert ist ein GitHub-Secret und automatisch maskiert; Prepare und Restore laufen auf GitHub-Runnern nicht.
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: scripts/ci_job_keychain.sh:18
  Evidence: run_script_tests.py: 60 Module, 0 rot, Exit 0 (docs/artifacts/ci-839-s2-schluesselbund/test-run-output.txt); die 16 Tests der neuen Datei laufen einzeln grün.
  Status: CONFIRMED

### Runde 2
**Adversary:** Gezielt nachgebohrt.
- Rückstellung lässt den Anmelde-Schlüsselbund unverändert: heal und restore schreiben nur Standard und Suchliste, löschen nur le-job-*. Kein Gegenfall gefunden.
- Abweichung "heal entfernt le-job-* auch bei Standard = Anmeldung": Fake zeigt, dass nur le-job-Namen aus der Liste fallen, fremde Einträge bleiben, der Standard wird nicht geschrieben. Sicher und idempotent.
- upload und upload-mac gleichzeitig: Gruppe testflight (cancel-in-progress false) und needs serialisieren; schema-check braucht keinen Schlüsselbund mehr.
- Neustart: heal erkennt den Standard auch bei fehlender Datei (Runner leert _temp) und die Liste nach Namen.
- Leerer RUNNER_TEMP: Abbruch mit klarer Meldung, nichts geändert.
- set -e und pipefail: `|| true` in current_default und current_list, sed liest alles (kein SIGPIPE), leere Arrays mit `${a[@]+...}` geschützt.
- Geheimnis im Log: keines gefunden.
- `--environment production` bleibt als Zeichenfolge erhalten.
**Implementierer:** keine Einwände.

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: scripts/ci_job_keychain.sh:57
  Description: Besteht die Suchliste nach dem Entfernen nur aus le-job-Einträgen, ruft heal `list-keychains -d user -s` ohne Argumente auf (Fake belegt den Aufruf); echtes Verhalten ungeprüft.
  Spec requirement: AC-5 — Ausgangszustand herstellen
  Conflict: nur theoretisch, der Anmelde-Schlüsselbund steht in der Liste von hem immer.
  Remediation: bei leerem keep den Anmelde-Schlüsselbund einsetzen.

Finding:
  ID: F002
  Severity: LOW
  Category: edge_case
  Code reference: scripts/ci_job_keychain.sh:98
  Description: restore erwartet als Standard exakt den Anmelde-Schlüsselbund unter HOME; hätte hem je einen anderen Standard, wäre jeder Lauf rot (Fake: rc=1), obwohl die Rückstellung stimmte. Entspricht der Spec.
  Spec requirement: AC-4
  Conflict: keiner, spec-konform.
  Remediation: keine nötig.

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`). Kein verdächtiger Schreibweg: Standard und Suchliste schreiben nur heal, prepare und restore in scripts/ci_job_keychain.sh. Bedingung davor: heal nur bei veraltetem Standard oder le-job-Eintrag. Test für diesen Weg: test_heal_resets_job_default_and_drops_job_entries und mein Fake-Lauf.

## Verdict

VERDICT: VERIFIED

Tests: 60 Module, 0 rot; 16 neue Tests grün. Checkliste 7/7 bewiesen. Findings nur LOW (F001, F002).

## Geprüfte Dateien

- sha256:f15db0a9b0fe85b072d7042c8aa1d03797144cf51bfc9b386a5beea267d7b45c  .github/workflows/testflight.yml
- sha256:64b748f736d6120a8b8c003b846234940c4f511ac2753a9c136902277d638074  scripts/ci_job_keychain.sh

## Prüfbasis

- base: d24a613fea4fc4e7e83e4b2483974d359d8bda38
- blob:7fe07acebec183b16b5cfd3b7670855b5396bc22  .github/workflows/testflight.yml
- blob:94ab61890e0fbc754cf98936a058b688db24b52e  scripts/ci_job_keychain.sh

## Geprüfte Dateien

- sha256:f15db0a9b0fe85b072d7042c8aa1d03797144cf51bfc9b386a5beea267d7b45c  .github/workflows/testflight.yml
- sha256:64b748f736d6120a8b8c003b846234940c4f511ac2753a9c136902277d638074  scripts/ci_job_keychain.sh

## Prüfbasis

- base: d24a613fea4fc4e7e83e4b2483974d359d8bda38
- blob:7fe07acebec183b16b5cfd3b7670855b5396bc22  .github/workflows/testflight.yml
- blob:94ab61890e0fbc754cf98936a058b688db24b52e  scripts/ci_job_keychain.sh
