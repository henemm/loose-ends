---
spec_file: docs/specs/feat-1042-s1-jetzt-reihenfolge.md
spec_sha256: 2c7bd9de8b159287829f2f06cd8565a7a9b4db6a49dc9d104b43f4450f08c6a2
spec_frozen_sha256: f961b2bc7a337432550ece8cef2e7fb2f4bf1caa3b33f03628627b66219a72de
---

# PO-Briefing: feat-1042-jetzt-sortierbar

- **Spec:** docs/specs/feat-1042-s1-jetzt-reihenfolge.md
- **Issue:** #1044
- **Erstellt:** 2026-12-05

## Was gebaut wird

„Jetzt“ ordnet Termine mit Uhrzeit fest in Zeitfolge und lässt Platz für frei einsortierte Aufgaben.

## Definition of Done

Termine mit Uhrzeit stehen vorn, ein gesetzter Platz sortiert dazwischen, die Zahl bleibt gleich, im Simulator belegt.

## Wie geprüft wird

Tests prüfen Folge, Zahl und Löschen des Platzes; der Simulator-Test läuft mit fester Uhr zu jeder Tageszeit; Ziehen ist nicht dabei.

## Kritische Anmerkungen

- Die Standardfolge ändert sich sofort sichtbar: Termine mit Uhrzeit rücken vor Tagesaufgaben ohne Uhrzeit, auch auf Uhr und Widget.
- Claude liest „Jetzt“ bis zum Schnitt S3 in der alten Folge, die App zeigt die neue; Spec nimmt das bewusst hin.
- Doku-Anpassungen haben keinen Test, nur Durchsicht.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
