---
spec_file: docs/specs/feat-1042-s1-jetzt-reihenfolge.md
spec_sha256: 6f18e85d72f2013936a6689fb13ad30d4e44888c4f6ec2ee92dcf211df86cdcd
spec_frozen_sha256: 8ad2a84147c2354cfc2270c852ec5c76cf561eeb709959093957f8f6ee5ec6c6
---

# PO-Briefing: feat-1042-jetzt-sortierbar

- **Spec:** docs/specs/feat-1042-s1-jetzt-reihenfolge.md
- **Issue:** #1044
- **Erstellt:** 2026-12-05

## Was gebaut wird

„Jetzt“ ordnet Termine mit Uhrzeit fest in Zeitfolge und lässt Platz für frei platzierte Aufgaben dazwischen; Ziehen folgt später.

## Definition of Done

Termine mit Uhrzeit stehen vorn in Zeitfolge, alle anderen Aufgaben danach, Zahl und Menge unverändert, im Simulator gezeigt.

## Wie geprüft wird

Automatische Tests prüfen Reihenfolge, Zahl und Löschen des Platzes; der Simulator zeigt die Standardfolge, das Ziehen selbst bleibt ungeprüft.

## Kritische Anmerkungen

- Claude sieht „Jetzt“ bis zum Folgeschnitt in alter Reihenfolge, die App in neuer; die Spec hält das ausdrücklich fest.
- Schon ohne Verschieben rücken Termine mit Uhrzeit vor Aufgaben „heute ohne Uhrzeit“ und ändern die ersten fünf Zeilen.
- Der Simulatortest springt nach 23:45 Uhr ab und prüft dann nichts.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
