---
entity_id: fix-918-mac-field-kept
type: bugfix
created: 2026-11-29
updated: 2026-11-29
status: draft
workflow: fix-918-mac-field-kept
---

# Spec: Mac-Hilfsschritt `macCapture` trennt Return vom Text (#918)

## Approval

- [ ] Approved

## Purpose

Die Mac-Klicktests (Job „Mac Gallery (macOS)“) scheitern sporadisch im Hilfsschritt `macCapture` mit „Field kept Einkaufen“: Das Schreibfeld der Startseite bleibt nach `typeText("Einkaufen\n")` gefüllt, nichts wird erfasst. Reproduziert in Lauf 46290500497 (Feld hielt „Einkaufen“ auch nach 30 s, Fokus im Feld, kein App-Fehler, App stark ausgelastet). Der Hilfsschritt schickt Buchstaben und Return in einem Schwall; er soll stattdessen warten, bis die App die Buchstaben verarbeitet hat, und erst dann Return senden. Nur Testcode ändert sich, kein Produktcode.

Analyse mit Belegen: `docs/context/fix-918-mac-field-kept.md`, Abschnitte „Diagnose“ und „Analysis“.

## Source

- **File:** `LooseEndsUITests/MacUITestSupport.swift`
- **Identifier:** `func macCapture(_ text: String, in app: XCUIApplication)`

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `macWait(timeout:until:)` in `MacUITestSupport.swift` | module | Vorhandene Abfrageschleife (0,25 s Takt), wartet auf Feldwert und leeres Feld |
| `macShot(_:_:)` und `macMainWindow(of:)` in `MacUITestSupport.swift` | module | Fensterbild als Anhang bei Fehlschlag |
| `LooseEnds/Views/InboxDrawerView.swift` (`TextField`, `.onSubmit(save)`, id `startCaptureField`) | module | Schreibfeld; unverändert |
| XCUITest (`typeText`, `typeKey`, `hasKeyboardFocus`) | framework | Tastatureingabe auf dem Mac |
| CI-Job „Mac Gallery (macOS)“ | ci | Einzige Umgebung, in der Mac-UI-Tests laufen (nie auf Hennings Mac) |
| `MacGalleryTests`, `MacDetailClickTests`, `MacKeyboardTests`, `MacStoreScreenshotsTests` | module | Die 10 Aufrufer von `macCapture`; ihr Code bleibt unverändert |

## Scope

### Affected Files
| File | Change Type | Description |
|------|-------------|-------------|
| LooseEndsUITests/MacUITestSupport.swift | MODIFY | `macCapture`: Text ohne Return tippen, per `macWait` auf den Feldwert warten, dann Return, dann bis 10 s auf leeres Feld; Fehlmeldung mit Feldwert und Fokus samt Fensterbild |

### Estimated Changes
- Files: 1 (nur Testcode)
- LoC: +25/-5, App-LoC 0

## Implementation Details

Neuer Ablauf in `macCapture` (Signatur unverändert):

1. Feld suchen, klicken, `field.typeText(text)` ohne `"\n"`.
2. `macWait` bis der Feldwert genau `text` ist. Gelingt das nicht, `XCTFail` mit dem tatsächlichen Feldinhalt; kein Return.
3. `field.typeKey(.return, modifierFlags: [])`.
4. `macWait` bis zu 10 s auf das leere Feld, mit demselben Prädikat wie heute (Wert `nil`, leer, Platzhalter oder „What should I remember?“). Gelingt es, kehrt die Funktion zurück.
5. Bei Fehlschlag: `macShot(macMainWindow(of: app), "mac-capture-field-kept")` und `XCTFail("Field kept <text>: value=<Feldwert> focus=<hasKeyboardFocus>")`. Kein zweites Return als Rettung, weil es einen echten Fehler verdecken würde.

Die Diagnose-Ausgaben aus Zweig `diag-918` (`DIAG918`, Bilder `diag918-*`, zweites Return) gehören nicht in den Fix; der Zweig `fix-918-mac-field-kept` geht von `origin/main` aus.

### Alternativen (verworfen)
- Nach Fehlschlag ein zweites Return: verdeckt einen möglichen Produktfehler.
- Nur die Wartezeit verlängern: Diagnose zeigt, dass das Feld auch nach 30 s voll bleibt.
- Produktseitig `save()` den Feldinhalt statt des Bindings lesen lassen: SwiftUI gibt den Feldeditor nicht heraus, und ohne Beleg für einen Produktfehler kein Eingriff in die Schreibzeile.

