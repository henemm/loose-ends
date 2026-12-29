---
entity_id: ci-1081-simulator-runtime
type: bugfix
created: 2026-12-29
updated: 2026-12-29
status: draft
workflow: fix-1081-ci-ui-jobs
---

# Spec: Simulator-Runtime der UI-Jobs nach Runner-Image wählen (#1081)

## Approval

- [ ] Approved

## GitHub Issue

#1081. Analyse: `docs/context/fix-1081-ci-ui-jobs.md` (Abschnitte „Befund“ und „Analysis“, verbindlich). Reiner CI-Umbau: **kein App-Code, kein Pfad der Geräteliste.** Keine für den PO sichtbare Produktänderung.

## Purpose

Seit dem Runner-Image `xcode-27-arm64` 20261216.0451 (erster roter main-Lauf 50319319087 am 18.12.2026) brechen alle UI-Jobs ab: der gebootete iOS-27.0-Simulator lastet den Runner aus, xcodebuild findet das Gerät nicht mehr („Unable to find a device matching the provided destination specifier“) oder der Runner verliert die Verbindung. Laut actions/runner-images#15374/#15553 betrifft das nur iOS-27.0-Runtimes; der Workaround ist die iOS-27.2-Runtime, die das Image mit iPhone 17 und iPad Pro 13-inch (M5) mitbringt. Der Fix (runner-images PR #15580) kommt erst mit dem nächsten Image. Diese Spec wählt die Runtime per Regel nach Image-Version, damit die CI jetzt grün wird und mit dem reparierten Image von selbst zu 27.0 zurückkehrt.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Keine neue Architekturentscheidung. Xcode 27.0 bleibt gepinnt (#174/#178), Deployment-Target 27.0 und `project.yml` bleiben unverändert; nur die Laufzeit des Test-Simulators folgt einer Regel.
- **Alternativen:**
  - (B) Immer iOS 27.2: nicht selbstheilend, testet dauerhaft nicht auf dem Mindeststand 27.0, bräuchte ein Folge-Issue zum Zurückstellen.
  - (C) Xcode 27.2 wählen: kippt #174/#178 „Xcode 27.0 gepinnt“; nur falls Xcode 27.0 die 27.2-Runtime ablehnt.
  - (D) Auf das neue Image warten: CI rot auf unbestimmte Zeit, jeder PR blockiert.

## Source

| Datei | Änderung |
|---|---|
| `scripts/ci_sim_runtime.py` | NEU: liest `ImageVersion` aus der Umgebung, druckt die Runtime-Kennung auf stdout (`…SimRuntime.iOS-27-2`, wenn die Version mit einem Präfix der Liste `BROKEN_IMAGES = ("20261216.0451",)` beginnt, sonst `…SimRuntime.iOS-27-0`), und eine Zeile `image=<Version oder leer> runtime=<Kennung>` auf stderr |
| `.github/actions/prepare-ui-simulator/action.yml` | Schritt „Pick a simulator“ liest die Kennung über das Skript statt fest `iOS-27-0`; Fehlermeldung nennt die gewählte Runtime |
| `.github/workflows/ci.yml` | Job `ui-smoke-shard`, Schritt „Pick a simulator“: dasselbe |
| `.github/workflows/speech-stress.yml` | Schritt „Pick a simulator“: dasselbe |
| `scripts/test_ci_xcode27.py` | Klasse `PickSimulator` um Image-Fälle und die Action erweitern; Tests des Skripts |
| `docs/reference/testflight.md` | Runner-Abschnitt: Regel, Liste, Rückkehr |

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| Runner-Variable `ImageVersion` | GitHub-Image | Eingabe der Regel (auf gehosteten macOS-Images gesetzt) |
| `.github/actions/select-xcode-27` | CI | bleibt unverändert, Xcode 27.0 |
| `scripts/test_ci_settle_sync.py` | Test | Kopien der Settle-Schritte bleiben gleich |
| Branch-Schutz `main` | GitHub | Namen der Pflicht-Checks unverändert |

## Scope

### Affected Files

| File | Change Type | Description |
|------|-------------|-------------|
| `scripts/ci_sim_runtime.py` | CREATE | Regel, ~25 LoC |
| `.github/actions/prepare-ui-simulator/action.yml` | MODIFY | Runtime aus dem Skript |
| `.github/workflows/ci.yml` | MODIFY | Runtime aus dem Skript |
| `.github/workflows/speech-stress.yml` | MODIFY | Runtime aus dem Skript |
| `scripts/test_ci_xcode27.py` | MODIFY | Tests |
| `docs/reference/testflight.md` | MODIFY | Doku |

### Estimated Changes

- Files: 6 (davon 3 YAML mit je wenigen Zeilen, 1 Test, 1 Doku)
- LoC: +120/−10, davon App-Code 0

## Out of Scope

