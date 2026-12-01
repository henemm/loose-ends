# Adversary Dialog — feat-1015-inhalt-auswahl
Spec: docs/specs/feat-1015-inhalt-auswahl.md
Datum: 2026-12-01 21:18

## Checkliste
- [x] **AC-1:** Standard ist alles sichtbar: ohne gespeicherte Wahl ist kein Eintrag verborgen, keine Mehr-Zeile steht da, und die Startseite sieht aus wie vor #1015. Test: `IndexSettingsTests` (Standard), `FieldsSmokeTests` (alle `viewRow_*` ohne Argument da, `indexMore` fehlt).
- [x] **AC-2:** Wählbar sind elf Einträge: Als nächstes, Fällig, Schnell, Alt, Wartet, Wiederkehrend, Geparkt, Etiketten, Projekte, Lose Enden, Erledigt. „Start“ (Mac und breites iPad, ⌘1) ist nie wählbar und bleibt immer stehen. Test: `IndexSettingsTests` (elf Einträge, kein Start), `FieldsSmokeTests` (elf Schalter `indexSwitch_<raw>`).
- [x] **AC-3:** Gespeichert wird die Menge der ausgeblendeten Einträge in Defaults und im iCloud-Schlüsselwertspeicher unter `hiddenIndexEntries`; unbekannte Namen werden ignoriert; ein anderes Gerät übernimmt die Wahl. Test: `IndexSettingsTests` (unbekannter Name), `DetailFieldsTests` (Store-Round-Trip und iCloud-Übernahme).
- [x] **AC-4:** Einstellungen › Felder hat den Abschnitt „Inhalt“ mit einem Schalter `indexSwitch_<raw>` je wählbarem Eintrag in der Reihenfolge des Inhalts und dem Fußtext „Ausgeschaltetes steht unter „weitere“ am Ende des Inhalts, ein Tipp holt es hervor. Etiketten und Projekte gibt es nur, solange ihr Feld an ist. Gilt auf allen deinen Geräten.“ Ein Schalter aus verbirgt den Eintrag, an zeigt ihn wieder. Test: `FieldsSmokeTests`.
- [x] **AC-5:** Sind Einträge verborgen, steht am Ende des Inhalts grau die Zeile „N weitere“ mit `chevron.down` (Kennung `indexMore`, VoiceOver-Hinweis „Zeigt die ausgeblendeten Einträge“); sind keine verborgen, fehlt sie. N ist die Zahl der tatsächlich verborgenen Einträge: seltene Ansichten ohne Aufgabe fehlen wie heute ganz und zählen nicht. Test: `ContentsIndexTests` (N, leere seltene Ansicht), `FieldsSmokeTests`.
- [x] **AC-6:** Etiketten und Projekte: ist ihr Feld aus, fehlt die Zeile ganz wie heute (#538 AC-5), steht nicht unter „weitere“ und zählt nicht in N; ihr Schalter im Abschnitt „Inhalt“ ist gesperrt und trägt die Zusatzzeile „Feld „Etikett“ ist aus“ bzw. „Feld „Projekt“ ist aus“. Test: `ContentsIndexTests`, `FieldsSmokeTests`.
- [x] **AC-7:** Eine ausgeblendete Etiketten-Zeile nimmt ihre Wörter (die Etikettennamen unter der Zeile) mit; beim Aufklappen erscheint sie samt Wörtern. Test: `ContentsIndexTests` (verborgene Etiketten-Zeile hat keine Wörter in der sichtbaren Teilung), `FieldsSmokeTests`.
- [x] **AC-8:** Ein Tipp auf „N weitere“ lässt die verborgenen Einträge an ihrem Platz in ihrer Gruppe erscheinen (sanfte Animation, `.snappy`); die Zeile heißt dann „Weniger anzeigen“ mit `chevron.up` und dem Hinweis „Blendet sie wieder aus“; ein zweiter Tipp verbirgt sie wieder. Test: `FieldsSmokeTests` (aufklappen, zuklappen).
- [x] **AC-9:** Der Klappzustand wird nicht gespeichert: nach einem Neustart und beim Wechsel der Seite ist der Inhalt wieder zugeklappt. Test: `FieldsSmokeTests` (Neustart mit Argument, `indexMore` zeigt „N weitere“).
- [x] **AC-10:** Eine geöffnete Ansicht (Mac und breites iPad, `selected`) bleibt an ihrem Platz sichtbar, auch wenn sie ausgeblendet ist, und zählt nicht in N. Test: `IndexSettingsTests` (`keep`), `ContentsIndexTests` (N ohne `keep`).
- [x] **AC-11:** Eine Gruppe ohne sichtbare Zeile entfällt samt ihrem Restabstand (kein leerer Streifen im Inhalt). Test: `ContentsIndexTests` (leere Gruppe fehlt).
- [x] **AC-12:** Die Wahl gilt auf der iPhone-Startseite und in der Seitenleiste auf Mac und breitem iPad (`SidebarView.indexGroups`, zwei Aufrufer, dieselbe Teilung). Test: `ContentsIndexTests` (eine Teilung, beide Aufrufer), `FieldsSmokeTests` (iPhone).
- [x] **AC-13:** Die Zahlen bleiben unberührt: die Start-Zeile mit `nowCount` und die Zahlen der sichtbaren Zeilen sind dieselben wie ohne Wahl (#637). Test: `ContentsIndexTests` (Zahl je Zeile gleich mit und ohne Wahl).
- [x] **AC-14:** DE und EN stehen im Katalog (`Localizable.xcstrings`) für alle neuen Schlüssel der Tabelle „Neue sichtbare Texte“; Katalogwächter (`scripts/test_catalog_languages.py`) grün. Test: Skript-Test in der CI.
- [x] **AC-15:** Kein neues Modellfeld und kein CloudKit-Schema; unter UI-Tests ist ohne Argument alles an und alles sichtbar, `--ui-testing-index-hidden <raw,raw>` setzt die Wahl. Test: `scripts/test_cloudkit_schema.py` unverändert grün, `FieldsSmokeTests`.

## Dialog

### Runde 1
**Adversary:** Beweis je AC verlangt: Code-Pfad plus Test. Eigene Läufe: `sim-unit ContentsIndexChoiceTests` bestanden (adversary-choice.txt), `test_catalog_languages.py` OK (9), `test_cloudkit_schema.py` OK (2), vorhandener Beleg test-run-output.txt (FieldsSmokeTests 12/12).
Bohrpunkte: (1) keep: `arrange` reicht `selected` als `keep` durch, `split(..., keep:)` nimmt keep aus hidden, also nicht in N; beide Aufrufer in SidebarView reichen `selection`. (2) Klappzustand ist `@State`, nicht gespeichert; Seitenwechsel siehe F001. (3) Leere Gruppen werden in `arrange` gefiltert, der Spacer steht nur bei index>0 der gefilterten Liste, kein Restabstand. (4) Katalog: alle sieben Texte vorhanden, DE-Wortlaut exakt wie Spec-Tabelle (EN ist Schluessel, wie im Repo ueblich). (5) Unbekannte Namen: compactMap ignoriert; takeCloud schreibt nur bei Unterschied; Argument ohne Wert gibt .standard. (6) tags/projects aus: Zeile fehlt im Input, zaehlt nicht; Schalter `.disabled` mit Zusatzzeile. (7) viewRow_* unveraendert, nur Filter. (8) App-Code +196/-6 inkl. Katalog, Funktionen kurz.
**Implementierer:** (nicht beteiligt, Kontextisolation)

### Runde 2
**Adversary:** Nachbohren. F001: `expanded` lebt im `ContentsIndex`, der auf iPhone als Wurzel der Navigation stehen bleibt, und in der Mac-Seitenleiste dauerhaft; ein Zurueck oder Seitenwechsel setzt ihn nicht zurueck, kein Test deckt den Seitenwechsel (nur Neustart). F002: `expanded` bleibt true, wenn hiddenCount durch Schalter auf 0 faellt; naechstes Verbergen erscheint aufgeklappt ohne Mehr-Zeile-Tipp. F003: `stored` verwirft unbekannte Namen beim Schreiben, ein neueres Geraet verliert sie. F004: 6 Dateien statt 4-5 (Scoping-Limit, Katalog und Neue Datei mitgezaehlt). Keine Stoerung bei Zahlen (AC-13) oder keep gefunden.
**Implementierer:** (nicht beteiligt)

Finding:
  ID: F001
  Severity: MEDIUM
  Category: spec_violation
  Code reference: LooseEnds/Views/StartZones.swift:250
  Description: `@State private var expanded = false` lebt so lange wie die View in der Hierarchie; auf der iPhone-Startseite (Wurzel) und in der Mac-/iPad-Seitenleiste bleibt sie beim Oeffnen einer Liste und Zurueck erhalten.
  Spec requirement: AC-9 - nach Neustart und beim Wechsel der Seite ist der Inhalt wieder zugeklappt.
  Conflict: Nur Neustart ist getestet (FieldsSmokeTests); Seitenwechsel ungetestet und nach SwiftUI-Lebenszyklus sehr wahrscheinlich nicht zugeklappt. Nicht mit eigenem UI-Lauf nachgestellt.
  Remediation: beim Verschwinden bzw. Wechsel von `selected` zuruecksetzen (onDisappear / onChange(of: selected)) und einen UI-Test Aufklappen, Liste oeffnen, Zurueck ergaenzen; oder Spec auf "nur Neustart" praezisieren.

Finding:
  ID: F002
  Severity: LOW
  Category: edge_case
  Code reference: LooseEnds/Views/StartZones.swift:313
  Description: `arrange` zaehlt nur; `expanded` wird nicht zurueckgesetzt, wenn count auf 0 faellt und die Mehr-Zeile verschwindet.
  Spec requirement: AC-5/AC-9
  Conflict: Wieder Verbergen zeigt Eintraege sofort aufgeklappt.
  Remediation: expanded bei hiddenCount == 0 zuruecksetzen.

Finding:
  ID: F003
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Models/IndexSettings.swift:36
  Description: `stored` gibt nur bekannte Eintraege aus; ein Schreibvorgang entfernt unbekannte Namen aus defaults und iCloud.
  Spec requirement: AC-3 - unbekannte Namen werden ignoriert
  Conflict: Ignorieren beim Lesen erfuellt; Verlust bei Schreiben ist vertretbar, aber Vorwaertskompatibilitaet eingeschraenkt.
  Remediation: akzeptieren oder unbekannte Namen durchreichen.

Finding:
  ID: F004
  Severity: LOW
  Category: anti_pattern
  Code reference: LooseEnds/Resources/Localizable.xcstrings:500
  Description: 6 geaenderte Dateien (5 Code/Ressource plus neue Datei), Limit 4-5; LoC +196 liegt unter 250.
  Spec requirement: Scoping-Limit CLAUDE.md
  Conflict: Dateizahl knapp ueber Limit.
  Remediation: Kenntnis nehmen.

Confirmation:
  AC: AC-1
  Code reference: Shared/Models/IndexSettings.swift:29
  Evidence: standard = IndexSettings(stored: nil), nichts verborgen; arrange gibt Gruppen unveraendert, kein Mehr-Button bei count 0; Tests Choice 8/8, Smoke.
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: Shared/Models/IndexSettings.swift:6
  Evidence: elf Faelle in IndexEntry, kein start; Schalter je Eintrag in FieldSettingsView.
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: LooseEnds/App/FieldSettingsStore.swift:99
  Evidence: setIndex schreibt defaults und cloud unter hiddenIndexEntries nur bei Aenderung; takeCloud uebernimmt (Zeile 166), unbekannte Namen per compactMap ignoriert.
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: LooseEnds/Views/FieldSettingsView.swift:64
  Evidence: Abschnitt Contents, Schalter indexSwitch_<raw> in allCases-Reihenfolge, Fusstext exakt laut Katalog (DE geprueft).
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: LooseEnds/Views/StartZones.swift:336
  Evidence: moreButton grau, chevron.down, id indexMore, Hint "Shows the hidden contents entries"; N zaehlt nur gegebene Zeilen (Test seltene Ansicht).
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: LooseEnds/Views/FieldSettingsView.swift:83
  Evidence: disabled bei Feld aus, Zusatzzeile "Field Tag/Project is off"; Zeile nicht im Input, also nicht in N (Test AC-6).
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: LooseEnds/Views/StartZones.swift:313
  Evidence: arrange filtert ganze IndexLine samt words; Test "takes its words along".
  Status: CONFIRMED

Confirmation:
  AC: AC-8
  Code reference: LooseEnds/Views/StartZones.swift:336
  Evidence: withAnimation(.snappy) toggle, "Show less" mit chevron.up, Hint "Hides them again"; Smoke-Test auf/zu.
  Status: CONFIRMED

Confirmation:
  AC: AC-10
  Code reference: LooseEnds/Views/SidebarView.swift:127
  Evidence: selected wird als keep durchgereicht (Zeilen 117 und 127), split nimmt keep aus hidden und zaehlt es nicht; Test keep: .system(.due).
  Status: CONFIRMED

Confirmation:
  AC: AC-11
  Code reference: LooseEnds/Views/StartZones.swift:315
  Evidence: .filter { !$0.isEmpty } vor dem ForEach, Spacer nur index>0; Test leere Gruppe.
  Status: CONFIRMED

Confirmation:
  AC: AC-12
  Code reference: LooseEnds/Views/SidebarView.swift:117
  Evidence: beide Aufrufer reichen indexSettings an dieselbe ContentsIndex.arrange.
  Status: CONFIRMED

Confirmation:
  AC: AC-13
  Code reference: LooseEnds/Views/StartZones.swift:313
  Evidence: arrange veraendert count nicht; Test numbersUnchanged.
  Status: CONFIRMED

Confirmation:
  AC: AC-14
  Code reference: LooseEnds/Resources/Localizable.xcstrings:501
  Evidence: vier neue Schluessel mit DE exakt laut Tabelle, uebrige vorhanden; test_catalog_languages.py OK.
  Status: CONFIRMED

Confirmation:
  AC: AC-15
  Code reference: LooseEnds/App/FieldSettingsStore.swift:76
  Evidence: forUITests setzt index aus indexHidden(arguments:), ohne Argument standard; Argument ohne Wert gibt standard; kein Modell/Schema (cloudkit-Test OK).
  Status: CONFIRMED

AC-9: AMBIGUOUS (Neustart bewiesen, Seitenwechsel siehe F001).


### Runde 3
**Adversary:** Fix F001/F002 geprüft. `LooseEnds/Views/StartZones.swift:309` setzt `expanded = false` bei Wechsel von `selected`, `:310` bei hiddenCount == 0. Eigener Lauf `test FieldsSmokeTests/testContentsFoldsAgainAfterOpeningAList` bestanden (adversary-r3.txt, 1 Test, 0 Fehler); RED-Beleg fix-f001-red.txt zeigt „…folded again: Show less“ vor dem Fix; test-run-output.txt: FieldsSmokeTests „Executed 13 tests, 0 failures“, Suites IndexSettings/ContentsIndexChoice bestanden. AC-10-Gegenprobe: `arrange` bekommt weiter `keep: selected` (`StartZones.swift:290`), das Zurücksetzen von `expanded` ändert nur das Aufklappen, die offene Ansicht bleibt über `split(keep:)` sichtbar und zählt nicht in N, auch wenn auf Mac/iPad ein verborgener Eintrag gewählt wird (SidebarView.swift:127 reicht `selection` durch). Folge: Auswahl einer Zeile klappt auf Mac/iPad ein, entspricht „Wechsel der Seite“.
**Implementierer:** F003 bewusst offen (Spec fordert nur Ignorieren beim Lesen), F004 laut Spec kein Limitverstoß.

Confirmation:
  AC: AC-9
  Code reference: LooseEnds/Views/StartZones.swift:309
  Evidence: onChange(of: selected) klappt zu; UI-Test Aufklappen, Liste öffnen, Zurück, „3 weitere“ grün (eigener Lauf); Neustart-Test grün.
  Status: CONFIRMED

Finding F001 und F002: BEHOBEN und bestätigt (StartZones.swift:309-310). F003 LOW offen, akzeptiert (Shared/Models/IndexSettings.swift:40, im Issue vermerkt). F004 geschlossen (Zählung laut Spec).

## Herkunft der Vorbedingungen

kein Sprachprofil konfiguriert (`precondition_origins.default_lang`)

## Verdict

═══════════════════════════════════════
VERDICT: VERIFIED
═══════════════════════════════════════
15/15 Punkte bewiesen. F001 und F002 behoben und geprüft, F003 LOW akzeptiert.
Tests: ContentsIndexChoiceTests, IndexSettings, FieldSettingsStore bestanden; FieldsSmokeTests 13 Tests, 0 failed (Beleg), Einzeltest eigener Lauf bestanden; 0 übersprungen.
Regressions: keine gefunden (keep/AC-10 und Zahlen unberührt).

## Geprüfte Dateien

- sha256:6a8d41149a3fd1cb8b327dd25e2a082e9cf6ae7314a27c7c8331c4b63a118fef  LooseEnds/App/FieldSettingsStore.swift
- sha256:6c5e203ade1e8bc0d73044d09b116babd76c431dfcaaf6455886734501020631  LooseEnds/Resources/Localizable.xcstrings
- sha256:b3840b038a5187ece7132d3cfd9cd26bc2c040cda6b35b55e88ffafd24749b08  LooseEnds/Views/FieldSettingsView.swift
- sha256:1fa7cae17d7aeeb1301f738f5c6aa627235894585e5929a9761e45811ca3e7a7  LooseEnds/Views/SidebarView.swift
- sha256:f4381ee8627f0299762f2a88a6bb745db7562cd8fec1faf8677f5fb624480878  LooseEnds/Views/StartZones.swift
- sha256:29154769b5c8f8f3c33b157797c6dd4db3c58b6333d39bc0f2b44ebe390c4e10  Shared/Models/IndexSettings.swift

## Prüfbasis

- base: fa30411b0138053142d651df826548c704828f51
- blob:2243c48c71a98339783e78b94fa98f28f7d4fa6d  LooseEnds/App/FieldSettingsStore.swift
- blob:676901790c26edac246c6ca5c4437a1d61fcb094  LooseEnds/Resources/Localizable.xcstrings
- blob:b59356623c6918b6d0734c425b90aec7b7b12ffb  LooseEnds/Views/FieldSettingsView.swift
- blob:f3f82cb48b9755a16e9799fde07b7cbe88c782ca  LooseEnds/Views/SidebarView.swift
- blob:7ffe8f7d98442a7052406ac5618a73d0f71c6e0e  LooseEnds/Views/StartZones.swift
- blob:2991d06c527d21f66040c6949ebe37e3d5320969  Shared/Models/IndexSettings.swift

## Geprüfte Dateien

- sha256:6a8d41149a3fd1cb8b327dd25e2a082e9cf6ae7314a27c7c8331c4b63a118fef  LooseEnds/App/FieldSettingsStore.swift
- sha256:6c5e203ade1e8bc0d73044d09b116babd76c431dfcaaf6455886734501020631  LooseEnds/Resources/Localizable.xcstrings
- sha256:b3840b038a5187ece7132d3cfd9cd26bc2c040cda6b35b55e88ffafd24749b08  LooseEnds/Views/FieldSettingsView.swift
- sha256:1fa7cae17d7aeeb1301f738f5c6aa627235894585e5929a9761e45811ca3e7a7  LooseEnds/Views/SidebarView.swift
- sha256:f4381ee8627f0299762f2a88a6bb745db7562cd8fec1faf8677f5fb624480878  LooseEnds/Views/StartZones.swift
- sha256:29154769b5c8f8f3c33b157797c6dd4db3c58b6333d39bc0f2b44ebe390c4e10  Shared/Models/IndexSettings.swift

## Prüfbasis

- base: fa30411b0138053142d651df826548c704828f51
- blob:2243c48c71a98339783e78b94fa98f28f7d4fa6d  LooseEnds/App/FieldSettingsStore.swift
- blob:676901790c26edac246c6ca5c4437a1d61fcb094  LooseEnds/Resources/Localizable.xcstrings
- blob:b59356623c6918b6d0734c425b90aec7b7b12ffb  LooseEnds/Views/FieldSettingsView.swift
- blob:f3f82cb48b9755a16e9799fde07b7cbe88c782ca  LooseEnds/Views/SidebarView.swift
- blob:7ffe8f7d98442a7052406ac5618a73d0f71c6e0e  LooseEnds/Views/StartZones.swift
- blob:2991d06c527d21f66040c6949ebe37e3d5320969  Shared/Models/IndexSettings.swift
