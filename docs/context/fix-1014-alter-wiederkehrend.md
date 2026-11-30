# Context: fix-1014-alter-wiederkehrend (#1014)

## Request Summary

Henning (2026-11-27, Screenshot Liste „Alt“): „Fahrradkette reinigen“ steht in „Alt“ mit „letzten Monat · 4-mal verschoben“,
obwohl sie eine wiederkehrende Aufgabe ist, die im letzten Monat mindestens einmal abgehakt wurde und danach neu dastand
(Rückfrage 2026-11-30). „Es wird immer das Alter der ursprünglichen Anlage genommen und nicht das der letzten Wiederkehr.“
Weitere Stelle laut PO (unsicher): Erinnerung „am längsten offen“.

## Related Files

| Datei | Rolle |
|---|---|
| `Shared/Models/ViewRules.swift:139-148` | `openSince(_:)` (#701): wiederkehrend → `max(letzte completion, capturedAt)`, sonst `capturedAt` |
| `Shared/Models/ViewRules.swift:6` | `oldAfterDays = 30` |
| `Shared/Models/ViewRules.swift:351-353` | Ansicht `.old`: `openSince < now − 30 Tage`, sortiert nach `openSince` |
| `Shared/Models/ViewRules.swift:424-432` | `postponeCount(_:)`: zählt **alle** Nutzer-Revisionen `dueDate` mit neuem > altem Datum, über alle Runden |
| `LooseEnds/Views/TaskListView.swift:603-614` | Notiz in „Alt“: `openSince.formatted(.relative(.named))` + „N-mal verschoben“ |
| `Shared/Models/StartHeadline.swift:105-106` | Kopfsatz „N liegen schon lange“ (`openSince < vor 30 Tagen`) |
| `Shared/Notifications/CarryReminders.swift:101-128` | Morgen-Erinnerung „am längsten offen“, sortiert nach `openSince` |
| `Shared/Services/TaskActions.swift:33-52` | `complete`: wiederkehrend → `CompletionRecord`, `dueDate` = nächste Runde ab `anchor`, keine Revision |
| `Shared/Models/RepeatRule.swift` | `nextDueDate`, `anchor` (#552) |
| Tests | `LooseEndsTests/ListPolishTests.swift`, `CarryRemindersTests.swift` (openSince/postponeCount) |

Alle Abhak-Wege (App, Detail, Mitteilung `DueReminders`, Widget `NextUpWidgetIntents`, Claude `OrderExecutor`,
`PendingCompletions`, Unteraufgaben) gehen über `TaskActions.complete` und legen ein `CompletionRecord` an. Ein Weg ohne
Abhak-Vermerk ist im Code nicht zu sehen.

## Befund (Hypothese, in /20-analyse nachzustellen)

1. **Definition der Runde:** `openSince` beginnt beim letzten Abhaken. Eine Aufgabe, die z. B. monatlich wiederkehrt und
   am 26.10. abgehakt wurde, rollt auf den 26.11.; am 27.11. ist sie laut App seit 32 Tagen offen → „Alt“, „letzten Monat“.
   Für Henning kam sie aber erst am 26.11. wieder („Alter der letzten Wiederkehr“). Die Zeit zwischen Abhaken und nächster
   Fälligkeit zählt die App als „liegt herum“. Erklärt „letzten Monat“ trotz Abhaken (Schwelle 30 Tage).
2. **Verschiebe-Zähler über Runden:** `postponeCount` zählt Verschiebungen aller früheren Runden mit („4-mal verschoben“).
3. Nicht belegbar aus der Abschrift (Claude-Dienst kennt weder Wiederholung noch Abhak-Vermerke): Datum des letzten Abhakens
   und Takt der Fahrradkette. Nachstellen daher im Simulator/Unit-Test mit konstruierter Runde.

## Existing Patterns

- #701 („Am längsten offen“ zählt die Runde) hat `openSince` eingeführt; dies ist dessen Fortsetzung.
- Reine Regeln in `ViewRules`, Unit-Tests zuerst; „Alt“-Notiz in `TaskListView`.
- `CompletionRecord.dueDateAtCompletion` existiert (Fälligkeit der abgehakten Runde).

## Dependencies / Dependents

`openSince` lesen: Ansicht „Alt“, Kopfsatz der Startseite, Morgen-Erinnerung. `postponeCount` liest nur die „Alt“-Notiz.

## Existing Specs

Spec von #701 (`docs/specs/` nach „701“ suchen); ADR-7 (Wiederholung ohne Serie).

## Risks

- Produktfrage: Beginnt eine Runde mit der neuen Fälligkeit (Wiederkehr) oder mit dem Abhaken? Alternative: Runde beginnt
  beim Abhaken, aber „Alt“ blendet wiederkehrende Aufgaben aus, deren Fälligkeit noch keine 30 Tage zurückliegt.
- Eine Fälligkeit in der Zukunft darf kein „Alter“ in der Zukunft ergeben (min mit `now` bzw. Fallback).
- Keine Modelländerung nötig (kein CloudKit-Schema, keine Gerätestufe: `Shared/Models/ViewRules.swift` steht nicht auf der Geräteliste).

## Analysis

**Type:** Bug (Regel falsch definiert, kein Datenverlust). Bestätigt durch bug-intake und Plan-Bewertung (2026-11-30).

**Ursache 1 (belegt im Code):** `ViewRules.openSince` (`Shared/Models/ViewRules.swift:143-148`, #701) beginnt eine Serie beim
letzten Abhaken. Bei Takt ≥ ~1 Monat liegt das Abhaken > 30 Tage zurück, wenn die neue Runde fällig wird → „Alt“, Kopfsatz
„liegen schon lange“ und Morgen-Erinnerung „am längsten offen“ nennen die gerade wiedergekehrte Aufgabe.
**Ursache 2:** `ViewRules.postponeCount` (`:424-432`) zählt Nutzer-Verschiebungen aller Runden.
Kein Abhak-Weg ohne `CompletionRecord` (alle über `TaskActions.complete`). Fallback `capturedAt` greift nur ohne Abhak-Eintrag.

**PO-Angaben (2026-11-30):** Fahrradkette wiederholt sich, wurde im letzten Monat abgehakt und kam wieder; weitere Stelle
(unsicher): Erinnerung „am längsten offen“.

### Affected Files

| Datei | Change |
|---|---|
| `Shared/Models/ViewRules.swift` | MODIFY `openSince`, `postponeCount` (~20 LoC) |
| `LooseEndsTests/ListPolishTests.swift` | MODIFY Tests postponeCount über Runden |
| `LooseEndsTests/CarryRemindersTests.swift` | MODIFY Tests openSince: Abhaken vor 35 Tagen, Runde gestern fällig |
| ggf. UI-Test „Alt“ mit vorbereiteter Serie | CREATE/MODIFY (Nachweis im Simulator) |

`TaskListView`, `StartHeadline`, `CarryReminders` lesen `openSince`/`postponeCount` und ziehen ohne Änderung mit.
Kein Modell, kein CloudKit-Schema, kein Pfad der Geräteliste.

### Scope / Risk
Klein, Risiko niedrig: reine Regel, drei Leser. Randfälle: `anchor` nil (alte Serien) → `dueDate`; keine Fälligkeit →
heutiges Verhalten; Runde in der Zukunft → höchstens `now`; nie abgehakte Serie → erste Fälligkeit; mindestens `capturedAt`.

### Technical Approach (Variante A, empfohlen)
- `openSince` für Serien = `max(capturedAt, min(now, rule.anchor ?? dueDate))`; ohne beides wie bisher `max(letztes Abhaken, capturedAt)`.
  `anchor` = Fälligkeit der laufenden Runde vor jeder Verschiebung (#552), also „seit der letzten Wiederkehr“.
- `postponeCount` für Serien: nur Revisionen mit `createdAt >= letztes Abhaken`.
- Kippt die Festlegung aus #701 („offen seit dem letzten Erledigen“); ADR-7 bleibt.

### Alternativen
| Variante | Kern | Wirkung | Aufwand |
|---|---|---|---|
| A | Rundenbeginn = Fälligkeit der Runde, Zähler je Runde | PO-Wunsch, alle drei Stellen | klein |
| B | „Alt“ blendet Serien mit junger Fälligkeit aus | nur eine Stelle, Zähler bleibt falsch | klein, Flickwerk |
| C | Neues Modellfeld `roundStartedAt` | exakt, CloudKit-Schema + Gerätestufe | groß |

### Open Questions
Keine PO-Frage: „seit der letzten Wiederkehr“ ist seine Vorgabe. Sichtbar ändern sich nur Werte (Alter, Zähler), kein
Layout → kein Entwurf nötig.
