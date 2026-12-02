---
spec_file: docs/specs/ci/ci-839-s2-schluesselbund.md
spec_sha256: 0bb49b0b704d7e94a836f171b5eebc1b4094cdac11c3146c0cc82a93e1a2d92d
spec_frozen_sha256: 2ecf793d3fbc84381c87e75910fc642efd28bfa9e1a9c73564b0529160cab691
---

# PO-Briefing: ci-839-s2-schluesselbund

- **Spec:** docs/specs/ci/ci-839-s2-schluesselbund.md
- **Issue:** #839
- **Erstellt:** 2026-12-02

## Was gebaut wird

Der TestFlight-Bau läuft auf dem eigenen iMac, ohne dass dessen gesperrter Anmelde-Schlüsselbund ihn blockiert.

## Definition of Done

Ein echter TestFlight-Lauf läuft komplett auf dem iMac grün durch, mit gültigen iOS- und Mac-Builds und unverändertem Schlüsselbund danach.

## Wie geprüft wird

Skripttests mit gefälschtem Schlüsselbund-Werkzeug belegen Ablauf und Aufräumen; ob Signieren auf dem echten iMac klappt, zeigt nur der Lauf.

## Kritische Anmerkungen

- Echtes Signieren ist unbelegt; hängt es an einem Zugriffsdialog, bleibt vorerst der GitHub-Runner, eigener Benutzer wäre neues Issue.
- Während Archiv bis Export (20–40 Minuten) landen Schreibzugriffe anderer Sitzungen auf dem iMac im Wegwerf-Schlüsselbund; dokumentiert.
- Der Schlüssel-Umzug nach Temp und die Token-Option gelten auch für GitHub-Runner, nicht nur für den iMac.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
