# Datenmodell und Ansichten (Version 1)

> Erstellt: 2026-09-16
> Status: Entwurf, Tech-Lead-Vorschlag
> Grundlage: `00-entscheidungen.md` (ADR-2 bis ADR-8)

## Prinzipien

1. Der Rohtext ist die einzige Nutzereingabe und unveränderlich.
2. Jedes abgeleitete Feld ist optional und trägt Herkunft und Konfidenz.
3. Es gibt genau eine Aufgabe je Sache. Keine Vorlagen, Instanzen, Spiegel-Structs, Watch-Kopien.
4. Alles, was die UI zeigt, ist aus dem Modell berechnet. Manuellen Zustand haben nur "Als nächstes" (`nextRank`) und seit #1042/#1044 die eigene Reihenfolge in "Jetzt" (`nowSlot`, Minuten des Tages: Termine mit Uhrzeit sind feste Anker in Zeitfolge, freie Zeilen stehen nach `nowSlot` dazwischen, ohne `nowSlot` am Ende; seit #1060 bleibt eine heute verstrichene Uhrzeit ohne `nowSlot` bis zum Tageswechsel am Platz ihrer Uhrzeit, `NowTasks.passedIDs`, und ist frei zum Ziehen; `nowSlot` fällt bei Erledigen, Parken und neuem Datum). Seit #1045 lässt sich eine freie Zeile in "Jetzt" lang halten und ziehen (iPhone, iPad; seit #1047 auf dem Mac mit der Maus ziehen oder mit ⌥↑/⌥↓ bei gewählter Zeile); `TaskActions.moveNow` schreibt beim Ablegen den `nowSlot`, der sie genau an der Ablage zeigt (wo nötig auch den slotloser Zeilen darüber oder freier Zeilen gleichen Schlüssels darunter), ohne Revision; Anker (`NowTasks.anchorIDs`) und das Knäuel lassen sich nicht ziehen; Zeilen in "Jetzt", auch die durchgestrichene Zeile im Drei-Sekunden-Fenster nach dem Abhaken, haben auf iPhone und iPad kein Kontextmenü (langes Drücken = Ziehen, Wischen und "…" im Detail bleiben), der Mac behält es auf dem Rechtsklick.
5. Enums sind Swift-Enums mit String-Rohwert. Beziehungen sind optional (CloudKit-Anforderung).

## Entities

### Task

