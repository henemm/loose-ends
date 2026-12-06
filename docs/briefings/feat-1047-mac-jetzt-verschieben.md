---
spec_file: docs/specs/feat-1042-s4-jetzt-mac.md
spec_sha256: 76292b103b4e00c02027ef664c7c8a5ab594e075335deb9108baf4c377aa2fb5
spec_frozen_sha256: 39e159f983e4ed2b5e3bb6433392a4d971cb1ca330f0c2ebce34fffc1c0a75cf
---

# PO-Briefing: feat-1047-mac-jetzt-verschieben

- **Spec:** docs/specs/feat-1042-s4-jetzt-mac.md
- **Issue:** #1047
- **Erstellt:** 2026-12-06

## Was gebaut wird

Auf dem Mac lässt sich eine freie Aufgabe in „Jetzt“ mit der Maus ziehen oder mit Wahltaste und Pfeil verschieben.

## Definition of Done

Im Mac-Testlauf der Prüfstrecke steht die gezogene oder per Taste bewegte Zeile am neuen Platz, Zeilen mit Uhrzeit bleiben fest.

## Wie geprüft wird

Zufallstests prüfen die Tastenregel, ein automatischer Mac-Test zieht und drückt echt; Hennings eigener Mac wird nicht getestet.

## Kritische Anmerkungen

- Maus-Ziehen von Zeilen mit Uhrzeit hat keinen eigenen Mac-Test; abgedeckt nur über die Regel aus dem iPhone-Schnitt.
- „Bleibt nach Neuaufbau dort“ wird im Mac-Test nur nach dem Ziehen geprüft, nicht nach einem Neustart.
- Mac-Zeilen verlieren technisch ihren Knopf; Klick und Bedienhilfe sollen gleich bleiben, belegt nur durch Mac-Test.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
