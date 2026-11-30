---
spec_file: docs/specs/bugfix/fix-1014-alter-wiederkehrend.md
spec_sha256: ff6c000bf7e49c17b501e6b66ee493a01654e594d2f315a320f6f0849845fb4d
spec_frozen_sha256: 2ea599454e0b192a5433f825e6d4e698c80cfad7d4f7d3335ab5b2149e90e793
---

# PO-Briefing: fix-1014-alter-wiederkehrend

- **Spec:** docs/specs/bugfix/fix-1014-alter-wiederkehrend.md
- **Issue:** #1014
- **Erstellt:** 2026-11-30

## Was gebaut wird

Wiederkehrende Aufgaben zählen ihr Alter und ihre Verschiebungen ab der letzten Wiederkehr, nicht ab Anlage oder Abhaken.

## Definition of Done

Eine gerade wiedergekehrte Aufgabe fehlt in „Alt“, im Satz „liegen schon lange“ und vorn in der Morgen-Erinnerung; der Verschiebe-Zähler zählt nur die laufende Runde.

## Wie geprüft wird

Automatische Tests und ein Simulator-Durchlauf belegen die Regeln für jede Anforderung; auf echten Geräten wird nicht geprüft.

## Kritische Anmerkungen

- Die Spec kippt bewusst die frühere Festlegung „offen seit dem letzten Erledigen“ aus #701.
- „Am längsten offen“ in der Erinnerung war laut Anfrage unsicher; die Spec ändert sie vorsorglich mit.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
