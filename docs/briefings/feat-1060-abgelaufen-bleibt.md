---
spec_file: docs/specs/feat-1060-abgelaufen-bleibt.md
spec_sha256: f5e27d8dfaee03349c6232eea831eb66cb47ed66a57d85825330f0d5d5f90ab6
spec_frozen_sha256: 64f99d4155d1a6e744c03e826a31390cea49a430c420faa725d3f24303f7759a
---

# PO-Briefing: feat-1060-abgelaufen-bleibt

- **Spec:** docs/specs/feat-1060-abgelaufen-bleibt.md
- **Issue:** #1060
- **Erstellt:** 2026-12-11

## Was gebaut wird

Eine heute verstrichene Uhrzeit bleibt in „Jetzt“ an ihrem Platz, zeigt „Neues Datum“ und lässt sich ziehen.

## Definition of Done

Im Simulator steht die verstrichene Zeile an ihrem Platz, zeigt „Neues Datum“ und bleibt nach dem Ziehen am Ablageort; Auslieferung über TestFlight.

## Wie geprüft wird

Unit-Tests und ein Simulator-Test belegen Reihenfolge, Ziehen und Tageswechsel; Verhalten auf einem echten Gerät wird nicht geprüft.

## Kritische Anmerkungen

- Bekannte Grenze: Eine früher vor ihrem Tag gezogene Aufgabe kann beim Verstreichen springen; selten, bewusst nicht behoben.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
