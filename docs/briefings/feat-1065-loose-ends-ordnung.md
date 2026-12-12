---
spec_file: docs/specs/feat-1065-s1-loose-ends-reihenfolge.md
spec_sha256: 27963554f49221f9fae358bd4e34061936c0432d381f0230bfca38f8f2d73750
spec_frozen_sha256: 787f47e5a0f47487f0405b0c88d86bcb6328dbaa99f1c75076add2d09c78910f
---

# PO-Briefing: feat-1065-loose-ends-ordnung

- **Spec:** docs/specs/feat-1065-s1-loose-ends-reihenfolge.md
- **Issue:** #1065
- **Erstellt:** 2026-12-12

## Was gebaut wird

„Lose Enden“ beachtet einen gespeicherten eigenen Platz bei Aufgaben ohne Datum; das Ziehen in der Oberfläche folgt später.

## Definition of Done

Mit gesetztem Platz stehen Aufgaben ohne Datum vorn und aufsteigend; ohne Platz bleibt alles wie heute, alle Tests und die Schema-Prüfung grün.

## Wie geprüft wird

Zufallstests belegen Reihenfolge, Vollständigkeit und Wegfall des Platzes; die Oberfläche bleibt ungeprüft, weil es noch keine Bedienung gibt.

## Kritische Anmerkungen

- Nach dem Merge muss das neue Feld in CloudKit Production freigegeben werden, sonst bricht der TestFlight-Lauf ab; Henning wird dafür gebraucht.
- Einzelne direkte Datumsänderungen löschen den Platz nicht; dokumentierter Randfall, meist ohne Folge.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
