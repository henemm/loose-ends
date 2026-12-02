---
entity_id: chore-1039-imac-speicher
type: bugfix
created: 2026-12-02
updated: 2026-12-02
status: draft
workflow: chore-1039-imac-speicher
---

# Spec: iMac-Runner, freier Platz sinkt Richtung 10-GiB-Abbruchgrenze (#1039)

## Approval

- [ ] Approved

## GitHub Issue

#1039 („iMac-Runner: freier Platz sinkt Richtung 10-GiB-Abbruchgrenze“), Folge von #839. Analyse:
`docs/context/chore-1039-imac-speicher.md` (Abschnitte „Messungen“ und „Analysis“, Variante A). Reiner CI- und
Werkzeugumbau: **kein App-Code, keine sichtbare Produktänderung.** „Kein Pfad der Geräteliste berührt.“

## Purpose

Der Runner `imac-testflight` verliert freien Platz auch ohne laufenden Job (17 auf 12,1 GiB am 2026-12-02), und unter
10 GiB bricht jeder TestFlight-Job ab. Diese Spec räumt nur nachweisliche Wegwerfdaten (Simulatorgeräte ohne Laufzeit,
alte DeviceSupport-Ordner) per Skript ab, macht die Schnappschuss-Lage in `status` sichtbar und lässt jeden Job vor dem
Platz-Wächter die ungefährliche Bereinigung fahren. Hennings Daten, Schnappschüsse und Simulator-Laufzeiten bleiben tabu.

## Ursache (belegt, lesend, 2026-12-02)

1. **Schwankung 12–27 GiB:** Die Time-Machine-Sicherung aufs NAS schließt seit 2026-12-01 22:21 MEZ keine Sicherung mehr ab
   (laufende Sicherung kopiert etwa 5 MB/min). Die stündlichen lokalen APFS-Schnappschüsse halten gelöschten Bau-Abfall
   (Archiv, DerivedData) fest, bis Time Machine sie nach erfolgreicher Sicherung abräumt. **Das wird in diesem Issue nicht
   behoben**, sondern in `henemm/henemm-infra#577`. Die Schnappschüsse sind Hennings einzige frische Sicherung und werden
   nie angefasst.
2. **Niedrige Grundlinie:** SSD zu 98 % belegt, der Rest sind private Daten (tabu). Wegwerfdaten: 29 Simulatorgeräte ohne
   installierte Laufzeit (9,5 GiB) und `iOS DeviceSupport` für iPhone17,1 26.2.1 und 26.3 (10,9 GiB, Ordner von
   Februar/März 2026, entstehen beim Anschließen neu).

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Keine Produkt-Architektur, nur Betrieb der CI aus #839; keine neue ADR nötig.
- **Alternativen:**
  - (A, gewählt) `clean` für Wegwerfdaten plus Frühwarnung in `status`; Gewinn etwa 20 GiB Grundlinie, geringes Risiko.
  - (B) Schwelle 10 auf 6 GiB senken: gewinnt keinen Platz, das Archiv scheitert mitten im Bau. Verworfen.
  - (C) Eigenes APFS-Volume für die CI, außerhalb der Schnappschüsse der Data-Volume: Abfall würde nie festgehalten, braucht
    aber Admin-Passwort und kippt die #839-Entscheidung „kein sudo“. Bleibt Alternative, falls Time Machine dauerhaft stockt.
  - (D) Zurück zu GitHub-Hosted (`runner=github`): löst das Platzproblem sicher, gibt aber das Ziel von #839 (iMac als
    Standard, Wartezeit 0–56 min der gehosteten Runner) auf; die #839-Entscheidung fiele.

## Source

| Datei | Änderung |
|---|---|
| `scripts/imac_runner.sh` | neuer Befehl `clean [--device-support]`; `status` um Schnappschusszahl und letzte Sicherung erweitert. |
| `.github/workflows/testflight.yml` | in `upload` und `upload-mac` ein Schritt nur auf self-hosted vor „Free disk on the self-hosted runner“. |
| `docs/reference/testflight.md` | Runner-Abschnitt: Aufräumen, Schnappschuss-Befund, Verweis `henemm-infra#577`. |
| `scripts/test_imac_runner.py` | neu, Skripttests mit Attrappen. |

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `scripts/imac_runner.sh` | Skript | `status`, `install`, hier um `clean` erweitert (nutzt dessen `DEVELOPER_DIR`) |
| `.github/workflows/testflight.yml` | Workflow | Jobs `upload`, `upload-mac`, Platz-Wächter (10 GiB, unverändert) |
| `xcrun simctl` | Werkzeug | `delete unavailable`, ohne sudo |
| `tmutil` | Werkzeug | `listlocalsnapshotdates /`, `latestbackup`, nur lesend |
| `scripts/test_ci_job_keychain.py` | Test | Stilmuster für Skripttests mit Attrappen im PATH |
| `scripts/run_script_tests.py` | Werkzeug | führt jedes `scripts/test_*.py` aus |
| `henemm/henemm-infra#577` | Issue | Behebung der stockenden Time-Machine-Sicherung (Schwankung) |

