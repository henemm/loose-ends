# Adversary Dialog — fix-918-mac-field-kept
Spec: docs/specs/bugfix/fix-918-mac-field-kept.md
Datum: 2026-11-29 20:36

## Checkliste
- [x] **AC-1:** GIVEN `macCapture` wird mit einem Text aufgerufen WHEN der Text getippt wird THEN enthält der `typeText`-Aufruf kein Return, und `typeKey(.return, modifierFlags: [])` wird erst gesendet, nachdem `macWait` den Feldwert genau gleich dem Text gesehen hat (Return ist vom Text getrennt).
- [x] **AC-2:** GIVEN das Feld zeigt den Text nicht innerhalb der Wartezeit WHEN `macCapture` läuft THEN scheitert es mit dem tatsächlichen Feldinhalt und sendet kein Return.
- [x] **AC-3:** GIVEN das Feld bleibt nach Return 10 s gefüllt WHEN `macCapture` scheitert THEN lautet die Meldung „Field kept <text>: value=<Feldwert> focus=<hasKeyboardFocus>“, das Fensterbild `mac-capture-field-kept` hängt am Test, und es gibt kein zweites Return.
- [ ] **AC-4:** GIVEN alle 10 Aufrufer von `macCapture` (Mac Gallery, Klick-, Tastatur-, Store-Bilder-Tests) WHEN der Job „Mac Gallery (macOS)“ auf dem PR läuft THEN sind sie ohne Änderung an ihrem Code grün.
- [x] **AC-5:** GIVEN die Änderung WHEN der Diff gegen `origin/main` geprüft wird THEN betrifft er genau eine Datei (`LooseEndsUITests/MacUITestSupport.swift`), ohne Produktcode und ohne Diagnose-Reste aus `diag-918`.

## Dialog

### Runde 1
**Adversary:** Diff gelesen (git diff, 19+/8-). Pruefe je AC gegen den Code.

Confirmation:
  AC: AC-1
  Code reference: LooseEndsUITests/MacUITestSupport.swift:127
  Evidence: typeText(text) ohne "\n"; Return (typeKey(.return, modifierFlags: []), Zeile 132) steht hinter dem guard auf macWait(until: field.value as? String == text), Zeile 128. Kein anderer Weg zu Zeile 132. CONFIRMED.

Confirmation:
  AC: AC-2
  Code reference: LooseEndsUITests/MacUITestSupport.swift:129
  Evidence: guard-else: XCTFail("Field shows <Feldwert|nil> instead of <text>") und return, vor dem Return. CONFIRMED.

Confirmation:
  AC: AC-3
  Code reference: LooseEndsUITests/MacUITestSupport.swift:134
  Evidence: nach 10 s ohne leeres Feld: macShot(..., "mac-capture-field-kept"), dann XCTFail("Field kept \(text): value=... focus=...") (Zeile 136); genau ein typeKey in der Datei (grep), kein zweites Return. hasKeyboardFocus ueber value(forKey:) ist im Repo schon etabliert (MacDetailClickTests.swift:21, MacKeyboardTests.swift:129, laufen in CI); XCTest-Header enthalten das Attribut nicht oeffentlich (grep ohne Treffer), Zugriff ist KVC wie im Bestand, Ausfall faellt per `?? false` auf false, wuerfe aber bei NSUnknownKeyException (siehe F001). CONFIRMED mit Vorbehalt.

Confirmation:
  AC: AC-5
  Code reference: LooseEndsUITests/MacUITestSupport.swift:122
  Evidence: git diff origin/main --stat ausserhalb docs: genau MacUITestSupport.swift (+19/-8). grep DIAG918/diag918 in LooseEndsUITests: keine Treffer; nur ein typeKey. CONFIRMED.

AC-4 (Aufrufer): 10 Aufrufer per grep (MacStoreScreenshotsTests:23, MacDetailClickTests:270/294, MacGalleryTests:31/128/134, MacKeyboardTests:28/303, MacUITestSupport:152 -- Helfer macOpenDetail) unveraendert, Signatur macCapture(_:in:) gleich, TEST BUILD SUCCEEDED in build-output.txt. Gruen im CI-Job "Mac Gallery (macOS)" ist NICHT belegbar vor Push: OFFEN.

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: LooseEndsUITests/MacUITestSupport.swift:135
  Description: value(forKey:"hasKeyboardFocus") liegt nur im Fehlerpfad und kann bei einem Key, den die SDK nicht kennt, mit NSUnknownKeyException die eigentliche Meldung "Field kept" verschlucken.
  Spec requirement: AC-3 -- Meldung mit focus=<hasKeyboardFocus>
  Conflict: Risiko nur theoretisch: dieselbe Abfrage laeuft in MacDetailClickTests.swift:21 und MacKeyboardTests.swift:129 in CI, der Key existiert also zur Laufzeit.
  Remediation: keine noetig.

