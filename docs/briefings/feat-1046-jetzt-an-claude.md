---
spec_file: docs/specs/feat-1042-s3-jetzt-an-claude.md
spec_sha256: 4ac531adc54f8581e7cf5780c0964762910b7a9b45de3e6ca6019c108704d656
spec_frozen_sha256: 1385761dbd19020c80f11f82aadd8d578efb14fff95cd4427c72c1246673588a
---

# PO-Briefing: feat-1046-jetzt-an-claude

- **Spec:** docs/specs/feat-1042-s3-jetzt-an-claude.md
- **Issue:** #1046
- **Erstellt:** 2026-12-06

## Was gebaut wird

Claude liest die Aufgaben unter „Jetzt“ in genau der Reihenfolge, in der die App sie nach dem Ziehen zeigt.

## Definition of Done

Nach einem Umsortieren in „Jetzt“ liefert Claude dieselbe Reihenfolge wie die App, und der angepasste Dienst läuft vor dem nächsten TestFlight-Bau.

## Wie geprüft wird

Automatische Tests, auch mit zufälligen Aufgabenmengen, belegen Reihenfolge und Rückfall für ältere Apps; sichtbar ändert sich in der App nichts.

## Kritische Anmerkungen

- Reihenfolge der Auslieferung ist zwingend: Dienst zuerst, sonst weist er die Daten der neuen App ab.
- Die Vertragsbeschreibung wird nur per Durchsicht geprüft, ohne automatischen Test.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
