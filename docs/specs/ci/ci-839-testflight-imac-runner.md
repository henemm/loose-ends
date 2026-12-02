---
entity_id: ci-839-testflight-imac-runner
type: feature
created: 2026-12-02
updated: 2026-12-02
status: draft
workflow: spike-839-xcode-cloud
---

# Spec: TestFlight-Bau auf eigenem Runner (iMac) statt GitHub-Warteschlange (#839)

## Approval

- [ ] Approved

## GitHub Issue

#839. Analyse: `docs/context/spike-839-xcode-cloud.md` (Abschnitte „Basis“, „Recherche“, „Analysis“, verbindlich).
PO-Entscheidung 2026-12-02 (Issue-Kommentar): Weg B, eigener Runner auf dem iMac; Xcode Cloud wird nicht erprobt.
Reiner CI- und Werkzeugumbau: **kein App-Code, kein Pfad der Geräteliste.** Keine sichtbare Produktänderung.

## Purpose

Ein TestFlight-Lauf dauert heute 21 bis 77 Minuten, obwohl die Arbeit stabil rund 20 Minuten braucht; der Rest ist
Warten auf einen GitHub-Runner `xcode-27` (Läufe 140–146). Diese Spec lässt die drei macOS-Jobs von `testflight.yml`
(`schema-check`, `upload`, `upload-mac`) auf einem selbst betriebenen GitHub-Runner auf dem iMac laufen. Alle
Prüfungen des Workflows bleiben Schritt für Schritt unverändert. Der alte Weg bleibt als Rückfall per Eingabe wählbar.

Ohne eigenen Rechner geht es nicht, weil: die Wartezeit auf GitHubs Runner liegt außerhalb unseres Einflusses
(gemessen 0–56 min je Job), und Xcode Cloud bräuchte Hennings Apple-Anmeldung in Xcode (Produkt anlegen geht nur
dort, die API kann `ciProducts` nur lesen und löschen) sowie einen Nachbau aller Archivprüfungen.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Keine Produkt-Architektur. Die CI-Regel „jeder Xcode-Job läuft auf `xcode-27` mit `select-xcode-27`“
  (`scripts/test_ci_xcode27.py`) bekommt eine benannte Ausnahme: die drei macOS-Jobs von `testflight.yml` laufen
  standardmäßig auf dem Label `imac-testflight`, mit `runner: github` auf `xcode-27`.
- **Alternativen:**
  - (A) Xcode Cloud (ursprünglicher Issue-Plan): Hennings einmalige Anmeldung, Nachbau von XcodeGen, APNs-Umgebung,
    Archivprüfungen, Schema-Check in `ci_scripts`, Kontingent 25 h/Monat; Forenberichte über Xcode-27-Probleme.
    Vom PO am 2026-12-02 verworfen.
  - (C) Bei GitHub bleiben: Wartezeit bleibt.
  - (D) Größere bezahlte GitHub-Runner: kostet Geld, widerspricht „keine bezahlte Infrastruktur ohne Hennings Wunsch“.

## Source

