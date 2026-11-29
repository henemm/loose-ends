# Context: fix-918-mac-field-kept (#918)

## Request Summary
Mac-Klicktests (`MacDetailClickTests`, Job „Mac Gallery (macOS)“, Sandbox-Schritt) scheitern sporadisch im
Hilfsschritt der Erfassung mit `XCTWaiterResult 2 ≠ 1 – Field kept Einkaufen`: das Schreibfeld der Startseite
ist 5 s nach `typeText("Einkaufen\n")` nicht leer. Ziel: Ursache belegen (zu kurze Wartezeit, Testtechnik oder
Produktfehler), beheben, Mac Gallery in mehreren Läufen grün.

## Auftreten (Belege)
| Datum | Lauf | Test |
|---|---|---|
| 2026-11-01 | main 41359927708, PR #803 41410711978 | testSubtaskOpensItsOwnDetailAndLeadsBack (#804) |
| 2026-11-13 | 43421718193 (PR #916) | testSubtaskOpensItsOwnDetailAndLeadsBack |
| 2026-11-24 | 45341841412 (PR #992) | testSubtaskIsAddedByClickAndCheckedByClick |
| 2026-11-29 | 46242178178 Versuch 1 | testSubtaskIsAddedByClickAndCheckedByClick |
| 2026-11-29 | 46242178178 Versuch 4 | testSubtaskOpensItsOwnDetailAndLeadsBack |

Immer nur die beiden Unteraufgaben-Tests, beide erfassen „Einkaufen“ über `openDetail("Einkaufen")`.
Andere Tests der Klasse rufen denselben Hilfsschritt mit anderen Wörtern und scheitern nie (Auffälligkeit,
noch ungeklärt). Die PRs berühren Erfassung, Detail und Hilfscode nicht. Die xcresult-Bündel der roten
Versuche sind überschrieben (Artefaktname je Versuch gleich); Versuch 4 zeigt im Log vorher
„Thread running at User-interactive QoS waiting on a lower QoS thread“ und „Wait for … to idle“.

## Related Files
- `LooseEndsUITests/MacUITestSupport.swift:119-133` — `macCapture`: Klick ins Feld, `typeText(text + "\n")`,
  Prädikat „leer oder Platzhalter“, 5 s.
- `LooseEndsUITests/MacDetailClickTests.swift:154,181` — die zwei betroffenen Tests (`openDetail("Einkaufen")`).
- `LooseEnds/Views/InboxDrawerView.swift:86-136` — Schreibzeile: `TextField` mit `.onSubmit(save)`; `save()`
  leert `text` nur bei Erfolg, bei Fehler `Logger.error` + `saveFailed`; leerer Text → nichts.
- `.github/workflows/ci.yml` — Job Mac Gallery, Schritt „Run the click test in the sandbox (#544)“.

## Existing Patterns
- Wiederholungs-Workflow für Mac-Tests: `.github/workflows/mac-panel-repeat.yml` (#978), Auswertung
  `scripts/mac_panel_repeat_summary.py` — Vorlage für einen Wiederholungslauf der Klicktests.
- #882/#1023: Abfrageschleife statt einmaliger Erwartung (`macWait`).

## Mögliche Ursachen (zu prüfen in /20-analyse)
1. Wartezeit zu kurz: App auf dem CI-Mac ausgelastet, Speichern/Leeren > 5 s.
2. Return geht verloren oder kommt vor dem Binding-Update an → `onSubmit` sieht leeren/teilweisen Text.
3. `CaptureService.save` wirft → Feld behält Text (Produktfehler, Log `Capture from the writing line failed`).
4. Fokus/Einfügestelle: Text landet doppelt oder in einem anderen Zustand (z. B. Feld zeigt „EinkaufenEinkaufen“).
5. Wortspezifisch: Autokorrektur/Rechtschreibprüfung macOS ersetzt „Einkaufen“ (deutsches Wort auf englischem System).

## Recherche
- Keine bekannte Meldung zu genau diesem Muster (macOS, `typeText` + `\n`, SwiftUI `TextField`).
- Verwandt: XCUITest verliert Zeichen auf iOS-27-Geräten seit Xcode 27 GA (FB24932647,
  https://developer.apple.com/forums/thread/849249) — iOS-Gerät, nicht Mac, aber gleiche Xcode-Version.
- Autokorrektur aktualisiert das Binding nicht immer (https://developer.apple.com/forums/thread/765012).

## Dependencies / Dependents
Nur Testcode und CI; Produktcode nur, falls Ursache 3 oder 5 bestätigt wird.

## Risks
- Ohne Reproduktion kein Fix (Regel #804). Reproduktion nur in der CI (Mac-Bilder nie von Hennings Mac).
- Eine bloß verlängerte Wartezeit würde einen echten Fehler (Ursache 3/5) verdecken.

## Diagnose (laufend)
- Lauf 46282416758 (2026-11-29): beide Einkaufen-Tests je 20× isoliert, Arm „Einkaufen“ und „Einkaufen gehen“:
  0 von 80 rot. Das einzelne Wort allein löst den Fehler nicht aus; isoliert nicht reproduzierbar.
- Lauf 46290500497: volle Klasse wie im Pflichtjob, 6 Maschinen × 3 Durchgänge, Diagnose im Hilfsschritt
  (Feldinhalt 5 s/30 s, Fokus, Fensterbild).
- Ergebnis Lauf 46290500497: **reproduziert**, 1 von 36 Einkaufen-Durchgängen (Slot 3, Durchgang 1,
  testSubtaskOpensItsOwnDetailAndLeadsBack). Feld hält „Einkaufen“ nach 5 s und nach 30 s, Fokus im Feld,
  „Now 0“ (nichts erfasst), kein App-Fehlerlog (Speichern hat nicht geworfen). Tippen dauerte 6 s für 10 Tasten
  (App ausgelastet). Damit: keine zu kurze Wartezeit; Return löst kein Erfassen aus. Ursachen 1 und 3 verworfen.
  Offen: Return gar nicht angekommen/geschluckt, oder `onSubmit` sieht ein noch leeres Binding (Ereignisstau).
- Lauf 46294412601: Diagnose-Log im `save()` (Text beim Absenden) + zweites Return nach Fehlschlag, 8 × 3.
- Ergebnis Lauf 46294412601: 0 von 48 Einkaufen-Durchgängen rot (ein fremder Fehlschlag: Menüleistenfeld,
  #978-Bereich). Gesamtrate in der vollen Klasse: 1 von 84. Die zwei Hypothesen (Return verloren vs. leeres
  Binding beim Absenden) lassen sich mit dieser Rate nicht billig trennen.

## Analysis

**Type:** Bug (Testtechnik unter Last; Produktfehler nicht belegt)

**Befund:** Reproduziert (Lauf 46290500497): Return erfasst nicht, Feld hält den Text dauerhaft mit Fokus, kein
App-Fehler, App stark ausgelastet (10 Tasten in 6 s). `typeText("Einkaufen\n")` schickt Buchstaben und Return in
einem Schwall; unter Last kommen sie gestaut an.

**Affected Files:**
- `LooseEndsUITests/MacUITestSupport.swift` (MODIFY): `macCapture` tippt den Text ohne Return, wartet per
  `macWait`, bis das Feld genau den Text zeigt, drückt dann Return mit `typeKey(.return, [])` und wartet bis 10 s
  auf das leere Feld. Scheitert es, nennt die Meldung Feldinhalt und Fokus und hängt ein Fensterbild an.
- Kein Produktcode.

**Scope/Risk:** 1 Datei, ~25 LoC Testcode; trifft alle 10 Aufrufer von `macCapture` (Mac-Galerie, Klick-, Tastatur-,
Store-Bilder-Tests). Niedrig.

**Technical Approach:** Return erst, wenn die App die Buchstaben verarbeitet hat (Feldwert = Text). Das nimmt
der Hypothese „leeres Binding beim Absenden“ den Boden; geht Return trotzdem verloren, sagt die neue Meldung es
eindeutig (Text da, Fokus da). Kein zweites Return als Rettung: das würde einen echten Fehler verdecken.

**Alternativen:**
- Nach Fehlschlag ein zweites Return (verworfen: verdeckt einen möglichen Produktfehler).
- Nur Wartezeit verlängern (verworfen: Diagnose 2 zeigt, dass das Feld auch nach 30 s voll bleibt).
- Produktseitig in `save()` den Feldinhalt statt des Bindings lesen (verworfen: SwiftUI gibt den Feldeditor nicht
  heraus; ohne Beleg für einen Produktfehler kein Eingriff in die Schreibzeile).

**Nachweis (Grenze offen benannt):** Grundrate 1 von 84. Nachweis: Diagnose-Workflow mit dem Fix (8 × 3 volle
Klasse) ohne Einkaufen-Fehlschlag plus mehrere grüne Mac-Gallery-Läufe. Statistisch belegt das nur eine deutliche
Senkung, keinen Nullwert; tritt der Fehler danach wieder auf, liefert die neue Meldung die Unterscheidung.

**Open Questions:** keine an den PO (rein technisch).
