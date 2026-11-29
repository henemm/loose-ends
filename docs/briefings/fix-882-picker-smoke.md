---
spec_file: docs/specs/fix-882-picker-smoke.md
spec_sha256: be5c54c9d9346e4ac17b7c421f8898a60545b426f2903e3589651b2937242fad
spec_frozen_sha256: d7852bc8d066fb1c9dcd88f1a8c9592247a0fae2ba38a7d96d46711c810a2062
---

# PO-Briefing: fix-882-picker-smoke

- **Spec:** docs/specs/fix-882-picker-smoke.md
- **Issue:** #882
- **Erstellt:** 2026-11-29

## Was gebaut wird

Zwei Kalender- und Dateiauswahl-Prüfungen der Gesamtprüfung warten künftig auf den Zustand und scheitern nicht mehr zufällig.

## Definition of Done

Die Gesamtprüfung läuft in fünf aufeinanderfolgenden CI-Läufen beim ersten Versuch grün, ohne Wiederholung.

## Wie geprüft wird

Schutztests mit simulierter Uhr belegen die Wartelogik, die betroffenen UI-Tests laufen im Simulator; die Seltenheit des Fehlers beweist erst die Fünf-Läufe-Serie.

## Kritische Anmerkungen

- Seltener Synchronisationsfehler (etwa 1 von 200 Läufen) bleibt ungelöst, liegt in #1022 und kann weiterhin einen Lauf rot färben.
- Zusätzlich eine kleine App-Änderung: Im Testbetrieb wird der Standardkalender beim Start geleert; der Normalbetrieb bleibt unberührt, hat aber keinen eigenen Test.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
