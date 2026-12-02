---
spec_file: docs/specs/ci/chore-1039-imac-speicher.md
spec_sha256: 529f890d3cdff61bfc48fc78104d26c449b7ffeb1541aba899fb02edc99e8846
spec_frozen_sha256: 2286b7d57f84420f764535eade744ee0fe6643e91594264b833a73b4c9e87d09
---

# PO-Briefing: chore-1039-imac-speicher

- **Spec:** docs/specs/ci/chore-1039-imac-speicher.md
- **Issue:** #1039
- **Erstellt:** 2026-12-02

## Was gebaut wird

Der iMac räumt vor jedem TestFlight-Bau nachweislich unnötige Simulator-Reste weg, damit der Bau-Rechner nicht an Platzmangel abbricht.

## Definition of Done

Einmaliges Aufräumen gibt mindestens 20 GB frei, und ein TestFlight-Lauf ohne Ausweichrechner endet grün auf dem iMac.

## Wie geprüft wird

Skripttests mit Attrappen belegen Aufräumregeln und Reihenfolge im Ablauf; ob der Platz dauerhaft über 25 GB bleibt, belegen sie nicht.

## Kritische Anmerkungen

- Dein Auftrag „dauerhaft über 25 GB“ ist nicht garantiert: Die stockende Time-Machine-Sicherung bindet etwa 15 GB und wird separat behoben.
- Alte Gerätedaten (über 90 Tage) werden nur bei der einmaligen Handaufräumung gelöscht, nicht automatisch; sie entstehen beim Anschließen neu.
- Abnahme im Betrieb (Handlauf, TestFlight-Lauf) steht nur in der Definition of Done, nicht als geprüftes Kriterium.

## Freigabe-Frage

Genügt dir ein Gewinn von etwa 20 GB jetzt, obwohl „dauerhaft über 25 GB“ erst nach Reparatur der Time-Machine-Sicherung sicher gilt?

## Ampel

Ampel: rot
