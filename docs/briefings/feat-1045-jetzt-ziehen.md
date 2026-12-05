---
spec_file: docs/specs/feat-1042-s2-jetzt-ziehen.md
spec_sha256: c7d5d426e4fd880fdcd13a783d46f3d4379b0b29a0a69281b23f92c2166092dd
spec_frozen_sha256: f23b0122193f2ac8f1b13c58706f1b9cd2481ffe3363d97d8a8b707508e5dded
---

# PO-Briefing: feat-1045-jetzt-ziehen

- **Spec:** docs/specs/feat-1042-s2-jetzt-ziehen.md
- **Issue:** #1045
- **Erstellt:** 2026-12-05

## Was gebaut wird

Auf iPhone und iPad lassen sich Aufgaben in „Jetzt“ lang halten, verschieben und bleiben dort stehen.

## Definition of Done

Im Simulator bleibt eine gezogene Aufgabe an ihrem Platz, Aufgaben mit Uhrzeit und das Knäuel bleiben fest, die Zahl über „Jetzt“ bleibt gleich.

## Wie geprüft wird

Rechentests und Simulator-Zieh-Test belegen Reihenfolge und Trennlinien auf dem iPhone; das breite iPad ist nur per Bildbelege gezeigt, der Mac gar nicht.

## Kritische Anmerkungen

- Breites iPad hat keinen automatischen Test, nur Bildbelege; Fehler dort fielen erst beim Ansehen auf.
- Langes Drücken öffnet in „Jetzt“ auf iPhone und iPad kein Menü mehr (bereits entschieden).
- Mac-Ziehen entfällt hier und kommt mit #1047; der Mac bleibt wie bisher.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
