---
spec_file: docs/specs/feat-1064-s2-loose-ends-ziehen.md
spec_sha256: 7f50803039bdc9b12a3f8579d8effd08ca321e8390d8e990ce6a6c076743ecdc
spec_frozen_sha256: 220d63a88ccc26237a311a0834a880a8fef8d3f709131424d2f68d6957406b22
---

# PO-Briefing: feat-1066-loose-ends-ziehen

- **Spec:** docs/specs/feat-1064-s2-loose-ends-ziehen.md
- **Issue:** #1066
- **Erstellt:** 2026-12-12

## Was gebaut wird

Auf iPhone und iPad lässt sich in „Loose ends“ unter „Kein Datum“ eine Zeile halten, ziehen und bleibt dort.

## Definition of Done

Im Simulator wird eine Zeile unter „Kein Datum“ gezogen, bleibt nach Neuaufbau dort, öffnet kein Menü, und das neue Feld liegt in Production.

## Wie geprüft wird

Automatische Tests belegen Reihenfolge, fehlende Revision und echtes Ziehen im Simulator; Mac und geparkte Zeilen sind nur per Bau- und Quelltext-Prüfung abgesichert.

## Kritische Anmerkungen

- Geparkte Zeilen und Mac haben keinen eigenen Test, nur Mac-Bau und Quelltext-Prüfung.
- Zusätzlich gebündelt: CloudKit-Production-Deploy des neuen Felds; Henning muss sich dafür einmal anmelden.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
