---
spec_file: docs/specs/feat-1042-s2-jetzt-ziehen.md
spec_sha256: bf1013ce2988ea280c5407ee5f352587c0f6499ab53766cedf8bf6dce267d82e
spec_frozen_sha256: 0539b90b7647e874e0b52e88c261e2784c68844719c6d4573d1f6f1a450678cf
---

# PO-Briefing: feat-1045-jetzt-ziehen

- **Spec:** docs/specs/feat-1042-s2-jetzt-ziehen.md
- **Issue:** #1045
- **Erstellt:** 2026-12-05

## Was gebaut wird

In „Jetzt“ lässt sich eine freie Zeile lang halten und verschieben, und sie bleibt dort stehen.

## Definition of Done

Im Simulator zieht man eine freie Zeile an eine neue Stelle, sie bleibt dort; Zeilen mit Uhrzeit und Knäuel bewegen sich nicht.

## Wie geprüft wird

Rechentests prüfen die Ablage-Regeln, Simulator-Tests ziehen und halten wirklich; der Mac-Zugtest läuft nur in der CI, nicht auf deinem Gerät.

## Kritische Anmerkungen

- Beim Ablegen werden auch darüberliegende, nie verschobene Zeilen neu nummeriert, anders als im Ticket; im ersten Briefing bereits genannt, unsichtbar.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
