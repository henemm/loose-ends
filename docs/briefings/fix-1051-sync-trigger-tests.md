---
spec_file: docs/specs/fast/fix-1051-sync-trigger-tests.md
spec_sha256: a3f45fe76b34c46bbde05ccf9a07cf9472e113c9addbd2545f6c75b3d1ef3341
spec_frozen_sha256: 7f95cd1492cd81b2c555558db69acdc1f8e1dbe8b86a45ec44ac86f07796469b
---

# PO-Briefing: fix-1051-sync-trigger-tests

- **Spec:** docs/specs/fast/fix-1051-sync-trigger-tests.md
- **Issue:** #1051
- **Erstellt:** 2026-12-12

## Was gebaut wird

Die Tests zum automatischen Senden und Abholen werden gegen fremde Systemmeldungen und Zeitschwankungen abgeschottet, damit sie nicht mehr zufällig rot werden.

## Definition of Done

Die Testklasse läuft 20-mal hintereinander grün, auch unter künstlicher Rechnerlast, der volle Unit-Lauf ist grün, und die andere Sitzung ist benachrichtigt.

## Wie geprüft wird

Wiederholungsläufe im Simulator unter Last weisen Stabilität nach; das Verhalten in der App wird nicht von Hand geprüft.

## Kritische Anmerkungen

- Kleine Änderung am App-Code (zwei zusätzliche Einstellmöglichkeiten, Vorgabewerte unverändert); das Ticket verlangte nur Testanpassungen. Verhalten bleibt gleich.
- Der Test mit echtem Speichern am Standardkanal prüft nur positiv, nicht "kein Abholen durch Speichern".

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
