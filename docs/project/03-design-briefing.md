# Design-Briefing für Claude Design

> Erstellt: 2026-09-16
> Status: Bereit für Claude Design
> Voraussetzung: `01-user-story.md` (approved), `02-datenmodell-und-ansichten.md`

Dieses Dokument ist in sich vollständig. Es setzt die anderen Dokumente nicht voraus,
verweist aber auf sie, wo Details stehen.

## Das Produkt in drei Sätzen

Ein Textfeld, das alles annimmt: Aufgabe sagen oder tippen, fertig. Dahinter ein stiller
Sekretär, der jede Eingabe einmal in Struktur übersetzt (Titel, Fälligkeit, Wichtigkeit,
Dringlichkeit, Dauer, Energie, Kontexte, Personen, Projekt, Abhängigkeit) und jede Änderung
sichtbar und rückgängig machbar hält. Vorne wenige berechnete Ansichten, die zur Situation
passen: im Garten, fünf Minuten Zeit, wartet schon lange.

## Design-Leitbild

- Minimalistisch, wenige Farben, iOS-nativ, so nah wie möglich am aktuellen Apple-Paradigma
  (Liquid Glass). Keine Custom-Widgets, keine eigenen Controls, wo ein Systemcontrol existiert.
- Die KI ist unsichtbar, bis sie etwas verändert hat. Dann ist sie ein dezentes Zeichen, kein Banner.
- Nichts ist Pflicht. Kein Formular, kein leeres Feld, das nach Eingabe ruft.
- Die App plant nicht. Sie zeigt. Kein Timer, kein Kalender-Raster, kein Coach.
- SF Symbols, Systemschriften, Dynamic Type, Dark Mode, Englisch und Deutsch (Textlängen).
- Farbbudget (ADR-14): Akzent heißt tippbar, Rot heißt Zeitdruck, Grau trägt Hierarchie, Grün nur beim Erledigen. Jeder Screen muss in Graustufen funktionieren.
- Zeichen sind ausschließlich SF Symbols, als Outline wo es eine gibt (Henning, 2026-10-12, #350). Keine Emojis, keine Schriftzeichen als Symbol, keine eigenen Bilder. Ausgenommen ist nur der Faden aus dem Logo (Knoten, loser Faden, #180): Er ist Marke, kein Bedienzeichen.

## Plattformen

| Plattform | Rolle | Layout |
|-----------|-------|--------|
| iPhone | Primär. Erfassen, Ansichten, Detail. | Ein Navigationsmodell, siehe offene Frage 1 |
| Mac | Gleichwertig, dieselben Views. | NavigationSplitView: Sidebar mit Ansichten, Liste, Detail |
| iPad | Wie Mac. | NavigationSplitView |
| Watch | Nur Erfassung per Sprache. | Ein Screen plus Bestätigung, Complication |
| Widgets | "Als nächstes" lesen, Control für Erfassung. | Small, Medium, Control-Center-Button |

Ein Code für alle: Was auf dem iPhone ein Screen ist, ist auf dem Mac eine Spalte.

## Screens und Flows

### 1. Erfassungs-Szene (Quick Capture)

Der wichtigste Screen. Erreichbar über Control Center, Action Button, App-Button, Mac-Hotkey.

- Öffnet ohne Tab, ohne Ladezustand. Mikrofon hört sofort, Wellenform zeigt es.
- Ein Textfeld, das den erkannten Text live zeigt und tippbar ist.
- Ein Button: Fertig. Kein Datum, keine Liste, keine Priorität, kein Tag.
- Nach Fertig: kurze Bestätigung, Szene schließt. Die Aufgabe erscheint in "Neu".
- Aus Mail (Teilen-Menü): dieselbe Szene, Textfeld vorbefüllt mit Betreff, Mail-Link angeheftet.
- Mac: schwebendes Panel, Hotkey öffnet, Enter sendet, Escape schließt.

### 2. Startscreen: Ansichten

Der Einstieg zeigt die Ansichten, nicht eine Aufgabenliste.

Systemansichten als Kacheln mit Zähler: Als nächstes, Neu, Fällig, Schnell, Alt, Wartet, Wiederkehrend, Geparkt.
Darunter Projekte (mit „Neues Projekt“), dann Kontexte, zuletzt eine Zeile „Erledigt“.
Darunter Kontexte (Startset: Computer, Telefon, Haus, Garten, Unterwegs, Besorgung, alle löschbar)
und Projekte. Erfassungs-Button ist auf jedem Screen an derselben Stelle erreichbar.

**Nachgeschärft (Henning, 2026-10-05):** Der Bildschirm öffnete auf einer Spalte meist leerer
Einträge. Seitdem stehen Als nächstes, Neu und Fällig immer da; Schnell, Alt, Wartet,
Wiederkehrend und Geparkt nur, solange sie eine Aufgabe haben. Projekte und Kontexte sind
einklappbare Gruppen, eingeklappt per Vorgabe; eingeklappt zeigen sie, wie viele es sind.
Anlegen, Umbenennen und Löschen bleiben in der aufgeklappten Gruppe.

**Startbildschirm in Zonen (Henning, 2026-10-12, #368, ersetzt #299):** Auf dem iPhone steht oben eine Eingangsleiste
für „Neu“, nur solange dort etwas wartet. Darunter „Jetzt“: überfällig, heute fällig und vorgemerkt, jede Aufgabe einmal, die
ersten fünf, der Rest hinter „N weitere“. Die Ansichten folgen darunter. Die Zahl am App-Symbol zählt dieselbe Menge. Die
Ansichten „Fällig“ (sieben Tage) und „Als nächstes“ bleiben unverändert.

**Überschrift (Henning, 2026-10-15, #426):** Über „Jetzt“ steht eine große Zeile in New York (30 pt, medium, leicht eng, #433), das Datum klein am Knoten darüber.
Jeden Tag der eine Satz, der auffällt (Regelleiter in `StartHeadline`), ab 16 Uhr ein Rückblick auf das Erledigte, wenn etwas
erledigt ist. Kein Lob, keine Serien, nie ein Satz über Nichterledigtes.
Ist heute etwas ohne Uhrzeit fällig, steht morgens genau das („Heute: Titel.“ bzw. „Heute N Dinge fällig.“), vor den wechselnden
ruhigen Sätzen (Henning, 2026-10-16); Uhrzeiten heute gehen weiter vor.

**Inhaltsverzeichnis (Henning, 2026-10-15, #421, ersetzt Chips und Raster aus #368):** Unter „Jetzt“ steht „Inhalt“ wie die erste
Seite eines Notizbuchs: Ansichtsnamen in New York, Punktlinie, Zahl klein in SF, drei Gruppen mit Abstand statt Karten
(Ansichten mit „Schnell“, dann Tags und Projekte, dann Lose Enden (früher „Alle offenen“, #518) und Erledigt). Tags und Projekte mit Aufgaben folgen
ihrer Zeile als Wörter in Akzent, aufrecht mit grauen Kommas wie ein Satz (#433), ein Tipp öffnet die Liste; ein Tipp auf „Etiketten“ oder „Projekte“ öffnet deren
eigene Seite (Henning, 2026-10-15, #428): alle Einträge im selben Stil, auch leere, ein Tipp öffnet die Liste, langes Drücken
benennt um, Wischen löscht nach Rückfrage, unten „Neues Etikett“ bzw. „Neues Projekt“. Auf der Startseite klappt nichts mehr
auf. Bewusste Ausnahme von #180 Regel 2, nur auf diesen Seiten. iPad und Mac behalten die einklappbaren Gruppen der
Seitenleiste. Entwurf: https://claude.ai/artifact/AppBHrhym57SBMURaQck5P

**Das Knäuel (englisch „the Tangle“, Henning 2026-10-30, #758) und die Schnur der Woche (Henning, 2026-10-23, #642, Schnitte #643 und #645; Leinwand
https://claude.ai/artifact/91YJuzqSFibDQNfS22soYK):** Solange eine Aufgabe das Knäuel ist, zeigt der Kopf am Datum statt des
grauen Knotens das schwarze Knäuel (ein Fünftel größer, Strich wie der Knoten), das Datum beginnt 64 pt eingerückt, und die
Aufgabe steht als eigene Zeile direkt unter dem Datum, vor dem Satz des Tages: Titel in New York, darunter „Seit N Tagen“
und das Etikett; aus dem Ende des Knäuels läuft ein loser Faden in zwei lockeren Loops (dieselbe Trochoide wie der Logo-Faden, Strich 1,6, tangential angesetzt) durch den leeren Rand bis 6 pt vor das erste Wort (#644; bei Accessibility-Größen fällt der Faden weg). Beim Erledigen lockert sich das Knäuel 0,3 s grün und wird in 0,8 s der graue Knoten, der Faden zieht sich ein, die Zeile geht mit; Reduce Motion zeigt nur das Ende. Ab 16 Uhr heißt die Überschrift „Heute entwirrt: Titel.“ Tipp öffnet das Detail, Wisch rechts erledigt, Halten das
Menü; „Jetzt“ zeigt die Aufgabe nicht noch einmal. Gesetzt wird sie über „Das Knäuel“ im Halten-Menü und im „…“ des
Details („Kein Knäuel mehr“, wenn sie es schon ist); hat eine andere Aufgabe das Knäuel, fragt die App erst. Unter „Jetzt“
steht „Diese Woche“ mit der Schnur, sobald die Woche eine Perle hat: eine Mulde, die Perlen (r = 6) von links ab 40 pt im
Abstand 40 pt, die neueste 1,1 s grün; die Perle in der Merkmalzeile ist eine kurze Schnur mit hohler Perle und Glanzpunkt.
Beides ist aus, bis es in „Felder“ (Gruppe „Antrieb“) eingeschaltet wird. Nach Build 110 (Henning, 2026-10-24, #655): das
Feature heißt „Perle sammeln“, die Zeile unter dem Datum beginnt ihre Merkmale mit „Das Knäuel“, die Schnur auf der Startseite
heißt „Perlen“ und ist eine Schnur von fünf ohne Zeitraum, die leeren Plätze als feine Punkte; „Für die Perlen: …“ steht
darunter, voll heißt gewonnen: „Die Schnur ist voll. Für die Perlen: …“ bis zur nächsten Perle, die eine neue Schnur beginnt.

Berechnungsregeln der Ansichten stehen in `02-datenmodell-und-ansichten.md`.

### 3. Ansicht (Aufgabenliste)

Eine Liste. Jede Zeile:

- Titel (oder Rohtext, wenn ungeprüft, dann visuell als Rohtext erkennbar).
- Wichtigkeit und Dringlichkeit erscheinen in der Zeile nur, wenn hoch: als schwarze SF Symbols (Wichtigkeit `exclamationmark.3`, Dringlichkeit `flame`) am Anfang der Merkmalzeile, ohne Text, ohne Farbe, nie als Emoji (Henning, 2026-10-24, #344, ersetzt Fahne und Blitz). Im Detail als Wörter (Niedrig, Mittel, Hoch), das Zeichen grau hinter dem Wert: Wichtigkeit als Ausrufezeichen-Leiter nach Stufe (`exclamationmark`, `.2`, `.3`), Dringlichkeit `flame`, ebenso Fällig `calendar`, Dauer `clock`, Projekt `folder`. Beide bestimmen außerdem die Sortierung.
- **Randspalte (Henning, 2026-10-15, #424):** Links am Rand steht die eine Zeit, die zählt, wie im Tagebuch: Uhrzeit oder „Heute“ (rot), „Gestern“/„Vor N Tagen“ bei verpasster Uhrzeit (rot), „Seit gestern“ (grau, #414), „Morgen“, Wochentag, Datum, ohne Fälligkeit die Dauer. Kein Kreis vor der Aufgabe; Unteraufgaben ohne Kreis, erledigt mit feinem grauem Haken. Das Datum fällt aus der Merkmalzeile.
- Höchstens drei kleine Merkmale, Rangfolge: Zustand (wartet), Fälligkeit, Dauer, Kontext, Person. In einer Kontext-Ansicht entfällt der Kontext. Der Rest ist im Detail. Eine Zeile ist nie höher als Titel plus eine Merkmalzeile, auch wenn alle Attribute gepflegt sind.
- ~~KI-Marker (Variante C)~~ entfällt seit #1000 Schnitt 3b (2026-11-27, ADR-22, Entwurf A): Merkmale, die eine Regel gesetzt hat, stehen grau wie jedes andere, die Zeit am Rand grau oder rot bei Zeitdruck; kein Funke am Titel. Akzent in der Zeile nur am Knopf „Neues Datum“.
- Blockiert-Zeichen, wenn eine andere Aufgabe vorher erledigt werden muss.
- Wisch rechts: Erledigt. Wisch links: Zu "Als nächstes" oder daraus entfernen. In "Alt": Wisch links parkt.
  Die Ansicht „Neu“ mit dem Wisch „Passt“ (#318) entfiel mit #1000 (ADR-22).
- Halten: Vorschau plus Menü mit Als nächstes, Erledigt, Verschieben (Morgen, Wochenende, nächste Woche, Datum), Parken, Löschen. Ausnahme seit #1045: auf iPhone und iPad haben die Zeilen von „Jetzt“ (auch die durchgestrichene des Erledigt-Fensters) kein Halten-Menü, Halten und Ziehen setzt dort die Reihenfolge; die Aktionen stehen über Wisch und Detail. Der Mac behält das Menü.
- "Als nächstes" ist manuell sortierbar (Drag), seit #1042 auch "Jetzt" um die festen Termine mit Uhrzeit herum (Feld `nowSlot`, Ziehen ab #1045). Alle anderen Ansichten haben feste Sortierung.
- Leerzustand je Ansicht in einem Satz, ohne Illustration.

### 4. Aufgaben-Detail

- Oben der Titel, editierbar. Darunter, klein, der Rohtext, nicht editierbar.
- Abgeleitete Felder als kompakte Zeilen: Fälligkeit, Wichtigkeit, Dringlichkeit, Dauer, Energie,
  Kontexte, Projekt, Wiederholung, "Im Kalender anzeigen". (Personen entfielen mit #301.)
- Jedes Feld, das die KI gesetzt hat, trägt ein kleines Zeichen. Tipp darauf: Vorher, Nachher,
  Begründung in einem Satz, Button "Zurücksetzen".
- Leere Felder sind leer, keine Platzhalter, die zur Eingabe drängen.
- Bereich "Blockiert durch": Liste der Aufgaben, die vorher erledigt sein müssen.
- Bereich "Unteraufgaben": eine Ebene, abhakbar, per Textfeld ergänzbar (siehe offene Frage 3). **Seit #565 (Henning,
  2026-10-20):** ein Tipp auf die Worte hakt ab, „Details“ (Akzent) am Zeilenende öffnet das eigene Detail der Zeile;
  eigene Merkmale (Fällig, Etikett, Ort, Dauer, Notiz) stehen grau unter den Worten, Fällig rot bei Zeitdruck. Return legt
  an und behält den Fokus, „Hinzufügen“ erscheint erst mit Text. Im Detail der Zeile oben „Teil von <Aufgabe>“. Erledigen
  mit offenen Zeilen fragt „Alle erledigen“ oder „Offene behalten“.
- Bereich "Quelle": Link zurück zur Mail, wenn vorhanden.
- Tipp auf ein Merkmal, das eine Regel gesetzt hat: Vorher, Nachher, Begründung, „Zurücksetzen“ (Wert vor der Regel) und „Ändern“ (Picker). Beides ist eine Korrektur. (Getönt ist es seit #1000 S3b nicht mehr.)
- „Anzeigen“ neben „n Felder von der KI gesetzt“ öffnet das Änderungen-Sheet (Screen 5) mit allen Einträgen und „Alle zurücksetzen“.
- Menü hinter „…“: Änderungen anzeigen, Neu analysieren, Als nächstes, Parken, Löschen (rot, mit Rückfrage, nicht rückgängig). „Neu analysieren“ ist die einzige zweite Verarbeitung und deshalb versteckt.

**Aus „Neu“ geöffnet (Henning, 2026-10-12, #349).** Der Haken oben rechts erledigt, liest sich in
einer Prüfansicht aber als „OK“. Deshalb steht dort, aus „Neu“ geöffnet, das Wort „Passt“ (Akzent,
hervorgehoben), und „Erledigt“ steht im Menü „…“. Unter dem Titel sagt eine Zeile, warum die Aufgabe
in „Neu“ ist: was umformuliert oder gesetzt wurde, „Titel nicht geprüft“ oder „Noch nicht sortiert“.
Öffnen allein bestätigt dort nichts; „Passt“ markiert die Änderungen als gesehen, nimmt einen
ungeprüften Titel an und führt zurück in die Liste. Eine unsortierte Aufgabe hat kein „Passt“, sie
verlässt „Neu“, sobald sie sortiert ist. Aus jeder anderen Ansicht gilt Öffnen weiter als gesehen.
Konzept mit Mockups: https://claude.ai/artifact/259uebtk5zCWHEzSydAjco

**Kein Haken in der Leiste (Henning, 2026-10-15, #435).** Auch außerhalb von „Neu“ liest sich der Haken oben rechts als
„Fertig, schließen“ und erledigte Aufgaben aus Versehen. Die Leiste zeigt nur „…“ (aus „Neu“ dazu „Passt“); „Erledigen“
ist der erste Eintrag im Menü „…“. Verlassen wird die Detailansicht über „Zurück“.

**Register statt Formular (Henning, 2026-10-15, #438, Epic #437).** Die Detailansicht folgt der Startseite: Titel in New York
medium, darunter der gesagte Satz als ein durchlaufender Satz hinter einem kleinen „GESAGT“. Felder als Registerzeilen:
Name klein in SF grau in fester Spalte, Wert in New York (Inhalt), kein Pfeil, die ganze Zeile öffnet den Editor. Fälligkeit in
Worten („Heute, 14:30“), rot bei Zeitdruck wie die Randspalte. Abschnittsköpfe wie die Zonenköpfe der Startseite.
Entwurf: https://claude.ai/artifact/HD818Gm9YorDsjN7uFy9z5

**Wortleiste und Schnellwahl (Henning, 2026-10-15, #440).** Leere Felder stehen unter den gesetzten als eine Zeile Wörter
in Akzent („+ Fällig  + Wichtigkeit  + Projekt …“); ein Tipp öffnet den Editor, „Detail hinzufügen“ entfällt. Der Editor der
Fälligkeit beginnt mit Schnellwahl: Heute, Morgen, Wochenende, Nächste Woche, dann Ohne Uhrzeit, 9, 12, 15, 18 Uhr; die
Uhrzeit schließt den Editor. „Morgen 15 Uhr“ braucht drei Griffe statt sechs. Schalter und Rad bleiben für alles andere.

### 5. Revisions-Sheet

Vom KI-Marker aus: Liste aller Änderungen an dieser Aufgabe, neueste oben.
Je Eintrag: Feld, alt, neu, wer (KI oder Nutzer), wann, Begründung. Je Eintrag "Zurücksetzen".
Nach dem Öffnen gilt der Marker als gesehen.

### 6. Projekt-Ansicht

Projekte sind Listen und später die Einheit fürs Teilen. Zeigt Aufgaben des Projekts,
optional manuell sortiert, mit Unteraufgaben eingerückt oder eingeklappt.
Hier entscheidet sich, ob Hierarchie gut aussieht (offene Frage 3).
**Entschieden (Henning, 2026-10-05, #28):** eingeklappt. Eine Aufgabe mit Unteraufgaben trägt vorn
einen Pfeil und in der Merkmalzeile ihren Fortschritt („2/5“); der Pfeil klappt die Unteraufgaben
eingerückt darunter auf, ein Tipp hakt eine ab wie im Detail.

### 7. Kontexte und Projekte verwalten

Eine Liste zum Umbenennen, Löschen, Neuanlegen. Keine Farben, keine Icons je Kontext in Version 1.

### 8. Watch

Ein Screen: Mikrofon-Button, Diktat, Bestätigung. Complication öffnet direkt das Diktat.
Kein Lesen, kein Abhaken in Version 1.

### 9. Widgets und Control

- Small: die oberste Aufgabe aus "Als nächstes".
- Medium: die obersten drei. Large (Henning, 2026-10-16, #488): die obersten sechs.
- Aussehen (Henning, 2026-10-16: liebevoll und ästhetisch): das Papier der App als Grund, oben der Knoten und „Als nächstes“ klein
  in Grau und Großbuchstaben, Titel in New York, ein dünner offener Kreis in Akzent zum Erledigen (Akzent nur für Antippbares),
  Haarlinien zwischen den Zeilen, leerer Zustand als kursiver Satz „Noch nichts vorgemerkt.“ Der Name der Erweiterung ist „Loose Ends“.
- **Wie die Listen (Henning, 2026-10-17, #521, ersetzt den Kreis):** links die Randspalte mit derselben Zeit wie in den Listen (#424),
  rot nur bei Zeitdruck; kein Kreis vor der Aufgabe. Erledigt wird am Zeilenende mit dem Haken, wie ihn das Wischen in der App zeigt:
  weiß auf Grün (`Completed`); klein mit dem Wort „Erledigen“. Wischen gibt es in Widgets nicht. Nach dem Tipp wird der Haken zum
  grünen Knoten, der sich zeichnet, „Erledigt“ am Rand, Titel grau; nach 1,65 s geht die Zeile, die nächste rückt nach. Im Kopf rechts
  die Zahl der Aufgaben in „Als nächstes“, klein „+N“, groß unten „Neue Aufgabe“ (öffnet die Erfassung per `looseends://capture`) und
  „N weitere“. Getönt und klar ist der Haken aus der Fläche gestanzt. **Bewusste Ausnahme vom Farbbudget (ADR-14):** Im Widget
  steht das Grün dauerhaft am Haken, weil der Haken dort das Wischen vertritt. Entwurf: https://claude.ai/artifact/XCazDXib75oqQSHxP8Sqmj
- Control Center: ein Button, der die Erfassungs-Szene öffnet.

### 10. Mitteilung

Eine Art: „Heute fällig“ am Fälligkeitstag. Halten zeigt drei Aktionen, keine öffnet die App:
Erledigt, Als nächstes, Morgen.

### 11. Ansichten Alt, Geparkt, Erledigt

„Alt“ zeigt das Alter je Zeile und wie oft verschoben, Wisch links parkt. „Geparkt“ ist die einzige
Ansicht, die geparkte Aufgaben zeigt, Wisch rechts aktiviert. „Erledigt“ ist nach Tagen gruppiert,
Wisch rechts holt zurück.

### 12. Onboarding

Drei Schritte, überspringbar: Siri-Zugriff, Mitteilungen, Startset der Kontexte ansehen.
Hinweis, wenn Apple Intelligence auf dem Gerät nicht verfügbar ist (dann gibt es keine Veredelung).

## Zustände, die das Design zeigen muss

| Zustand | Bedeutung | Sichtbar durch |
|---------|-----------|----------------|
| Ungeprüft | KI war sich beim Titel nicht sicher | Rohtext-Optik, in "Neu" |
| Unverarbeitet | Veredelung steht noch aus (offline, Modell nicht verfügbar) | Dezenter Hinweis, in "Neu" |
| KI hat geändert | Ungesehene KI-Revisionen | Marker an der Zeile und am Feld |
| Blockiert | Wartet auf andere Aufgabe | Zeichen an der Zeile, ausgeblendet in "Als nächstes" |
| Geparkt | Bewusst beiseitegelegt | Nur in "Geparkt" sichtbar |
| Überfällig | Fälligkeit mit Uhrzeit vorbei | Datum in Rot, der einzige Rotton |
| Weitergetragen | Fälligkeit ohne Uhrzeit, Tag vorbei (#414) | Grau „Seit gestern“ / „Seit N Tagen“ statt Datum |
| Wiederkehrend | Rückt nach Erledigung weiter | Zeichen an der Zeile, Ansicht "Wiederkehrend" |
| Aus Mail | Hat Quell-Link | Zeichen im Detail |

**Etiketten statt Kontexte (Henning, 2026-10-15, #420).** Sichtbar heißt ein Kontext überall „Etikett“ (englisch „Tag“), mit dem
Etikett-Zeichen (`tag`) in Zeile, Detail und Startseite. Nicht „Tag“ im Deutschen: das liest sich als Kalendertag („Diesen Tag löschen?“). Im Code und im Datenmodell bleibt `TaskContext`.

## Tonalität

Ruhig, knapp, vertrauensvoll. Die App erklärt sich nicht, sie zeigt.
Texte in Englisch (Basis) und Deutsch. Keine Ausrufezeichen, keine Gamification, keine Motivationssprüche.

## Nicht gestalten

Timer, Fokusmodus, Kalender-Raster, Tagesplanung, Charts, Coach, Standortkarten (ein Ort wird über die
Suche gewählt, ohne Karte, #226),
Sharing-Flows, freie Suche in natürlicher Sprache.

## Offene Fragen an Claude Design

1. **Navigationsmodell iPhone.** Startscreen mit Ansichten wie in Erinnerungen, oder Tab-Leiste
   mit drei Tabs (Ansichten, Als nächstes, Erfassen)? Welche Variante hält die Erfassung am kürzesten?
2. **KI-Marker.** Wie sieht ein Zeichen aus, das man bemerkt, aber das nicht drängt, und das
   in der Zeile und am einzelnen Feld funktioniert?
3. **Hierarchie.** Wie zeigen wir Unteraufgaben und Projekte so, dass es eine Ebene bleibt,
   aber sich nicht nach Checkliste anfühlt? Das war die Bedingung des PO für Hierarchie überhaupt.
   **Beantwortet (2026-10-05, #28):** eingeklappt, per Pfeil aufklappbar — siehe Screen 6.
   **Ergänzt (Henning, 2026-10-20, #565):** Konzept D, eine Zeile, die bei Bedarf Aufgabe wird (ADR-8 ergänzt);
   kein Konzept „Checkliste“ daneben, damit es sich nicht nach Checkliste anfühlt.
4. **Ungeprüft.** Wie unterscheidet sich Rohtext von Titel, ohne dass die Zeile hässlich wird?
5. **Mac.** Reicht NavigationSplitView mit Sidebar, oder braucht die Erfassung ein eigenes Panel-Design?

## Technischer Rahmen für das Design

- SwiftUI, ein Multiplattform-Target. Alles, was gezeichnet wird, muss mit Systemkomponenten gehen.
- Accessibility-Identifier folgen dem Muster `camelCaseButton`, `taskRow_<uuid>`, `contextTile_<uuid>`.
- Dynamic Type bis XXL, VoiceOver für alle Aktionen inklusive Zurücksetzen.
- Deployment Target iOS 27, macOS 27, watchOS 27. Apple Intelligence ab iPhone 15 Pro.

**Anhänge (Henning, 2026-10-15, #442).** Unter der Notiz ein Abschnitt „Anhänge“: Fotos und Dateien anhängen, Tipp zeigt sie (Quick Look), Wischen löscht nach Rückfrage, höchstens 50 MB je Anhang. „Scan“ (iPhone und iPad) öffnet die Dokumentkamera des Systems: mehrere Seiten werden ein PDF (JPEG, 150 dpi). Das Teilen-Menü folgt.

**Ergänzen (Henning, 2026-10-15, #441) — entfernt am 2026-10-19 (#560, Henning: „Entferne ‚Ergänzen‘, das ist viel zu kompliziert“).** Am Ende der Detailansicht ein Feld „Ergänzen“: ein Satz, getippt oder diktiert, wird beim Schreiben von denselben Regeln gelesen wie die Erfassung (Fällig, Dauer, Wichtigkeit, Dringlichkeit, Etiketten), kein Modell. Darunter steht, was erkannt wurde, und „Nicht erkannt: …“. „Übernehmen“ schreibt es als Nutzer-Revision; Etiketten kommen dazu, die Nicht erkannten Wörter bleiben im Feld. Der Rohtext bleibt unverändert. Dauer liest `DurationRule` („20 Minuten“, „eine halbe Stunde“, aufgerundet auf die nächste Stufe; „in 2 Stunden“ ist ein Zeitpunkt, keine Dauer).

**Editoren als Notizbuchseiten (Henning, 2026-10-16, #482).** Kein Editor ist mehr eine Systemliste mit weißer Karte und Häkchen. Jeder ist eine Seite auf Papier: klein die Beschriftung, groß in New York der jetzige Wert, darunter eine Form, die zum Feld passt. Wichtigkeit und Dringlichkeit als steigende Leiter mit kleinen Balken (rot nur Dringlichkeit Hoch), Dauer als Maßband, Etiketten als Satz (gewählt: Tinte mit Strich in Petrol), Projekt als Verzeichnis mit Punktlinie und Knoten. Die Wahl trägt einen Punkt am Rand, das Häkchen bleibt dem Erledigen. Einzelwahl schließt nach dem Tipp. Herkunft als Zitat mit markiertem Wort, Vorher/Nachher, Zurücksetzen. Entwurf: https://claude.ai/artifact/TsJ3X8aTtdu1zysX8uGh3j. Energie als sieben Punkte, Fällig mit Schnellwahl, zwei Wochen Kalender, Uhrzeiten als Wörter und eigener Uhrzeit, Wiederholung mit Häufigkeit als Wörtern, Kreisen für Wochentage und dem Satz im Kopf. Auf dem Mac öffnet jeder Editor als Popover an seiner Zeile, das Detail bleibt stehen; Escape schließt.

**Schreibzeile unter „Neu“ (Henning, 2026-10-21, #601).** Auf der Startseite steht direkt unter dem Knopf „N zu prüfen“ eine
Schreibzeile auf dem Papier (kein Kasten, kein Mikrofon, Platzhalter in New York), über „Jetzt“, auf iPhone, iPad und Mac
gleich. Return legt die Aufgabe sofort an und behält den Cursor; beim ersten Return klappt der Knopf zur Schublade auf:
Kopf mit Zahl (zählt sofort), darunter die Zeilen dieser Sitzung wie in den Listen (Titel per Regel, Datum am Rand), die
Schreibzeile als letzte Zeile. Aufhören (Tastatur weg, Tipp auf den Satz des Tages, Escape, Seitenwechsel) faltet die
Schublade in den Knopf. Bewegung weich, 0,4 s, ohne Feder; die Zahl wechselt als Ziffer, der Rand leuchtet kurz.
Verworfen: Entwürfe mit Timer („Tablett“), Schreibleiste unten, Eingang als Liste; „Zuletzt erfasst“ rechts auf dem Mac
entfällt. Entwurf: https://claude.ai/artifact/R8C6iLGAHXHrMqBvuyU6Zs; Spec `docs/specs/feat-601-schreibzeile.md`.

**Startseite ruhiger (Henning, 2026-10-25, #677, Entwurf C3).** Mit allen Funktionen wirkte die Startseite unruhig.
Entschieden aus drei Wegen und drei Fassungen: C3, „Randspalte, Schreibzeile still“
(https://claude.ai/artifact/U4YX8SxTtVZZQPUktiL5MA). Schnitt 1: Der getönte Knopf „N zum Durchsehen“ entfällt; „Neu N“
steht als Randwort in Akzent links neben der Schreibzeile, in der Randspalte der Zeilen, und öffnet „Neu“. Ohne Neues bleibt
der Rand leer. Die Schreibzeile ist nur eine Haarlinie an der Kante der Titel; „Was soll ich aufnehmen?“ erscheint erst mit dem
Cursor. Die Schublade zeigt ihre Zeilen über der Linie ohne Tönung und ohne Leuchten. Die Perlen stehen ohne Überschrift am
Ende des Blatts (iPhone unter dem Inhalt), Schnur 240 pt und Satz (14 pt) an der Kante der Titel. Schnitt 2: eine Textkante.
Knoten und Knäuel stehen in der Randspalte, Datum (in Worten statt Versalien) und Satz des Tages (26 statt 30 pt) an der Kante
der Titel. „Jetzt N“ und auf dem iPhone „Inhalt“ sind Randwörter in Grau mit einer Haarlinie ab der Titelkante, die Zahl in
Tinte (#637); die Zeilen des Inhalts stehen an der Titelkante. Die Seitenleiste auf Mac und iPad behält ihren Kopf. Abweichung
vom Entwurf: Das Datum steht über dem Satz statt in der Randspalte, weil dort Knoten oder Knäuel stehen (#180).

**Nachgeholt nach Build-Ansicht (Henning, 2026-10-25, #677: „noch nicht vollständig umgesetzt“).** Jetzt wie C3: Das Datum
steht in der Randspalte (Wochentag über „25. Okt.“, darüber der Knoten, solange kein Knäuel da ist), daneben der Satz des
Tages. Der Satz nennt keine Aufgabe, die in „Jetzt“ ohnehin steht („Heute eine feste Zeit, um 15:00.“ statt des Titels;
nach dem Rückblick entfällt „Um 15:00 noch: …“); erledigte Titel bleiben. Das Knäuel folgt in eigener Zeile unter dem Satz,
klein in der Randspalte neben dem Titel; der lange Faden (#644) entfällt, der grüne Moment beim Erledigen bleibt am Zeichen.
„Jetzt N“ ist ein Randwort ohne Linie, die Schreibzeile rückt dicht unter den Satz. Eine Haarlinie an der Titelkante schließt
„Jetzt“, „Inhalt“ steht in der Randspalte neben der ersten Zeile. Die Perlenschnur ist auf drei Fünftel verkleinert (Perlen
3,6 pt, 24 pt Abstand), auch unter dem Sonntagssatz.

**„Neu“ als Satz (Henning, 2026-10-26, #693, Variante B).** Das Randwort „Neu N“ allein ging auf der Seite unter, und die
leere Schreibzeile las sich wie die Trennlinie über „Inhalt“. Entschieden aus drei Tafeln (https://claude.ai/artifact/RMJRkKtExasZtEU3Mbu9Gm):
Im Rand steht „Neu“ in Akzent, daneben in der Titelspalte „N zum Durchsehen“ in New York in Zeilentitelgröße, in Akzent,
mit `chevron.right`; Wort und Satz sind ein Knopf und öffnen „Neu“. Ohne Neues entfallen beide. Die Schreibzeile zeigt
„Was soll ich aufnehmen?“ immer, kursiv und grau (hebt „erst mit dem Cursor“ aus #677 auf). Die Zeilen der Schublade stehen
zwischen Satz und Schreibzeile. Beim Zuklappen gleiten sie nach oben in den Kopf, und der Satz leuchtet einmal kurz
auf (Akzent 14 % hinter den Worten, gut 0,6 s; Henning, 2026-10-26), damit man sieht, wohin sie gehen; bei reduzierter
Bewegung nur Überblenden ohne Leuchten.

**Das Knäuel unter „Jetzt“ (Henning, 2026-10-26, #703).** Das Knäuel zählt immer, mit oder ohne Datum, und steht als erste
Zeile unter „Jetzt“ (Knäuel im Rand, Titel, „Das Knäuel · Seit …“, der Moment beim Erledigen wie in #644). Zahl am Icon =
Zahl über „Jetzt“ = Zeilen darunter; niemand rechnet (#637). Unter dem Datum steht nur noch der Satz des Tages, darunter
„Neu“ (#693). Ohne Knäuel steht der Knoten über dem Datum wie bisher. Tafeln: https://claude.ai/artifact/RMJRkKtExasZtEU3Mbu9Gm
(zweite Reihe).

## Mac-App (Henning, 2026-10-16, Epic #467, ersetzt #408)

Entwurf mit sieben Tafeln: `docs/artifacts/feat-408-mac-entwurf/` (Dateien) und https://claude.ai/artifact/RuLo7oxphcG4oJfTJ7HeLT (Ansicht, Kommentare). Die Mac-App ist dieselbe Papierwelt wie das iPhone; es gibt keine eigene Mac-Gestaltung (ADR-1), nur Fenster, Zeiger und Tastatur.

- **Startseite** statt „Ansicht wählen“, solange links nichts gewählt ist: Datum, Satz des Tages (`StartHeadline`, dieselbe Regel wie auf dem iPhone), Eingabefeld, „Jetzt“. Die Zeilen sind die des iPhone: Zeit am Rand, Titel in Serif, Merkmale mit Symbolen (15 pt), **kein Faden und keine Punkte**; das war der alte Entwurf vom 14.10. und ist überholt (Kommentar im Entwurf).
- **Rechte Spalte** ab 900 pt Inhaltsbreite: „Schnell“ (offen, nicht blockiert, Dauer höchstens 15 Min., die ersten drei nach Dringlichkeit und Wichtigkeit), „Nächste Tage“. Kein neues Modellfeld. „Zuletzt erfasst“ entfiel mit #601 (die Schublade unter „Neu“ zeigt das Getippte).
- **Schrift** wie überall (#180): Serif für Inhalt (Satz, Titel, Eingabefeld, Notiz), SF für die App (Seitenleiste, Fenstertitel, Einstellungen, Merkmale, kleine Überschriften in Großbuchstaben).
- **Farbe** wie überall (ADR-14): Akzent nur für Antippbares und Auswahl (12 %), Rot nur Zeitdruck, Grün nur Erledigen, Grau Hierarchie. Hell und dunkel.
- **Raum:** Fenster mindestens 760 × 520 pt, Seitenleiste 220 bis 300 pt (Standard 250), Textbreite der Startseite höchstens 640 pt.
- **Seitenleiste (Henning, 2026-10-16, #476):** der „Inhalt“ der iPhone-App (#421): Namen in New York, Punktlinie, Zahl klein in SF, Gruppen mit Abstand, „Tags“ und „Projekte“ mit ihren Wörtern in Akzent, die offene Ansicht in zartem Grau markiert; keine Symbole. Tags und Projekte verwaltet man auf ihrer Seite (#428), wie auf dem iPhone. iPad behält die Fold-Gruppen.
- **Liste, Detail, Einstellungen, Menüleisten-Panel** auf Papier mit Haarlinien statt grauer Karten; Titel in der Werkzeugleiste in SF.
- **Zeiger und Tastatur:** ⌘N neue Aufgabe, ⌘, Einstellungen, Leertaste erledigt die gewählte Zeile, ⌫ löscht mit Rückfrage, Rechtsklick öffnet das Menü der Zeile, Hover Grau 7 %.
