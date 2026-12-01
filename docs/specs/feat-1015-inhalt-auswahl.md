---
entity_id: feat-1015-inhalt-auswahl
type: feature
created: 2026-12-01
updated: 2026-12-01
status: draft
workflow: feat-1015-inhalt-auswahl
---

# Spec: #1015 Inhaltsverzeichnis aufräumen — Einträge wählen, Rest unter „N weitere“

## Approval

- [ ] Approved

Grundlage: Entwurf A, von Henning am 2026-12-01 freigegeben. Der freigegebene Entwurf samt gewählter und verworfener
Variante und allen neuen Texten steht im Issue-Kommentar
https://github.com/henemm/loose-ends/issues/1015#issuecomment-7313707170; Quellen der Tafeln unter
`docs/artifacts/feat-1015-inhalt-auswahl/`. Kontext und Analyse: `docs/context/feat-1015-inhalt-auswahl.md`.

## Purpose

Henning (#1015): „Manche Menüpunkte des Inhaltsverzeichnisses nutze ich gar nicht.“ Wie bei den Aufgabenfeldern
(Einstellungen › Felder, #538) wählt der Nutzer, welche Einträge des Inhalts er sieht. Was er abwählt, steht nicht weg,
sondern unter einer grauen Zeile „N weitere ⌄“ am Ende des Inhalts und gleitet auf Tipp an seinen Platz herein. Ohne
Wahl ändert sich nichts: Standard ist alles sichtbar.

**Rein regelbasiert, kein Modell.** Kein SwiftData-Feld, kein CloudKit-Schema; die Wahl liegt im iCloud-Schlüsselwertspeicher.

## Source

| Datei | Änderung |
|---|---|
| `Shared/Models/IndexSettings.swift` | NEU: `IndexEntry` (next, due, quick, old, waiting, repeating, parked, tags, projects, open, done) mit Rohwert (Speicherform), `IndexSettings` (Menge der ausgeblendeten Einträge, `stored:`-Init, `.standard` leer), reine Teilung in sichtbar und verborgen (`keep` = geöffnete Ansicht) |
| `LooseEnds/App/FieldSettingsStore.swift` | Schlüssel `hiddenIndexEntries` (Defaults + iCloud-Schlüsselwertspeicher, Muster `offeredFields`), Setzen, Übernahme von iCloud; unter UI-Tests alles sichtbar, Launch-Argument `--ui-testing-index-hidden <raw,raw>` setzt die Wahl |
| `LooseEnds/Views/FieldSettingsView.swift` | Abschnitt „Inhalt“ mit Schalter `indexSwitch_<raw>` je wählbarem Eintrag, Fußtext; Etiketten/Projekte gesperrt mit Zusatzzeile, solange ihr Feld aus ist |
| `LooseEnds/Views/SidebarView.swift` | `indexGroups` ordnet die Einträge zu, wendet die Teilung an, leere Gruppen fallen weg; reicht die Zahl der verborgenen Einträge an den Index |
| `LooseEnds/Views/StartZones.swift` | `ContentsIndex`: Mehr-Zeile „N weitere ⌄ / Weniger anzeigen ⌃“ (Muster `NowBlock.moreButton`), Klappzustand `@State`, Kennung `indexMore` |
| `LooseEnds/Resources/Localizable.xcstrings` | Neue Schlüssel (DE und EN), siehe „Neue sichtbare Texte“ |
| `LooseEndsTests/IndexSettingsTests.swift` | NEU: Teilung, Standard, Speicherform, unbekannte Namen, offene Ansicht, Etiketten/Projekte |
| `LooseEndsTests/ContentsIndexTests.swift`, `LooseEndsTests/DetailFieldsTests.swift` | Zählung N, leere Gruppen; Store-Round-Trip und iCloud-Übernahme (Muster ab Z. 105) |
| `LooseEndsUITests/FieldsSmokeTests.swift` | Ausblenden → Mehr-Zeile → Aufklappen → Zuklappen; gesperrter Schalter |

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `ViewRules.indexViews(in:)`, `dailyViews`, `occasionalViews` | module | Welche Ansichten es gibt; seltene nur mit Aufgabe, unverändert |
| `DetailFieldSettings` (`.contexts`, `.project`) | module | Etiketten/Projekte hängen weiter an der Feldwahl (#538) |
| `FieldSettingsStore` | module | Speicher und iCloud-Sync der Wahl |
| `NowBlock.moreButton` (`StartZones.swift`) | view | Vorlage der Mehr-Zeile (grau, Chevron, `.snappy`) |
| `ContentsIndex`, `IndexLine`, `SidebarView.indexGroups` | view | Anzeige des Inhalts auf iPhone-Startseite und Seitenleiste Mac/breites iPad |
| `docs/specs/feat-538-felder-ordnung.md`, `feat-421-inhaltsverzeichnis.md` | spec | Vorgänger; AC-5 von #538 bleibt, siehe AC-6 |

## Scope

### Affected Files

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `Shared/Models/IndexSettings.swift` | CREATE | 60 |
| `LooseEnds/App/FieldSettingsStore.swift` | MODIFY | 30 |
| `LooseEnds/Views/FieldSettingsView.swift` | MODIFY | 30 |
| `LooseEnds/Views/SidebarView.swift` | MODIFY | 25 |
| `LooseEnds/Views/StartZones.swift` | MODIFY | 45 |
| `LooseEnds/Resources/Localizable.xcstrings` | MODIFY | zählt nicht |
| Tests (siehe Source) | CREATE/MODIFY | zählen nicht |

### Estimated Changes

- Dateien: 5 App-Code-Dateien + Katalog (innerhalb 4–5 Dateien, Katalog und Tests zählen nicht)
- LoC: etwa +190/−0 App-Code (Grenze 250). Ein Schnitt, ein Workflow.

## Implementation Details

**Modell (`IndexSettings`).** `IndexEntry` zählt die elf wählbaren Einträge auf: Als nächstes, Fällig, Schnell, Alt, Wartet,
Wiederkehrend, Geparkt, Etiketten, Projekte, Lose Enden (`ViewKind.open`, englisch „All open“), Erledigt. „Start“ (Mac und
breites iPad, ⌘1) ist kein `IndexEntry` und damit nie wählbar. Gespeichert wird die Menge der **ausgeblendeten**
Einträge als Liste von Rohwerten; ein unbekannter Name wird beim Lesen ignoriert (spätere Versionen, ältere Geräte).
Die reine Teilung nimmt die Einträge einer Gruppe, die Menge der ausgeblendeten und `keep` (die geöffnete Ansicht) und
liefert sichtbar und verborgen; `keep` bleibt sichtbar.

**Speicher.** Ein Schlüssel `hiddenIndexEntries` im bestehenden `FieldSettingsStore`, gleiche Mechanik wie `offeredFields`
(Defaults plus iCloud-Schlüsselwertspeicher, Übernahme beim Start und bei externer Änderung); kein eigener Store
(wäre +80 LoC mit doppelter Sync-Mechanik). Unter `--ui-testing` frische Suite, nichts ausgeblendet; das Launch-Argument
`--ui-testing-index-hidden old,repeating,parked` setzt die Wahl für einen Lauf.

**Anzeige.** `SidebarView.indexGroups` bleibt bei drei Gruppen ([Start, Ansichten] · [Etiketten, Projekte] · [Lose Enden,
Erledigt]). Je Gruppe wird die Teilung angewendet. Eine Ansicht, die nur leer ist (seltene ohne Aufgabe), fehlt wie heute
ganz und zählt weder als sichtbar noch in N. Etiketten und Projekte fehlen bei ausgeschaltetem Feld ganz (wie heute, #538)
und zählen nicht in N. Die Mehr-Zeile steht nach der letzten Gruppe; `N` ist die Zahl der tatsächlich verborgenen
Einträge. Aufgeklappt stehen die verborgenen Einträge an ihrem Platz in ihrer Gruppe (`withAnimation(.snappy)`), die Zeile
heißt „Weniger anzeigen“ mit `chevron.up`. Der Klappzustand ist `@State` und wird nicht gespeichert. Ist eine Gruppe leer,
entfällt auch ihr Restabstand (10 pt). Dieselbe Teilung gilt iPhone-Startseite (`inMargin: true`) und Seitenleiste.

**Einstellungen.** Auf Einstellungen › Felder folgt unter den Aufgabenfeldern ein Abschnitt „Inhalt“ mit elf Schaltern in
der Reihenfolge des Inhalts; Schalter an = sichtbar. Etiketten und Projekte: ist ihr Feld in der Feldwahl aus, ist der
Schalter gesperrt (gedimmt) und trägt die Zusatzzeile „Feld „Etikett“ ist aus“ bzw. „Feld „Projekt“ ist aus“.

### Neue sichtbare Texte (DE, englischer Katalog-Schlüssel)

| Katalog-Schlüssel (EN) | Deutsch | Wo und wann |
|---|---|---|
| `Contents` (vorhanden) | Inhalt | Abschnittstitel auf Einstellungen › Felder |
| `%lld more` (vorhanden) | %lld weitere | Mehr-Zeile, zugeklappt, mit `chevron.down` |
| `Show less` (vorhanden) | Weniger anzeigen | Mehr-Zeile, aufgeklappt, mit `chevron.up` — derselbe Schlüssel wie unter „Jetzt“ |
| `Field “%@” is off` | Feld „%@“ ist aus | Zusatzzeile unter gesperrtem Schalter Etiketten/Projekte (Argument: Feldname „Etikett“/„Projekt“) |
| `Switched-off entries stand under “more” at the end of the contents, a tap brings them out. Tags and projects exist only while their field is on. Applies on all your devices.` | Ausgeschaltetes steht unter „weitere“ am Ende des Inhalts, ein Tipp holt es hervor. Etiketten und Projekte gibt es nur, solange ihr Feld an ist. Gilt auf allen deinen Geräten. | Fußtext des Abschnitts „Inhalt“ |
| `Shows the hidden contents entries` | Zeigt die ausgeblendeten Einträge | VoiceOver-Hinweis der Mehr-Zeile, zugeklappt |
| `Hides them again` | Blendet sie wieder aus | VoiceOver-Hinweis der Mehr-Zeile, aufgeklappt |

Hinweis zur Schreibweise: Der Entwurf schrieb „Weniger zeigen“; die Spec nimmt den vorhandenen Schlüssel `Show less`
(„Weniger anzeigen“) wie unter „Jetzt“, damit beide Klappzeilen gleich lauten. Die Schalter tragen die vorhandenen Ansichtsnamen
(`Next up`, `Due`, `Quick`, `Old`, `Waiting`, `Repeating`, `Parked`, `Tags`, `Projects`, `All open`, `Completed`).

## Alternativen

- **B Fußnote** (immer sichtbare kleine Zeile mit Sepia-Wörtern): fiele am Farbbudget (Akzent = antippbar, grau =
  Hierarchie, kein Sepia) und erfüllt „auf Knopfdruck hinein“ nur halb. Wäre nur mit einer Änderung der Farbregel
  in `CLAUDE.md` möglich.
- **C Glasknopf mit Menü** („drei Punkte“): fiele an #421 (Inhalt als Notizbuchseite, keine Karten, Papiergrund) und an
  der Regel „Glas nur für Steuerelemente über Inhalt“; der Entwurf zum Inhaltsverzeichnis (E1, #421) müsste neu gefasst werden.
- **Kontextmenü „Ausblenden“ direkt im Index** statt Einstellungen: schneller, aber unauffindbar und ohne Rückweg
  für Verborgenes; später als Ergänzung möglich, fällt keine Regel. Nicht Teil dieses Schnitts.
- **Eigener Store statt `FieldSettingsStore`:** +80 LoC und doppelte iCloud-Mechanik; fiele an „bestehende Patterns
  fortführen“ (Konsistente Architektur), keine ADR betroffen.

## Test Plan

### Automated Tests (TDD RED)

- [ ] `IndexSettingsTests`: GIVEN keine gespeicherte Wahl WHEN Teilung THEN alle Einträge sichtbar, keiner verborgen.
- [ ] `IndexSettingsTests`: GIVEN `old, repeating, parked` ausgeblendet WHEN Teilung der Ansichtsgruppe THEN diese drei
  verborgen, Reihenfolge der übrigen unverändert.
- [ ] `IndexSettingsTests`: GIVEN gespeicherte Liste mit `old` und `zzz` WHEN gelesen THEN nur `old` ausgeblendet, kein Absturz.
- [ ] `IndexSettingsTests`: GIVEN `Start` WHEN Auswahl aufgezählt THEN kein Eintrag für Start; elf Einträge.
- [ ] `IndexSettingsTests`: GIVEN `old` ausgeblendet und `keep = old` WHEN Teilung THEN `old` sichtbar und nicht verborgen.
- [ ] `ContentsIndexTests`: GIVEN `old` ausgeblendet, aber keine alte Aufgabe WHEN N berechnet THEN `old` zählt nicht.
- [ ] `ContentsIndexTests`: GIVEN beide Zeilen der dritten Gruppe ausgeblendet WHEN Gruppen gebildet THEN die Gruppe fehlt.
- [ ] `ContentsIndexTests`: GIVEN Feld Etikett aus und `tags` ausgeblendet WHEN N berechnet THEN `tags` zählt nicht.
- [ ] `DetailFieldsTests` (Store): GIVEN `store.setHidden` WHEN neuer Store auf denselben Defaults THEN Wahl gleich;
  GIVEN iCloud-Wert WHEN Übernahme THEN lokal gleich.
- [ ] `FieldsSmokeTests`: GIVEN Start mit `--ui-testing-index-hidden old,repeating,parked` und Aufgaben dafür WHEN Startseite
  THEN `viewRow_old` fehlt, `indexMore` zeigt „3 weitere“; WHEN Tipp THEN die drei Zeilen stehen da, die Zeile zeigt
  „Weniger anzeigen“; WHEN Tipp THEN sie sind wieder verborgen.
- [ ] `FieldsSmokeTests`: GIVEN Einstellungen › Felder, Feld Projekt aus WHEN Abschnitt „Inhalt“ THEN
  `indexSwitch_projects` gesperrt; GIVEN `indexSwitch_old` aus WHEN zurück zur Startseite THEN `indexMore` steht da.

## Acceptance Criteria

- **AC-1:** Standard ist alles sichtbar: ohne gespeicherte Wahl ist kein Eintrag verborgen, keine Mehr-Zeile steht da, und
  die Startseite sieht aus wie vor #1015. Test: `IndexSettingsTests` (Standard), `FieldsSmokeTests` (alle `viewRow_*`
  ohne Argument da, `indexMore` fehlt).
- **AC-2:** Wählbar sind elf Einträge: Als nächstes, Fällig, Schnell, Alt, Wartet, Wiederkehrend, Geparkt, Etiketten, Projekte,
  Lose Enden, Erledigt. „Start“ (Mac und breites iPad, ⌘1) ist nie wählbar und bleibt immer stehen. Test:
  `IndexSettingsTests` (elf Einträge, kein Start), `FieldsSmokeTests` (elf Schalter `indexSwitch_<raw>`).
- **AC-3:** Gespeichert wird die Menge der ausgeblendeten Einträge in Defaults und im iCloud-Schlüsselwertspeicher unter
  `hiddenIndexEntries`; unbekannte Namen werden ignoriert; ein anderes Gerät übernimmt die Wahl. Test:
  `IndexSettingsTests` (unbekannter Name), `DetailFieldsTests` (Store-Round-Trip und iCloud-Übernahme).
- **AC-4:** Einstellungen › Felder hat den Abschnitt „Inhalt“ mit einem Schalter `indexSwitch_<raw>` je wählbarem Eintrag
  in der Reihenfolge des Inhalts und dem Fußtext „Ausgeschaltetes steht unter „weitere“ am Ende des Inhalts, ein Tipp holt
  es hervor. Etiketten und Projekte gibt es nur, solange ihr Feld an ist. Gilt auf allen deinen Geräten.“ Ein Schalter
  aus verbirgt den Eintrag, an zeigt ihn wieder. Test: `FieldsSmokeTests`.
- **AC-5:** Sind Einträge verborgen, steht am Ende des Inhalts grau die Zeile „N weitere“ mit `chevron.down`
  (Kennung `indexMore`, VoiceOver-Hinweis „Zeigt die ausgeblendeten Einträge“); sind keine verborgen, fehlt sie. N ist
  die Zahl der tatsächlich verborgenen Einträge: seltene Ansichten ohne Aufgabe fehlen wie heute ganz und zählen nicht.
  Test: `ContentsIndexTests` (N, leere seltene Ansicht), `FieldsSmokeTests`.
- **AC-6:** Etiketten und Projekte: ist ihr Feld aus, fehlt die Zeile ganz wie heute (#538 AC-5), steht nicht unter
  „weitere“ und zählt nicht in N; ihr Schalter im Abschnitt „Inhalt“ ist gesperrt und trägt die Zusatzzeile „Feld „Etikett“
  ist aus“ bzw. „Feld „Projekt“ ist aus“. Test: `ContentsIndexTests`, `FieldsSmokeTests`.
- **AC-7:** Eine ausgeblendete Etiketten-Zeile nimmt ihre Wörter (die Etikettennamen unter der Zeile) mit; beim Aufklappen
  erscheint sie samt Wörtern. Test: `ContentsIndexTests` (verborgene Etiketten-Zeile hat keine Wörter in der sichtbaren
  Teilung), `FieldsSmokeTests`.
- **AC-8:** Ein Tipp auf „N weitere“ lässt die verborgenen Einträge an ihrem Platz in ihrer Gruppe erscheinen
  (sanfte Animation, `.snappy`); die Zeile heißt dann „Weniger anzeigen“ mit `chevron.up` und dem Hinweis „Blendet sie
  wieder aus“; ein zweiter Tipp verbirgt sie wieder. Test: `FieldsSmokeTests` (aufklappen, zuklappen).
- **AC-9:** Der Klappzustand wird nicht gespeichert: nach einem Neustart und beim Wechsel der Seite ist der Inhalt
  wieder zugeklappt. Test: `FieldsSmokeTests` (Neustart mit Argument, `indexMore` zeigt „N weitere“).
- **AC-10:** Eine geöffnete Ansicht (Mac und breites iPad, `selected`) bleibt an ihrem Platz sichtbar, auch wenn sie
  ausgeblendet ist, und zählt nicht in N. Test: `IndexSettingsTests` (`keep`), `ContentsIndexTests` (N ohne `keep`).
- **AC-11:** Eine Gruppe ohne sichtbare Zeile entfällt samt ihrem Restabstand (kein leerer Streifen im Inhalt).
  Test: `ContentsIndexTests` (leere Gruppe fehlt).
- **AC-12:** Die Wahl gilt auf der iPhone-Startseite und in der Seitenleiste auf Mac und breitem iPad
  (`SidebarView.indexGroups`, zwei Aufrufer, dieselbe Teilung). Test: `ContentsIndexTests` (eine Teilung, beide
  Aufrufer), `FieldsSmokeTests` (iPhone).
- **AC-13:** Die Zahlen bleiben unberührt: die Start-Zeile mit `nowCount` und die Zahlen der sichtbaren Zeilen sind
  dieselben wie ohne Wahl (#637). Test: `ContentsIndexTests` (Zahl je Zeile gleich mit und ohne Wahl).
- **AC-14:** DE und EN stehen im Katalog (`Localizable.xcstrings`) für alle neuen Schlüssel der Tabelle „Neue sichtbare
  Texte“; Katalogwächter (`scripts/test_catalog_languages.py`) grün. Test: Skript-Test in der CI.
- **AC-15:** Kein neues Modellfeld und kein CloudKit-Schema; unter UI-Tests ist ohne Argument alles an und alles
  sichtbar, `--ui-testing-index-hidden <raw,raw>` setzt die Wahl. Test: `scripts/test_cloudkit_schema.py` unverändert grün,
  `FieldsSmokeTests`.

## Definition of Done

- [ ] Alle ACs belegt; Unit-Tests (`IndexSettingsTests`, Store-Round-Trip, `ContentsIndexTests`) und UI-Test (`FieldsSmokeTests`) grün
- [ ] Bestehende UI-Tests mit `viewRow_*` unverändert grün (Standard: nichts ausgeblendet)
- [ ] Simulator-Beleg per `./scripts/sim.sh test-proof FieldsSmokeTests`, Screenshots eingeklappt/aufgeklappt hell und dunkel angesehen und beschrieben
- [ ] Katalog DE/EN vollständig (`scripts/test_catalog_languages.py` grün)
- [ ] CLAUDE.md „Where things live“ um `IndexSettings` und den Schlüssel ergänzt
- [ ] PR mit `Closes #1015`, CI grün, gemergt

## Abnahme

Stufe 1: `IndexSettingsTests`, `ContentsIndexTests`, `DetailFieldsTests`, voller Unit-Lauf. Stufe 2: Simulator,
`./scripts/sim.sh test-proof FieldsSmokeTests` (Ausblenden, „N weitere“, Aufklappen, gesperrter Schalter) samt
Screenshots von Startseite und Einstellungen, hell und dunkel. Stufe 3: Kein Pfad der Geräteliste berührt.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine — Erweiterung von ADR-19/#538 (Feldwahl in Einstellungen › Felder, iCloud-Schlüsselwertspeicher):
  gleiche Mechanik, gleiches Muster, kein neues Modell, keine neue Abhängigkeit.
- **Rationale:** Die Wahl nutzt den bestehenden `FieldSettingsStore` und das Klappmuster von „Jetzt“; keine frühere
  Entscheidung wird gekippt (#421 Notizbuchseite und das Farbbudget bleiben erhalten).

## Changelog

- 2026-12-01: Initial spec created
