---
spec_file: docs/specs/bugfix/fix-918-mac-field-kept.md
spec_sha256: 1f4f00f50ded6b54bb775ede339c3905a9dc05c0e80670e10b1c3e666e206314
spec_frozen_sha256: aec4bfad85a38d973ea9303731befd9b4cd7cdcc9c7f339ad8efb04da10c975e
---

# PO-Briefing: fix-918-mac-field-kept

- **Spec:** docs/specs/bugfix/fix-918-mac-field-kept.md
- **Issue:** #918
- **Erstellt:** 2026-11-29

## Was gebaut wird

Der automatische Mac-Test erfasst Aufgaben nun zuverlässiger, weil er Eingabetaste und Text getrennt sendet.

## Definition of Done

Der Mac-Testlauf ist in mehreren Wiederholungen ohne den Fehler „Field kept Einkaufen“ grün, und die App selbst bleibt unverändert.

## Wie geprüft wird

Wiederholte Testläufe auf dem Mac-Testrechner der CI zeigen eine deutlich niedrigere Fehlerrate, beweisen aber keine Fehlerfreiheit.

## Kritische Anmerkungen

- Der Fehler trat zuvor nur bei 1 von 84 Läufen auf; „mehrere grüne Läufe“ kann Besserung daher kaum belegen.
- Ein Produktfehler ist nicht ausgeschlossen, nur nicht belegt; die Spec ändert bewusst keinen App-Code.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
