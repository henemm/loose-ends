# Context: #839 Schnitt 2 — Schlüsselbund auf dem iMac-Runner

## Request Summary

Schnitt 1 (PR #1035) hat die drei macOS-Jobs von `testflight.yml` auf den eigenen Runner `imac` (Label
`imac-testflight`) gelegt. Der erste Beleg-Lauf (46821303605) scheiterte in `schema-check`, Schritt
„Store the management token“: `cktool save-token` → `-25293` (errSecAuthFailed). Ursache nachgestellt: der
Anmelde-Schlüsselbund von `hem` auf dem iMac ist gesperrt („User interaction is not allowed“), GitHub-Runner
haben dagegen einen offenen. Schnitt 2 macht die drei Jobs schlüsselbund-fähig, ohne den Anmelde-Schlüsselbund
des PO zu ändern, und führt danach die Belege A–C aus `docs/specs/ci/ci-839-testflight-imac-runner.md`.

## Related Files

| Datei | Rolle |
|---|---|
| `.github/workflows/testflight.yml` | Jobs `schema-check` (Z. 43–70), `upload` (72–454), `upload-mac` (459–696). Betroffene Schritte: „Store the management token“ (53–61), „Export Production“ (62–68), „Store the App Store Connect API key“ (123–127, 494–498), alle Verweise auf `$HOME/private_keys/AuthKey_…p8` (135, 147, 413, 442, 448, 502, 514, 661, 684, 690), „Archive“/„Archive (macOS)“ mit `-allowProvisioningUpdates` (legt Development-Zertifikat samt privatem Schlüssel im Standard-Schlüsselbund an), „Upload to TestFlight“ (Export signiert ebenfalls). |
| `.github/workflows/cloudkit-schema.yml` | Nutzt `cktool save-token` ebenfalls (Z. 48), läuft aber auf GitHub-Runnern; **out of scope**. |
| `scripts/test_asc_cleanup_certs.py` | `test_12_cleanup_steps_sit_in_the_right_order` hält die Reihenfolge „Store the App Store Connect API key“ → „Clear leftover…“ → „Archive“ → „Upload to TestFlight“ → „Clear … of this run“ → „Remove the key“; `test_12_run_blocks_are_valid_bash`. |
| `scripts/test_asc_wait_build.py` | `test_10_upload_job_keeps_every_step` (Schrittnamen inkl. „Remove the key“), `test_10_run_blocks_are_valid_bash`. |
| `scripts/test_ci_xcode27.py` | Schnitt-1-Tests (Runner-Ausdruck, Platz-Wächter, Aufräumschritt als **letzter** Schritt). Neue Schritte nach „Remove the build folder“ würden Test 8 brechen. |
| `scripts/imac_runner.sh` | `status`/`install` des Runners; ggf. Statuszeile für den Schlüsselbund-Zustand. |
| `docs/reference/testflight.md` | Abschnitt „Eigener Runner auf dem iMac (#839)“; Schlüsselbund-Weg nachtragen. |
| `docs/specs/ci/ci-839-testflight-imac-runner.md` | Spec S1; DoD-Belege A–C noch offen. |

## Existing Patterns

- `confirm`/`confirm-mac` schreiben den ASC-Schlüssel schon heute nach `$RUNNER_TEMP/asc_key.p8` mit `umask 077`
  und `trap … EXIT` — Vorbild für die Verlegung aus `$HOME`.
- `asc_cleanup_certs.py` liest den Schlüssel über `ASC_KEY_FILE` (Pfad frei wählbar).
- Selbst-gehostet-Weichen über `if: runner.environment == 'self-hosted'` (S1); GitHub-Pfad bleibt unverändert.

## Befunde auf dem iMac (2026-12-02, nur lesend)

- `xcrun cktool export-schema --help`: Option `-t, --token <token>` vorhanden → `save-token` entfällt.
- `security default-keychain` und `list-keychains -d user`: nur `~/Library/Keychains/login.keychain-db`.
- Runner läuft als `hem`, Ordner `~/actions-runner-loose-ends`; frei 18 597 916 KiB (~17,7 GiB).

## Recherche

- GitHub, „Sign Xcode applications“: temporären Schlüsselbund in `$RUNNER_TEMP` anlegen (`create-keychain`,
  `set-keychain-settings -lut`, `unlock-keychain`), in die Suchliste (`list-keychains -d user -s`); auf
  selbst betriebenen Runnern am Ende `if: always()` `security delete-keychain`, weil `$RUNNER_TEMP` den
  Schlüsselbund nicht sicher mitnimmt. https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications
- Apple-Foren: `unlock-keychain` vor `xcodebuild` über SSH (https://developer.apple.com/forums/thread/713606),
  errSecAuthFailed -25293 (https://developer.apple.com/forums/thread/822120), errSecInternalComponent beim
  Signieren in Actions (https://developer.apple.com/forums/thread/718411).
- Nicht belegt: ob `xcodebuild -allowProvisioningUpdates` den neu erzeugten privaten Schlüssel in den
  **Standard**-Schlüsselbund oder den ersten der Suchliste schreibt → in der Analyse nachstellen.

## Dependencies / Dependents

- Secrets `CLOUDKIT_MANAGEMENT_TOKEN`, `ASC_*`, `APPLE_TEAM_ID` unverändert.
- Andere Claude-Sitzungen auf dem iMac (gleicher Benutzer `hem`): `security list-keychains -d user -s` und
  `default-keychain -s` sind benutzerweit und wirken während des Laufs auch dort; sie bauen aber unsigniert
  (`CODE_SIGNING_ALLOWED=NO`).

## Risks

- **Benutzerweite Schlüsselbund-Einstellungen**: Suchliste/Standard-Schlüsselbund müssen nach dem Lauf exakt
  wiederhergestellt werden, auch bei rotem oder abgebrochenem Lauf; ein abgebrochener Job (Timeout, Runner-Neustart)
  kann den `always()`-Schritt verpassen → Rückstellung zusätzlich am Jobanfang (Selbstheilung).
- **Token in der Prozessliste**: `cktool --token` zeigt den Management-Token kurz in `ps` des iMac (nur Benutzer
  `hem` und Admins sehen ihn).
- **Zugriffsdialog** (`SecItem`-Partitionsliste) beim Signieren mit frisch erzeugtem Schlüssel → Lauf hängt bis
  Timeout; ggf. `set-key-partition-list` nötig.
- **Alternative**: eigener macOS-Benutzer für den Runner (eigener Anmelde-Schlüsselbund, keine Wirkung auf `hem`)
  — sauberer, aber Einrichtung mit Admin-Rechten auf dem iMac.
- `cloudkit-schema.yml` hat dasselbe Muster, läuft aber auf GitHub — bleibt.

## Analysis

**Type:** Bugfix im CI-Werkzeug (Lauf auf dem iMac scheitert), kein App-Code, kein Pfad der Geräteliste.

### Nachgestellt (2026-12-02, iMac, nur Wegwerf-Schlüsselbund)

Wegwerf-Schlüsselbund in `mktemp -d` angelegt, entsperrt, als erster in `list-keychains -d user -s <tmp> <alt>` und per
`default-keychain -d user -s <tmp>` gesetzt: `security add-generic-password` ohne `-k` landet im Wegwerf-Schlüsselbund,
nicht im Anmelde-Schlüsselbund; Rückstellung von Standard und Liste ergab exakt den Ausgangszustand. Damit ist der
Mechanismus belegt, mit dem auch `cktool save-token` und das von Xcode erzeugte Development-Zertifikat schreiben
(Standard-Schlüsselbund). Ob `xcodebuild -allowProvisioningUpdates` den Schlüssel wirklich dorthin legt und ob `codesign`
ohne Dialog darauf zugreift, belegt erst der echte Lauf; der kann vor dem Merge vom Zweig aus laufen
(`gh workflow run testflight.yml --ref <zweig>`, Datei existiert auf `main`).

### Varianten

| Variante | Behebt Signieren? | Wirkung auf andere Sitzungen als `hem` | Aufwand |
|---|---|---|---|
| A: `--token`; Job-Schlüsselbund als Standard + Suchliste nur auf self-hosted, Rückstellung `always()` + zustandslose Selbstheilung am Jobanfang | ja (Mechanismus belegt) | Schreibzugriffe anderer auf den Standard-Schlüsselbund landen ~20–40 min im Job-Schlüsselbund (Lesen geht, Anmelde-Schlüsselbund bleibt in der Liste) | ~150 LoC Werkzeug + Tests |
| B: eigener macOS-Benutzer für den Runner | ja | keine | 0 LoC, aber Admin-Einrichtung, eigenes Xcode-Erststart, Runner neu registrieren; Stunden Handarbeit auf dem iMac |
| C: nur Suchliste, Standard unverändert | unbelegt, vermutlich nein (Standard bleibt gesperrt) | kleiner | ~120 LoC, vermutlich umsonst |

**Empfehlung A.** B ist die Alternative ohne geteilten Zustand, falls A im Beleg-Lauf scheitert (Dialog) oder die
Umleitung stört; sie kippt keine ADR, nur die Einrichtung aus S1 (`scripts/imac_runner.sh install`).

### Technical Approach

1. **schema-check:** Schritt „Store the management token“ prüft nur noch das Secret (kein `save-token`); „Export Production“
   ruft `cktool export-schema --token "$CLOUDKIT_MANAGEMENT_TOKEN" … --environment production` (Zeichenfolge
   `--environment production` bleibt, `test_check_cloudkit_production.py`). Auf beiden Runnern gleich (funktional gleich,
   weniger Verzweigung). Kein `set -x`.
2. **ASC-Schlüssel nach `$RUNNER_TEMP`** (beide Runner, beide Jobs): „Store the App Store Connect API key“ schreibt mit
   `umask 077` nach `$RUNNER_TEMP/AuthKey_<id>.p8` und setzt `ASC_KEY_FILE` über `$GITHUB_ENV`; alle Verweise nutzen
   `$ASC_KEY_FILE`; „Remove the key“ löscht dort. Kein `mkdir` unter `$HOME` mehr.
3. **Neues Skript `scripts/ci_job_keychain.sh`** mit `heal`, `prepare`, `restore` (testbar mit gefälschtem `security`):
   - `heal`: zustandslos; ist der Standard-Schlüsselbund nicht `~/Library/Keychains/login.keychain-db` und liegt er unter
     dem Temp-Ordner eines Runners (oder fehlt), wird der Standard auf den Anmelde-Schlüsselbund gesetzt und jeder
     Listeneintrag mit Namen `le-job-*.keychain-db` entfernt. Fremdes wird nie angefasst.
   - `prepare`: `heal`, dann `create-keychain` mit Zufallspasswort (`::add-mask::`) in `$RUNNER_TEMP/le-job-<run>.keychain-db`,
     `set-keychain-settings` ohne Sperr-Zeitlimit, `unlock-keychain`, Liste = Job-Schlüsselbund + bisherige Liste,
     Standard = Job-Schlüsselbund; alte Liste/Standard in `$RUNNER_TEMP` für `restore`.
   - `restore`: Standard und Liste aus der Sicherung zurück (sonst `heal`), `delete-keychain`, prüft danach, dass der
     Standard der Anmelde-Schlüsselbund ist; scheitert nie hart an fehlender Sicherung.
4. **Reihenfolge in `upload`/`upload-mac`:** … „Store the App Store Connect API key“ → „Clear leftover development
   certificates“ → **„Prepare the job keychain“** (nur self-hosted) → „Archive“ → Prüfungen → „Upload to TestFlight“ →
   „Show what went wrong“ → „Upload logs“ → „Clear the development certificates of this run“ → **„Restore the keychain“**
   (`always() && self-hosted`) → „Remove the key“ → „Remove the build folder of this run“ (bleibt letzter Schritt).
   Fenster der Umleitung = Archiv bis Export.
5. **Doku:** `docs/reference/testflight.md` (Abschnitt eigener Runner: Job-Schlüsselbund, Fenster, Selbstheilung,
   Rückfall), `CLAUDE.md` Ship-Absatz ein Halbsatz.

### Affected Files

| Datei | Change |
|---|---|
| `.github/workflows/testflight.yml` | MODIFY (~+40/−15) |
| `scripts/ci_job_keychain.sh` | CREATE (~80) |
| `scripts/test_ci_job_keychain.py` | CREATE (Tests, zählen nicht) |
| `scripts/test_ci_xcode27.py`, `scripts/test_asc_cleanup_certs.py` | MODIFY nur falls Reihenfolge-/Namensprüfungen es verlangen |
| `docs/reference/testflight.md`, `CLAUDE.md` | MODIFY Doku |

**Scope/Risk:** kein App-Code; Werkzeug ~120 LoC; Risiko hoch (Signier-Pfad, benutzerweite Einstellung auf geteiltem
Rechner) → Adversary 2 Runden.

### Risiken (aus der Bewertung)

- Umleitung fremder Schreibzugriffe während des Fensters (s. Varianten); kurz gehalten, dokumentiert.
- Zugriffsdialog beim Signieren mit frisch erzeugtem Schlüssel → Lauf hängt bis Zeitlimit; `set-key-partition-list`
  geht erst, wenn der Schlüssel existiert. Beleg-Lauf zeigt es; sonst Variante B.
- Token und Schlüsselbund-Passwort kurz in `ps` des iMac (nur `hem`/Admins), im Log maskiert.
- Abbruch zwischen Umstellen und Rückstellen: Selbstheilung am Anfang jedes Jobs.

### Belege

Nach grünen Skripttests: ein Lauf vom Zweig ohne `runner`-Eingabe → Beleg A (drei Jobs auf `imac`, VALID iOS+macOS,
„Was testen“), B (Wartezeit ≤ 2 min je Job), C (`xcode-select -p` gleich, Platz ≥ vorher − 1 GiB) **plus**
Standard-Schlüsselbund und Liste vorher/nachher gleich und kein `le-job-*` übrig.

### Open Questions

Keine für den PO (Werkzeugentscheidung).
