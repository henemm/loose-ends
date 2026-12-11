# Nachfolger-App: Entscheidungslog

> Erstellt: 2026-09-16
> Status: Briefing abgeschlossen (PO: Henning, Tech Lead: Claude)
> Zweck: Grundlage für User Story, Datenmodell und das Claude-Design-Briefing

## Grundsatzentscheidung

**Neues Projekt statt Refactoring.** FocusBlox ist eine Timeboxing- und Coaching-App;
die Nachfolger-App ist ein Erfassungs- und Ansichten-Werkzeug mit stiller KI-Veredelung.
Das ist ein anderes Produkt, kein aufgeräumtes altes. FocusBlox wird eingefroren.

Begründung aus der Codebase-Analyse (siehe Session-Protokoll):
- 39.400 LoC Produktivcode, 61.300 LoC Tests, davon 770 UI-Tests an Accessibility-IDs gebunden
- 8.800 LoC Mac-Parallel-UI mit duplizierter Geschäftslogik
- Task-Modell mit ~45 Feldern, dreifach handgepflegt (LocalTask, WatchLocalTask, PlanItem)
- Keine ViewModel-Schicht, SwiftData-Objekte direkt in Views
- Hooks erlauben max. 5 Dateien / ±250 LoC je Workflow: Strukturumbau darunter nicht durchführbar

**Organspende aus FocusBlox** (kopieren, nicht refactoren):
Foundation-Models-Services (Enrichment, Titel-Engine, Scoring, Split), EventKitRepository
mit Protokoll und Mock, SpotlightIndexingService, App-Intents-Entities, beide Share-Extensions,
NotificationService, `docs/reference/learnings.md`.

**Nicht übernehmen:** RecurrenceService, Fokusblöcke, Coach, Review, Disziplin,
alles in `FocusBloxMac/`, alle UI-Tests.

## Antworten des PO (Runde 1 und 2)

