# PO-Briefing: spike-839-xcode-cloud

- **Spec:** docs/specs/ci/ci-839-testflight-imac-runner.md
- **Issue:** #839
- **Erstellt:** 2026-12-02

## Was gebaut wird

Der TestFlight-Bau läuft auf dem eigenen iMac statt in GitHubs Warteschlange und startet ohne lange Wartezeit.

## Definition of Done

Ein echter TestFlight-Lauf erreicht für iOS und Mac den Status gültig, mit höchstens zwei Minuten Wartezeit je Arbeitsschritt.

## Wie geprüft wird

Skripttests belegen Runner-Wahl, Xcode-Prüfung und Aufräumen; die tatsächliche Zeitersparnis zeigt erst der echte Lauf nach dem Merge.

## Kritische Anmerkungen

- Die Zeitersparnis, Kern des Tickets, ist nur als Messbeleg nach dem Merge geprüft, nicht als Test.
- Der iMac hat nur 14 GiB frei; bei knappem Platz bricht der Lauf ab, Rückfall ist GitHub.
- Zusätzlich ändert die Spec eine GitHub-Sicherheitseinstellung für Fremd-PRs und baut mit Xcode 27.2 statt 27.0.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