| Feld | Typ | Herkunft | Anmerkung |
|------|-----|----------|-----------|
| id | UUID | System | stabil, auch für App Intents und Spotlight |
| ownerID | String | System | für späteres Sharing |
| rawText | String | Nutzer | unveränderlich |
| capturedAt | Date | System | |
| capturedVia | enum CaptureChannel | System | siri, watch, control, share, mail, app, actionButton |
| sourceURL | URL? | System | `message:` bei Mail, sonst Share-URL oder Siri-Link |
| notes, notesSourceRaw | String? | Nutzer/Regel | Notiz (#439): langes Textfeld, Telefonnummern, Links, Mails, Adressen antippbar (`NoteLinks`, `NSDataDetector`); Änderung = Revision `notes` |
| attachments | [TaskAttachment]? | Nutzer | Anhänge (#442): `TaskAttachment` mit `data` (externalStorage, CloudKit-Asset), `fileName`, `typeIdentifier`, `createdAt`; kaskadierend gelöscht |
| status | enum TaskStatus | System/Nutzer | unprocessed, unverified, active, parked, done |
| parkedAt | Date? | Nutzer | gesetzt bei Parken, gelöscht bei Aktivieren |
| processedAt | Date? | System | Modell hat die Aufgabe gesehen, genau einmal gesetzt (ADR-4) |
| rulesAppliedAt | Date? | System | Regelschritt gelaufen, unabhängig vom Modell gesetzt (ADR-4, #144) |
| nextRank | Double? | Nutzer | nur gesetzt, wenn in "Als nächstes" |
| completedAt | Date? | Nutzer | bei Wiederholung: siehe CompletionRecord |
| project | Project? | KI/Nutzer | |
| parent | Task? | Nutzer | Hierarchie, UI zeigt eine Ebene |
| blockedBy | [Task] | KI/Nutzer | Finish-to-Start, Zyklus verboten |
| repeatRule | RepeatRule? | KI/Nutzer | eingebettet, siehe unten |
| showInCalendar | Bool | Nutzer | ADR-13 |
| calendarEventID | String? | System | |

**Siri-Felder (#25 Schnitt 1, `SiriCapture`):** Titel → Titel (via `TitleRule`), Notiz → an den Rohtext angehängt,
Datum → `dueDate` + `dueHasTime`, Liste → Projekt (angelegt, wenn unbekannt), Wiederholung → `RepeatRule`,
Ort → `TaskPlace` (Herkunft user), Link → `sourceURL`, Markierung → `isFlagged`, Tags → Kontexte.
Abschnitt und Bilder werden abgelehnt. Alle Werte tragen den Autor `.user`.

### Abgeleitete Felder auf Task

Jedes dieser Felder existiert dreifach: Wert, `…Source` (enum FieldSource: ai, user, rule — `rule` = aus den Worten des Nutzers gelesen, `ai` = vom Modell geschätzt; vor #101 trugen Regelwerte `ai`), `…Confidence` (Double 0…1).
Leerer Wert bedeutet: nicht gesetzt oder unter Schwelle.

| Feld | Typ | Werte |
|------|-----|-------|
| title | String? | kurzer, aktiver Satz; nie leer, sonst Rohtext anzeigen |
| dueDate | Date? | Tag oder Tag mit Uhrzeit (`dueHasTime: Bool`) |
| importance | enum Importance? | low, medium, high |
| urgency | enum Urgency? | low, medium, high |
| duration | enum Duration? | minutes5, minutes15, minutes30, hour1, hours2plus |
| energy | enum Energy? | −3 … +3: gibt oder nimmt die Aufgabe Energie; nur von Hand, gespeichert als Text "-3" … "3"; alte Werte low/medium/high lesen sich als leer (#112) |
| contexts | [Context] | 0…n, Startset löschbar |
| people | [String] | **Entfallen** (Henning, 2026-10-09, #105 → #301): kein Use Case, nie gemessen. Die Spalte bleibt nur fürs CloudKit-Schema (nur additiv), nichts liest oder schreibt sie |

### Context

| Feld | Typ |
|------|-----|
| id | UUID |
| name | String (lokalisierbar für Startset) |
| isSystemDefault | Bool |
| sortOrder | Int |

Startset: Computer, Telefon, Haus, Garten, Unterwegs, Besorgung. Alle löschbar und umbenennbar.

### Project

| Feld | Typ | Anmerkung |
|------|-----|-----------|
| id | UUID | |
| ownerID | String | Sharing-Einheit später |
| name | String | |
| sortOrder | Int | |
| archivedAt | Date? | |

### Revision

| Feld | Typ | Anmerkung |
|------|-----|-----------|
| id | UUID | |
| task | Task? | |
| field | enum RevisedField | title, dueDate, importance, urgency, duration, energy, contexts, people, project, blockedBy, repeatRule |
| oldValue | String? | JSON-kodiert |
| newValue | String? | JSON-kodiert |
| author | enum FieldSource | ai, user, rule (#101) |
| reason | String? | Modellbegründung, ein Satz |
| createdAt | Date | |

Regeln: Eine Aufgabe zeigt den Marker, solange sie Revisionen mit `author == ai` hat, die der Nutzer
noch nicht gesehen hat (`seenAt` auf der Revision). Rückgängig schreibt eine neue Revision mit
`author == user` und dem alten Wert. Revisionen werden nie gelöscht.

### CompletionRecord

| Feld | Typ |
|------|-----|
| id | UUID |
| task | Task? |
| completedAt | Date |
| dueDateAtCompletion | Date? |

Bei Aufgaben ohne Wiederholung reicht `Task.completedAt`. Bei Wiederholung wird je Erledigung
ein Record geschrieben und die Aufgabe rückt weiter. Der Korpus fürs Lernen sieht so alle Erledigungen.

### RepeatRule (eingebettet, Codable)

| Feld | Typ | Werte |
|------|-----|-------|
| frequency | enum | daily, weekly, monthly, yearly |
| interval | Int | 1…n |
| weekdays | [Weekday]? | nur bei weekly |
| basis | enum | fromDueDate, fromCompletion |

Beim Erledigen: `CompletionRecord` schreiben, `dueDate` auf das nächste Datum gemäß Regel setzen,
`status` bleibt active. Kein Erledigt-Zustand für die wiederkehrende Aufgabe selbst.
Beenden der Wiederholung: `repeatRule = nil`, dann normale Erledigung.

### SavedView

| Feld | Typ | Anmerkung |
|------|-----|-----------|
| id | UUID | |
| name | String | |
| kind | enum ViewKind | next, new, due, quick, old, waiting, repeating, parked, open, done, context, project |
| contextID / projectID | UUID? | bei kind context/project |
| isSystem | Bool | Systemansichten nicht löschbar, aber ausblendbar |
| sortOrder | Int | |

Version 1 hat keine freien Filterregeln. Die Ansichtsarten sind im Code definiert und getestet.

## Ansichten (Berechnungsregeln)

Alle Ansichten zeigen nur `status in (unprocessed, unverified, active)` und keine Aufgaben mit
`parent != nil` (Unteraufgaben erscheinen in ihrer Elternaufgabe) — außer mit eigenem Merkmal (#565): eine Unteraufgabe
mit eigenem Datum steht überall, wo eine Aufgabe mit Datum steht: „Fällig“, „Jetzt“, „Lose Enden“ (bei den Datierten),
„Nächste Tage“ auf dem Mac, Startzeile und Zahl am App-Symbol (Henning, 2026-10-21: auf morgen verschoben war sie bis
dahin nirgends zu sehen); eine mit eigenem Etikett in dessen Liste; jede Zeile nennt ihre Aufgabe. „Neu“ und „Als
nächstes“ bleiben oberste Aufgaben. Ausnahmen: "Alt" zeigt auch
blockierte, "Geparkt" zeigt nur `parked`, "Erledigt" zeigt nur `done`, "Alle offenen" zeigt alles außer `done`
(auch Geparktes und Wartendes, #319).

| Ansicht | Regel | Sortierung |
|---------|-------|------------|
| Als nächstes | `nextRank != nil` und nicht blockiert | nextRank manuell |
| (Vermerk) | „Neu“ entfällt seit #1000 (S1 Startseite, S2 „Passt“, S3a Ansicht und Regeln, 2026-11-27; ADR-22): eine erfasste Aufgabe steht sofort in ihrer Liste | – |
| Fällig | `dueDate <= heute` (Henning, 2026-10-15: morgen ist noch nicht fällig) | dueDate aufsteigend, überfällig zuerst |
| Schnell | `duration in (minutes5, minutes15)` | urgency, importance |
| Alt | `ViewRules.openSince(_:now:) < heute − 30 Tage`: `capturedAt`; bei Serien der Beginn der laufenden Runde (`RepeatRule.anchor`, sonst `dueDate`, nie nach `now`, nie vor `capturedAt`; ohne beides letztes Abhaken), #1014 (überholt #701); derselbe Wert gilt für den Kopfsatz „N liegen schon lange“ und „am längsten offen“ der Morgen-Erinnerung; `postponeCount` zählt bei Serien nur Verschiebungen seit dem letzten Abhaken | openSince aufsteigend |
| Wartet | `blockedBy` enthält mindestens eine offene Aufgabe | blockierende Aufgabe zuerst |
| Wiederkehrend | `repeatRule != nil` | dueDate aufsteigend |
| Geparkt | `status == parked` | parkedAt absteigend |
| Lose Enden (früher „Alle offenen“, #518) | `status != done` (Neu, Aktiv, Wartend, Geparkt), Zeile direkt über „Erledigt“, Geparktes mit Mond-Glyphe | „Erst was drängt“ (#545, `byPressureThenWeight`): mit Datum vor ohne Datum, mit Datum nach dueDate (überfällig und heute oben, dann die nächsten Tage), ohne Datum zuerst die mit gesetztem `TaskItem.looseSlot` (`Double?`, aufsteigend, kein Platz = unverändert danach; wird bei Erledigen, Parken, Löschen und Datumsänderung genullt; #1065; auf iPhone und iPad lässt sich eine Zeile unter „Kein Datum“ innerhalb dieses Blocks ziehen, `TaskActions.moveLoose` schreibt den Platz ohne Revision, dort öffnet langes Drücken kein Menü, der Mac folgt in #1067, #1066), dann urgency, importance, dann capturedAt; Geparktes als eigener Block ganz unten unter grauem Kopf, in der Reihenfolge von „Geparkt“ |
| Erledigt | `status == done` | completedAt absteigend, nach Tagen gruppiert |
| Kontext X | `contexts` enthält X | urgency, importance, dann capturedAt |
| Projekt P | `project == P` | manuell innerhalb des Projekts, sonst capturedAt |

"Blockiert" heißt: mindestens eine Aufgabe in `blockedBy` hat `status != done`.

**Fälligkeit in der Zeile (#414):** `ViewRules.dueState` — heute fällig rot; nach dem Tag rot nur mit Uhrzeit (`missed`),
ohne Uhrzeit grau „Seit gestern“ / „Seit N Tagen“ (`carried`, Kalendertage). Erledigtes und Geparktes ohne Zeitdruck.
Ansichten, „Jetzt“ und die Zahl am App-Symbol zählen eine weitergetragene Aufgabe weiter als überfällig, „Jetzt“ und die
Zahl am App-Symbol nur bis 7 Tage (siehe Mitteilungen).

**Jetzt (Startseite iPhone, iPad, Mac, #368, neu gefasst #637):** „Heute fällig“, „Als nächstes“ und alles, was ein neues
Datum braucht (`leftovers`), als eine Liste, jede Aufgabe einmal. Das ist genau die Menge, die die Zahl am App-Symbol zählt,
und die Zahl steht über „Jetzt“ und an „Start“ (`ViewRules.now(...).all.count`, `badgeCount` ruft dieselbe Funktion). Zuerst
heute fällig (früheste Uhrzeit zuerst), dann alle Eingereihten nach nextRank (auch Liegengebliebene: das Einreihen von
Hand gilt), zuletzt die Liegengebliebenen ohne Rang, älteste Frist zuerst, mit „Neues Datum“ am Rand. Gleiche Fälligkeit:
nextRank (ohne Rang zuletzt), dann capturedAt.

## Aktionen auf einer Aufgabe

| Aktion | Wo | Wirkung |
|--------|----|---------|
| Erledigt | Wisch rechts, Halten-Menü, Mitteilung | `status = done`, `completedAt`; bei repeatRule: CompletionRecord und nächste Fälligkeit. Drei Sekunden abbrechbar durch erneuten Tipp. |
| Als nächstes | Wisch links, Halten-Menü, Mitteilung | `nextRank` setzen oder entfernen |
| Verschieben | Halten-Menü: Morgen, Wochenende, nächste Woche, Datum; Mitteilung: Morgen | `dueDate` ändern, Revision `author == user` |
| Parken / Aktivieren | Wisch in „Alt“ und „Geparkt“, Halten-Menü | `status = parked` bzw. `active`, `parkedAt` |
| Zurückholen | Wisch rechts in „Erledigt“ | `status = active`, `completedAt = nil`, letzter CompletionRecord bleibt |
| Feld ändern | Detail, Picker je Feld | Revision `author == user`, Lernbeispiel |
| Löschen | Halten-Menü, Detail-Menü | hart, nach Rückfrage, nicht rückgängig |
| Neu analysieren | Detail-Menü | zweite Verarbeitung, ausdrücklich |

## Mitteilungen

Eine Art in Version 1, eine Mitteilung je Aufgabe, für jede offene Aufgabe (`isOpen`: unverarbeitet, ungeprüft, aktiv; #352: das Datum setzen die Regeln auch ohne Modell; #311):
Aufgabe **mit Uhrzeit** (`dueHasTime`) → „Jetzt fällig“ genau zur Fälligkeitszeit; Aufgabe **ohne
Uhrzeit** → „Heute fällig“ am Fälligkeitstag zur Uhrzeit aus den Einstellungen (Standard 9:00, gilt auf
allen Geräten über den iCloud-Schlüsselwertspeicher). Ist der Zeitpunkt vorbei, entfällt die Mitteilung. Aktionen ohne App-Start: Erledigt, Als nächstes, Morgen. Ein Tipp auf die Mitteilung selbst öffnet die Aufgabe im Detail (#331). Keine Mitteilung
für KI-Verarbeitung.

**Lose Enden am Abend und am Morgen (#414, neu gefasst #518, Henning 2026-10-17, `CarryReminders`):** Was vor heute fällig
war und offen ist (`ViewRules.leftovers`: oberste Ebene, nicht blockiert, mit oder ohne Uhrzeit), wird nicht weitergetragen:
es braucht eine neue Fälligkeit, Parken oder Erledigt. Bis dahin steht es unten in „Jetzt“ mit „Neues Datum“ am Rand (seit #637; vorher blieb es draußen) und zählt in der Zahl am
App-Symbol, die dieselbe ist wie die über „Jetzt“. „Fällig“ und „Lose Enden“ (früher „Alle offenen“) zeigen es oben unter
„Neues Datum nötig“; Wisch links öffnet dort die Fälligkeit (Schnellwahl, Kalender). Zwei Mitteilungen, je ein Schalter in
den Einstellungen, beide an (iCloud-Schlüsselwertspeicher, gespeichert als `quiet`/`morning`/`evening`/`both`):
**Abends** zur Abendzeit (Vorgabe 20:00, `carry_evening_JJJJ-MM-TT`) „Neues Datum nötig: N“ mit allem, was an diesem Tag
fällig ist, an den drei Tagen danach und danach montags, bis es ein neues Datum hat; „Alle auf morgen“ ohne App-Start,
„Durchsehen“ und ein Tipp öffnen das Blatt „Neues Datum nötig“. **Morgens** zur eigenen Morgenzeit (Vorgabe 9:00, `carry_JJJJ-MM-TT`) jeden
Tag, solange etwas offen ist: „Lose Enden: N“ (N wie die Ansicht), darunter „N brauchen ein neues Datum.“ oder „Am längsten
offen: …“; „Anzeigen“ und ein Tipp öffnen „Lose Enden“. Geplant werden acht Tage im Voraus; die Einzelerinnerungen nehmen
höchstens 28 der 64 Plätze, die iOS hält (`DueReminders.maxPlanned`), damit beide und die Orte immer Platz haben.

## Veredelungs-Pipeline

1. **Auslöser:** Erfassung (im Intent-Prozess oder in der App). Nachzügler: beim App-Start alle
   Tasks mit `processedAt == nil`.
2. **Wiedererkennung** (ADR-5, neu gefasst 2026-09-27 nach #69/#131; ersetzt das geplante
   Embedding-Retrieval): Der Rohtext wird gegen die Rohtexte bereits verarbeiteter Aufgaben
   gestellt — **Gleichheit der normalisierten Wortmenge**, keine Ähnlichkeitsschwelle. Die
   Vergleichsmenge liest seit #144 `processedAt` und `rulesAppliedAt` gemeinsam, damit sie auch auf
   einem Gerät ohne Apple Intelligence gefüllt ist (ADR-4). Trägt eine frühere Aufgabe dieselbe
   Wortmenge, setzt sie Kontexte und Dauer still, mit Konfidenz 1.0,
   KI-Marker und Revision; ein einziges abweichendes Wort verhindert die Übernahme. Das Modell wird
   für Dauer und Kontexte weiter gefragt (Entscheidung Henning, 2026-09-27: neu formulierte Aufgaben
   brauchen die Schätzung), sein Wert greift aber nur auf ein noch leeres Feld — die Wiedererkennung
   läuft vorher und `EnrichmentWriter` überschreibt einen gesetzten Wert nicht. Prompt-Beispiele nach
   Ähnlichkeit gibt es nicht: auf 287 echten Aufgaben gemessen trägt die Nachbarsuche nur bei fast
   wortgleichem Text (`docs/reference/retrieval-leave-one-out-rules.md`). Umsetzung: #136
   (`Shared/Enrichment/RecognitionRule.swift`).
3. **Modell:** `SystemLanguageModel` (on-device) mit `@Generable`-Ergebnisstruktur: alle abgeleiteten
   Felder je mit Konfidenz und einer Begründung in einem Satz. Kontextvokabular und Projektnamen
   werden als erlaubte Werte mitgegeben. Deutsche und englische Eingaben.
4. **Schwelle:** Konfidenz unter 0,6 (initial, per Eval justiert): Feld bleibt leer.
   Titel unter Schwelle: `status = unverified`, Titel = Rohtext.
5. **Abhängigkeiten:** Zweiter, optionaler Schritt mit `PrivateCloudComputeLanguageModel`
   (32K Kontext) gegen die Titel aller offenen Aufgaben. Nur wenn mehr als zehn offene Aufgaben
   existieren und das Gerät online ist. Ergebnis: `blockedBy` mit Konfidenz.
6. **Schreiben:** Felder setzen, je Feld eine Revision mit `author == ai`, `processedAt` setzen,
   Spotlight-Index aktualisieren (`IndexedEntity`).
7. **Fehler:** Modell nicht verfügbar (kein Apple Intelligence, Gerät gesperrt, Limit): Task bleibt
   `unprocessed`, Nachzügler-Lauf beim nächsten Start. Keine stillen `try?`.

### Signale für Wichtigkeit und Dringlichkeit (regelbasiert, #117)

Seit #117 regelbasiert bestimmt (`Shared/Enrichment/ImportanceUrgencyRule.swift`), analog zu
`DueDateRule` für das Fälligkeitsdatum (#95) — kein Modellaufruf mehr für diese beiden Felder,
Konfidenz immer 1.0, kein Treffer bleibt `nil` statt eines Fallback-Standardwerts (Grund: #111).

*Wichtigkeit* (`matchImportance`), je → `.high`: Geldbeträge/Zahlungsbezug (money), Amts- und
Rechtssprache (official), jemand wartet darauf (peopleWaiting).
*Dringlichkeit* (`matchUrgency`), je → `.high`: unmittelbarer Zeitdruck (immediacy), Fristbezug
(deadline).

- Wichtigkeit und Dringlichkeit bleiben getrennte, unabhängige Felder.
- Alter ist keine Wichtigkeit, sondern eine eigene Ansicht — die Regelfunktionen erhalten deshalb
  gar keinen Referenzzeitpunkt.

## Lernkorpus aus FocusBlox

Export aus `LocalTask` nach JSON mit Mapping:
`title` → rawText und title (Source user), `tags` → contexts, `importance` (1…3) → Importance,
`urgency` → Urgency, `estimatedDuration` → Duration-Bucket, `aiEnergyLevel` → Energy,
`dueDate`, `createdAt` → capturedAt, `completedAt`, `blockerTaskID` → blockedBy,
`recurrencePattern` → RepeatRule wo abbildbar. Aufgabentyp und Fokusblock-Felder entfallen.
Der Export dient dem Startwissen für die Wiedererkennung und dem Evaluations-Framework (Messung
der Prompts), nicht der Migration in die App-Datenbank.

Umgesetzt in `scripts/export-focusblox-corpus.swift` (Issue #23). Liest den SwiftData-Store von
FocusBlox direkt (read-only, per SQLite), keine Abhängigkeit vom FocusBlox-Xcode-Projekt. Konkrete
Zuordnungen, die in der Mapping-Tabelle offen waren:

- `urgency`: FocusBlox kennt nur `urgent`/`not_urgent` → `high`/`low`. `medium` bleibt unbelegt, da
  es dafür keine Quelle im Korpus gibt.
- `estimatedDuration` (Minuten) → `DurationBucket`: ≤5 `minutes5`, ≤15 `minutes15`, ≤30 `minutes30`,
  ≤60 `hour1`, sonst `hours2plus`.
- `recurrencePattern` "custom" kodiert seine Basis-Frequenz in `recurrenceMonthDay`
  (1001=täglich, 1002=wöchentlich, 1003=monatlich, 1004=jährlich — FocusBlox-interner Hack in
  `RecurrenceService.nextDueDate`), `recurrenceInterval` ist der Multiplikator. `monthDay` selbst
  (Tag im Monat) hat in `RepeatRule` keine Entsprechung und entfällt.
- Wochentage: FocusBlox zählt 1=Montag…7=Sonntag, `RepeatRule.weekdays` nutzt die
  `Calendar`-Zählung 1=Sonntag…7=Samstag — der Export rechnet um.
- Export lief am 2026-09-18 gegen den echten Store: 287 Aufgaben, `blockerTaskID` bei keiner davon
  gesetzt (Feld war in FocusBlox in der Praxis ungenutzt).

Export-Ausgabe enthält echte private Aufgabentitel und wird nie committed
(`docs/reference/focusblox-corpus.json` ist in `.gitignore`). Die Datei liegt einmal, im Hauptordner;
ein Worktree unter `.claude/worktrees/` liest sie von dort, ohne Kopie (`LooseEndsTests/MeasurementData.swift`,
#135). Fehlt sie, nennt `sim.sh unit` nach dem Lauf und die CI in ihrer Zusammenfassung jede Messstrecke,
die deshalb nicht gemessen hat (`scripts/measurement_status.py`, #149).

## App Intents und Spotlight

- Reminders-App-Schema (#25, ab iOS/macOS 27, nicht watchOS): `LooseEnds/Intents/ReminderSchema.swift`, nur im
  App-Ziel. `ReminderEntity` (`reminders.reminder`, nur lesend, aus `TaskItem`): id, title (= `displayTitle`),
  list, isCompleted, creationDate (= `capturedAt`), dueDate als `DateComponents` (mit Stunde und Minute nur bei
  `dueHasTime`); note, tags, urls, recurrence, isFlagged, locationTrigger verlangt das Schema, sie bleiben bis
  Schnitt 3 leer. `ListEntity` (`reminders.list`) = Projekt (ADR-8), dazu die virtuelle Eingangsliste
  „Loose Ends“ (Kennung `inbox`) für Aufgaben ohne Projekt; Vorschläge: Eingang, dann nicht archivierte
  Projekte nach `sortOrder`; Namenssuche ohne Groß/Klein und Akzente (`nameKey`). `LocationTriggerEntity`
  (`PlaceDescriptor` + Ereignis `arrive`/`depart`) und `SectionEntity` sind Pflicht des Schemas, ihre Queries
  lösen nichts auf. Geschrieben wird nur über `SiriCapture`; `ReminderTranslation.input` übersetzt Siris
  SDK-Typen in `SiriCapture.Input` (Datum ohne Jahr, Monat oder Tag entfällt ohne Fehler; Koordinate vor
  Adresse; Eingangsliste = kein Projekt). Der Intent `createReminder` folgt in Schnitt 2b.
- Intents: `createReminder` (Schnitt 2b); `updateReminder`, `deleteReminders`, `createList` (Schnitt 3); plus eigene:
  `CaptureTextIntent` (Rohtext rein), `CompleteTaskIntent`, `ShowViewIntent(kind)`.
- `ExecutionTargets`: Capture und Complete in der App-Intents-Extension, Show in der App.
- Watch: dieselben Intents, Diktat als Eingabe.
- Control Center: kein eigenes Control mehr (#326, Henning 2026-10-11: „öffnet nur die App, wenig Mehrwert“). Erfasst wird über das Steuerelement der Kurzbefehle-App mit dem App-Kurzbefehl „Aufgabe erfassen“ (`CaptureTextIntent`, fragt nach Text, kein App-Start). `OpenCaptureIntent` bleibt als Aktion für Kurzbefehle und Aktionstaste.

## Offene Punkte für den Spike

1. ~~Erlaubt iOS 27 einem Control die Werteabfrage (Diktat ohne App-Start)?~~ **Beantwortet
   (2026-09-17, Issue #20): Nein.** Controls unter iOS 27 bleiben auf Button-/Toggle-Intents
   beschränkt (`AppIntentControlConfiguration`, neu: `RunSystemShortcutIntent` fürs Starten von
   Shortcuts/Apps aus einem Widget-Button) — keine freie Werteabfrage oder Diktat direkt im Control
   Center. Die bestehende Lösung (Control öffnet die App in der schlanken Erfassungs-Szene,
   `LooseEndsWidgets/CaptureControl.swift`) bleibt damit der richtige Weg, kein App-Start-Entfall
   in Sicht.
2. ~~Läuft `SystemLanguageModel` verlässlich in der App-Intents-Extension und als Nachzügler in `BGAppRefreshTask`?~~
   **Beantwortet (2026-09-17, Issue #21): Nein, nicht verlässlich.** Foundation Models unterliegen in
   Extension-Prozessen einem strengen, nicht dokumentierten Rate Limit — ein Entwickler löste es
   bereits nach vier Anfragen im 30-Sekunden-Abstand aus (Fehlermeldung irreführend: "Safety guardrail
   was triggered", tatsächliche Ursache laut Systemlog Rate Limiting). Ein Apple-Frameworks-Engineer
   bestätigte: Rate Limiting greift, wenn das Gerät im Akkubetrieb ist UND der Prozess im Hintergrund
   läuft — der Entwickler berichtete Limits aber auch im Netzbetrieb. Offener Report bei Apple:
   FB18332004. Apples Empfehlung (nicht streamen, `respond` statt `streamResponse` nutzen) ist im
   Code bereits umgesetzt (`FoundationModelsEnricher.swift:19`).

   **Konsequenz für ADR-4:** Die Veredelung im Intent-Prozess (Siri/Shortcut-Erfassung ohne App-Start)
   darf nicht als verlässlich angenommen werden. Die bestehende Fehlerbehandlung der Pipeline (Schritt
   7: Modell nicht verfügbar → Task bleibt `unprocessed`, Nachzügler-Lauf beim nächsten App-Start)
   passt genau zu diesem Risiko und bleibt der Rettungsanker — keine Architekturänderung nötig, aber
   das Rate Limit sollte beim Eval/Test bewusst mit einkalkuliert werden (nicht nur "Modell nicht
   verfügbar auf altem Gerät" als Fehlerquelle testen, sondern auch "Rate Limit im Extension-Prozess").
   Für `BGAppRefreshTask` (App-Prozess, nicht Extension) ist laut Engineer-Aussage kein Rate Limit zu
   erwarten, solange das Gerät am Netz hängt — dort bleibt Verlässlichkeit ungetestet, aber das Risiko
   ist geringer als im Extension-Prozess.
3. ~~Wie schnell ist der Kaltstart in die Erfassungs-Szene auf iPhone 15 Pro? Ziel unter einer Sekunde.~~
   **Beantwortet (2026-10-08, Issue #22): 558 ms im Mittel** vom Prozessstart bis „Mikrofon hört“
   (Median 556 ms, Maximum 590 ms), 10 Kaltstarts per `devicectl`, Release-Prüfbau, iPhone 16 Pro
   (Näherung für das iPhone 15 Pro), iOS 27.0. Größte Posten: Oberfläche bis zur Erfassung 224 ms,
   Mikrofon anwerfen 149 ms; die Datenbank mit CloudKit nur 24 ms. Nicht gemessen ist der Systemanteil
   vom Druck auf das Control bis zum Prozessstart (Reihe mit echten Drücken von Henning abgewählt).
   Bericht: `docs/reference/kaltstart-messung.md`.
4. ~~Konfidenzschwelle mit dem FocusBlox-Korpus kalibrieren (Evaluations-Framework).~~ **Beantwortet
   (2026-09-18, Issue #23): Schwelle 0,6 bestätigt, keine Anpassung.** `FoundationModelsEnricher`
   lief gegen eine Stichprobe von 60 der 287 exportierten FocusBlox-Aufgaben
   (Suite entfernt (#395), Bericht ist der Gerätestand aus #23:
   `docs/reference/focusblox-calibration-report.md`). Ergebnis für importance/urgency/duration/energy:
   Precision und Recall bewegen sich zwischen Schwelle 0,3 und 0,7 kaum (z. B. duration konstant bei
   51 % Precision), erst ab 0,8–0,9 sinkt die Trefferzahl ohne klaren Precision-Gewinn. Die
   Konfidenz des Modells ist auf diesem Korpus also kein trennscharfes Signal in diesem Bereich —
   eine andere Schwelle hätte keinen belegbaren Vorteil. Absolute Precision ist niedrig (25–53 % je
   Feld). Duration (aus dem Text am ehesten ableitbar) schneidet mit ~50 % am besten ab. Keine
   Schwellenänderung, daher kein Folge-PR an `EnrichmentWriter.confidenceThreshold` nötig.
   **Korrektur (2026-09-22, #111):** Die Annahme „FocusBlox hat importance/urgency/energy interaktiv
   in der Eisenhower-Matrix gesetzt" war eine ungeprüfte Vermutung und ist falsch. Direkt im
   FocusBlox-Quellcode nachgeprüft: `importance`/`urgency` setzt dort nie ein Modell (Code-Kommentar
   „AI darf diese NICHT setzen"), nur ein Text-Schlüsselwort hebt den Wert an, sonst harter
   Standardwert. `aiEnergyLevel` wiederum wird von keiner einzigen SwiftUI-View referenziert — Henning
   hat diesen Wert nie gesehen oder gesetzt, er kam ausschließlich aus einem internen KI-Prompt
   („kognitive Tiefe", nicht „gibt/nimmt Energie"). Die niedrige Precision dieser drei Felder erklärt
   sich also nicht durch fehlenden Text-Kontext, sondern dadurch, dass die „Wahrheit" selbst großteils
   Fallback-Standardwerte bzw. das Urteil eines anderen, älteren Modells ist, nicht menschliches
   Feedback. Details und Zahlen in #111.
   **Neu gelesen (2026-09-19, `06-annahmen-und-experimente.md`):** „Kein trennscharfes Signal" heißt
   nicht „Schwelle bestätigt", sondern „der Mechanismus hinter ADR-3 hat kein Signal". Wichtigkeit,
   Dringlichkeit und Energie liegen auf Zufallsniveau und werden trotzdem in über 90 % der Fälle
   gesetzt. Ersatzsignale und Alternativen werden in #65 gemessen, bevor weitere Ansichten entstehen.
5. ~~Kann die Share-Extension aus Apple Mail die `message:`-URL zuverlässig erhalten?~~ — beantwortet
   2026-10-08 (#24): **Nein.** Auf iOS 27.0 gibt es keinen Teilen-Knopf für eine ganze Mail; markierter Text
   kommt ohne Quelle an; „Drucken → Teilen“ liefert eine PDF-Datei, keine `message:`-URL. Fallback: Datei-Links
   werden nicht als `sourceURL` gespeichert, „Source“ erscheint nur bei echter URL. Für einen echten
   Rücksprung bleiben Ziehen aus Mail in die App und der Siri-Weg (#25). Bericht:
   `docs/reference/mail-ruecksprung-messung.md`.
