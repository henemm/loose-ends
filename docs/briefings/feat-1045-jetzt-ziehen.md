---
spec_file: docs/specs/feat-1042-s2-jetzt-ziehen.md
spec_sha256: bc30bfcb6a902cebff8c66dd81a870db1942cfd28f878720360549b4579089de
spec_frozen_sha256: f8649519a81fa31e7118d7ac9872d0db5c81876e7a3820fed16e18030ed7fb84
---

# PO-Briefing: feat-1045-jetzt-ziehen

- **Spec:** docs/specs/feat-1042-s2-jetzt-ziehen.md
- **Issue:** #1045
- **Erstellt:** 2026-12-05

## Was gebaut wird

In „Jetzt“ lassen sich Aufgaben ohne Uhrzeit per langem Drücken verschieben und bleiben dort stehen.

## Definition of Done

Im Simulator lässt sich eine Aufgabe ohne Uhrzeit an eine andere Stelle ziehen und bleibt; Aufgaben mit Uhrzeit und das Knäuel bleiben fest.

## Wie geprüft wird

Automatische Tests prüfen die Ablage-Logik und das Ziehen auf dem iPhone-Simulator; Mac-Ziehen ist nicht automatisch geprüft.

## Kritische Anmerkungen

- Abweichung vom Ticket: Beim Ablegen werden auch Aufgaben darüber neu nummeriert, nicht nur die gezogene; für dich unsichtbar.
- Ob langes Drücken neben dem Kontextmenü zieht, ist unbelegt; wird zuerst im Simulator geprüft, sonst Umbau und Aufteilung.
- Vor dem nächsten TestFlight-Bau braucht es einmal deine Anmeldung in der CloudKit-Konsole.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
