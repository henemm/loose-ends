---
spec_file: docs/specs/feat-1053-mac-naechstes-ziehen.md
spec_sha256: 8fcc6cdf18c86be4bcde0a744a2776d0745a132412912ece6bca0ec357fbd706
spec_frozen_sha256: bdf79d67230d989897d1bbaa87bdb9249c570469102e15e0cafda3ec22ec17a0
---

# PO-Briefing: feat-1053-mac-naechstes-ziehen

- **Spec:** docs/specs/feat-1053-mac-naechstes-ziehen.md
- **Issue:** #1053
- **Erstellt:** 2026-12-11

## Was gebaut wird

Auf dem Mac lassen sich Zeilen in „Als Nächstes“ mit der Maus an einen anderen Platz ziehen.

## Definition of Done

Der Mac-Test in der CI zeigt gezogene Zeilen in neuer Reihenfolge; Klick öffnet weiterhin die Aufgabe, die Tasten verhalten sich wie bisher.

## Wie geprüft wird

Automatische Mac-Tests in der CI prüfen Ziehen, Klicken, Listenwechsel und Tasten; Wischen, Kontextmenü und VoiceOver-Vorlesen werden nur per Codevergleich geprüft.

## Kritische Anmerkungen

- Die Ursache (Link fängt den Mausdruck) ist nur eine Annahme; bleibt der Ziehtest rot, wird die Analyse neu geöffnet.
- Zusatz ohne Anforderung: ein Zufallstest für die Reihenfolgeregel, nur als Absicherung, ohne Folge für den PO.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
