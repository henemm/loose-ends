---
entity_id: ci-1037-imac-signieren
type: bugfix
created: 2026-12-02
updated: 2026-12-02
status: draft
workflow: ci-1037-imac-signieren
---

# Spec: Signieren auf dem iMac-Runner ohne den Anmelde-Schlüsselbund (#839 Schnitt 3)

## Approval

- [ ] Approved

## GitHub Issue

#1037 („#839 S3: Signieren auf dem iMac-Runner (errSecInternalComponent im Archiv)“), Teil von #839. Analyse:
`docs/context/ci-1037-imac-signieren.md` (Abschnitt „Analysis“, Variante A, verbindlich). Vorgänger:
`docs/specs/ci/ci-839-s2-schluesselbund.md` (S2). Reiner CI- und Werkzeugumbau: **kein App-Code, keine sichtbare
Produktänderung.** „Kein Pfad der Geräteliste berührt.“ (`project.yml`, Info.plist und entitlements bleiben unberührt.)

## Purpose

Der Beleg-Lauf 46835469423 scheiterte im Schritt „Archive“ mit `codesign … errSecInternalComponent`: `xcodebuild` wählt die
Identität „Apple Development: … (986F8V7Y9Z)“ aus dem gesperrten Anmelde-Schlüsselbund von `hem`, weil `prepare` ihn in der
Suchliste hinter dem Job-Schlüsselbund stehen lässt. Diese Spec nimmt ihn für das Fenster Archiv bis Export aus der
Suchliste, damit Xcode nur den Job-Schlüsselbund sieht und das je Lauf neu erzeugte Zertifikat dort nutzt. Der
Anmelde-Schlüsselbund wird nie entsperrt, beschrieben oder gelöscht.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Keine Produkt-Architektur, nur Betrieb der CI aus #839 (Runner `imac-testflight`); keine ADR berührt.
- **Alternativen:**
  - (A, gewählt) Suchliste im Fenster = `[Job] + gesicherte Liste ohne Anmelde-Schlüsselbund`; Sicherung enthält ihn weiter,
    `restore` stellt exakt her, `heal` hängt ihn wieder an. So arbeiten auch GitHubs eigene Signier-Anleitungen (Job-Schlüsselbund
    als einzige Benutzer-Suchliste). Etwa 15 LoC.
  - (A+) Zusätzlich ein Hintergrund-Wächter mit `set-key-partition-list` während des Archivs (~25 LoC): nur als Plan B.
  - (Weg 2) Eigener macOS-Benutzer für den Runner: sauberste Trennung, braucht aber Admin (sudo, Passwort) und Neuregistrierung
    des Runners; derzeit blockiert.
  - (Weg 3) Standard `runner=github`: erfüllt „Lauf ohne Eingabe grün“ sicher, gibt aber das Ziel von #839 (iMac als Standard)
    auf; die Entscheidung aus #839 S1 fiele. Nur als Rückfall, mit PO-Frage.

## Source

