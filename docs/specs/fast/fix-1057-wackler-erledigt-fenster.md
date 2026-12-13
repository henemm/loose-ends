# Mini-Spec: #1057 Wackler im Erledigt-Fenster von „Jetzt“

- **Workflow:** fix-1057-wackler-erledigt-fenster (Fast Track)
- **Issue:** #1057 (verwandt #1059, #1050)
- **ADR:** keine berührt

## Problem

`StartNumberTests.testStruckThroughRowInNowOpensNoMenu` fällt in der CI gelegentlich aus, viermal belegt mit
„the struck-through row is gone 21,3 / 21,6 / 23,8 s into its 20 s window“ (Läufe 47793354221 ×2, 48840644738)
und einmal mit „After Undo the number over Now is not 5“ (47742065826, Fenster abgelaufen, bevor Undo traf).
Ursache: Das Erledigt-Fenster unter `--ui-testing-long-done-window` ist fest 20 s ab dem Tippen auf „Abhaken“. In
diesem Fenster sucht der Test die Zeile (`nowRows` liest jede Zeile einzeln: exists, frame, label), hält bis 3 s
und wartet 1,5 s auf ein Menü. Auf einem langsamen Runner kosten die Abfragen allein über 15 s; der Test misst
damit seine eigene Abfragezeit gegen ein festes App-Fenster. Die App verhält sich richtig.

`testSwipeStillCompletesInNow` fiel dreimal mit „nowCount wird nicht innerhalb von 10 s 4“ aus, jeweils im selben
langsamen Job; 10 s Wartezeit für ein 3-s-Fenster plus Abfragen. Die Aufnahme, die das belegen würde, ging verloren:
der Bild-Upload scheiterte am Dateinamen `Debug description for "nowCount"`.

Messung vorher (Wiederholungslauf, je 20 Iterationen, einzeln gestartet): Läufe 48873473508 (mit CPU-Last) und
48873478404 (ohne): beide Tests 0 von 20. Der Ausfall tritt nur im vollen Klassenlauf auf langsamem Runner auf; die
Ursache ist deshalb aus den Meldungen der Fehlläufe belegt, nicht aus dem Wiederholungslauf.

## Änderung

1. App (`LooseEnds/App/ContentView.swift`): neuer Testschalter `--ui-testing-held-done-window` setzt das
   Erledigt-Fenster auf 600 s; `--ui-testing-long-done-window` (20 s) bleibt unverändert für die übrigen Tests.
2. `testStruckThroughRowInNowOpensNoMenu` startet mit dem neuen Schalter; Ablauf und Erwartungen unverändert
   (kein Menü, Zeile mit Undo steht nach dem Halten noch, Undo nimmt zurück, Zahl wieder 5).
3. `testSwipeStillCompletesInNow`: Wartezeit auf die Zahl 4 von 10 s auf 30 s; Erwartung unverändert.
4. CI: Namen der exportierten Testbilder (Jobs `ui-smoke-lang`, iPad) werden auf `[A-Za-z0-9._ -]` bereinigt.
5. Werkzeug: `now-drag-repeat.yml` nimmt die Eingabe `tests`, `now_drag_repeat_summary.py` die Option `--test`.

## Acceptance Criteria

- **AC-1:** Unter `--ui-testing-held-done-window` dauert das Erledigt-Fenster 600 s, unter `--ui-testing-long-done-window` weiterhin 20 s, ohne Schalter 3 s.
- **AC-2:** `testStruckThroughRowInNowOpensNoMenu` nutzt den neuen Schalter, seine Prüfungen (kein Menü, Undo steht, Zahl 5) sind unverändert.
- **AC-3:** `testSwipeStillCompletesInNow` wartet bis zu 30 s auf die Zahl 4 und prüft danach die Reihenfolge wie bisher.
- **AC-4:** Testbildnamen mit Anführungszeichen werden beim Export bereinigt, der Upload der Belege scheitert nicht mehr daran.
- **AC-5:** Der Wiederholungslauf mit beiden Tests (20 Iterationen, mit CPU-Last) zeigt 0 Ausfälle, und die reguläre CI ist grün.

## Scope

App-Code: eine Datei (`LooseEnds/App/ContentView.swift`, ca. 3 Zeilen). Testcode: `LooseEndsUITests/StartNumberTests.swift`.
Werkzeug und CI: `.github/workflows/ci.yml`, `.github/workflows/now-drag-repeat.yml`, `scripts/now_drag_repeat_summary.py`,
`scripts/test_now_drag_repeat_summary.py`. Kein Pfad der Geräteliste berührt (nur ein Startschalter unter UI-Tests).

## Test Plan

- `scripts/test_now_drag_repeat_summary.py`: `--test` zählt genau die gewählten Tests (zufällige Protokolle, Startwert 1057).
- Neuer Quelltest `scripts/test_done_window_flags.py`: die drei Fensterdauern in `ContentView.swift` (AC-1), der Schalter in
  `testStruckThroughRowInNowOpensNoMenu` (AC-2), die 30-s-Wartezeit (AC-3), die Bereinigung der Bildnamen in `ci.yml`
  mit zufälligen Namen gegen den Ausdruck (AC-4).
- `./scripts/sim.sh test-proof StartNumberTests` lokal grün (Nutzungsbeleg).
- Wiederholungslauf `now-drag-repeat.yml` mit `tests=testStruckThroughRowInNowOpensNoMenu,testSwipeStillCompletesInNow`, 20 Iterationen, `last=true` (AC-5).

## Definition of Done

- Alle AC erfüllt, reguläre CI grün, Wiederholungslauf 0 von 20 je Test.
- Issue-Kommentar mit Ursache, Messung vorher und nachher.
