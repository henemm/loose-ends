---
spec_file: docs/specs/feat-1015-inhalt-auswahl.md
spec_sha256: e697705c068246e58c059c8651d07fdcbbe9cf769f9b2f9347938283ef01df54
spec_frozen_sha256: d033f096304eece64187b7ea2a9720b53244bac16196ae233fc6a72a26e8ab65
---

# PO-Briefing: feat-1015-inhalt-auswahl

- **Spec:** docs/specs/feat-1015-inhalt-auswahl.md
- **Issue:** #1015
- **Erstellt:** 2026-12-01

## Was gebaut wird

Der Nutzer wählt in den Einstellungen, welche Inhaltseinträge sichtbar sind; der Rest steht unter „N weitere“ und klappt auf Tipp auf.

## Definition of Done

Abgewählte Einträge verschwinden aus dem Inhalt, „N weitere“ holt sie per Tipp zurück, ohne Wahl sieht alles aus wie bisher.

## Wie geprüft wird

Automatische Tests und ein Simulator-Durchlauf belegen Ausblenden, Aufklappen und Speicherung; Wahl-Abgleich zwischen echten Geräten wird nicht am Gerät geprüft.

## Kritische Anmerkungen

- Deine Antwort „Perlenschnur bleibt unverändert“ steht nirgends ausdrücklich in der Spec; nur „Startseite wie vorher“ ohne Wahl.
- Zusatz: Schalter für Etiketten und Projekte sind gesperrt, solange ihr Feld aus ist; im Ticket nicht verlangt.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
