---
spec_file: docs/specs/fix-972-fields-smoke-v2.md
spec_sha256: c3c91300c508d95f704ef130c729af6b535175088e11759f029386e77108ac81
spec_frozen_sha256: 47b4453dbb756f72db609671c1fba3eb7221045288a7b166a5dec33f0b871ee0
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

- Das Issue selbst war nicht lesbar; geprüft wurde gegen die Angaben in der Spec.
- Gleiches Warte-Muster steckt in zwei weiteren Tests; sie bleiben ungeändert und werden nur als Notiz vermerkt.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
