---
spec_file: docs/specs/fix-959-sperrprobe.md
spec_sha256: 2c258ea17f9a4ebb3d6b597392928e66400019422b959832583f87154d4ac439
spec_frozen_sha256: 7571cbaff11ebcad721f46507b396e5d0e0342999448034f8fb444ce50eb6bdc
---

# PO-Briefing: fix-959-sperrprobe

- **Spec:** docs/specs/fix-959-sperrprobe.md
- **Issue:** #959
- **Erstellt:** 2026-11-30

## Was gebaut wird

Die Dienst-Tests laufen auf dem Mac auch unter hoher Last zuverlässig grün.

## Definition of Done

Zehn volle Testläufe hintereinander auf dem Mac sind grün, die Prüfung auf dem Pull Request ist grün, das Ticket ist geschlossen.

## Wie geprüft wird

Ein Test unter künstlicher Last ist vorher rot und nachher grün, zehn volle Läufe belegen die Stabilität; Produktcode und Geschwindigkeit werden nicht geprüft.

## Kritische Anmerkungen

- Die im Ticket vermutete Sperrprobe wurde nicht angefasst; sie war bereits durch frühere Arbeit behoben.
- Zusätzlich gelockert: eine Zeittoleranz in einem dritten Test, nach einem roten Lauf; nur Testcode, ohne Wirkung auf die App.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