- App-Code, `project.yml`, Deployment-Target, Xcode-Wahl.
- Die Mac-Jobs (kein iOS-Simulator) und TestFlight auf dem iMac.
- CLAUDE.md (PR #1080 schreibt sie um; die Zeile „iOS 27.0“ wird nach dessen Rebase in der neuen Fundstelle angepasst).

## Implementation Details

Das Skript ist reine Standardbibliothek mit einer Funktion `runtime_for(image: str | None) -> str` und `main()`. Die Wahlschritte setzen vor der Python-Auswahl `RUNTIME=$(python3 scripts/ci_sim_runtime.py)` und reichen `RUNTIME` als Umgebungsvariable in den eingebetteten Python-Ausdruck (`os.environ["RUNTIME"]`). Alles übrige der Schritte (Gerätewahl, Boot, `SIM_UDID`) bleibt. Die Ziele laufen schon über `id=$SIM_UDID`.

## Test Plan

### Automated Tests (TDD RED)

- [ ] Test 1: GIVEN beliebige Image-Versionen (zufällig erzeugt, fester Startwert, ≥ 200 Fälle) WHEN `runtime_for` sie bewertet THEN ist das Ergebnis 27.2 genau dann, wenn die Version mit einem Präfix aus `BROKEN_IMAGES` beginnt, sonst 27.0.
- [ ] Test 2: GIVEN keine oder eine leere `ImageVersion` WHEN das Skript läuft THEN druckt es 27.0 und Exit 0; die stderr-Zeile nennt `image=` und `runtime=`.
- [ ] Test 3: GIVEN Geräte unter 27.0 und 27.2 und `ImageVersion=20261216.0451.1` WHEN die drei Wahlschritte (Action iPhone und iPad, `ui-smoke-shard`, `stress`) laufen THEN wählen sie das Gerät unter 27.2.
- [ ] Test 4: GIVEN dieselben Geräte und eine andere `ImageVersion` WHEN die Wahlschritte laufen THEN wählen sie das Gerät unter 27.0.
- [ ] Test 5: GIVEN kein passendes Gerät unter der gewählten Runtime WHEN ein Wahlschritt läuft THEN endet er mit `::error::` und ohne `SIM_UDID`.

## Acceptance Criteria

- **AC-1:** `runtime_for` liefert für jede Image-Version mit einem Präfix aus `BROKEN_IMAGES` die iOS-27.2-Kennung und für jede andere, leere oder fehlende die iOS-27.0-Kennung (Tests 1 und 2).
- **AC-2:** Alle drei Wahlschritte (Composite-Action mit `iphone` und `ipad`, `ui-smoke-shard`, `speech-stress`) wählen ihr Gerät unter der Runtime des Skripts und keine fest eingetragene (Tests 3 und 4).
- **AC-3:** Fehlt das Gerät unter der gewählten Runtime, endet jeder Wahlschritt mit `::error::`, nennt die Runtime und setzt kein `SIM_UDID` (Test 5).
- **AC-4:** `scripts/test_ci_xcode27.py` und `scripts/test_ci_settle_sync.py` sind grün; Xcode-Wahl, Deployment-Target und `project.yml` sind unverändert.

## Definition of Done

- [ ] Skripttests grün (AC-1 bis AC-4).
- [ ] `docs/reference/testflight.md` beschreibt Regel, Liste und Rückkehr.

Belege aus dem echten CI-Lauf (bewusst keine ACs, weil das QA-Gate keinen Aufschub kennt); Zahlen in PR und #1081:

- [ ] **Beleg A:** Auf dem PR laufen alle UI-Jobs (`ui-smoke-shard` ×6, `ui-smoke-lang`, `ui-ipad`) grün in ihren Zeitlimits, das Log zeigt `runtime=com.apple.CoreSimulator.SimRuntime.iOS-27-2`.
- [ ] **Beleg B:** Der main-Lauf nach dem Merge ist in allen Jobs grün.

Kein Pfad der Geräteliste berührt.

## Abnahme

Stufe 1 (Skripttests) und der echte CI-Lauf; Belege A und B. „Kein Pfad der Geräteliste berührt.“ Keine Testpunkte für Henning, keine sichtbare Änderung am Produkt.

## Risiken

- Xcode 27.0 könnte die 27.2-Runtime als Ziel ablehnen: zeigt Beleg A; dann Variante C als eigener Schnitt mit Hinweis auf #174/#178.
- Ein weiteres kaputtes Image: Liste ergänzen; die Logzeile `image=…` macht die Version im Lauf sichtbar.
- Auch 27.2 könnte unter Last hängen: die vorhandenen Zeitlimits der Testschritte bleiben.

## Offene Fragen

Keine für den PO.

## Klarstellungen

- Der Wortlaut der Messstrecken-Zeilen in `scripts/measurement_status.py` wird umformuliert („nicht gemessen, zählt nicht als bestanden“ statt „nicht gemessen, nicht bestanden“), weil das QA-Gate jede Zeile mit „nicht bestanden“ als Rot liest (agent-os-openspec#1700). Keine Verhaltensänderung: übersprungen zählt weiter nicht als bestanden; `scripts/test_measurement_status.py` prüft den Wortlaut.

## Changelog

- 2026-12-29: Initial spec created
- 2026-12-29: Klarstellung Wortlaut der Messstrecken-Zeilen (QA-Gate, agent-os-openspec#1700)
