---
spec_file: docs/specs/fix-972-fields-smoke-v2.md
spec_sha256: d78049186b0d3c19c18b0111725375e8b61df9380a22f9f34c9507ab3e887ef9
spec_frozen_sha256: d699a4a50b947ec3642643abc725d2e9fddbfd585bcde23fae9f8404766436a5
---

# PO-Briefing: fix-972-fields-smoke-v2

- **Spec:** docs/specs/fix-972-fields-smoke-v2.md
- **Issue:** #972
- **Erstellt:** 2026-11-28

## Was gebaut wird

Ein automatischer Test der Feldauswahl scheitert nicht mehr zufällig, wenn die Testumgebung kurz hängt; die App bleibt unverändert.

## Definition of Done

Der Test läuft zehnmal hintereinander grün, die Prüfung auf dem Pull Request ist grün, und in den nächsten fünf Hauptläufen scheitert er nicht.

## Wie geprüft wird

Drei Schutztests mit simulierter Uhr belegen Warten, Bestehen und echtes Scheitern; ob es in der CI dauerhaft hält, zeigen nur kommende Läufe.

## Kritische Anmerkungen

- Das Issue selbst war nicht lesbar; geprüft wurde gegen das Kontext-Dokument zur Wiederaufnahme.
- Gleiches Warte-Muster steckt in zwei weiteren Tests; sie bleiben ungeändert und werden nur als Notiz vermerkt.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
