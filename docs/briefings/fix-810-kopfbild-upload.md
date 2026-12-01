---
spec_file: docs/specs/fix-810-kopfbild-upload.md
spec_sha256: 81deae2cb222e40be5950828c7372a5db1ec18c889edb1dce3ef611463f87f47
spec_frozen_sha256: 428dd18166c17db0465b82958c7c175e8bbcd60526406a8fff97ac07f5181dbb
---

# PO-Briefing: fix-810-kopfbild-upload

- **Spec:** docs/specs/fix-810-kopfbild-upload.md
- **Issue:** #810
- **Erstellt:** 2026-12-01

## Was gebaut wird

Ein abgebrochener Bild-Upload zum App Store heilt beim nächsten Lauf von selbst, und eine fehlende Kategorie wird klar gemeldet.

## Definition of Done

Ein Wiederholungslauf nach Abbruch endet mit allen Bildern bereit, oder mit einer Fehlermeldung, die Bildname und Zustand nennt.

## Wie geprüft wird

Automatische Tests gegen eine Apple-Attrappe belegen jede Anforderung; ein echter Lauf gegen Apple gehört nicht zur Abnahme.

## Kritische Anmerkungen

- Abweichung: Ticket verlangt Bytes und Abschluss nachholen; Spec löscht die halbfertige Reservierung bei Apple und legt neu an.
- Zusatz: erstmals ein Löschen bei Apple, bisher galt „löscht nie“; auch das zweite Skript (Store-Bilder) wird mitgeändert.

## Freigabe-Frage

Darf das Skript ausnahmsweise unfertige Bild-Reservierungen bei Apple löschen und neu anlegen, statt sie fortzusetzen?

## Ampel

Ampel: rot
