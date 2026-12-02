---
spec_file: docs/specs/ci/ci-1037-imac-signieren.md
spec_sha256: 7d2d0f47dcd78afa9ca009bb3a3552e861f38b38f8ea8969de0f07b1d51b9e58
spec_frozen_sha256: 26b3cf9a7527b99c6940ff98d82a29caf4818c0f5dac0e3c7c5f10948316aba5
---

# PO-Briefing: ci-1037-imac-signieren

- **Spec:** docs/specs/ci/ci-1037-imac-signieren.md
- **Issue:** #1037
- **Erstellt:** 2026-12-02

## Was gebaut wird

Der TestFlight-Bau läuft auf dem eigenen iMac wieder ohne Signierfehler, ohne dass jemand etwas eintippen muss.

## Definition of Done

Ein TestFlight-Lauf ohne Zusatzeingabe auf dem iMac endet grün, iOS und macOS sind bei Apple gültig, Rechnereinstellungen danach unverändert.

## Wie geprüft wird

Skripttests mit Ersatzwerkzeug belegen die Schlüsselbund-Logik; ob die Signierung wirklich klappt, zeigt nur der echte Lauf, nicht die Tests.

## Kritische Anmerkungen

- Ob Signieren klappt, ist unbewiesen; der grüne Lauf steht nur als Beleg nach dem Bau, nicht als Kriterium. Rückfall ist vorgeplant.
- Während des Baus (20–40 Minuten) fehlt der Anmelde-Schlüsselbund in der Suchliste aller Sitzungen auf dem iMac.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
