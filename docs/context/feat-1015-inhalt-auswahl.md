# Kontext: feat-1015-inhalt-auswahl (#1015 „Inhaltsverzeichnis aufräumen“)

## Request Summary

Henning (Issue-Text, Screenshot vom iPhone, Startseite): „Manche Menüpunkte des Inhaltsverzeichnis nutze ich gar
nicht.“ Wie bei den Aufgabenfeldern (Einstellungen › Felder, #538) soll der Nutzer wählen, welche Einträge des
Inhaltsverzeichnisses er sieht. Die übrigen liegen unter einem „drei Punkte“-Element (oder etwas, das ästhetisch
zur App passt) und gleiten/blenden auf Knopfdruck hinein.

Screenshot (älterer Bau, noch mit „Neu“, das seit #1000 fehlt): Inhalt = Als nächstes, Fällig, Neu, Schnell (14),
Alt (3), Wiederkehrend (17), Geparkt (1) · Etiketten (6) mit Wörtern Computer, Telefon, Haus, Garten · Lose Enden
(25), Erledigt (170).

## Related Files

- `Shared/Models/ViewRules.swift:10–26` — `dailyViews` [.next, .due], `occasionalViews` [.quick, .old, .waiting,
  .repeating, .parked]; `indexViews(in:)` = daily immer + occasional nur mit Aufgabe.
- `Shared/Models/Enums.swift:87` — `ViewKind` (Titel-Schlüssel, Symbole).
- `LooseEnds/Views/SidebarView.swift:51–80` — `indexGroups`: drei Gruppen [Start (nur Mac/breites iPad) + Ansichten],
  [Etiketten, Projekte] (schon heute an `DetailFieldSettings` `.contexts`/`.project` gekoppelt, #538),
  [Alle offenen („Lose Enden“), Erledigt]. Zwei Aufrufer: iPhone-Startseite (`inMargin: true`, Zeile 115) und
  Mac/breites iPad-Seitenleiste (Zeile 125).
- `LooseEnds/Views/StartZones.swift:209–360` — `IndexWord`, `IndexLine`, `ContentsIndex` (Rand-Wort „Inhalt“,
  Gruppen mit 10 pt Abstand, Zeile = New York + Punktleiter + Zahl). Ebenda `NowBlock.moreButton` (Z. 179):
  bestehendes Klappmuster „N weitere ⌄ / Weniger zeigen ⌃“, grau, `withAnimation(.snappy)`.
- `LooseEnds/App/FieldSettingsStore.swift` — Speicher der Feldwahl: `UserDefaults` + iCloud-KV-Store, Schlüssel je
  Wert (`offeredFields`, `beadsPerString`, …); unter UI-Tests frische Suite, alles an.
- `Shared/Models/DetailFields.swift` — `DetailFieldSettings` (rein, `stored:`-Init aus String-Array, `.standard`,
  `.everything`).
- `LooseEnds/Views/FieldSettingsView.swift` — Seite „Felder“: Abschnitte je Gruppe, ein Schalter je Feld,
  `fieldSwitch_<raw>`; erreichbar aus `SettingsView.swift:114` (Mac als Sheet) und `:306` (iOS).
- Tests: `LooseEndsUITests/FieldsSmokeTests.swift`; Unit-Tests zu `ViewRules` in `LooseEndsTests`.

## Existing Patterns

- Feldwahl #538: reine Einstellungsstruktur in `Shared/Models`, Speicher im App-Target, Sync über
  iCloud-KV-Store, Schalter-Seite in den Einstellungen.
- Klappmuster `NowBlock.moreButton` (graue Hierarchie-Zeile, Chevron SF Symbol, `.snappy`).
- Farbbudget: Akzent = antippbar, grau = Hierarchie; nur SF Symbols (#350).

## Existing Specs

`docs/specs/feat-421-inhaltsverzeichnis.md` (Index als Notizbuchseite), `feat-428-etiketten-seite.md`,
`feat-538-felder-ordnung.md` (+ Entwürfe `docs/artifacts/feat-538-felder-ordnung/`).

## Dependencies / Dependents

- „Eine Zahl überall“ (#637): Start-Zeile mit `nowCount` bleibt unberührt.
- Mac-Seitenleiste ist derselbe Index (#476, #828) → Wahl wirkt auch dort; Start-Zeile (⌘1) darf nicht
  ausgeblendet werden. Mac-Tastatur-Zeilen (#480) betreffen nur „Jetzt“, nicht den Index.
- Etiketten/Projekte hängen schon an der Feldwahl: Feld aus → Zeile fehlt ganz. Klären, ob die neue Wahl das
  ersetzt oder ergänzt.

## Offene Produktfragen (für /20-analyse, Entwurf vor Spec)

1. Welche Einträge wählbar sind (alle außer Start? auch Fällig/Als nächstes?).
2. Ort der Wahl: eigener Abschnitt „Inhalt“ auf der Seite „Felder“ oder eigene Seite in den Einstellungen.
3. Gestalt des Mehr-Elements (Zeile „N weitere“ wie bei „Jetzt“ vs. Ellipse-Symbol vs. Rand-Wort) und Wirkung
   auf Mac-Seitenleiste.
4. Gelten ausgeblendete, aber nicht leere Einträge weiter für Zähler? (Nur Anzeige.)

## Risks

- Sichtbare UI-Änderung → Entwurf (Heute/Entwurf/Alternative, Hell+Dunkel) vor der Spec Pflicht.
- Umfang: Modell + Speicher + Index-View + Einstellungsseite + Katalog (5 Dateien) → nah an der Grenze;
  ggf. zwei Schnitte (S1 Wahl + Speicher + Einstellungen, S2 Mehr-Element im Index).
- Neuer iCloud-KV-Schlüssel (kein CloudKit-Schema, kein SwiftData-Modell).
- Kein Pfad der Geräteliste berührt (voraussichtlich).

## Analysis

**Type:** Feature (sichtbare UI-Änderung → Entwurf vor Spec).

**Entwurf:** https://claude.ai/artifact/Dd96MsdTBnU7rHHC3vEG9R, Quellen in `docs/artifacts/feat-1015-inhalt-auswahl/`
(Heute = Hennings Bildschirmfoto; A = Empfehlung „N weitere“ am Ende + Abschnitt „Inhalt“ in Einstellungen › Felder;
B = Fußnote mit Sepia-Wörtern, fällt Farbbudget; C = Glasknopf mit Menü, fällt #421 Notizbuchseite/„keine Karten“).
Wartet auf Hennings Wahl.

### Affected Files (Change Type)

| Datei | Change | ~LoC |
|---|---|---|
| `Shared/Models/IndexSettings.swift` | CREATE: `IndexEntry` (next, due, quick, old, waiting, repeating, parked, tags, projects, open, done), Wertetyp mit Menge ausgeblendeter Einträge, reine Teilung sichtbar/ausgeblendet (`keep` = offene Ansicht) | 60 |
| `LooseEnds/App/FieldSettingsStore.swift` | MODIFY: Schlüssel `hiddenIndexEntries` (UserDefaults + iCloud-KV), Setzen, Übernahme aus iCloud | 30 |
| `LooseEnds/Views/FieldSettingsView.swift` | MODIFY: Abschnitt „Inhalt“, Schalter `indexSwitch_<raw>`; Etiketten/Projekte gesperrt, wenn ihr Feld aus | 30 |
| `LooseEnds/Views/SidebarView.swift` | MODIFY: `indexGroups` → Einträge zuordnen, Teilung anwenden, leere Gruppen fallen weg | 25 |
| `LooseEnds/Views/StartZones.swift` | MODIFY: `ContentsIndex` Mehr-Zeile „N weitere ⌄ / Weniger zeigen ⌃“ (Muster `NowBlock.moreButton`, ID `indexMore`), Klappzustand `@State`, Ausgeblendete gleiten an ihrem Platz herein | 45 |
| `LooseEnds/Resources/Localizable.xcstrings` | MODIFY: Abschnittstitel, Fußtext, Hinweise (DE/EN) | – |

Tests: `LooseEndsTests/IndexSettingsTests.swift` (neu), Store-Round-Trip in `DetailFieldsTests`, `ContentsIndexTests`,
UI-Test in `FieldsSmokeTests` (ausblenden → Mehr-Zeile → aufklappen).

### Scope / Risk

~190 LoC App-Code, 5 Dateien + Katalog → zwei Schnitte: **S1** Modell + Speicher + Einstellungen (rein additiv, ~120 LoC);
**S2** Index mit Mehr-Zeile (~70 LoC). Risiko mittel: Hauptnavigation, aber Standard „alles sichtbar“ ändert nichts, bis der
Nutzer schaltet; >30 UI-Tests mit `viewRow_*` bleiben unberührt. Kein Pfad der Geräteliste, kein CloudKit-/SwiftData-Schema.

### Technical Approach (Empfehlung, von Plan/Sonnet geprüft)

- Speicher im bestehenden `FieldSettingsStore` (eigener Store: +80 LoC, doppelte Sync-Mechanik → verworfen).
- Gespeichert wird die Menge der **ausgeblendeten** Einträge; unbekannte Namen ignoriert; Standard leer.
- Start (Mac/iPad, ⌘1) nie wählbar; alle übrigen wählbar, auch Als nächstes/Fällig.
- Eine gerade geöffnete Ansicht (Mac/breites iPad) bleibt an ihrem Platz sichtbar und zählt nicht in „N weitere“.
- Etiketten/Projekte: Feld aus → Zeile fehlt ganz (wie heute, #538), nicht in „weitere“; ihr Schalter gesperrt.
- Ausgeblendete Etiketten-Zeile nimmt ihre Wörter mit.
- Mehr-Zeile nur, wenn mindestens ein Eintrag verborgen ist; keine Zählersumme; Klappzustand nicht gespeichert.
- Seltene Ansichten ohne Aufgabe bleiben wie heute ganz weg (zählen nicht in „weitere“).

### Alternativen

- B Fußnote (immer sichtbar, klein): fällt Farbbudget (Sepia), erfüllt „auf Knopfdruck herein“ nur halb.
- C Glasknopf + Menü: fällt #421 (Notizbuchseite, keine Karten) und den Papiergrund.
- Kontextmenü „Ausblenden“ direkt im Index statt Einstellungen: schneller, aber unauffindbar; später als Ergänzung möglich.

### Open Questions (PO)

1. ~~Welcher Entwurf?~~ → **A „3 weitere“**, Henning 2026-12-01 (Issue-Kommentar).
