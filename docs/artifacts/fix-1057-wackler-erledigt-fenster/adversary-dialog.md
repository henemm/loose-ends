# Adversary Dialog — fix-1057-wackler-erledigt-fenster
Spec: docs/specs/fast/fix-1057-wackler-erledigt-fenster.md
Datum: 2026-12-12 07:53

## Checkliste
- [x] **AC-1:** Unter `--ui-testing-held-done-window` dauert das Erledigt-Fenster 600 s, unter `--ui-testing-long-done-window` weiterhin 20 s, ohne Schalter 3 s.
- [x] **AC-2:** `testStruckThroughRowInNowOpensNoMenu` nutzt den neuen Schalter, seine Prüfungen (kein Menü, Undo steht, Zahl 5) sind unverändert.
- [x] **AC-3:** `testSwipeStillCompletesInNow` wartet bis zu 30 s auf die Zahl 4 und prüft danach die Reihenfolge wie bisher.
- [x] **AC-4:** Testbildnamen mit Anführungszeichen werden beim Export bereinigt, der Upload der Belege scheitert nicht mehr daran.
- [ ] **AC-5:** Der Wiederholungslauf mit beiden Tests (20 Iterationen, mit CPU-Last) zeigt 0 Ausfälle, und die reguläre CI ist grün.

## Dialog

### Runde 1
**Adversary:** Beweise verlangt: Quelltext je AC, Randfaelle. `python3 scripts/test_done_window_flags.py` (10 Tests OK) und `python3 scripts/test_now_drag_repeat_summary.py` (18 Tests OK) selbst ausgefuehrt. Hash der Dateien im Simulator-Beleg (ContentView, StartNumberTests) gleich der Platte.

Confirmation:
  AC: AC-1
  Code reference: LooseEnds/App/ContentView.swift:33
  Evidence: held -> 600 (Z.33), sonst long -> 20 (Z.34), sonst PendingCompletions.defaultWindow = 3 (Shared/Services/PendingCompletions.swift:11). Beide Schalter gleichzeitig: held gewinnt (zuerst geprueft), harmlos. Einziger Nutzer von doneWindow ist Z.24; long-done-window nutzen weiter CaptureSmokeTests.swift:1002 und StartScreenInteractionTests.swift:14, unveraendert 20 s. Produkt-Build ohne Schalter: 3 s.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: LooseEndsUITests/StartNumberTests.swift:464
  Evidence: Launch-Argumente enthalten --ui-testing-held-done-window; Schleife 1,0/1,5/3,0, assertNoMenuAppears, undo.exists, Undo-Tap, Zahl "5", assertOrder unveraendert (Diff aendert nur Argument, Kommentar, Meldungstext).
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: LooseEndsUITests/StartNumberTests.swift:452
  Evidence: timeout 10 -> 30 auf Praedikat label == "4"; assertOrder mit gleicher Liste Z.453.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: .github/workflows/ci.yml:481
  Evidence: re.sub(r"[^A-Za-z0-9._ -]","-",...) an beiden Stellen (ci.yml:481 und :546). Probe: 'Debug description for "nowCount"' -> 'Debug description for -nowCount-'; Pfadzeichen, Zeilenumbruch, Nicht-ASCII werden zu '-'; '..' bleibt, ergibt aber '..-de.png', kein Pfadausbruch.

  Status: CONFIRMED

Finding:
  id: F001
  severity: LOW
  category: edge_case
  description: Bereinigung ersetzt Nicht-ASCII (z. B. Umlaute) durch '-'; zwei Anhaenge, die sich nur darin unterscheiden, ueberschreiben sich beim Kopieren (shutil.copy). Auch vorher galt bei gleichem Stamm dasselbe.
  evidence: .github/workflows/ci.yml:481
  remediation: optional; Kollision ist rein Beleg-Kosmetik, kein Blocker.

**Implementierer:** n/a (Adversary-Runde).

### Runde 2
**Adversary:** Werkzeug AC-5 geprueft.

Confirmation:
  AC: AC-5 (Werkzeug)
  Code reference: .github/workflows/now-drag-repeat.yml:47
  Evidence: Eingabe `tests`, Default leer -> die drei Ziehtests; Namen werden gegen ^test[A-Za-z0-9]+$ validiert (kein Injektionsweg in -only-testing); `only`-Array je Test, `--test` je Test an scripts/now_drag_repeat_summary.py:78; count(text, tests) zaehlt genau die gewaehlten (Z.48-49); Test-Case-Regex _CASE (Z.30) trifft beide Tests. Ein falsch geschriebener Name ergibt total 0 und die Zusammenfassung bewertet das als Fehler (Z.~91 `got.total == 0`), also kein stilles Gruen.
  Status: CONFIRMED (Werkzeug)

