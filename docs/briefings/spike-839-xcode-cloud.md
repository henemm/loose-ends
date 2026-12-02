---
spec_file: docs/specs/ci/ci-839-testflight-imac-runner.md
spec_sha256: c81a256244523dcf83669aecb3dd791f4fd7da6918ae8044139e55cd0748d7b1
spec_frozen_sha256: 878472089813d6c93468675418573b00d78282612cdbf755569404419eaa6dd2
---

# PO-Briefing: spike-839-xcode-cloud

- **Spec:** docs/specs/ci/ci-839-testflight-imac-runner.md
- **Issue:** #839
- **Erstellt:** 2026-12-02

## Was gebaut wird

TestFlight-Bau läuft auf dem eigenen iMac statt in GitHubs Warteschlange, damit er zuverlässig in etwa 25 Minuten fertig ist.

## Definition of Done

Ein TestFlight-Lauf ohne Eingabe läuft auf dem iMac, wartet höchstens 2 Minuten auf Start und liefert gültige iOS- und Mac-Builds.

## Wie geprüft wird

Skripttests belegen Runner-Wahl, Xcode-Versionsprüfung und Aufräumen; ob der Bau auf dem iMac wirklich schneller läuft, zeigt erst der Lauf nach dem Merge.

## Kritische Anmerkungen

- Issue-Text nicht geprüft, nur Kontextdokument; Xcode-Cloud-Probelauf entfällt laut PO-Entscheidung 2.12. (nicht verifiziert).
- Geschwindigkeitsgewinn ist durch Tests nicht belegt; Nachweis steht als Beleg A bis C erst nach Merge aus.
- Der iMac wird rund 25 Minuten je Bau belastet; vom PO bereits angenommen.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
