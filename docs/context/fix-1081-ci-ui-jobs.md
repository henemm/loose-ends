# Kontext: fix-1081-ci-ui-jobs

Issue #1081: Die UI-Jobs der CI (UI Smoke, Sprachen, iPad, Speech Stress) brechen seit dem 18.12.2026 ab, ohne Änderung am App-Code.

## Befund (belegt)

- Letzter grüner main-Lauf 49085913265 (13.12.): Image `xcode-27-arm64` 20261123.0387.2. Erster roter 50319319087 (18.12.): Image 20261216.0451.1. Gleiches macOS 27.0.1 und Xcode 27.0.
- Fehlerbilder: „hosted runner lost communication“, „exceeded the maximum execution time“, „Unable to find a device matching the provided destination specifier“ (xcodebuild sieht nach 7–25 min das gebootete Gerät nicht mehr), Folge „not acquired by Runner“.
- Upstream: actions/runner-images#15553, #15374 (Maintainer: betrifft iOS-27.0-Runtimes, Workaround iOS 27.2), #15608; Fix PR #15580 gemergt 25.12., noch kein neues Image (Stand 29.12.: neuestes Release weiterhin 20261216.0451).
- Das Image hat eine iOS-27.2-Runtime mit iPhone 17 und iPad Pro 13-inch (M5).

## Betroffene Stellen

- `.github/actions/prepare-ui-simulator/action.yml` (genutzt von `ui-smoke-lang`, `ui-ipad`, `now-drag-repeat.yml`): Runtime fest `iOS-27-0`.
- `.github/workflows/ci.yml` Job `ui-smoke-shard`, Schritt „Pick a simulator“ (Zeile ~179): eigene Kopie, Runtime fest.
- `.github/workflows/speech-stress.yml` Zeile ~41: eigene Kopie, Runtime fest.
- Tests: `scripts/test_ci_xcode27.py` (Klasse `PickSimulator`), `scripts/test_ci_settle_sync.py` (vergleicht Kopien).
- Doku: `docs/reference/testflight.md` (Runner-Abschnitt). CLAUDE.md nicht (PR #1080 schreibt sie um).

## Ähnliche Lösungen

- `select-xcode-27` pinnt Xcode 27.0 und bricht bei anderer Version ab (#174/#178) – Muster „harte Prüfung mit klarer Meldung“.
- Kopien der Simulator-Schritte werden per Test gleich gehalten (#761, #799).

## Risiken

- Ob Xcode 27.0 auf der 27.2-Runtime testen kann, zeigt erst der CI-Lauf.
- PR #1080 berührt dieselbe Doku-Zeile; nach dessen Rebase anpassen.
- App-Code, `project.yml`, Deployment-Target bleiben unverändert.

## Analysis

**Art:** Bugfix (CI-Werkzeug, kein App-Code).

**Ursache:** Das Runner-Image 20261216.0451 bringt eine neuere CoreSimulator-Version mit, unter der die iOS-27.0-Runtime nur per Rückfall eingehängt wird; ein darauf gebooteter Simulator lastet den Runner aus, xcodebuild verliert das Gerät oder der Runner die Verbindung. Belegt durch Image-Vergleich grün/rot und die Upstream-Issues samt Maintainer-Aussage (siehe Befund).

**Ansatz:** Eine Regel wählt die Simulator-Runtime: iOS 27.0, außer das Image steht auf der Liste bekannt kaputter Images (Präfix `20261216.0451`, gelesen aus der Runner-Variablen `ImageVersion`) → iOS 27.2. Ein kleines Skript `scripts/ci_sim_runtime.py` liefert die Kennung und schreibt eine Logzeile `image=… runtime=…`; die drei Wahlschritte (Composite-Action, `ui-smoke-shard`, `speech-stress`) lesen sie statt der festen Kennung. Die Ziele laufen schon per `id=$SIM_UDID`, sonst ändert sich nichts.

| Variante | Selbstheilend | Änderung | Risiko |
|---|---|---|---|
| A Regel nach Image (gewählt) | ja, neues Image → 27.0 | 1 Skript neu, 3 Schritte, Tests | Liste muss bei weiterem kaputtem Image ergänzt werden |
| B immer 27.2 | nein, Folge-Issue nötig | 3 Schritte | testet dauerhaft nicht auf dem Mindeststand 27.0 |
| C Xcode 27.2 wählen | – | select-xcode-27 | kippt die Festlegung #174/#178 „Xcode 27.0 gepinnt“; nur falls Xcode 27.0 die 27.2-Runtime ablehnt |
| D auf neues Image warten | ja | keine | CI rot auf unbestimmte Zeit, blockiert jeden PR |

**Tests:** `scripts/test_ci_xcode27.py` `PickSimulator`: für beliebige Image-Versionen (zufällig erzeugt, fester Startwert) gilt: Präfix der Liste → 27.2, sonst 27.0; leer/fehlend → 27.0; beide Kopien und die Action wählen dasselbe Gerät. `test_ci_settle_sync.py` bleibt grün.

**Nachweis:** PR-Lauf mit allen UI-Jobs grün in ihren Zeitlimits, Logzeile `runtime=…iOS-27-2` sichtbar; danach main-Lauf grün.

**Risiko:** Niedrig bis mittel – nur CI; offen, ob Xcode 27.0 auf 27.2 testet (dann Variante C).