| # | Frage | Antwort |
|---|-------|---------|
| 1 | App Store? | Noch nicht. Keine Nutzer außer Henning. |
| 2 | Warum gescheitert? | Die Idee Timeboxing hat nicht gezündet. |
| 3 | Kalender zurück? | Nur als Option: terminierte Aufgabe im Kalender anzeigen. |
| 4 | Migration? | Nicht zwingend. Daten als Lernkorpus exportieren: ja. |
| 5 | Kanäle zuerst | Siri, Watch, Control Center. |
| 6 | E-Mail | Nur Apple Mail. Wege: Siri auf einer Mail und Teilen-Menü. Rücksprung zur Mail: **Kann statt Muss** (Henning, 2026-10-25, #289): Teilen aus Mail liefert auf iOS 27.0 keine `message:`-URL, ein Weg ist nicht belegt; Betreff und Absender bleiben als Text. Ziehen aus Mail und der Siri-Weg werden erst nach der ersten Einladung geprüft. |
| 7 | Erfassung | Ein Textfeld. Im Hintergrund die meisten FocusBlox-Attribute. App lernt aus alten Aufgaben. |
| 8 | Modelle | On-device, Private Cloud Compute ok, Fremdmodell als Fallback optional. |
| 9 | Wichtigkeit | Wörter, Historie, weitere Signale (siehe Datenmodell). |
| 10 | KI-Änderungen | Überschreiben ok. Muss sichtbar (Marker an der Aufgabe) und reversibel sein. Nur eine Prozessierung je Aufgabe. |
| 11 | Abhängigkeiten | Nur innerhalb der App. |
| 12 | Lernen aus Korrekturen | Ja. |
| 13 | Ansichten | Feste Dimensionen. Natürliche Sprache später als Experiment. |
| 14 | Standort | ~~Keine Standort-Berechtigung.~~ Neu gefasst 2026-10-06 (#226): Eine Aufgabe kann einen Ort tragen und erinnert beim Ankommen oder Verlassen. Gefragt wird „Beim Verwenden der App“, erst beim ersten Ort. Anlass: Siri liefert im Reminders-Schema einen Ort (#25), und ohne Feld ginge er verloren. "Garten" bleibt Kontext (Tag), nicht Ort. |
| 15 | Heute-Ansicht | Nein. "Als nächstes" mit manueller Sortierung. |
| 16 | Plattformen | iPhone, Mac, Watch (nur Sprache rein). Maximales Code-Sharing. |
| 17 | Erinnerungen-Sync | Nein. |
| 18 | Teilen | Später. Einheit: Projekt = Liste. |
| 19 | iPhone 15 Pro Minimum | Ja. |
| 20 | Prozess | Plugin `henemm/agent-os-openspec`. |
| 21 | UI | Nach abgeschlossenem Briefing mit Claude Design. |
| R2-2 | Kontexte | Tags mit löschbarem Startset. |
| R2-3 | Unsicherheit | Konfidenzschwelle; darunter passiert nichts, Aufgabe ist als ungeprüft erkennbar. |
| R2-6 | Control Center | Direkt Diktat ohne App. Textfeld als Alternative. FocusBlox-Weg über Kurzbefehle war eine Katastrophe. |
| R2-10 | Kalender | Apple Kalender, nur anzeigen. Verschieben später. |
| R2-11 | Ansichten v1 | Vorschlag angenommen, plus "Wiederkehrend". |
| R2-12 | Blockierte Aufgaben | Aus "Als nächstes" ausgeblendet. |
| R2-13 | Projekte, Hierarchie | Ja, beides. Braucht exzellente UI. |
| R2-14 | Wiederholung in v1 | Ja, aber einfach gedacht. |
| R2-15 | Sprachen | Englisch Default, Deutsch von Anfang an. Seit #750 über Sprachpakete, `LanguagePacks.shipped` als einzige Liste (ADR-10). |
| R2-17 | Identität | Alles neu: Name, Bundle-ID, CloudKit-Container. |
| R2-18 | Tests/Prozess | Fast-Track für Gerüst, Unit-Tests statt UI-Tests bis die UI steht. |
| R3-1 | Navigation iPhone | Startscreen mit Kacheln (Option A). Tab-Leiste verworfen. |
| R3-2 | KI-Marker | Variante C: getönte Merkmale. Geänderter Titel trägt zusätzlich den Funken. |
| R3-3 | Farbe | Sehr einfarbig ist gewollt, aber mit Farbbudget (ADR-14). FocusBlox war bunt, nicht unübersichtlich. |
| R3-4 | Parken | Ja, in Version 1. |
| R3-5 | Mitteilungs-Aktionen | Ja, in Version 1: Erledigt, Als nächstes, Morgen. |
| R4-1 | Daten für Messungen (#74) | Nur Apples Cloud (Private Cloud Compute). Kein Fremdmodell. |
| R4-2 | Messgerät (#74) | iPhone 16 Pro ist die Referenz. Der Mac bleibt auf macOS 26. |
| R4-3 | Geräte (#74) | iPhone 16 Pro, iPad mit M-Chip, ein älteres iPad ohne Gerätemodell, Apple Watch. |
| R4-4 | Rohtexte als Messkorpus (#74) | Ja, die echten Erfassungen aus Loose Ends. Lokal auf dem Mac, nie im Repository. |

## Tech-Lead-Entscheidungen (ADR-Kurzform)

**ADR-1 Ein App-Target für iOS und macOS.** SwiftUI-Multiplattform-Target, Layout über
NavigationSplitView und Größenklassen. Kein separates Mac-Target, damit niemand hineinduplizieren kann.
Zusätzliche Targets: Watch-App, Widgets/Controls-Extension, App-Intents-Extension, Share-Extension.

**ADR-2 SwiftData mit CloudKit, private Datenbank, neuer Container.** Alle Entities mit UUID
und Besitzer-Feld, damit Projekt-Sharing später ohne Schema-Bruch möglich ist.
Enums als typsichere Swift-Enums mit String-Rohwert, keine losen Strings im Modell.
Ergänzt durch ADR-21: für Claude zusätzlich eine Abschrift auf dem eigenen Dienst, die Datenhaltung der App bleibt CloudKit.

**ADR-3 Rohtext ist unveränderlich, alles andere ist abgeleitet.** Jedes abgeleitete Feld
trägt Herkunft (KI oder Nutzer) und Konfidenz. Kein Feld ist Pflicht.

**ADR-4 Veredelung genau einmal.** In der App: nach der Erfassung und als Nachzügler-Lauf im Vordergrund für Aufgaben ohne `processedAt`
(berichtigt 2026-10-24, #68: „im Intent-Prozess“ war nie gebaut, siehe unten).
Erneute Analyse nur auf ausdrücklichen Nutzerwunsch.
Seit #95 markiert `processedAt` nur noch den Modelllauf: Der Regelschritt für das Fälligkeitsdatum
(`DueDateRule`) läuft unabhängig davon bei jeder Veredelung, weil er ohne Modell auskommt und
deterministisch ist — „genau einmal" gilt für das Modell, nicht für die regelbasierten Felder.
Seit #144 markiert `rulesAppliedAt` unabhängig davon, ob das Modell verfügbar war oder der
Modellaufruf glückte, dass der Regelschritt (Fälligkeitsdatum, Wichtigkeit, Dringlichkeit,
Wiedererkennung) für diese Aufgabe gelaufen ist; die Vergleichsmenge der Wiedererkennung
(`RecognitionRule`) liest `processedAt` und `rulesAppliedAt` gemeinsam, damit sie nicht am
Modell hängt.
Seit #535 setzt ein dauerhafter Modellfehler (Guardrail, Kontextfenster) `processedAt` ohne
KI-Revision, damit die Aufgabe nicht bei jedem Durchlauf erneut ans Modell geht; vorübergehende
Fehler (Zeitgrenze, Last, Gerätezustand, unbekannte Fehler) lassen es leer. „Neu analysieren"
bleibt der ausdrückliche zweite Versuch.
Seit #982 (S1, ADR-22) setzt nichts mehr `processedAt`; der Nachzügler-Lauf nimmt eine Aufgabe genau einmal
über `rulesAppliedAt` (offen = beide Marken leer), „Neu analysieren“ führt nur noch den Regelschritt aus.
Seit #34 ist die erneute Analyse „Neu analysieren" im Detail-Menü: derselbe Regelschritt und
derselbe Modellaufruf wie beim ersten Mal (`EnrichmentCoordinator.reanalyze`). Sie darf jedes
Feld neu setzen, das der Nutzer nie angefasst hat — von der KI gesetzt oder noch leer —, jede
Änderung als neue KI-Revision vom alten Wert aus. Was der Nutzer gesetzt hat, bleibt; ein gleicher
Wert erzeugt keine Revision; fehlt ein Feld im neuen Ergebnis, wird nichts gelöscht. Regeln vor dem
Modell gilt auch hier: Ein Feld, das eine Regel trifft, überschreibt das Modell nicht.

Ergänzung 2026-10-24 (#68, Henning: „Ja, nur in der App“): **Das Modell läuft nur in der App** (Vordergrund und Nachzügler, auch Menüleiste und Teilaufgaben),
nie in Intent, Share-Erweiterung, Widget oder Watch; diese Prozesse speichern nur Rohtext und Titel. Wer kein Modell hat (älteres iPad, Mac ohne Apple Intelligence),
veredelt mit Regeln; die Watch hat keines (`FoundationModelsEnricher` ist für watchOS nicht übersetzt). Ein Doppellauf von iPhone und Mac wird **nicht gesperrt**:
Der Schaden ist begrenzt (der Writer setzt nie Kontext oder Projekt, #215/#469; Nutzerwerte sind geschützt, #244; höchstens zusätzliche KI-Revisionen), belegt in
`ModelUnavailableTests`. Zeigt er sich in den Messläufen, ist das Sperrfeld der Nachfolger. Matrix und offene Gerätezellen: `docs/reference/modell-verfuegbarkeit.md`.
Verworfene Alternativen und was sie kippen würden: Modell auch im Intent-/Share-Prozess (kippt ADR-9); Sperrfeld `enrichingDevice` (macht „genau einmal“ zur harten Garantie,
kostet Schema und CloudKit-Deploy); PCC-Fallback für iPad ohne Modell und Watch (kippt ADR-1 und den Datenschutztext in #342); nur Vordergrund mit sichtbarem „wird geprüft“
(fügt UI hinzu, kippt den Nachzügler im Hintergrund); Modell für v1 streichen (kippt ADR-4 ganz und Epic #370).

**ADR-5 Lernen ist Wiedererkennung, kein Training** (geändert 2026-09-27, Henning, nach #69/#131).
Ursprünglich: ähnliche alte Aufgaben über Embeddings als Prompt-Beispiele. Die Messung hat das
gekippt — auf Hennings 287 echten Aufgaben trägt die Ähnlichkeitssuche nur dort, wo der Text fast
wortgleich wiederkehrt (Kontexte 100 %, Dauer 97,2 % bei ~60 % Abdeckung); bei bloß teilweise
ähnlichem Text fällt sie auf Rateniveau (55 %), bei Energie unter die Konstante. Deshalb gilt:
Ein bekannter Rohtext setzt die damaligen Werte still, mit KI-Marker und Revision wie jede
Anreicherung. Alles andere wird nicht aus Nachbarn abgeleitet. Korrekturen des Nutzers bleiben
Beispiele erster Klasse, erledigte Aufgaben werden nie gelöscht, die FocusBlox-Historie bleibt
Startkorpus und Evaluations-Datensatz. Prompt-Beispiele nach Ähnlichkeit sind damit gestrichen,
nicht verschoben — Beleg: `docs/reference/retrieval-leave-one-out-rules.md`.

**ADR-6 Revisionen statt Undo-Stack.** Jede KI- oder Nutzeränderung an einem abgeleiteten Feld
ist ein Revisions-Eintrag. Rückgängig pro Feld. Ein Rückgängig ist eine Korrektur und damit ein Lernbeispiel.

**ADR-7 Wiederholung ohne Serien.** Eine Aufgabe trägt optional eine Wiederholungsregel.
Beim Erledigen wird ein Erledigungs-Protokoll geschrieben und dieselbe Aufgabe rückt auf die
nächste Fälligkeit. Keine Vorlagen, keine Instanzen, keine Serien-IDs, kein Stacking.

**ADR-8 Hierarchie im Modell unbegrenzt, in der UI eine Ebene.** `parent` ist optional.
Version 1 zeigt Unteraufgaben als Liste innerhalb der Aufgabe. Projekte sind Listen und die
spätere Sharing-Einheit.

**ADR-9 Erfassung ohne App-Start.**
- Siri und Action Button: App-Schema `reminders.createReminder`, läuft in der App-Intents-Extension.
- Watch: Complication und Intent mit Diktat, läuft ohne iPhone-App.
- Control Center: Ein Control kann keine Eingabe abfragen. Das Control öffnet die App direkt in
  einer schlanken Erfassungs-Szene (kein Tab, kein Laden), das Mikrofon hört sofort (Speech-Framework),
  Textfeld als Alternative. Budget: unter einer Sekunde bis Eingabebereitschaft, per Test gemessen.
  Annahme zu prüfen im Spike: ob iOS 27 Controls mit Werteabfrage erlaubt. Falls ja, entfällt der App-Start.
- Mail: App-Schema für "mach daraus eine Aufgabe" plus Share-Extension. Aufgabe speichert die `message:`-URL.

**ADR-10 Lokalisierung ab Tag eins.** String Catalog, Englisch Basis, Deutsch parallel. Seit #750 (2026-10-30) tragen
Sprachpakete in `Shared/Language/` jedes Regelwort; `LanguagePacks.shipped` ist die einzige Sprachliste, Skripte lesen sie.
Regeln prüfen alle ausgelieferten Sprachen zugleich (Denglisch im Korpus, kein Sprachfeld im Produkt). Der Prompt an das Modell
ist englisch, die Antwort folgt der Sprache der Notiz (berichtigt „Prompts in der Sprache des Nutzers“); die Ergebnisstruktur bleibt
sprachunabhängig. Das Knäuel heißt je Sprache anders (englisch „the Tangle“, #758). Die Datenschutzseite gibt es je Sprache (#763).
Eine Sprache gilt als ausgeliefert, wenn sie die Schwelle aus `docs/reference/date-title-fidelity.md` erreicht (#759); der Weg dahin
steht in `docs/reference/neue-sprache.md`.

**ADR-11 Tests.** Unit-Tests für Veredelung (mit Fake-Modell über das `LanguageModel`-Protokoll),
Ansichtsberechnung, Wiederholungsregel, Revisionen. Evaluations-Framework für Prompts mit dem
FocusBlox-Korpus. UI-Tests erst nach Design-Freeze und nur als Smoke-Tests.
Auf Hennings Gerät läuft kein Testlauf und kein Fernstart einer App. Was sich nur auf echter
Hardware zeigt, wird gemessen (Labor-App) oder beobachtet, nie bedient. Bedienabläufe — auch
UI-Tests — bleiben im Simulator; ein Versuch, sie signiert auf dem Gerät zu fahren, überschrieb
2026-09-30 Hennings produktive Installation und bewies dabei nicht, wofür er gebaut war (#153).

**ADR-12 Prozess.** Plugin `agent-os-openspec`. Fast-Track für Projektgerüst, Modell, Targets,
Container. Danach Standard-Workflow mit 250-LoC-Grenze. Kein `try?` ohne Behandlung,
`Logger` statt `print`, Swift 6 Strict Concurrency, Deployment Target iOS/macOS/watchOS 27.

**ADR-13 Kalender.** EventKit: Aufgabe mit Fälligkeit und Schalter "im Kalender anzeigen"
erzeugt einen Termin in einem eigenen Kalender der App ("Loose Ends"); mit Uhrzeit ein Block so lang
wie die Dauer, ohne Uhrzeit ganztägig. Die App liest keine fremden Termine. Technisch braucht sie
trotzdem den vollen Zugriff, weil nur der eigene Termine wiederfinden, aktualisieren und entfernen
lässt (der reine Schreibzugriff seit iOS 17 kann das nicht). Gefragt wird erst, wenn die erste
Aufgabe in den Kalender will. Priorität Should, nicht Must.

**ADR-14 Farbbudget.** Jede Farbe hat genau eine Bedeutung, nie Farbe als einziger Unterschied:
Akzent = tippbar (inklusive KI-Tönung), Rot = Zeitdruck (überfällig, heute fällig, immer mit Text),
Grau-Abstufung = Hierarchie (blockiert, erledigt, ungeprüft), Grün = nur im Moment des Erledigens.
Nachgeschärft (Henning, 2026-10-14, #414): Nach ihrem Tag bleibt nur eine Fälligkeit mit Uhrzeit rot. Eine
Fälligkeit ohne Uhrzeit ist meist ein gesprochener Vorsatz („morgen“, „am Freitag“) und kein Zeitdruck; sie
steht danach grau als „Seit gestern“ bzw. „Seit N Tagen“ (`ViewRules.dueState`).
Neu gefasst (Henning, 2026-10-18, #548): Eine verpasste Frist ist erloschen („die alte kann ich nicht mehr einhalten“).
Mit Uhrzeit ist sie nach der Uhrzeit vorbei, ohne Uhrzeit nach dem Tag. Danach ist nichts mehr rot: In der Randspalte
steht der Akzent-Knopf „Neues Datum“ (tippbar) über der grauen Spur „war heute 15:00“ / „war gestern“ / „war Di.“
(`NewDateRule`, `ViewRules.MarginMark.passed`). Der Knopf öffnet die Datumswahl (Heute später, Morgen, Wochenende,
Nächste Woche, Kalender mit Uhrzeit, Parken, Erledigt). Die alte Zeit bleibt in den Revisionen.
Wichtigkeit und Energie haben keine Farbe, sie sortieren und tragen ein Glyph. Projekte dürfen eine
Nutzerfarbe zur Identifikation tragen (später), Kontexte bekommen Symbole. Jeder Screen muss in
Graustufen funktionieren. Begründung: FocusBlox nutzte zehn Farbtöne für elf Bedeutungen, Rot stand
für Wichtigkeit, Überfälligkeit, Tier und Löschen zugleich.

**ADR-15 Parken.** Status `parked`. Geparkte Aufgaben verlassen alle Ansichten außer „Geparkt“,
zählen in keinem Zähler und keiner Mitteilung, bleiben aber Lernkorpus und Wiederholungs-fähig.
Parken per Wisch in „Alt“ und über das Halten-Menü, Aktivieren per Wisch in „Geparkt“.

**ADR-16 Mitteilung mit Aktionen.** Version 1 kennt genau eine Mitteilung: am Fälligkeitstag zur
eingestellten Uhrzeit. Drei Aktionen ohne App-Start: Erledigt, Als nächstes, Morgen (Fälligkeit +1 Tag,
zählt als Korrektur). Keine Mitteilung für KI-Verarbeitung, keine Zusammenfassungen.
Ergänzt (Henning, 2026-10-14, #414): Die Einstellung „Noch offen am Tagesende“ erlaubt eine zweite, gebündelte
Mitteilung. „Morgens erinnern“ (Vorgabe) bringt zur Erinnerungszeit alles, was nach seinem Tag noch offen ist, in einer
Mitteilung zurück, an höchstens drei Morgen, mit „Heute nochmal“ und „Anzeigen“. „Still weitertragen“ schickt keine.
„Abends durchsehen“ schickt zur eigenen Abendzeit (Vorgabe 20:00) eine Mitteilung mit allem, was an diesem Tag fällig
und noch offen ist, mit „Alle auf morgen“ und „Durchsehen“ (Blatt „Von heute offen“: Erledigt, Morgen, Wochenende,
nächste Woche, Parken). Das ist ein freiwilliger Tagesreview; als Vorgabe bleibt er aus.
Neu gefasst (Henning, 2026-10-17, #518): Liegengebliebenes wird nicht weitergetragen, es braucht eine neue Fälligkeit.
Statt der Auswahl gibt es zwei Schalter, beide an: „Abends: neue Termine planen“ (Abendzeit, Vorgabe 20:00: „Neues Datum
nötig: N“ mit allem, was an dem Tag fällig war, an den drei Tagen danach und dann montags, bis es ein neues Datum hat;
„Alle auf morgen“ und „Durchsehen“) und „Morgens: lose Enden ansehen“ (eigene Morgenzeit, Vorgabe 9:00, jeden Tag, solange etwas offen ist:
„Lose Enden: N“, darunter was ein neues Datum braucht oder was am längsten offen ist; öffnet „Lose Enden“).
Nachgeschärft (Henning, 2026-10-18, #550, #551): Der Abend fragt erst, wenn die Frist hinter der Abendzeit liegt (mit
Uhrzeit nach der Uhrzeit, ohne Uhrzeit nach der Erinnerungszeit des Tages; liegt sie später, am nächsten Abend), und
„Alle auf morgen“ verschiebt nur, was beim Tippen noch kein neues Datum hat. Der Morgen ist nur die Einladung: „Lose
Enden: N“ (ohne Geparktes und ohne „wartet auf“) und „Am längsten offen“; die Zahl der Undatierten gehört dem Abend.
Zahl auf dem App-Icon (Henning, 2026-10-20, #584): genau „Fällig“ plus „Als nächstes“, jede Aufgabe einmal, wie die
Listen zählen; eine vorbeigegangene Zeit und ein früherer Tag zählen weiter, bis die Aufgabe ein neues Datum hat
(seit #518 fielen sie heraus, und das Icon sagte 3, während „Fällig“ 4 zeigte). Die Zahl ändert sich damit nur beim
Bearbeiten und beim Tageswechsel; den Tageswechsel bringt die Morgenmitteilung mit (`badge` im Inhalt), damit das Icon
ohne App-Start stimmt. Der Abend trägt keine Zahl.
Eine Zahl überall (Henning, 2026-10-23, #637: „Die Zahl aus der Badge (5) muss sich IMMER genauso in der App
wiederfinden … auf allen Plattformen gleich“): „Jetzt“ zeigt auch Liegengebliebenes und ändert damit #518 —
heute Fälliges zuerst, dann alles Eingereihte nach Rang (Liegengebliebenes mit Rang darunter), am Ende die
Liegengebliebenen ohne Rang, älteste Frist zuerst, mit „Neues Datum“ und Spur am Rand, ohne Rot. Der Kern von #518
bleibt: Liegengebliebenes braucht ein neues Datum, Abend und Morgen fragen weiter. Symbol und „Jetzt“ sind dieselbe
Zahl und ergänzen #584: `ViewRules.badgeCount` ist `ViewRules.nowCount`, die Zeilenzahl von `ViewRules.now` plus das Knäuel (#643), wenn es
zu „Fällig“ oder „Als nächstes“ gehört (Henning, 2026-10-24: „Zahl über Jetzt zählt das Knäuel mit“), keine zweite
Rechnung. Die Zahl steht über „Jetzt“ (iPhone, iPad, Mac) und an der Zeile „Start“ (iPad, Mac), in Tinte, nicht im Akzent.
Fallen Morgen- und Erinnerungszeit zusammen, kommt eine Mitteilung „Lose Enden: N · Heute: …“ statt zweier, und
Aufgaben ohne Uhrzeit bekommen an dem Tag keine Einzelmitteilung. Jedes Gerät meldet für sich. Der Plan hält ohne
App-Start: tägliche Hintergrund-Auffrischung und Neuplanung bei einem CloudKit-Import (#553).

**ADR-7 ergänzt (Henning, 2026-10-18, #552).** Ein neues Datum an einer wiederkehrenden Aufgabe gilt nur für diese
Runde: Die Serie steht auf ihrem Anker (`RepeatRule.anchor`), das Erledigen rechnet von dort weiter, nicht vom
verschobenen Datum. Der Anker wandert mit jeder Runde; Regeln von früher ohne Anker rechnen wie bisher vom Datum.

**ADR-19 Felder: zeigen, was da ist (Henning, 2026-10-18, #538).** Die Detailseite zeigt nur, was die Aufgabe trägt,
in fünf Gruppen und einer Ordnung (Was · Wann · Gewicht · Ablage · Zusammenhang); alles Leere steht in einer Wortzeile
darunter, je Gruppe umgebrochen. Wiederholung und Kalender warten auf Fällig, Unteraufgaben und Wartet auf auf die oberste
Ebene. Fest ohne Schalter: Titel, Gesagt, Fällig, Herkunft, Quelle. Eine Seite „Felder“ in den Einstellungen
schaltet je Feld, ob es angeboten wird; aus heißt nie versteckt. Vorgabe an: Notiz, Anhänge, Im Kalender, Dauer,
Etiketten. Die Wahl gilt auf allen Geräten (iCloud-Schlüsselwertspeicher) und steuert auch die Gruppen der Startseite.

**ADR-8 ergänzt: eine Zeile, die bei Bedarf Aufgabe wird (Henning, 2026-10-20, #565).** Eine Unteraufgabe wird schnell
als Zeile angelegt und abgehakt; „Details“ an der Zeile öffnet ihr eigenes Detail mit denselben Feldern wie eine Aufgabe,
oben „Teil von …“. Eine Ebene tief, kein zweites Konzept „Checkliste“ daneben. Außerhalb ihrer Aufgabe erscheint sie nur
mit eigenem Merkmal: eigenes Datum überall, wo eine Aufgabe mit Datum steht („Fällig“, „Jetzt“, „Lose Enden“ bei den
Datierten, „Nächste Tage“ auf dem Mac; Henning, 2026-10-21, nachdem eine auf morgen verschobene Zeile bis dahin nirgends
mehr stand), eigenes Etikett in dessen Liste, immer mit ihrer Aufgabe in der Zeile; „Neu“ und „Als nächstes“ bleiben
bei obersten Aufgaben. Wer eine Aufgabe mit
offenen Unteraufgaben erledigt, wird gefragt: „Alle erledigen“ oder „Offene behalten“; Widget und Mitteilung fragen nicht
und lassen Offenes offen. Regeln lesen auch die Zeile (Fällig aus dem Text, Etikett-Wort), das On-Device-Modell nie: die
Zeile bleibt, was der Nutzer gegliedert hat, und bekommt kein zweites Konzept als Aufgabe im Eingang. Die anderen Regeln
(Wichtigkeit, Dringlichkeit, Wiedererkennen, Telefonnummer, Projekt) bleiben bei obersten Aufgaben; „Neu analysieren“
an einer Zeile läuft nur über diese zwei Regeln.

**ADR-20 Antrieb: Das Knäuel und die Perlen (Henning, 2026-10-23, #642, Recherche und Konzept in
`07-antrieb-recherche-und-konzept.md`).** Zwei optionale Felder einer Aufgabe, beide aus für neue Nutzer, beide in der
Felder-Liste (ADR-19), keine Seite „Antrieb“. **Das Knäuel** (#643): genau eine offene Aufgabe, vor der man sich drückt,
von Hand gesetzt (Halten-Menü, „…“ im Detail); eine zweite Aufgabe fragt erst, ob es wandern soll. Solange es eins gibt,
steht im Kopf der Startseite am Datum statt des grauen Knotens das schwarze Knäuel (ein Fünftel größer, das Datum beginnt
64 pt eingerückt bündig über dem Aufgabentext), und die Aufgabe steht als eigene Zeile unter dem Datum, vor dem Satz des
Tages, nicht noch einmal in „Jetzt“. `knaeuelAt` auf `TaskItem`, jede Änderung eine Revision mit `author == user`
(`RevisedField.knaeuel`); Erledigen lässt die Marke auf der erledigten Aufgabe (die Schnur liest sie), Parken, Zurückholen
und Löschen nehmen sie, eine neue Runde einer Wiederholung auch. Das Knäuel ist eine von Hand gezeichnete Linie aus der
Familie des Logo-Fadens (`ThreadShape.Form.knaeuel`): **zweite Ausnahme von #350** nach dem Faden selbst. Aus seinem Ende läuft
der lose Faden (`KnaeuelThread`, #644: zwei Loops der Logo-Trochoide, a = 4,0, b = 4,9, tangential am Endpunkt, 1,6 pt) bis
vor das erste Wort der Zeile; beim Erledigen lockert sich das Knäuel grün in den Knoten (`LooseningKnaeuel`, 0,3 s + 0,8 s),
der Faden zieht sich ein, ab 16 Uhr sagt die Überschrift „Heute entwirrt: …“. Kein Satz
darüber, kein Zähler, kein Rot, wenn es liegen bleibt. **Zählt** (#645): eine Aufgabe zählt oder nicht, keine Gewichte,
keine Punkte, und seit #818 (Henning, 2026-11-04) keine Obergrenze offener Perlen: eine Grenze bräuchte einen Hinweis „aufgebraucht“,
und zählen soll die Schnur, nicht die Zahl der Marken; das Knäuel zählt immer. `countsAt` auf `TaskItem`, Revision `RevisedField.counts`. Die Perle (Schnur mit hohler
Perle und Glanzpunkt, `PearlGlyph`, dritte Ausnahme von #350) steht an erster Stelle der Merkmalzeile. Die **Schnur der
Woche** (`ViewRules.weekBeads`, Montag bis Sonntag unabhängig vom Gebietsschema) steht unter „Jetzt“, solange die Woche
eine Perle hat: eine durchhängende Schnur, die Perlen von links dicht aufgereiht, keine leeren Plätze, kein Wochenziel, die
neueste 1,1 s grün (der eine grüne Moment, ADR-14). Nichts wird gespeichert: die Schnur ist aus `completedAt` bzw. den
`CompletionRecord`s zählender Aufgaben gerechnet. **Die Woche** (#646): ab Sonntag 16 Uhr bis Mitternacht (nicht mehr am Montag, Henning 2026-10-26: „Diese Woche“ war dort die vorige) sagt die Überschrift „Diese Woche: vier
Perlen.“ (`StartHeadline.week`, `ViewRules.weekToSpeakOf`), darunter die Schnur und die Titel, ein Tipp öffnet „Erledigt“; die
Schnur unter „Jetzt“ steht derweil nicht doppelt. Ohne Perle kein Satz, kein Vergleich, kein „nur“. „Erledigt“ ist nach Wochen
gruppiert (`ViewRules.groupedByCompletionWeek`, Montag bis Sonntag, Kopf „20. bis 26. Oktober“, aktuelle Woche „Diese Woche ·
…“), jede Woche mit ihrer Schnur, auch leer; die Tage bleiben innen, der Wochentag steht in der Randspalte; zählende Aufgaben
tragen die Perle, die Knäuel-Aufgabe das kleine graue Knäuel (`TaskRow`, in jeder Liste). **Für die Perlen** (#647, Wortlaut #655): ein Satz für die Perlen, Freitext, nichts wird geprüft; kursiv unter der Schnur („Für
die Perlen: Samstag Kino.“), nur solange die Schnur eine Perle hat (Henning, 2026-10-24: allein stand der Satz ohne
Zusammenhang), ein Tipp setzt den Cursor hinein, leer heißt keine Zeile; geschrieben wird er in „Felder“ unter „Zählt“ und gehalten wie die
Schalter (`FieldSettingsStore.reward`, Defaults und iCloud-Schlüsselwertspeicher); er bleibt über den Montag stehen. Im Detail
steht unter dem Rohtext „Das Knäuel · seit Montag“ mit „Lösen“ und „Zählt immer, es ist das Knäuel“. Bewusst nicht gebaut:
Serien, Punkte für jede Aufgabe, Vergleich, Mitteilungen, Lob (Belege in 07, Teil 2.4).
**Nachgeschärft nach Build 110 (Henning, 2026-10-24, #655):** Das Feature heißt **„Perle sammeln“** („Zählt“ sagte nichts):
Menü „Perle sammeln“ / „Keine Perle“, (die Obergrenze „5 von 5“ ist seit #818 entfallen), Einstellung „Perlen sammeln“, Detail „Sammelt
eine Perle“ bzw. „Sammelt immer eine Perle, es ist das Knäuel“. Die Zeile unter dem Datum trägt als erstes Merkmal das graue
Wort „Das Knäuel“ (das Zeichen allein sagte nicht, warum sie da steht). Die Schnur auf der Startseite ist **eine Schnur von
fünf ohne Zeitraum** (`ViewRules.currentString`, `stringLength` = 5; Henning, 2026-10-24: „Wann hat man gewonnen?“): zwei
Perlen pro Woche ließen die Wochenschnur meist leer, und ohne Ende war es kein Prinzip. Die leeren Plätze stehen als feine
Punkte. **Voll heißt gewonnen:** mit der fünften Perle (grün, der Moment) steht darunter „Die Schnur ist voll. Für die
Perlen: Cognac bestellen.“, in der Tinte, bis die nächste Perle eine neue Schnur beginnt; gezählt wird aus allen Perlen in
Runden von fünf, nichts wird gespeichert. Die Zeile heißt „Perlen“ und steht, sobald eine Perle oder ein Satz da ist.

**Nachgeschärft nach Build 111 (Henning, 2026-10-24, #667):** Die Menüeinträge sind Handlungen, nicht Namen: **„Zum
Knäuel machen“ / „Kein Knäuel mehr“** und **„Perle anhängen“ / „Perle abnehmen“** („Das Knäuel“ und „Perle sammeln“
klangen falsch, denn der Nutzer löst etwas aus; verworfen nach Rückfrage: „Knäuel lösen“ klingt nach entwirren, „Perle
aussetzen“ nach überspringen, „Perle zurück“ steht neben dem Zurück-Knopf). Dieselben Wörter unter dem Rohtext im Detail
(kein „Lösen“ mehr). Der Knäuel-Eintrag trägt ein SF-Symbol (`scribble.variable`; das gezeichnete Zeichen
war im Menü nicht auffindbar, PR #651). **Ein Menü für Liste und Detail:** das „…“ im Detail zeigt das Halten-Menü der
Liste Eintrag für Eintrag (`TaskInteractions.menu`): Erledigen, Nächstes, Knäuel, Perle, Verschieben, Parken, Neu
analysieren, Trennlinie, Löschen; Löschen aus dem Detail fragt wie in der Liste und verlässt es danach. Erledigte und
geparkte Aufgaben bekommen auch im Detail Wiederherstellen bzw. Aktivieren und Löschen.
„Erledigt“ bleibt nach Wochen, der Sonntagssatz spricht weiter von der Woche.

**ADR-21 Claude bekommt ein Fenster, die Datenhaltung bleibt in iCloud (Henning, 2026-10-31, #613, Weg B; ergänzt ADR-2).**
CloudKit bleibt der Abgleich zwischen den Geräten. Der eigene Dienst (`server/`, TypeScript, Postgres, Hetzner) hält nur die
**Abschrift** (offene Aufgaben, „Jetzt“ und seine Zahl aus `ViewRules`, ohne Rohtext und Notiz) und die **Aufträge**
(`capture`, `complete`, `setDue`), die ein Gerät später als Nutzeränderung mit dem Grund „Claude“ ausführt (Vertrag:
`docs/reference/claude-abschrift-vertrag.md`). **Warum nicht das Backend an die Stelle von CloudKit:** PowerSync unterstützt
offiziell nur GRDB, 54 von 149 Dateien der App hängen an SwiftData; der OAuth-Server von Supabase nennt CIMD nicht;
Weg B spart die Untertickets #616–#620 (ca. 20 Arbeitstage). Quellen und Rechnung im Kommentar von #613 vom 2026-10-31.
**Alternative (Weg A):** Ein Backend löst CloudKit ganz ab (Supabase oder eigener Dienst mit PowerSync als Offline-Schicht).
Das würde ADR-2 vollständig kippen und „privat in deiner iCloud“ für alle streichen; es bleibt die Option, sollten Nutzer
ohne Apple-Geräte dazukommen. **Make or Buy:** Ein OAuth-Server und eine Konfliktlösung werden nie selbst geschrieben;
Rückfall für den OAuth-Teil ist Supabase Pro. **Folge für das Versprechen:** „Privat in deiner iCloud“ gilt unverändert für
alle, die Claude nicht verbinden. Wer Claude verbindet, legt die Abschrift (ohne Rohtext und Notiz) auf dem Dienst ab. Der
Datenschutztext (`docs/reference/datenschutz-entwurf.md`, öffentlich auf henemm.com, heute „kein eigener Server, kein Konto bei
uns“) ist deshalb zu ändern, **bevor** ein externer Nutzer Claude verbinden kann (#625, #615); bis dahin ruft die App den
Dienst nirgends auf. **Betrieb:** zuerst der bestehende Hetzner-Server, vor externen Nutzern ein eigener Server im selben
Projekt (#796, #625).
**Nachtrag 2026-11-06 (#621 S3, Freigabe Henning):** Der OAuth-Aussteller ist die Bibliothek `oidc-provider` 9.13.3 (exakt
gepinnt) mit CIMD (claude.ai weist sich per Client-Dokument aus, keine offene Registrierung), eingebettet in den eigenen Dienst.
Der Rückfall „Supabase Pro“ für den OAuth-Teil entfällt: Supabase Auth kann kein CIMD, und die Konten lägen doppelt (dort und als
`apple_sub`-Modell aus #615). „Nie selbst schreiben“ bleibt erfüllt, denn PKCE, Rotation, Replay-Erkennung und CIMD kommen aus der
zertifizierten Bibliothek. CIMD ist ein Entwurf (draft-02); ein Update der Bibliothek nur bewusst, mit dem Durchlauf-Test aus S3.
Verworfen: Eigenbau auf dem MCP-SDK (es hat keinen Aussteller, kippt „nie selbst schreiben“), Supabase Auth (kippt die Ablage aus
#621 S2 und Weg B aus #612).
**Nachtrag 2026-11-22 (#625 S5a, Entscheidung Henning):** Die Tür kann offen laufen (`ALLOWED_APPLE_SUBS=*`): jedes Apple-Konto bekommt ein Konto, neue höchstens `NEW_ACCOUNTS_PER_DAY` (Vorgabe 20) in 24 Stunden gleitend, Bestandskonten nie abgewiesen; geöffnet wird erst im Store-Schnitt (S5d), bis dahin bleibt die Liste.

**ADR-17 Ergänzte Screens nach Lückenprüfung.** Als nächstes (manuell sortiert), Neu (Eingang),
Feld-Picker statt Formular, Wisch- und Halten-Gesten mit Verschieben (Morgen, Wochenende, nächste Woche,
Datum), Erledigt mit Zurückholen, Erfassung aus Mail, Bestätigung, Alt mit Parken, Mitteilung.
Aus FocusBlox übernommen: verzögertes Erledigen mit Abbrechen durch erneuten Tipp, Halten-Vorschau,
Suche, Wiederherstellen aus Erledigt. Nicht übernommen: tippbare Badges in der Zeile, Kategoriefarben,
Prioritäts-Score, Hygiene-Kartenstapel, Sprint-Button.
*Nachtrag 2026-12-05 (#1042, #1044):* "Als nächstes" ist nicht mehr die einzige von Hand sortierte Ansicht. "Jetzt" hat eine eigene Reihenfolge: Termine mit Uhrzeit sind feste Anker in Zeitfolge, die übrigen Zeilen stehen nach `TaskItem.nowSlot` (Minuten des Tages, keine Revision) davor, dazwischen oder danach, ohne `nowSlot` am Ende. Mitgliedschaft und Zahl von "Jetzt" bleiben (#637).
*Nachtrag 2026-12-11 (#1060, Entscheidung Henning):* Verstreicht die Uhrzeit heute, bleibt die Zeile für den Rest des Tages an ihrem Platz, zeigt "Neues Datum" und lässt sich ab dann ziehen; das Verstreichen allein ändert die Reihenfolge nie und schreibt nichts. "Ohne `nowSlot` am Ende" gilt für sie erst ab dem nächsten Tag. Verworfen: verstrichene Zeile nach oben; beim Verstreichen einen Platz schreiben (es gibt keinen Auslöser zur Uhrzeit).

**ADR-18 Prüfkennung.** Jeder signierte Gerätebau (`./scripts/sim.sh device-build` und jeder
künftige Geräte-Testweg) trägt die Kennung `com.henning.looseends.probe` samt eigener App-Gruppe
und eigenem iCloud-Container, Anzeigename „LE Prüfbau". Debug (Hennings Xcode-„Run") und Release
bleiben beim Standard-Suffix (leer) und damit bitgleich zu heute. Anlass: Der Gerätelauf von #153
installierte 2026-09-30 unter Hennings Produktivkennung und überschrieb seine Installation. Die
Kennung hängt am Prüfweg, nicht an der Build-Konfiguration — Begründung und Alternative in
`docs/specs/tooling/fix-156-pruefkennung.md` (#156).

**ADR-22 Kein Modell, kein „Neu“ (Henning, 2026-11-26, Epic #999; kippt den Modellteil von ADR-4; #982 S1 umgesetzt 2026-11-26).**
„Die AI hat in der Summe keinen Mehrwert, sondern stört eher.“ Anlass: erfundene Titel und Dauern
(#982: aus „Vor Konzert“ wurde „Vor Konzert Zimmer aufräumen“, 15 Min.). Das On-Device-Modell kommt aus dem
Produktweg (#982); jedes Feld setzen nur Regeln, und nur aus dem, was gesagt wurde: Titel = `TitleRule`,
Dauer nur genannt (`DurationRule`) oder wiedererkannt (`RecognitionRule`), sonst leer („lieber leer als
geraten“). Weil nichts mehr erfunden wird, entfällt die Sichtung: „Neu“, „N zu sichten“ und „Sieht gut aus“
verschwinden, eine erfasste Aufgabe steht sofort in ihrer Liste (#1000). Die Regeln werden an Hennings eigenen
Erfassungen nachgeschärft (#1001). Bisherige KI-Werte und Revisionen bleiben stehen (ADR-3), Messcode in
`Measurement/` und die Labor-App bleiben. Verworfen: Modell nur auf Wunsch über „Neu analysieren“; „Neu“ als
Anzeige „Zuletzt erfasst“; Bestätigen nur bei Regeltreffern; Wortliste, die Kurzaufgaben 5 Minuten gibt.

## Bewusst nicht in Version 1

Fokusblöcke, Timer, Coaching, Tagesreview (außer der Wahl „Abends durchsehen“, #414), Disziplin-Statistiken, Aufgabentyp (Einkommen,
Wartung, Erholung), Erinnerungen-Sync, Teilen, freie Fragen in natürlicher Sprache,
Kalender-Verschieben, Watch-Lesen, Projektfarben, Mehrfachauswahl.