## Scope

### Affected Files

| File | Change Type | Description |
|------|-------------|-------------|
| `scripts/imac_runner.sh` | MODIFY | `clean`, erweiterter `status` (~60 LoC) |
| `.github/workflows/testflight.yml` | MODIFY | zwei Schritte „Clean throwaway data“ (~10 LoC) |
| `docs/reference/testflight.md` | MODIFY | Runner-Abschnitt (~20 Zeilen) |
| `scripts/test_imac_runner.py` | CREATE | Tests (~80 LoC) |

### Estimated Changes

- Files: 4 (kein App-Code; die Grenze 4–5 Dateien / ±250 LoC gilt nur für App-Code)
- LoC: ungefähr +170

## Out of Scope

- Time Machine selbst (Einstellungen, Ziel, Schnappschüsse): `henemm-infra#577`; nie `tmutil delete*` oder `thinlocalsnapshots`.
- Simulator-Laufzeiten (`simctl runtime delete`), DerivedData, Caches, Papierkorb, `go-build`, private Ordner.
- Schwelle des Platz-Wächters (bleibt 10 GiB), Alternativen B, C, D.

## Implementation Details

- **`clean [--device-support]`:** ruft immer `xcrun simctl delete unavailable` mit dem `DEVELOPER_DIR` des Skripts. Mit
  `--device-support` zusätzlich Unterordner erster Ebene von `$HOME/Library/Developer/Xcode/iOS DeviceSupport` und
  `watchOS DeviceSupport`, deren mtime älter als 90 Tage ist (nur diese beiden Ordner, Pfade mit Leerzeichen sicher
  gequotet, keine Symlink-Verfolgung). Ausgabe: freier Platz vorher und nachher in GiB, je gelöschtem Ordner eine Zeile.
  Ein Fehler von `simctl` bricht nicht ab, er wird mit Meldung ausgegeben und das Skript macht weiter; kein stilles
  `|| true`. Unbekannte Argumente brechen mit Meldung ab.
- **`status`:** zusätzlich Anzahl lokaler Time-Machine-Schnappschüsse (`tmutil listlocalsnapshotdates /`, Köpfzeile nicht
  mitgezählt) und letzte abgeschlossene Sicherung (`tmutil latestbackup`; Fehler oder leere Ausgabe ergibt „unbekannt“).
  Nur lesend, als Frühwarnung.
- **Workflow:** in beiden Jobs vor dem Schritt „Free disk on the self-hosted runner“ ein Schritt mit der Bedingung
  „nur self-hosted“ (dieselbe Bedingung wie der Wächter), der `scripts/imac_runner.sh clean` ohne `--device-support`
  aufruft. Der Wächter bleibt unverändert und entscheidet danach.
- **Nie angefasst:** Simulator-Laufzeiten, Schnappschüsse, DerivedData, Caches, Papierkorb, alles außerhalb der genannten Pfade.

## Test Plan

### Automated Tests (TDD RED)

In `scripts/test_imac_runner.py` (unittest, Muster `scripts/test_ci_job_keychain.py`): Attrappen für `xcrun` und `tmutil`
im PATH, temporäres `HOME`, Aufrufprotokoll in einer Datei.

- [ ] **Test 1** `test_clean_deletes_unavailable_simulators`: GIVEN Attrappe `xcrun`, WHEN `clean`, THEN genau ein Aufruf
  `simctl delete unavailable`, Exit 0, Ausgabe nennt Platz vorher und nachher.
- [ ] **Test 2** `test_clean_without_flag_keeps_device_support`: GIVEN alte Ordner unter beiden DeviceSupport-Pfaden, WHEN
  `clean` ohne Flag, THEN alle Ordner bestehen weiter.
- [ ] **Test 3** `test_clean_with_flag_removes_only_old_subfolders`: GIVEN je ein Ordner 120 Tage und 10 Tage alt unter
  `iOS DeviceSupport` und `watchOS DeviceSupport` plus ein alter Ordner in `Library/Developer/Xcode/DerivedData` und eine
  alte Datei direkt im DeviceSupport-Ordner, WHEN `clean --device-support`, THEN nur die beiden alten Unterordner sind weg,
  junge, DerivedData und die Datei bleiben, je gelöschtem Ordner eine Ausgabezeile.
- [ ] **Test 4** `test_clean_handles_spaces_in_paths`: GIVEN `HOME` mit Leerzeichen, WHEN `clean --device-support`, THEN der
  alte Ordner ist weg, der Lauf endet mit Exit 0.
- [ ] **Test 5** `test_clean_continues_when_simctl_fails`: GIVEN `xcrun` mit Exit 1, WHEN `clean --device-support`, THEN
  Meldung zum Fehler in der Ausgabe und die DeviceSupport-Bereinigung läuft trotzdem.