| Datei | Änderung |
|---|---|
| `.github/workflows/testflight.yml` | Neue `workflow_dispatch`-Eingabe `runner` (Auswahl `imac` / `github`, Standard `imac`). `schema-check`, `upload`, `upload-mac`: `runs-on: ${{ (inputs.runner \|\| 'imac') == 'github' && 'xcode-27' \|\| fromJSON('["self-hosted","imac-testflight"]') }}` (ein `v*`-Tag hat keine Eingabe → iMac). In `upload` und `upload-mac` je ein erster Schritt „Free disk on the self-hosted runner“ (nur `runner.environment == 'self-hosted'`): bricht unter 10 GiB frei mit `::error::` ab. Am Ende je ein Schritt mit `if: always() && runner.environment == 'self-hosted'`, der `build/` und den DerivedData-Ordner dieses Laufs entfernt. `Archive`/`Archive (macOS)` zusätzlich `-derivedDataPath build/DerivedData`; alle übrigen Schritte unverändert. `confirm`/`confirm-mac` bleiben auf `ubuntu-latest`. |
| `.github/actions/select-xcode-27/action.yml` | Auf GitHub-Runnern unverändert (`sudo xcode-select`, genau „Xcode 27.0“). Auf `RUNNER_ENVIRONMENT=self-hosted`: kein `sudo`, kein `xcode-select -s`; stattdessen `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` in `$GITHUB_ENV` (gilt nur für diesen Lauf, die anderen Sitzungen auf dem iMac bleiben unberührt). Dort gilt jede Xcode-27-Version unter `/Applications/Xcode.app` (`Xcode 27` oder `Xcode 27.N`), gleich wie ihre `Build version` endet (Xcode 27.0 = `27A266a`); eine andere Hauptversion bricht ab. Eine Beta wird nie gewählt, weil der Pfad fest `/Applications/Xcode.app` ist und Apple Betas als `Xcode-beta.app` ausliefert; die Build-Version taugt nicht als Beta-Merkmal (siehe Implementation Details). |
| `scripts/imac_runner.sh` (neu) | Einrichtung und Zustand des Runners, läuft per `ssh imac bash -s` oder dort direkt: `status` (Runner-Dienst, Label, Xcode-Version, freier Platz, `xcodegen`/`xcbeautify` vorhanden), `install` (Runner-Paket in `~/actions-runner-loose-ends`, Registrierung mit kurzlebigem Token aus `gh api …/actions/runners/registration-token`, Label `imac-testflight`, Name `imac`, `--no-default-labels` nicht verfügbar → Standard-Labels bleiben, LaunchAgent per `svc.sh install && svc.sh start`, `PATH` mit `/opt/homebrew/bin` in `.path`), `brew install xcodegen xcbeautify` falls fehlend. Kein Token wird gespeichert oder ausgegeben. |
| `scripts/test_ci_xcode27.py` | Erwartungen: Ausnahme für die drei TestFlight-Jobs (Ausdruck oben, Rückfall `xcode-27`), Tests der Action auf self-hosted (siehe Test Plan), Label `imac-testflight` nur in `testflight.yml`. |
| `docs/reference/testflight.md`, `CLAUDE.md` | Abschnitt „Eigener Runner auf dem iMac (#839)“: Einrichtung, Rückfall `runner=github`, Platz-Wächter; in CLAUDE.md ein Satz im Ship-Absatz. |

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| iMac (`ssh imac`, Apple M4, 10 Kerne, 16 GB, Xcode 27.2 Build 27B52, Homebrew unter `/opt/homebrew`) | Rechner | führt die drei Jobs aus; freier Platz 2026-12-02: 14 GiB |
| GitHub Actions Runner (offizielles Paket, aktuelle Version) | Werkzeug | keine neue Abhängigkeit im Repo |
| Repo-Einstellung „Approval for running fork pull request workflows“ | GitHub | wird von `first_time_contributors` auf `all_external_contributors` gesetzt (öffentliches Repo: ein Fork-PR darf den Runner nie ohne Freigabe erreichen) |
| Secrets `ASC_*`, `APPLE_TEAM_ID`, `CLOUDKIT_MANAGEMENT_TOKEN` | GitHub | unverändert |

## Scope

### Affected Files

Siehe Source; 6 Dateien, davon 2 Doku und 1 Test. App-Code: keiner, daher greift die Grenze 4–5 Dateien / ±250 LoC (nur App-Code) nicht; Werkzeugcode ohne Tests und Doku ~150 LoC.

### Estimated Changes

Workflow und Action ~+60 LoC, Einrichtungsskript ~+90 LoC, Tests ~+80 LoC, Doku ~+30 Zeilen.

## Out of Scope

- Xcode Cloud, `ci_scripts/`.
- Die Test-Workflows (`ci.yml`, `speech-stress.yml` u. a.) bleiben auf GitHub-Runnern.
- Aufräumen der vollen iMac-Platte (Fotos, Filme) — nicht unsere Daten.
- Änderungen an Archivprüfungen, Schema-Check oder „Was testen“.

## Implementation Details

- Ein persistenter Runner behält den Arbeitsordner; `actions/checkout` säubert ihn. `Archive` und `Archive (macOS)`
  bekommen auf beiden Runnern `-derivedDataPath build/DerivedData` (einzige Änderung an bestehenden Schritten), damit
  alles dieses Laufs unter `build/` im Arbeitsordner liegt. Der Aufräumschritt löscht nur `build/` dieses Arbeitsordners,
  nie `~/Library/Developer/Xcode/DerivedData` (dort liegen die Ordner der anderen Sitzungen).
- Zertifikate: unverändert; „Clear leftover development certificates“ und „Clear the development certificates of this
  run“ laufen auch auf dem iMac.
- `cktool save-token` legt den Token im Schlüsselbund des iMac ab; das ist derselbe Token wie im Secret.
- Beta-Erkennung (Adversary F001, 2026-12-02): Die Build-Version unterscheidet Beta und Veröffentlichung nicht.
  Laut xcodereleases.com (`data.json`) enden veröffentlichte Builds oft auf Buchstaben (27.0 `27A266a`, 16.0 `16A242d`,
  15.4 `15F31d`), Betas teils auf Ziffern (27.1 Beta `27A9269`). Eine öffentliche Beta-Kennung im Bündel gibt es nicht.
  Deshalb trägt der feste Pfad `/Applications/Xcode.app` die Beta-Abgrenzung (Betas heißen `Xcode-beta.app`).
  Grenze: Wer eine Beta in `Xcode.app` umbenennt, baut mit ihr; das Archiv prüft danach SDK 27 wie bisher.
- Gleichzeitigkeit: `concurrency: testflight` bleibt; ein Runner nimmt nur einen Job zugleich, `upload-mac` wartet also
  auf `upload` (heute parallel zu `confirm`). Erwartete Dauer ohne Warten ~25–30 min.

## Test Plan

### Automated Tests (TDD RED)

In `scripts/test_ci_xcode27.py`:

1. `test_testflight_jobs_default_to_the_imac`: `schema-check`, `upload`, `upload-mac` tragen genau den Ausdruck mit
   `imac-testflight` und Rückfall `xcode-27`; `confirm`/`confirm-mac` `ubuntu-latest`; alle übrigen Jobs aller Workflows
   wie bisher `xcode-27`/`ubuntu-latest`.
2. `test_runner_input_offers_imac_and_github`: Eingabe `runner`, `type: choice`, Optionen `imac`, `github`, Standard `imac`.
3. `test_label_only_in_testflight`: `imac-testflight` kommt in keiner anderen Datei unter `.github/` vor; `self-hosted` nur in `testflight.yml` und in `.github/actions/select-xcode-27/action.yml` (dort als Vergleichswert von `RUNNER_ENVIRONMENT`).
4. `test_self_hosted_never_uses_sudo_or_xcode_select`: Action mit `RUNNER_ENVIRONMENT=self-hosted` und Fakes: keine
   Aufrufe von `sudo`/`xcode-select`, `$GITHUB_ENV` enthält `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer`.
5. `test_self_hosted_accepts_released_27`: „Xcode 27.2“/„Build version 27B52“, „Xcode 27.0“/„27A266a“ (echte Build-Version von Xcode 27.0) und „Xcode 27“/„27A100“ → Exit 0.
6. `test_self_hosted_rejects_other_major`: „Xcode 26.6“/„17F113“, „Xcode 28.0“/„28A1“, „Xcode 270.1“/„270A1“ → Exit 1 mit `::error::`.
6a. `test_self_hosted_never_looks_at_xcode_beta`: liegt neben `/Applications/Xcode.app` ein `Xcode-beta.app`, setzt die Action trotzdem `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` (statische Prüfung: in der Action kommt `Xcode-beta` nicht vor, der Pfad ist fest).
7. Bestehend: GitHub-Pfad unverändert (`test_selects_fixed_xcode_27_app`, `test_accepts_xcode_27_0`, `test_rejects_other_version`).
8. `test_disk_guard_and_cleanup_only_on_self_hosted`: `upload` und `upload-mac` haben den Platz-Wächter als ersten
   Schritt nach `checkout` und den Aufräumschritt als letzten, beide mit `runner.environment == 'self-hosted'`, der
   Aufräumschritt zusätzlich `always()`.
9. `test_cleanup_stays_in_the_workspace`: beide Archiv-Schritte tragen `-derivedDataPath build/DerivedData`; der
   Aufräumschritt, in Bash in einem Temp-Arbeitsordner mit gefälschtem `HOME` ausgeführt, entfernt `build/` und lässt
   `$HOME/Library/Developer/Xcode/DerivedData/LooseEnds-session-x` stehen.

## Acceptance Criteria

- **AC-1:** Ohne Eingabe und bei einem `v*`-Tag laufen `schema-check`, `upload`, `upload-mac` auf dem Label
  `imac-testflight`; mit `runner: github` auf `xcode-27`; `confirm`/`confirm-mac` immer auf `ubuntu-latest` (Tests 1, 2).
- **AC-2:** Auf einem selbst betriebenen Runner ruft die Action weder `sudo` noch `xcode-select` auf und setzt
  `DEVELOPER_DIR` nur für den Lauf; auf GitHub-Runnern verhält sie sich unverändert (Tests 4, 7).
- **AC-3:** Auf dem eigenen Runner wird jede Xcode-27-Version unter `/Applications/Xcode.app` angenommen, auch mit
  Buchstaben am Ende der Build-Version (Xcode 27.0 = `27A266a`); eine andere Hauptversion wird abgelehnt, eine Beta
  (`Xcode-beta.app`) nie gewählt (Tests 5, 6, 6a).
- **AC-4:** Das Label des Runners steht nur in `testflight.yml` (Test 3).
- **AC-5:** Vor dem Bau bricht ein Lauf mit weniger als 10 GiB freiem Platz mit Fehlermeldung ab; nach jedem Lauf
  (auch einem roten) ist `build/` samt DerivedData dieses Laufs entfernt, DerivedData anderer Sitzungen
  bleibt (Tests 8, 9).
- **AC-6:** Alle Skripttests grün über `scripts/run_script_tests.py`.

## Definition of Done

- [ ] AC-1 bis AC-6 grün.
- [ ] Runner auf dem iMac eingerichtet (`scripts/imac_runner.sh status`: Dienst läuft, Label `imac-testflight`, online
  in `gh api repos/henemm/loose-ends/actions/runners`).
- [ ] Fork-PR-Freigabe auf `all_external_contributors` (per `gh api` gelesen).

Belege aus dem echten Lauf (Phase 7, bewusst keine ACs, weil das QA-Gate keinen Aufschub kennt); Zahlen im PR und in #839:

- [ ] **Beleg A:** Ein TestFlight-Lauf nach dem Merge ohne Eingabe `runner`: die drei macOS-Jobs laufen auf `imac`,
  alle Jobs `success` bis „VALID“ für iOS und macOS, „Was testen“ gesetzt.
- [ ] **Beleg B (Wartezeit):** für jeden der drei Jobs `started_at − created_at` ≤ 2 min; Gesamtdauer gegen die
  Basis 21–77 min (Läufe 140–146) in #839 eingetragen.
- [ ] **Beleg C:** `xcode-select -p` auf dem iMac vor und nach dem Lauf gleich; freier Platz danach nicht kleiner als
  vorher minus 1 GiB.

„Kein Pfad der Geräteliste berührt.“ Der Beleg-Lauf erzeugt einen normalen TestFlight-Bau ohne Produktänderung;
„Was testen“ sagt das, Henning bekommt keine Testpunkte.

## Abnahme

Stufe 1 (Skripttests), dann Belege A–C aus dem echten Lauf. Keine Gerätestufe.

## Risiken

- **Platte des iMac fast voll** (14 GiB frei): Platz-Wächter bricht vorher ab; Rückfall `runner=github`.
- **Schlüsselbund-Dialog** beim Signieren auf dem iMac könnte einen Lauf anhalten: Job-Limits bleiben (Lauf bricht ab),
  Beleg A zeigt es; Rückfall `runner=github`.
- **iMac aus oder Runner offline:** der Job wartet; Rückfall `runner=github`, `status` zeigt den Zustand.
- **Last auf dem iMac** ~25 min je Bau für die dort laufenden Sitzungen (vom PO angenommen).
- **Öffentliches Repo:** Fork-PRs nur nach Freigabe; Label nur in `testflight.yml`, das nur per Hand oder Tag startet.
- **Xcode 27.2 statt 27.0** für den TestFlight-Bau, während die Tests auf 27.0 laufen: veröffentlichte Version, die
  Archivprüfungen (SDK `iphoneos27.`/`macosx27.`) gelten unverändert.

## Offene Fragen

Keine für den PO.

## Changelog

- 2026-12-02: erstellt nach PO-Entscheidung Weg B.
- 2026-12-02: AC-3 und Tests 5/6/6a nach Adversary F001: Beta-Erkennung über Build-Endung entfernt (Xcode 27.0 selbst
  wäre abgelehnt worden), Beta-Abgrenzung über den festen Pfad `/Applications/Xcode.app`.
