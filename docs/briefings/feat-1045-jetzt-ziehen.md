---
spec_file: docs/specs/feat-1042-s2-jetzt-ziehen.md
spec_sha256: 0cd0605f61bbe9edc94ef0bd1e1eefac5648e16855d1dfcd2763088f8199b47a
spec_frozen_sha256: 512a077bbbc7cc67e3987ebf9995662ce0f9a858f7cec31810e3d1fd1f430bf3
---

# PO-Briefing: feat-1045-jetzt-ziehen

- **Spec:** docs/specs/feat-1042-s2-jetzt-ziehen.md
- **Issue:** #1045
- **Erstellt:** 2026-12-05

## Was gebaut wird

In „Jetzt“ lässt sich eine freie Aufgabe lange halten und an eine andere Stelle ziehen, wo sie bleibt.

## Definition of Done

Im Simulator bleibt eine gezogene Zeile an der Ablage, Zeilen mit Uhrzeit und Knäuel bleiben fest, alle Trennlinien stehen, kein Menü beim langen Drücken.

## Wie geprüft wird

Unit-Tests und Simulator-Tests belegen Reihenfolge, Trennlinien und Menüverzicht; Mac-Ziehen prüft nur die CI, nicht Hennings Geräte.

## Kritische Anmerkungen

- Beim Ablegen schreibt die App bei Bedarf auch die Reihenfolge nicht gezogener Zeilen; am 2026-12-05 vom PO gebilligt.
- Auf iPhone und iPad entfällt in „Jetzt“ das Menü beim langen Drücken; der Mac behält es (PO-Entscheidung).

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