### Nachweisgrenze
Die Grundrate beträgt 1 von 84 Durchgängen der vollen Klasse (Läufe 46290500497 und 46294412601). Der Nachweis belegt deshalb nur eine deutliche Senkung, keinen Nullwert. Tritt der Fehler danach wieder auf, unterscheidet die neue Meldung (Text da, Fokus da, Return ohne Wirkung) die Hypothesen „Return verloren“ und „Absenden sieht leeres Binding“.

## Test Plan

Die Wirkung ist nur in der CI auf macOS prüfbar; Mac-UI-Tests laufen nie auf Hennings Mac. Ein Schutztest im Skript-Testbereich ist für eine XCUITest-Wartelogik nicht sinnvoll.

### Automated Tests (TDD RED)
- [ ] Test 1: GIVEN die Klasse `MacDetailClickTests` läuft wie im Pflichtjob (volle Klasse, unter Last) WHEN `macCapture("Einkaufen")` mit dem alten Ablauf Text und Return in einem Schwall tippt THEN bleibt das Feld in seltenen Fällen gefüllt. RED-Nachweis: reproduzierter Fehlschlag aus Lauf 46290500497 (Feld hielt „Einkaufen“ 30 s, Fokus im Feld, „Now 0“).
- [ ] Test 2: GIVEN dasselbe Setup mit dem neuen Ablauf WHEN `macCapture` den Text tippt, auf den Feldwert wartet und dann Return sendet THEN ist das Feld leer und die Aufgabe erfasst; alle Aufrufer in `MacGalleryTests`, `MacDetailClickTests`, `MacKeyboardTests` und `MacStoreScreenshotsTests` laufen unverändert grün.
- [ ] Test 3: GIVEN ein Fehlschlag des Erfassens WHEN `macCapture` scheitert THEN nennt die Meldung „Field kept <text>: value=… focus=…“ und hängt das Bild `mac-capture-field-kept` an.

GREEN-Nachweis: die CI-Läufe in der Definition of Done.

## Acceptance Criteria

- **AC-1:** GIVEN `macCapture` wird mit einem Text aufgerufen WHEN der Text getippt wird THEN enthält der `typeText`-Aufruf kein Return, und `typeKey(.return, modifierFlags: [])` wird erst gesendet, nachdem `macWait` den Feldwert genau gleich dem Text gesehen hat (Return ist vom Text getrennt).
- **AC-2:** GIVEN das Feld zeigt den Text nicht innerhalb der Wartezeit WHEN `macCapture` läuft THEN scheitert es mit dem tatsächlichen Feldinhalt und sendet kein Return.
- **AC-3:** GIVEN das Feld bleibt nach Return 10 s gefüllt WHEN `macCapture` scheitert THEN lautet die Meldung „Field kept <text>: value=<Feldwert> focus=<hasKeyboardFocus>“, das Fensterbild `mac-capture-field-kept` hängt am Test, und es gibt kein zweites Return.
- **AC-4:** GIVEN alle 10 Aufrufer von `macCapture` (Mac Gallery, Klick-, Tastatur-, Store-Bilder-Tests) WHEN der Job „Mac Gallery (macOS)“ auf dem PR läuft THEN sind sie ohne Änderung an ihrem Code grün.
- **AC-5:** GIVEN die Änderung WHEN der Diff gegen `origin/main` geprüft wird THEN betrifft er genau eine Datei (`LooseEndsUITests/MacUITestSupport.swift`), ohne Produktcode und ohne Diagnose-Reste aus `diag-918`.

## Definition of Done (außerhalb der ACs)

- [ ] Wiederholungsnachweis: Diagnose-Workflow (8 Maschinen × 3 volle Klassenläufe) mit dem Fix ohne „Field kept“ (Grundrate vorher 1 von 84; belegt nur Senkung, keinen Nullwert). Läufe stehen erst nach der Umsetzung fest und sind deshalb kein AC.
- [ ] Mehrere grüne Läufe des Jobs „Mac Gallery (macOS)“ auf dem PR.
- [ ] Gerätestufe: „Kein Pfad der Geräteliste berührt.“

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine
- **Rationale:** Nur die Eingabelogik eines Mac-UI-Testhelfers ändert sich; keine Struktur-, Daten- oder Schnittstellenentscheidung, keine bestehende ADR betroffen.

## Changelog

- 2026-11-29: Initial spec created
