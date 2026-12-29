---
spec_file: docs/specs/ci/ci-1081-simulator-runtime.md
spec_sha256: 6fc1240c6d9c7351e59e6f6380d8907694bf6c04209cdcb636ded333fd79b86e
spec_frozen_sha256: fa1ea12d68da383e088d3ddddd140522886ab8ce869e7223dd9f8c81caaeb11d
---

# PO-Briefing: fix-1081-ci-ui-jobs

- **Spec:** docs/specs/ci/ci-1081-simulator-runtime.md
- **Issue:** #1081
- **Erstellt:** 2026-12-29

## Was gebaut wird

Die automatischen UI-Tests laufen wieder grün, weil sie auf dem kaputten Runner-Image einen neueren Simulator verwenden.

## Definition of Done

Ein CI-Lauf auf dem PR und danach auf main schließt alle UI-Jobs grün innerhalb ihrer Zeitlimits ab, ohne App-Änderung.

## Wie geprüft wird

Skripttests belegen die Auswahlregel; ob Xcode 27.0 mit dem neueren Simulator wirklich grün läuft, zeigt erst der echte CI-Lauf.

## Kritische Anmerkungen

- Ob Xcode 27.0 den neueren Simulator akzeptiert, ist offen; sonst wäre ein eigener Schnitt mit anderer Xcode-Version nötig.
- Bis zum reparierten Image testet die CI nicht auf dem Mindeststand iOS 27.0; danach kehrt sie selbst zurück.
- Die grünen CI-Läufe sind bewusst keine Akzeptanzkriterien, sondern Belege in PR und Issue.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
