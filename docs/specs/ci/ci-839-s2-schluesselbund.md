---
entity_id: ci-839-s2-schluesselbund
type: bugfix
created: 2026-12-02
updated: 2026-12-02
status: draft
workflow: ci-839-s2-schluesselbund
---

# Spec: TestFlight-Jobs auf dem iMac-Runner schlüsselbund-fähig (#839 Schnitt 2)

## Approval

- [ ] Approved

## GitHub Issue

#839, Schnitt 2. Analyse: `docs/context/ci-839-s2-schluesselbund.md` (Abschnitte „Analysis“, „Belege“, verbindlich).
Vorgänger: `docs/specs/ci/ci-839-testflight-imac-runner.md` (S1, PR #1035). Reiner CI- und Werkzeugumbau:
**kein App-Code, keine sichtbare Produktänderung.** „Kein Pfad der Geräteliste berührt.“

## Purpose

Der erste Beleg-Lauf auf dem iMac (46821303605) scheiterte in `schema-check`: `cktool save-token` meldet `-25293`, weil der
Anmelde-Schlüsselbund von `hem` auf dem iMac gesperrt ist (GitHub-Runner haben einen offenen). Diese Spec macht
`schema-check`, `upload` und `upload-mac` schlüsselbund-fähig, ohne den Anmelde-Schlüsselbund des PO zu verändern: der
Management-Token geht per `--token` statt per Schlüsselbund, der ASC-Schlüssel liegt in `$RUNNER_TEMP` statt unter `$HOME`,
und Archiv und Export laufen mit einem Wegwerf-Schlüsselbund pro Job, der danach (auch bei rotem Lauf) zurückgebaut wird.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Keine Produkt-Architektur, nur Betrieb der CI aus S1 (Runner `imac-testflight`); keine ADR berührt.
- **Alternativen:**
  - (B) Eigener macOS-Benutzer für den Runner: eigener Anmelde-Schlüsselbund, keine Wirkung auf `hem` und andere Sitzungen.
    Sauberer, aber Admin-Einrichtung, Xcode-Erststart und Neuregistrierung des Runners (Stunden Handarbeit). Rückfall,
    falls Beleg A einen Zugriffsdialog oder Hänger zeigt (dann neues Issue, bis dahin `runner=github`).
  - (C) Nur die Suchliste ändern, Standard-Schlüsselbund unverändert: Standard bleibt gesperrt, Schreiben (`cktool`,
    Zertifikat von Xcode) scheitert vermutlich weiter; ~120 LoC vermutlich umsonst.
  - Gewählt ist (A): Wegwerf-Schlüsselbund als Standard und erster der Suchliste, nur auf self-hosted, nur Archiv bis Export.
    Mechanismus am 2026-12-02 auf dem iMac mit einem Wegwerf-Schlüsselbund nachgestellt (Eintrag ohne `-k` landet dort,
    Rückstellung ergibt exakt den Ausgangszustand).

## Source

| Datei | Änderung |
|---|---|
| `.github/workflows/testflight.yml` | `schema-check`: kein `cktool save-token`; „Store the management token“ prüft nur, dass das Secret gesetzt ist; „Export Production“ ruft `cktool export-schema --token "$CLOUDKIT_MANAGEMENT_TOKEN"` und behält die Zeichenfolge `--environment production` (`test_check_cloudkit_production.py`); kein `set -x`. `upload`/`upload-mac`: „Store the App Store Connect API key“ schreibt mit `umask 077` nach `$RUNNER_TEMP/AuthKey_<id>.p8`, setzt `ASC_KEY_FILE` über `$GITHUB_ENV`; alle Verweise nutzen `$ASC_KEY_FILE`; kein Verzeichnis mehr unter `$HOME`. Neue Schritte „Prepare the job keychain“ (nur `runner.environment == 'self-hosted'`, nach „Clear leftover development certificates“, vor „Archive“ bzw. „Archive (macOS)“) und „Restore the keychain“ (`always() && runner.environment == 'self-hosted'`, nach „Clear the development certificates of this run“, vor „Remove the key“). „Remove the build folder of this run“ bleibt der letzte Schritt. Die Schrittnamen „Store the management token“, „Store the App Store Connect API key“ und „Remove the key“ bleiben, weil Tests daran hängen. |
| `scripts/ci_job_keychain.sh` (neu) | `heal`, `prepare`, `restore`; Umgebungsvariable `SECURITY` (Standard `security`) für Tests überschreibbar. Details unter Implementation Details. |
| `scripts/test_ci_job_keychain.py` (neu) | Tests mit gefälschtem `security` (Aufrufprotokoll, Zustand in Dateien) und Workflow-Strukturtests. |
| `scripts/test_ci_xcode27.py`, `scripts/test_asc_cleanup_certs.py` | Nur anpassen, wenn Reihenfolge- oder Namensprüfungen es verlangen. |
| `docs/reference/testflight.md`, `CLAUDE.md` | Abschnitt „Eigener Runner auf dem iMac (#839)“: Job-Schlüsselbund, Fenster, Selbstheilung, Rückfall; in CLAUDE.md ein Halbsatz im Ship-Absatz. |

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `docs/specs/ci/ci-839-testflight-imac-runner.md` | Spec (S1) | Runner `imac-testflight`, Eingabe `runner`, Platz-Wächter, Aufräumschritt |
| `security` (macOS) | Werkzeug | `create-keychain`, `unlock-keychain`, `list-keychains`, `default-keychain`, `delete-keychain`, `set-keychain-settings` |
| `xcrun cktool` | Werkzeug | Option `-t, --token` bei `export-schema` (auf dem iMac geprüft) |
| `scripts/asc_cleanup_certs.py` | Skript | liest den Schlüssel über `ASC_KEY_FILE`, Pfad frei wählbar |
| Secrets `CLOUDKIT_MANAGEMENT_TOKEN`, `ASC_*`, `APPLE_TEAM_ID` | GitHub | unverändert |
| `.github/workflows/cloudkit-schema.yml` | Workflow | bleibt unverändert (GitHub-Runner, nutzt `save-token`) |
| Weitere Sitzungen als `hem` auf dem iMac | Betrieb | Standard und Suchliste sind benutzerweit; sie bauen unsigniert und bleiben unberührt |

## Scope

### Affected Files

| File | Change Type | Description |
|------|-------------|-------------|
| `.github/workflows/testflight.yml` | MODIFY | `--token`, Schlüssel unter `RUNNER_TEMP`, zwei neue Schritte je Job |
| `scripts/ci_job_keychain.sh` | CREATE | Job-Schlüsselbund |
| `scripts/test_ci_job_keychain.py` | CREATE | Tests |
| `scripts/test_ci_xcode27.py`, `scripts/test_asc_cleanup_certs.py` | MODIFY (bedingt) | Reihenfolge/Namen |
| `docs/reference/testflight.md`, `CLAUDE.md` | MODIFY | Doku |

### Estimated Changes

App-Code: keiner (Grenze 4–5 Dateien / ±250 LoC gilt nur für App-Code). Werkzeug ~120 LoC (Skript ~80, Workflow ~+40/−15),
Tests ~+150, Doku ~+25 Zeilen.

## Out of Scope

- `cloudkit-schema.yml`, alle Test-Workflows, Archivprüfungen, „Was testen“.
- Der Anmelde-Schlüsselbund von `hem` (nie entsperrt, geändert oder beschrieben).
- Variante B (eigener Benutzer) und `set-key-partition-list`, außer Beleg A zeigt den Bedarf.

## Implementation Details

- **heal** (zustandslos): ist der Standard-Schlüsselbund nicht `~/Library/Keychains/login.keychain-db` und liegt er unter
  dem Temp-Ordner eines Runners oder fehlt er, wird der Standard auf den Anmelde-Schlüsselbund gesetzt und jeder
  Listeneintrag `le-job-*.keychain-db` aus der Liste entfernt. Fremde Einträge bleiben. Ein Schlüsselbund, dessen
  Dateiname nicht `le-job-*.keychain-db` lautet, wird nie angefasst; der Anmelde-Schlüsselbund wird nie entsperrt,
  geändert (`set-keychain-settings`) oder gelöscht.
- **prepare:** `heal`, dann Zufallspasswort (im Log mit `::add-mask::` maskiert, nie auf stdout im Klartext),
  `create-keychain` in `$RUNNER_TEMP/le-job-<run>.keychain-db`, `set-keychain-settings` ohne Sperr-Zeitlimit,
  `unlock-keychain`, Suchliste = Job-Schlüsselbund zuerst, danach die bisherige Liste (mit Anmelde-Schlüsselbund),
  Standard = Job-Schlüsselbund. Alter Standard und alte Liste gehen als Sicherung nach `$RUNNER_TEMP`.
- **restore:** stellt Standard und Liste exakt aus der Sicherung her, löscht den Job-Schlüsselbund (`le-job-*`). Ohne
  Sicherung fällt es auf `heal` zurück. Es prüft danach, dass der Standard der Anmelde-Schlüsselbund ist; nur wenn das
  nicht stimmt, endet es mit `::error::` und Exit-Code ≠ 0, sonst scheitert es nie (ein roter Lauf bleibt rot aus seinem Grund).
- **Fenster:** nur Archiv bis Export, ~20–40 min. Schreibzugriffe anderer Sitzungen als `hem` auf den Standard-Schlüsselbund
  landen in dieser Zeit im Job-Schlüsselbund (Lesen geht weiter, der Anmelde-Schlüsselbund bleibt in der Liste). Ein
  abgebrochener Job (Zeitlimit, Neustart) verpasst `Restore` evtl.; `heal` am Anfang jedes Folgejobs stellt das her.
- **Token und Passwort** stehen kurz in `ps` des iMac (nur `hem` und Admins), im Log maskiert.
- GitHub-Runner: Verhalten unverändert bis auf Schlüsselpfad und `--token`.

## Test Plan

### Automated Tests (TDD RED)

In `scripts/test_ci_job_keychain.py` (Skript mit gefälschtem `security`, Zustand in Dateien):

1. `test_heal_resets_job_default_and_drops_job_entries`: GIVEN Standard = `le-job-1.keychain-db` unter einem Runner-Temp-Ordner und
   Liste mit einem `le-job-*` und einem fremden Eintrag, WHEN `heal`, THEN Standard = Anmelde-Schlüsselbund, `le-job-*` aus
   der Liste, der fremde Eintrag bleibt.
2. `test_heal_does_nothing_when_default_is_login`: GIVEN Standard = Anmelde-Schlüsselbund, WHEN `heal`, THEN kein schreibender
   `security`-Aufruf.
3. `test_prepare_sets_job_keychain_first_and_default`: WHEN `prepare`, THEN Job-Schlüsselbund erstellt und entsperrt, Liste =
   Job zuerst, dann die vorherige Liste inklusive Anmelde-Schlüsselbund, Standard = Job; `set-keychain-settings` ohne `-t`.
4. `test_prepare_never_touches_login_keychain`: kein `unlock-keychain`, `set-keychain-settings` oder `delete-keychain` mit dem
   Anmelde-Schlüsselbund als Ziel.
5. `test_restore_brings_back_exact_default_and_list`: GIVEN `prepare` lief, WHEN `restore`, THEN Standard und Liste gleich dem
   Zustand vorher, Job-Schlüsselbund gelöscht.
6. `test_restore_without_backup_falls_back_to_heal`: GIVEN keine Sicherungsdatei, THEN Ergebnis wie `heal`, Exit 0.
7. `test_restore_fails_only_if_default_is_not_login`: Exit 0 bei Anmelde-Schlüsselbund als Standard danach; Exit ≠ 0 samt
   `::error::`, wenn der gefälschte `security` den Standard nicht zurücksetzt.
8. `test_no_secret_on_stdout`: das Passwort erscheint auf stdout/stderr nur hinter `::add-mask::`, nie sonst.
9. `test_script_ignores_foreign_keychains`: ein Eintrag ohne Namen `le-job-*.keychain-db` unter dem Temp-Ordner wird weder
   gelöscht noch aus der Liste genommen.

Workflow-Struktur (gleiche Datei):

10. `test_schema_check_uses_token_option_not_keychain`: in `schema-check` kein `save-token`; `export-schema` mit `--token` und
    der Zeichenfolge `--environment production`.
11. `test_asc_key_lives_under_runner_temp`: in `testflight.yml` kein `$HOME/`-Schlüsselpfad (`private_keys`, `AuthKey_`
    unter `$HOME`); „Store the App Store Connect API key“ schreibt nach `$RUNNER_TEMP`, setzt `umask 077` und `ASC_KEY_FILE`
    über `$GITHUB_ENV`.
12. `test_keychain_steps_order_in_upload_jobs`: in `upload` und `upload-mac` die Reihenfolge Clear leftover → Prepare →
    Archive … Clear of this run → Restore → Remove the key → Remove the build folder.
13. `test_keychain_steps_carry_self_hosted_condition`: beide neuen Schritte mit `runner.environment == 'self-hosted'`, Restore
    zusätzlich `always()`; „Remove the build folder of this run“ ist weiterhin der letzte Schritt (S1-Test 8 bleibt grün).
14. `test_run_blocks_are_valid_bash`: alle `run`-Blöcke der neuen und geänderten Schritte sowie `ci_job_keychain.sh` bestehen `bash -n`.

## Acceptance Criteria

- **AC-1:** `schema-check` braucht keinen Schlüsselbund: kein `save-token`, Export mit `--token` und
  `--environment production` (Test 10).
- **AC-2:** Der ASC-Schlüssel liegt nie unter `$HOME`, sondern in `$RUNNER_TEMP` mit `umask 077`, und wird in jedem Lauf
  durch „Remove the key“ entfernt (Tests 11, 12).
- **AC-3:** Der Job-Schlüsselbund entsteht nur auf self-hosted Runnern; der Anmelde-Schlüsselbund wird nie geändert,
  entsperrt oder beschrieben (Tests 3, 4, 9, 13).
- **AC-4:** Nach jedem Lauf, auch einem roten, sind Standard-Schlüsselbund und Suchliste gleich dem Zustand davor und kein
  `le-job-*` bleibt übrig (Tests 5, 7, 13).
- **AC-5:** Nach einem abgebrochenen Lauf stellt `heal` am Beginn des nächsten Jobs den Ausgangszustand her (Tests 1, 2, 6).
- **AC-6:** Auf GitHub-Runnern ändert sich außer Schlüsselpfad und `--token` nichts; Passwort und Token erscheinen im Log
  nur maskiert (Tests 8, 13).
- **AC-7:** Alle Skripttests grün über `scripts/run_script_tests.py`, einschließlich der bestehenden Tests zu Schrittnamen und
  Reihenfolge (Test 14).

## Definition of Done

- [ ] AC-1 bis AC-7 grün.

Belege aus dem echten Lauf (Phase 7, bewusst keine ACs, weil das QA-Gate keinen Aufschub kennt). Lauf vom Zweig vor dem Merge:
`gh workflow run testflight.yml --ref ci/839-s2-schluesselbund -f what_to_test=…` (ohne Eingabe `runner`); Zahlen im PR und in #839:

- [ ] **Beleg A:** die drei macOS-Jobs laufen auf `imac`, alle Jobs `success`, iOS und macOS `VALID`, „Was testen“ gesetzt.
- [ ] **Beleg B (Wartezeit):** `started_at − created_at` ≤ 2 min je Job; Gesamtdauer gegen die Basis 21–77 min eingetragen.
- [ ] **Beleg C:** `xcode-select -p` auf dem iMac vor und nach dem Lauf gleich; freier Platz danach ≥ vorher − 1 GiB.
- [ ] **Beleg D:** Standard-Schlüsselbund und Suchliste des iMac vor und nach dem Lauf gleich, kein `le-job-*` übrig, Sperrzustand
  des Anmelde-Schlüsselbunds unverändert.

Zeigt Beleg A einen Zugriffsdialog oder Hänger beim Signieren, ist Variante B (eigener macOS-Benutzer) ein neues Issue und
`runner=github` bis dahin der Weg. „Kein Pfad der Geräteliste berührt.“ Henning bekommt keine Testpunkte.

## Abnahme

Stufe 1 (Skripttests), dann Belege A–D aus dem echten Lauf. Kein Simulator- oder Gerätelauf, weil kein App-Code berührt ist.

## Risiken

- **Umleitung fremder Schreibzugriffe** während des Fensters (Archiv bis Export); kurz gehalten, dokumentiert.
- **Zugriffsdialog** beim Signieren mit frisch erzeugtem Schlüssel: der Lauf hängt bis zum Zeitlimit; `set-key-partition-list`
  geht erst, wenn der Schlüssel existiert. Beleg A zeigt es, sonst Variante B.
- **Token und Passwort** kurz in `ps` des iMac (nur `hem`/Admins), im Log maskiert.
- **Abbruch zwischen Umstellen und Rückstellen:** `heal` am Anfang jedes Jobs.
- Ob `xcodebuild -allowProvisioningUpdates` den Schlüssel in den Standard-Schlüsselbund legt, belegt erst der echte Lauf.

## Offene Fragen

Keine für den PO (Werkzeugentscheidung).

## Changelog

- 2026-12-02: erstellt nach dem Fehlschlag des Beleg-Laufs aus S1 (`-25293` in `schema-check`).