| Datei | Änderung |
|---|---|
| `scripts/ci_job_keychain.sh` | `prepare`: Suchliste = Job-Schlüsselbund plus gesicherte Liste ohne `$LOGIN`, Standard bleibt Job. Die Sicherung (`BACKUP_LIST`) wird weiter mit allen Einträgen geschrieben, auch `$LOGIN`. `heal`: fehlt `$LOGIN` in der Suchliste, wird er hinten angehängt (fremde Einträge bleiben, kein schreibender Aufruf, wenn alles stimmt). `restore` bleibt: mit Sicherung exakte Wiederherstellung, ohne Sicherung `heal`. Kopfkommentar angepasst. |
| `scripts/test_ci_job_keychain.py` | Tests mit dem `security`-Ersatz (siehe Test Plan). |
| `docs/reference/testflight.md` | Abschnitt „Eigener Runner auf dem iMac (#839)“, Schlüsselbund-Absatz: im Fenster Archiv bis Export fehlt der Anmelde-Schlüsselbund in der Suchliste; der Satz „Lesen geht weiter“ wird korrigiert; Selbstheilung, Plan B und Rückfall. |
| `docs/context/ci-1037-imac-signieren.md` | Belege aus dem echten Lauf nachtragen. |
| `.github/workflows/testflight.yml` | unverändert (`prepare`/`restore` mit `if: always()` sind verdrahtet); nur Plan B würde sie berühren. |

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `scripts/ci_job_keychain.sh` | Skript | `heal`/`prepare`/`restore` aus S2, hier geändert |
| `.github/workflows/testflight.yml` | Workflow | ruft `prepare` und `restore` (`if: always()`), unverändert |
| `scripts/asc_cleanup_certs.py` (#191) | Skript | räumt das je Lauf neu erzeugte „Created via API“-Zertifikat |
| `security` (macOS) | Werkzeug | `list-keychains`, `default-keychain`, `create-keychain`, `unlock-keychain`, `delete-keychain` |
| `docs/specs/ci/ci-839-s2-schluesselbund.md` | Spec (S2) | Job-Schlüsselbund, Belege A–D |
| Weitere Sitzungen als `hem` auf dem iMac | Betrieb | Die Suchliste ist benutzerweit; sie gilt im Fenster auch für sie (lesender Befund siehe Risiken) |

## Scope

### Affected Files

| File | Change Type | Description |
|------|-------------|-------------|
| `scripts/ci_job_keychain.sh` | MODIFY | Suchliste ohne Anmelde-Schlüsselbund im Fenster, `heal` hängt ihn wieder an (~15 LoC) |
| `scripts/test_ci_job_keychain.py` | MODIFY | neue und angepasste Tests |
| `docs/reference/testflight.md` | MODIFY | Schlüsselbund-Absatz (~10 Zeilen) |
| `docs/context/ci-1037-imac-signieren.md` | MODIFY | Belege nachtragen |

### Estimated Changes

- Files: 4 (kein App-Code; die Grenze 4–5 Dateien / ±250 LoC gilt nur für App-Code)
- LoC: Werkzeug +15/−3, Tests ca. +50, Doku ca. +10 Zeilen

## Out of Scope

- `testflight.yml` (außer Plan B), `cloudkit-schema.yml`, Archivprüfungen, „Was testen“.
- Der Anmelde-Schlüsselbund von `hem`: nie entsperrt, geändert, beschrieben oder gelöscht; kein `security find-*` auf ihn.
- Weg 2 und Weg 3 (nur als Rückfall, je eigenes Issue).

## Implementation Details

- **prepare:** `heal` (hängt `$LOGIN` an, falls er fehlt), Sicherung von Standard und Liste (mit `$LOGIN`), Job-Schlüsselbund
  anlegen und entsperren, Suchliste = `[Job] + Sicherung ohne den Eintrag `$LOGIN``, Standard = Job. Fremde Einträge der
  Liste bleiben.
- **heal:** zusätzlich zu den bestehenden Regeln (Standard zurück, `le-job-*` aus der Liste): enthält die Liste `$LOGIN` nicht,
  wird er angehängt. Stimmt alles, gibt es keinen schreibenden `security`-Aufruf. Bei einem fehlenden Login-Eintrag in einer
  Liste, die auch sonst nichts Auffälliges hat, ist das die Reparatur nach hart abgebrochenem Lauf (Runner tot, Rechner aus).
- **restore:** unverändert in der Wirkung: mit Sicherung stellt es Standard und Liste (mit `$LOGIN`) exakt her; ohne Sicherung
  heilt es (inklusive des Wiederanhängens).
- **Fenster:** Archiv bis Export, etwa 20–40 min. Im Fenster steht der Anmelde-Schlüsselbund nicht in der Suchliste von `hem`
  (benutzerweit). Der Standard bleibt der Job-Schlüsselbund; Schreibzugriffe landen dort, Lesen aus dem Anmelde-Schlüsselbund
  entfällt.
- **Beweislage vor dem Bau:** Xcode erzeugt Zertifikat und Schlüssel im Lauf selbst (Partition `apple:`, so auf GitHub-Runnern
  seit #191); `set-key-partition-list` vorab ist unmöglich, der Schlüssel existiert erst im Archiv.

### Rückfallplan (höchstens zwei rote Läufe)

1. **Lauf 1 rot, Identität kommt aus dem Job-Schlüsselbund, aber ACL oder Dialog verhindert `codesign`:** Plan B einmal.
   Hintergrund-Wächter während des Archivs, der `security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k <Job-Passwort>`
   auf dem Job-Schlüsselbund wiederholt ausführt (~25 LoC in `testflight.yml` oder im Skript, Passwort maskiert, Wächter wird
   im `restore` beendet).
2. **Xcode nimmt weiter den Anmelde-Schlüsselbund oder der zweite Lauf ist rot:** Weg 3 (Standard `runner=github`) als eigenes
   Issue umsetzen, dazu eine PO-Frage, ob „iMac als Standard“ bleibt (Weg 2 setzt Admin-Zugang voraus).

## Test Plan

### Automated Tests (TDD RED)

In `scripts/test_ci_job_keychain.py` (Skript mit gefälschtem `security`, Zustand in Dateien):

- [ ] **Test 1** `test_prepare_list_excludes_login`: GIVEN Liste `[login, fremd]` und Standard = login, WHEN `prepare`, THEN die
  Suchliste ist `[Job, fremd]` (ohne login), Standard = Job.
- [ ] **Test 2** `test_prepare_backup_keeps_login`: GIVEN dieselbe Ausgangslage, WHEN `prepare`, THEN enthält die Sicherungsdatei
  der Liste login und fremd, in der Ausgangsreihenfolge.
- [ ] **Test 3** `test_heal_restores_login_when_missing`: GIVEN Liste `[fremd]` ohne login und Standard = login, WHEN `heal`,
  THEN Liste `[fremd, login]`, der fremde Eintrag bleibt.
- [ ] **Test 4** `test_heal_does_nothing_when_state_is_right`: GIVEN login in der Liste, Standard = login, kein `le-job-*`, WHEN
  `heal`, THEN kein schreibender `security`-Aufruf.
- [ ] **Test 5** `test_restore_with_backup_brings_back_exact_list`: GIVEN `prepare` lief (Liste ohne login), WHEN `restore`, THEN
  Liste und Standard gleich dem Zustand vor `prepare` (login enthalten), Job-Schlüsselbund gelöscht.
- [ ] **Test 6** `test_restore_without_backup_heals`: GIVEN Liste `[Job, fremd]` ohne login, keine Sicherungsdatei, WHEN `restore`,
  THEN login wieder in der Liste, `le-job-*` entfernt, Exit 0.
- [ ] **Test 7** Bestehende S2-Tests (Anmelde-Schlüsselbund nie entsperrt, geändert, gelöscht; fremde Schlüsselbunde unberührt;
  Passwort nur hinter `::add-mask::`; `restore` scheitert nur bei falschem Standard) bleiben grün, soweit nötig an die neue
  Listenreihenfolge angepasst.

Keine UI-Tests: kein Produktcode und keine Oberfläche berührt, die Abnahme ist der echte TestFlight-Lauf unten.

## Acceptance Criteria

- **AC-1:** `prepare` setzt die Benutzer-Suchliste auf den Job-Schlüsselbund plus die gesicherte Liste ohne den
  Anmelde-Schlüsselbund, der Standard bleibt der Job-Schlüsselbund (Test 1).
- **AC-2:** Die Sicherung enthält den Anmelde-Schlüsselbund, und `restore` stellt Liste und Standard exakt wieder her (Tests 2, 5).
- **AC-3:** `heal` hängt einen fehlenden Anmelde-Schlüsselbund wieder an, lässt fremde Einträge stehen und ändert nichts, wenn alles
  stimmt; auch `restore` ohne Sicherung heilt so (Tests 3, 4, 6).
- **AC-4:** Der Anmelde-Schlüsselbund wird nie entsperrt, beschrieben, mit `set-keychain-settings` geändert oder gelöscht (Test 7).
- **AC-5:** Alle Skripttests grün über `scripts/run_script_tests.py`, einschließlich der bestehenden Tests zu Schrittnamen und
  Reihenfolge in `testflight.yml`.
- **AC-6:** `docs/reference/testflight.md` beschreibt das Fenster ohne Anmelde-Schlüsselbund in der Suchliste und enthält den Satz
  „Lesen geht weiter“ nicht mehr in alter Form.

## Definition of Done

- [ ] AC-1 bis AC-6 grün.

Belege aus dem echten Lauf (Phase 7, bewusst keine ACs, weil das QA-Gate keinen Aufschub kennt). Lauf vom Zweig vor dem Merge,
**ohne** Eingabe `runner`: `gh workflow run testflight.yml --ref ci/1037-imac-signieren -f what_to_test=…`. Zahlen im PR und in
#1037:

- [ ] **Beleg A:** die drei macOS-Jobs laufen auf `imac`, alle Jobs `success`, iOS und macOS `VALID`, „Was testen“ gesetzt.
- [ ] **Beleg B (Wartezeit):** `started_at − created_at` ≤ 2 min je Job; Gesamtdauer gegen die Basis 21–77 min eingetragen.
- [ ] **Beleg C:** `xcode-select -p` und freier Plattenplatz auf dem iMac vorher = nachher (Platz nachher ≥ vorher − 1 GiB).
- [ ] **Beleg D:** Standard-Schlüsselbund, Suchliste und Sperrzustand des Anmelde-Schlüsselbunds vorher = nachher, kein `le-job-*` übrig.

Rot: Rückfallplan oben. „Kein Pfad der Geräteliste berührt.“ Henning bekommt keine Testpunkte, weil er nichts Sichtbares
ändert oder bedient.

## Abnahme

Stufe 1 (Skripttests), dann Belege A–D aus dem echten Lauf. Kein Simulator- oder Gerätelauf, weil kein App-Code berührt ist.

## Risiken

- **Nebenwirkung auf andere Sitzungen von `hem`:** Die Suchliste ist benutzerweit; im Fenster (20–40 min) finden Lesezugriffe nichts
  im Anmelde-Schlüsselbund. Lesender Befund 2026-12-02: aus ssh und Runner ist er ohnehin gesperrt, der git-Systemhelfer ist
  `osxkeychain`, `gh` meldet keinen Schlüsselbund-Hinweis; höchstens ein Entsperr-Dialog an der Konsole entfällt.
- **ACL/Partition-Liste:** Ob `codesign` den von Xcode erzeugten Schlüssel ohne Dialog nutzen darf, zeigt erst der echte Lauf;
  Ausweg Plan B.
- **Abbruch im Fenster:** Cancel und Zeitlimit laufen durch `restore` (`if: always()`); Runner-Tod oder Rechner aus hinterlässt
  eine Liste ohne Anmelde-Schlüsselbund bis zum nächsten `heal` (Beginn jedes Folgejobs). Ein Runner-Job-Completed-Hook ist ein
  mögliches Folge-Issue.
- **Zertifikatsanfall:** je Lauf entsteht wieder ein neues Entwicklungszertifikat, das `asc_cleanup_certs.py` räumt, wie auf
  GitHub-Runnern.
- **Parallelität:** nur ein Runner auf dem iMac, Jobs laufen nacheinander.

## Offene Fragen

Keine für den PO (Werkzeugentscheidung). Die PO-Frage entsteht nur, wenn der Rückfallplan bis Weg 3 läuft.

## Changelog

- 2026-12-02: erstellt nach dem Fehlschlag des Beleg-Laufs 46835469423 (`errSecInternalComponent` im Archiv).