**Implementierer:** (nicht beteiligt)

### Runde 2
**Adversary:** Bohre bei Edge Cases nach.
- Sonderzeichen/Umlaute: Aufrufertexte "Rasen maehen", "Buecher sortieren", "Blumen giessen" (mit Umlauten/ss), "Heute Aufgabe 12", Store-Texte via LaunchLanguage.phrase. Swift String == vergleicht kanonisch aequivalent (NFC/NFD egal); typeText ist unveraendert gegenueber vorher. Keine Interpunktion/Zeilenumbrueche in den Texten, die der Feldwert anders zurueckgeben koennte. Vorbehalt: ein Text mit fuehrendem/abschliessendem Leerzeichen wuerde den Gleichheitstest scheitern lassen; keiner der Aufrufer hat das.
- Feld schon gefuellt: dann waere value == alt+text, Test scheitert in Zeile 129 mit dem tatsaechlichen Inhalt (gewollt, kein Return). Vorher wurde ein Rest still miterfasst; Aufrufer rufen aber jeweils nach geleertem Feld auf.
- value als Nicht-String: macFieldIsEmpty (Zeile 141) wertet nil/Nicht-String als leer (wie das alte Praedikat value == nil); Zeile 128 wertet es als "nicht gleich text" -> Fail mit "nil". Konsistent.
- Platzhalter: value == placeholderValue oder "What should I remember?" gilt als leer, wie zuvor. NSPredicate-Auswertung (Apple forum 86653) ist durch Direktvergleich ersetzt, gleiche Semantik.
- @MainActor: macWait nimmt @MainActor-Closure, macCapture und macFieldIsEmpty sind @MainActor; macFieldIsEmpty ist private in einer extension XCTestCase und wird aus der Closure ohne self aufgerufen -- kompiliert laut build-output.txt (TEST BUILD SUCCEEDED).
- Timing: macWait Takt 0,25 s, Gesamt bis 20 s je Aufruf im Fehlerfall; Aufrufer mit 12 Texten behalten im Erfolgsfall die Dauer. Die alte 5-s-Frist ist auf 10 s verlaengert (spec-konform).
- Race: die Hypothese "Absenden sieht leeres Binding" wird durch Warten auf den Feldwert nicht sicher behoben (Wert in Accessibility kann dem SwiftUI-Binding vorauslaufen); Spec nennt das als Nachweisgrenze (1 von 84), DoD-Wiederholungslauf offen.

Finding:
  ID: F002
  Severity: LOW
  Category: edge_case
  Code reference: LooseEndsUITests/MacUITestSupport.swift:128
  Description: Der Wartegrund "Feldwert == text" ist Accessibility-Sicht, nicht Binding-Stand; Wirksamkeit gegen die seltene Rate (1/84) ist nur ueber CI-Wiederholungen belegbar.
  Spec requirement: AC-4 / DoD Wiederholungsnachweis
  Conflict: Kein Code-Fehler, aber Wirkung unbewiesen bis zum CI-Lauf.
  Remediation: Wiederholungsnachweis laut DoD fahren.

**Implementierer:** (nicht beteiligt)

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`). Betrifft nur Testcode, keine Produktions-Schreibstellen.

## Verdict

═══════════════════════════════════════
VERDICT: AMBIGUOUS
═══════════════════════════════════════
AC-1, AC-2, AC-3, AC-5 bewiesen (Code-Ebene, Build gruen). AC-4 (Aufrufer gruen im CI-Job "Mac Gallery (macOS)") ist vor dem Push nicht belegbar und bleibt offen; Aufrufer und Signatur sind unveraendert.
Tests: Mac-UI-Tests laufen nur in der CI; lokal nur Kompilierung (TEST BUILD SUCCEEDED), 0 ausgefuehrt
Findings: F001 LOW, F002 LOW

## Geprüfte Dateien

- sha256:8760cd4d1bf6442fc3433c0cc39e49f774c76a5f6800bbd3c8de70e6b95adbaa  LooseEndsUITests/MacUITestSupport.swift

## Prüfbasis

- base: adb8111cf042173abc433490f1b2b9f52235c5b0
- blob:630516ecaf8b7dbebe8b18179d67008241db605c  LooseEndsUITests/MacUITestSupport.swift

## Geprüfte Dateien

- sha256:8760cd4d1bf6442fc3433c0cc39e49f774c76a5f6800bbd3c8de70e6b95adbaa  LooseEndsUITests/MacUITestSupport.swift

## Prüfbasis

- base: adb8111cf042173abc433490f1b2b9f52235c5b0
- blob:630516ecaf8b7dbebe8b18179d67008241db605c  LooseEndsUITests/MacUITestSupport.swift