AC-5 Ergebnis: Wiederholungslauf 48943997480 steht auf in_progress (gh run view), reguläre CI laeuft erst nach PR. Beides AUSSTEHEND, nicht belegbar, nicht BROKEN. Lokal: Simulator-Beleg 13/13 StartNumberTests bestanden, 0 uebersprungen (Stand e286c72; seither nur Testcode-Aenderung 9c2ec02 an StartNumberTests, Hashes passen zur Platte). Hinweis: Spec nennt selbst, dass der Fehler lokal nicht und im Wiederholungslauf vorher 0/20 reproduzierbar war; ein 0/20 beweist die Wirkung also nur schwach, die reguläre CI ist das eigentliche Mass.

Finding:
  id: F002
  severity: LOW
  category: edge_case
  description: 600 s Fenster: bricht ein Test vor undo.tap ab, bleibt die Zeile, der Prozess endet ohnehin mit dem Test; kein Folgeeffekt auf andere Tests, da je Test neuer App-Start.
  evidence: LooseEnds/App/ContentView.swift:33
  remediation: keine.

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict
VERDICT: VERIFIED (AC-1 bis AC-4 bewiesen, AC-5 Werkzeug korrekt; CI-Ergebnisse stehen aus)
Tests: 28 Skripttests bestanden, 0 fehlgeschlagen, 0 uebersprungen; Simulator 13/13.
Ausstehend: Wiederholungslauf 48943997480 (in_progress) und reguläre CI nach PR; vor Merge abwarten.

## Geprüfte Dateien

- sha256:b4c84b0ec4d19bf307a1e8e6380db4f425077c3384de26be68913b3667855bdd  .github/workflows/ci.yml
- sha256:349e695a8226b8fc7de2a6bab813344dc93824bb30080b429cc8d5ba23dd8eaf  .github/workflows/now-drag-repeat.yml
- sha256:4821426345fd884033895cbca02724be9d36c6a02e27f8998185b35a54e52afe  LooseEnds/App/ContentView.swift
- sha256:9ec834c421b69928a7e08cdd141af40b1ad894582446f75d53968f994b555b75  LooseEndsUITests/StartNumberTests.swift

## Prüfbasis

- base: c5c68eb7e39f5002062d27301feaab430fa00e13
- blob:3a8f0eb3cc87c70339593f9dc625615128217b36  .github/workflows/ci.yml
- blob:e8e047011635ffd946407756672400e907e30b6e  .github/workflows/now-drag-repeat.yml
- blob:2dd5bddab17168d0c06052203c333a6fe75689b9  LooseEnds/App/ContentView.swift
- blob:dbbfbc677254048d177716556937adc51004ddf1  LooseEndsUITests/StartNumberTests.swift
- fp:c5b40eccfa8d85ec5219d871fa6f3c65fa7e62fdafeba3b1e4da1ecde13e2d56  .github/workflows/ci.yml
- fp:fb013d561f0b0dbe20cdcb788ffca0fbec34c9d0f9e65ca053ff63fa3da5fdf8  .github/workflows/now-drag-repeat.yml
- fp:707ef20ad31df46375c690edcdc1cb986022b9bec88da0bb1633a12e9fb26a53  LooseEnds/App/ContentView.swift
- fp:2f2ff0f71e5388c358ead1ca34b8e8eecf9eefca2b42b90857537927082c8148  LooseEndsUITests/StartNumberTests.swift

## Geprüfte Dateien

- sha256:b4c84b0ec4d19bf307a1e8e6380db4f425077c3384de26be68913b3667855bdd  .github/workflows/ci.yml
- sha256:349e695a8226b8fc7de2a6bab813344dc93824bb30080b429cc8d5ba23dd8eaf  .github/workflows/now-drag-repeat.yml
- sha256:4821426345fd884033895cbca02724be9d36c6a02e27f8998185b35a54e52afe  LooseEnds/App/ContentView.swift
- sha256:9ec834c421b69928a7e08cdd141af40b1ad894582446f75d53968f994b555b75  LooseEndsUITests/StartNumberTests.swift

## Prüfbasis

- base: c5c68eb7e39f5002062d27301feaab430fa00e13
- blob:3a8f0eb3cc87c70339593f9dc625615128217b36  .github/workflows/ci.yml
- blob:e8e047011635ffd946407756672400e907e30b6e  .github/workflows/now-drag-repeat.yml
- blob:2dd5bddab17168d0c06052203c333a6fe75689b9  LooseEnds/App/ContentView.swift
- blob:dbbfbc677254048d177716556937adc51004ddf1  LooseEndsUITests/StartNumberTests.swift
- fp:c5b40eccfa8d85ec5219d871fa6f3c65fa7e62fdafeba3b1e4da1ecde13e2d56  .github/workflows/ci.yml
- fp:fb013d561f0b0dbe20cdcb788ffca0fbec34c9d0f9e65ca053ff63fa3da5fdf8  .github/workflows/now-drag-repeat.yml
- fp:707ef20ad31df46375c690edcdc1cb986022b9bec88da0bb1633a12e9fb26a53  LooseEnds/App/ContentView.swift
- fp:2f2ff0f71e5388c358ead1ca34b8e8eecf9eefca2b42b90857537927082c8148  LooseEndsUITests/StartNumberTests.swift
