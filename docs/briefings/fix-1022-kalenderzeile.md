---
spec_file: docs/specs/fix-1022-kalenderzeile.md
spec_sha256: dfe875093272e31eb43f97afee2161d02a4f86b609989ef4dfec83d224e3ef54
spec_frozen_sha256: af4542702f4bcb96739c6e99f10c934dea86b56ae9b4c85d6630d994f305e07d
---

# PO-Briefing: fix-1022-kalenderzeile

- **Spec:** docs/specs/fix-1022-kalenderzeile.md
- **Issue:** #1022
- **Erstellt:** 2026-11-30

## Was gebaut wird

Nach einem einmal fehlgeschlagenen Kalenderabgleich kehrt die Kalenderzeile in der Aufgabe von selbst zurück, ohne erneutes Speichern.

## Definition of Done

Bei künstlich ausgelöstem Abgleichfehler erscheint die Kalenderzeile nach wenigen Sekunden wieder, genau einmal, und alle Tests sind grün.

## Wie geprüft wird

Unit-Tests prüfen die Wiederholungsregeln, ein Oberflächentest den künstlichen Fehler; die echte Fehlerursache und die Fehleraufzeichnung sind nicht getestet.

## Kritische Anmerkungen

- Ticket-Ziel „Ursache mit Log belegt“ entfällt: Ursache nicht mehr belegbar, nur künftige Sammlung der Fehleraufzeichnung in den automatischen Testläufen.
- Anforderung Fehleraufzeichnung samt Sammlung in den Testläufen hat keinen eigenen Test, nur eine Sichtprüfung im Testlauf.

## Freigabe-Frage

Genügt es, dass die Ursache vorerst unbelegt bleibt und erst beim nächsten Auftreten über die neue Aufzeichnung geklärt wird?

## Ampel

Ampel: rot