- [ ] **Test 6** `test_status_shows_snapshots_and_latest_backup`: GIVEN `tmutil` liefert 3 Schnappschussdaten und ein
  Sicherungsdatum, WHEN `status`, THEN Ausgabe nennt 3 Schnappschüsse und das Datum; GIVEN `latestbackup` mit Fehler, THEN
  „unbekannt“.
- [ ] **Test 7** `test_workflow_cleans_before_disk_guard_in_both_jobs`: GIVEN `testflight.yml`, WHEN geparst, THEN in `upload`
  und `upload-mac` steht der Schritt mit `imac_runner.sh clean` (ohne `--device-support`) vor „Free disk on the self-hosted
  runner“ und trägt die Bedingung „nur self-hosted“.

Keine UI-Tests: kein Produktcode und keine Oberfläche berührt.

## Acceptance Criteria

- **AC-1:** `imac_runner.sh clean` führt `xcrun simctl delete unavailable` aus, gibt freien Platz vorher und nachher aus und
  bricht bei einem `simctl`-Fehler nicht ab, sondern meldet ihn (Tests 1, 5).
- **AC-2:** `clean` ohne Flag lässt jeden DeviceSupport-Ordner stehen; `clean --device-support` löscht nur Unterordner erster
  Ebene von `iOS DeviceSupport` und `watchOS DeviceSupport` mit mtime über 90 Tage, je Ordner eine Ausgabezeile, auch bei
  Leerzeichen im Pfad (Tests 2, 3, 4).
- **AC-3:** `clean` berührt nie Simulator-Laufzeiten, Schnappschüsse, DerivedData, Caches, Papierkorb oder Pfade außerhalb der
  beiden DeviceSupport-Ordner (Test 3, Kontrollordner bleiben).
- **AC-4:** `status` zeigt die Zahl lokaler Time-Machine-Schnappschüsse und die letzte abgeschlossene Sicherung, bei Fehler
  „unbekannt“ (Test 6).
- **AC-5:** In `upload` und `upload-mac` läuft `clean` (ohne `--device-support`) nur auf self-hosted vor dem unverändert
  gebliebenen 10-GiB-Wächter (Test 7).
- **AC-6:** `docs/reference/testflight.md` beschreibt Aufräumen, den Schnappschuss-Befund und verweist auf `henemm-infra#577`.
- **AC-7:** Alle Skripttests grün über `scripts/run_script_tests.py`, einschließlich der bestehenden Tests zu `testflight.yml`.

## Definition of Done

- [ ] AC-1 bis AC-7 grün.

Abnahme im Betrieb (Phase 7, bewusst keine ACs, weil das QA-Gate keinen Aufschub kennt):

- [ ] **Beleg A:** einmal von Hand `ssh imac bash -s -- clean --device-support < scripts/imac_runner.sh`; Platz vorher und
  nachher belegt (Erwartung mindestens 20 GiB Zugewinn, Ziel mehr als 25 GiB frei).
- [ ] **Beleg B:** TestFlight-Lauf ohne Eingabe `runner` grün auf dem iMac (alle Jobs `success`, iOS und macOS `VALID`,
  „Was testen“ gesetzt), freier Platz vor dem Wächter im Log.

Ehrlicher Vorbehalt: Stockt Time Machine weiter, gilt „dauerhaft mehr als 25 GiB“ nur zusammen mit `henemm-infra#577`; das
bleibt in #1039 offen benannt (Schwankung durch Schnappschüsse etwa 15 GiB). Henning bekommt keine Testpunkte, weil er nichts
Sichtbares ändert oder bedient; sein Sicherungsthema geht als Befund an ihn.

## Abnahme

Stufe 1 (Skripttests), dann Beleg A und B im Betrieb. Kein Simulator- oder Gerätelauf, weil kein App-Code berührt ist.
„Kein Pfad der Geräteliste berührt.“

## Risiken

- **Zu viel gelöscht:** begrenzt durch feste Pfade, nur Unterordner erster Ebene, 90-Tage-Grenze; DeviceSupport entsteht beim
  Anschließen eines Geräts neu (Gerätearbeit läuft am MacBook Pro). Der Job löscht ohne Flag nie DeviceSupport.
- **Simulatorgeräte anderer Sitzungen:** `delete unavailable` trifft nur Geräte ohne installierte Laufzeit, die nicht
  startbar sind.
- **Schwankung bleibt:** solange Time Machine stockt, halten Schnappschüsse Platz fest; Frühwarnung über `status`, Behebung in
  `henemm-infra#577`.
- **`tmutil` ohne Berechtigung:** Fehler wird zu „unbekannt“, `status` bricht nicht ab.

## Offene Fragen

Keine für den PO (Werkzeugentscheidung). Der Time-Machine-Befund wird Henning ohne Aufgabe mitgeteilt.

## Changelog

- 2026-12-02: erstellt nach lesender Ursachenanalyse (Schnappschüsse bei stockender Time-Machine-Sicherung, niedrige Grundlinie).
