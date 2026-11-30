---
spec_file: docs/specs/fix-1022-kalenderzeile.md
spec_sha256: be4d9a6f3e87c10dec4736abb2da6d4200267fa4ae3d2a566a40cb0625338d0c
spec_frozen_sha256: 6da21febdeafe24b868917c8b4b59be463d887362b7bd42cab4b1239f18a368c
---

# PO-Briefing: fix-1022-kalenderzeile

- **Spec:** docs/specs/fix-1022-kalenderzeile.md
- **Issue:** #1022
- **Erstellt:** 2026-11-30

## Was gebaut wird

Nach einem fehlgeschlagenen Kalenderabgleich kehrt die Kalenderzeile der Aufgabe von selbst zurück, ohne erneutes Speichern.

## Definition of Done

Bei künstlich ausgelöstem Abgleichfehler erscheint die Kalenderzeile nach wenigen Sekunden wieder, genau einmal, und alle Tests sind grün.

## Wie geprüft wird

Unit-Tests prüfen die Wiederholungsregeln, ein Oberflächentest den künstlichen Fehler, ein Skript-Test die Log-Sammlung; echte Fehlerursache und Log-Inhalt bleiben ungetestet.

## Kritische Anmerkungen

- Ticket-Ziel „Ursache mit Log belegt“ entfällt, Ursache nicht mehr belegbar; nur künftige Log-Sammlung. Du hast das nicht entschieden.
- Dass das Log Fehlerart und Code nennt, hat keinen Test.

## Freigabe-Frage

Genügt es, dass die Ursache unbelegt bleibt und erst beim nächsten Auftreten über die neue Aufzeichnung geklärt wird?

## Ampel

Ampel: rot
