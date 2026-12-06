---
spec_file: docs/specs/bugfix/fix-1050-ziehtest-stabil.md
spec_sha256: 084f6dbc551a3b962b1128cc5bd6e822c88b66e0c09cbbfde0b7c43887117206
spec_frozen_sha256: afa3e3e6ae7ea49672a23671235c351ea1361babfbaf68b9b0b04ae710469283
---

# PO-Briefing: fix-1050-ziehtest-stabil

- **Spec:** docs/specs/bugfix/fix-1050-ziehtest-stabil.md
- **Issue:** #1050
- **Erstellt:** 2026-12-06

## Was gebaut wird

Der automatische Test fürs Verschieben von Aufgaben in „Jetzt“ fällt auf langsamen Prüfrechnern nicht mehr zufällig aus.

## Definition of Done

Bei mindestens 20 Wiederholungen je Verschiebetest gibt es null Ausfälle, belegt mit Zahlen vorher und nachher, ohne abgeschwächte Prüfung.

## Wie geprüft wird

Wiederholungsläufe messen die Ausfallrate vorher und nachher; die App selbst bleibt unverändert und wird nicht neu getestet.

## Kritische Anmerkungen

- Ausfall vorher muss erst nachgestellt werden; gelingt das nicht, bleibt die Ursache nur am Fehllauf belegt, Fix läuft trotzdem.
- Zusätzlich entstehen ein Mess-Workflow und Auswerteskript, die das Ticket nicht verlangt hat; kein App-Code betroffen.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
