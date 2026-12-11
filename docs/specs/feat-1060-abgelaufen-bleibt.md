---
entity_id: feat-1060-abgelaufen-bleibt
type: feature
created: 2026-12-11
updated: 2026-12-11
status: draft
workflow: feat-1060-abgelaufen-bleibt
---

# Spec: #1060 (Epic #1042) „Jetzt“: Abgelaufene Uhrzeit bleibt heute an ihrem Platz

## Approval

- [ ] Approved

Grundlage: PO-Entscheidung Henning, 2026-12-11 (Issue #1060); Kontext, Befund und Gegenprüfung am Code: `docs/context/feat-1060-abgelaufen-bleibt.md`. Vorgänger: `docs/specs/feat-1042-s1-jetzt-reihenfolge.md` (#1044, Regel), `docs/specs/feat-1042-s2-jetzt-ziehen.md` (#1045, Ziehen), #1046 (`now.order`), #1047 (Mac-Tasten). **Kein neuer sichtbarer Text, keine neue Gestaltung, kein neues Feld, kein Schema, kein Vertrag.**

## Purpose

Verstreicht in „Jetzt“ eine Uhrzeit von heute, springt die Zeile heute ans Ende und fällt bei mehr als fünf Zeilen hinter „N weitere“. Künftig bleibt sie für den Rest des Tages dort stehen, wo sie war, zeigt „Neues Datum“ und lässt sich ab dann ziehen. Das Verstreichen allein ändert die Reihenfolge nie. Am nächsten Tag steht sie ohne eigenen Platz wieder am Ende.

**Rein regelbasiert, kein Modell, nichts wird beim Verstreichen geschrieben:** Es gibt keinen Auslöser zur Uhrzeit (ist die App zu, läuft nichts); die Regel liest nur die Uhr.

## Source

- **File:** `Shared/Models/ViewRules.swift`
- **Identifier:** `ViewRules.now(in:now:calendar:)`, `ViewRules.mix`, `ViewRules.nowKey`, `NowTasks.passedIDs` (neu), `TaskActions.moveNow`

## Dependencies

| Entity | Type | Purpose |
|---|---|---|
| `ViewRules.now`, `mix`, `nowKey`, `NowTasks.anchorIDs` (#1044, #1045) | module | Regel der Folge; wird geändert |
| `TaskActions.moveNow`, `NowDrop` (#1045) | module | rechnen mit denselben Schlüsseln; `moveNow` bekommt `NowTasks`, `NowDrop` bleibt unverändert |
| `TaskItem.dueHasTime`, `dueDate`, `nowSlot`, `nextRank` | field | Eingaben der Regel; keine neuen Felder |
| `StartZones.NowBlock` (`.moveDisabled` nur für `anchorIDs`), `StartPage` (⌥↑/⌥↓, `NowKeyMove`) | view | Aufrufer von `moveNow`, ziehen mit |
| `TranscriptCodec` `now.order` (#1046), Uhr, Widget, `nowRows`, `nowCount` | module | lesen dieselbe Folge, folgen ohne eigene Änderung |
| `--ui-testing-now-order`, `ViewRules.clock()` (#1044) | test seed | feste Uhr 08:00; Saat wird erweitert |

## Scope

### Affected Files

| Datei | Change | ~LoC App-Code |
|---|---|---|
| `Shared/Models/ViewRules.swift` | MODIFY: `NowTasks.passedIDs`; `nowKey`/`mix` nach der Schlüsselregel unten, Rang 0/1 | 25 |
| `Shared/Services/TaskActions.swift` | MODIFY: `moveNow(_ now: NowTasks, from:to:calendar:)` statt Liste und Ankermenge | 10 |
| `LooseEnds/Views/StartZones.swift`, `LooseEnds/Views/StartPage.swift` | MODIFY: Aufruf | 6 |
| `LooseEnds/App/LooseEndsApp.swift` | MODIFY: Testsaat `--ui-testing-now-passed` | 20 |
| `LooseEndsTests/NowOrderTests.swift`, `NowMoveTests.swift`, `NowKeyMoveTests.swift`, `LooseEndsUITests/StartNumberTests.swift` | MODIFY: Tests (`passedTimeIsFree` angepasst) | zählt nicht |
| `docs/project/00-entscheidungen.md`, `docs/project/02-datenmodell-und-ansichten.md`, `CLAUDE.md` | MODIFY: Doku | zählt nicht |

### Estimated Changes

- Dateien: 5 App-Swift-Dateien (`ViewRules`, `TaskActions`, `StartZones`, `StartPage`, `LooseEndsApp`), keine weitere.
- LoC: etwa +45/−20 App-Code (Grenze 250). Risiko niedrig.

## Implementation Details

### Schlüsselregel (`nowKey`)

Der Schlüssel einer Zeile in „Jetzt“, in dieser Reihenfolge:

1. **Anker** (heute fällig, Uhrzeit noch voraus): Minute der Uhrzeit.
2. sonst **eigener `nowSlot`**, falls gesetzt.
3. sonst, falls die Uhrzeit **heute verstrichen** ist (`dueHasTime`, Fälligkeit am selben Kalendertag wie `now`, nicht mehr Anker): Minute der Uhrzeit.
4. sonst keiner: die Zeile steht am Ende.

Das gilt auch für verstrichene Zeilen mit `nextRank`. Am nächsten Tag fehlt die Bedingung „selber Kalendertag“, der dritte Fall entfällt von selbst, die Zeile steht ohne `nowSlot` wieder am Ende (älteste Fälligkeit zuerst, wie bisher).

### Gleichstand (`mix`)

Anker und heute verstrichene Zeilen **ohne** `nowSlot` haben Rang 0, gemeinsam nach `byDueThenRank` sortiert (verstrichen liegt immer vor kommend). Freie Zeilen mit `nowSlot` haben Rang 1. So rutscht eine verstrichene Zeile beim Verstreichen nie vor oder hinter einen Nachbarn gleichen Schlüssels: die Reihenfolge vor und nach dem Verstreichen ist gleich.

### `NowTasks.passedIDs` und `moveNow`

`ViewRules.now` füllt `passedIDs` (die heute verstrichenen Zeilen ohne `nowSlot`, Rang 0) neben `anchorIDs`. `moveNow` nimmt `NowTasks` statt Liste und Ankermenge und liest `all`, `anchorIDs`, `passedIDs` daraus, damit es dieselben Schlüssel hat wie `mix`. `NowDrop` bleibt unverändert: `isFree` heißt weiter „kein Anker“; eine verstrichene Nachbarzeile gleichen Schlüssels bekommt bei Bedarf über `spread` einen eigenen `nowSlot`; `tail()` greift nur bei Zeilen ohne Schlüssel, also nie bei einer heute verstrichenen. Aufrufer `StartZones.swift` (Ziehen) und `StartPage.swift` (⌥↑/⌥↓) ziehen mit. Ziehen war schon erlaubt (`.moveDisabled` nur für `anchorIDs`), „Neues Datum“ zeigt `TaskRow` über `MarginMark.passed` unabhängig vom Platz.

### Schreiben

Nichts beim Verstreichen. Geschrieben wird nur wie bisher beim Ablegen (`nowSlot`, keine Revision). `nowSlot` fällt weiter bei Erledigen, Parken, Löschen und jeder Datumsänderung (#1044 AC-7).

### Testsaat

Zusätzliches Startargument `--ui-testing-now-passed` zur Saat von `--ui-testing-now-order`: Eine verstrichene Aufgabe mit 00:01 Uhr heute (die Randmarke „Neues Datum“ liest `Date()`, die Reihenfolge die feste Uhr 08:00; 00:01 liegt nach beiden vorbei), davor eine freie Aufgabe mit `nowSlot` 0. So sind „an ihrem Platz“, „ganz oben“ und „am Ende“ unterscheidbar.

### Geänderte Festlegung

#1044 AC-6, zweiter Halbsatz („ohne `nowSlot` am Ende“), wird **für den laufenden Tag** ersetzt; der Nachtrag 2026-12-05 in `docs/project/00-entscheidungen.md` (Zeile 341) wird ergänzt. Der Test `NowOrderTests.passedTimeIsFree` wird angepasst. Ab dem Tageswechsel gilt der alte Halbsatz weiter.

### Sichtbare Wirkung

Nur die Lage einer verstrichenen Zeile heute. Menge, Zahl über „Jetzt“, Symbolzahl, Knäuel unverändert; Widget, Uhr, `nowRows`, `nowCount` und `now.order` folgen ohne eigene Änderung.

## Alternativen (verworfen)

- **Beim Verstreichen `nowSlot` schreiben:** braucht einen Auslöser zur Uhrzeit (App zu = kein Auslöser), schreibt aus der Anzeige und würde den Platz am nächsten Tag behalten.
- **Verstrichene Aufgabe nach oben:** vom PO verworfen.
- **Neues Modellfeld, um frisch Gezogenes von altem `nowSlot` zu trennen:** für den seltenen Fall zu groß (siehe Known Limitations).

## Known Limitations

Steht eine Aufgabe unter „Als Nächstes“ und hat sie schon eine Uhrzeit an einem **späteren** Tag, ist sie bis dahin in „Jetzt“ frei und lässt sich ziehen. Wurde sie so vor ihrem Tag gezogen, steht sie an ihrem Tag bis zur Uhrzeit fest an dieser Uhrzeit; verstreicht sie, gilt der alte gezogene Platz wieder, und die Zeile kann springen. (Wer erst zieht und danach das Datum setzt, ist nicht betroffen: jede Datumsänderung löscht den Platz.) Den Platz hat der Nutzer selbst gesetzt; ihn vom frisch gezogenen zu unterscheiden, bräuchte ein weiteres Feld, und der Fall ist zu selten. Ebenso bleibt aus #1045 die Grenze: eine Zeile zwischen zwei Ankern derselben Minute abzulegen ist nicht möglich, sie steht hinter beiden.

## Test Plan

### Automated Tests (TDD RED)

Unit-Tests in `NowOrderTests`, `NowMoveTests`, `NowKeyMoveTests` (feste Uhr; Zufallstests mit festem Startwert):

- [ ] GIVEN zufällige Listen aus Ankern (ohne alten `nowSlot`, siehe Known Limitations), auch mehreren derselben Minute, freien Zeilen mit und ohne `nowSlot`, Zeilen mit `nextRank` und Zeilen mit Uhrzeiten WHEN `now` direkt vor und direkt nach dem Verstreichen einer Uhrzeit gebildet wird THEN ist die Reihenfolge von `all` gleich, und kein `nowSlot` und kein anderes Feld wurde geschrieben.
- [ ] GIVEN eine Zeile mit Uhrzeit 09:00 heute bei Uhr 10:00 und ohne `nowSlot` WHEN `now` THEN sie ist nicht in `anchorIDs`, steht an der Stelle ihrer Uhrzeit (zwischen Zeilen mit Schlüssel 480 und 660) und ist in `passedIDs`; `passedTimeIsFree` entsprechend angepasst.
- [ ] GIVEN dieselbe Zeile WHEN sie per `moveNow` gezogen wird THEN steht sie danach genau an der Ablage, `nowSlot` ist gesetzt und gilt jetzt statt der Uhrzeit.
- [ ] GIVEN eine verstrichene Zeile von gestern ohne `nowSlot` WHEN `now` am nächsten Tag THEN steht sie am Ende, die ältesten zuerst; GIVEN dieselbe mit `nowSlot` THEN bleibt ihr Platz.
- [ ] GIVEN zufällige Listen mit verstrichenen Zeilen, auch neben und zwischen ihnen und im Gleichstand WHEN irgendeine freie Zeile an irgendeine Stelle gezogen wird THEN steht sie danach genau dort (ausgenommen: zwischen zwei Anker derselben Minute).
- [ ] GIVEN Mengen mit und ohne verstrichene Zeilen WHEN `now` THEN sind `count`, `nowCount` und die Menge der Ids in `all` unverändert, und `TranscriptCodec` `now.order` hat dieselbe Folge wie `all`.
- [ ] GIVEN eine verstrichene Zeile WHEN `NowKeyMove` (⌥↑/⌥↓) und `moveNow` auf sie wirken THEN rückt sie um eine Stelle, `nowSlot` steht danach so, dass die Folge stimmt (Mac, Unit-Test).

### UI-Test, Stufe 2 (iPhone-Simulator)

`StartNumberTests`, Start mit `--ui-testing --ui-testing-now-order --ui-testing-now-passed`:

- [ ] GIVEN die Saat mit der verstrichenen Aufgabe (00:01) und davor der freien Aufgabe mit `nowSlot` 0 WHEN Startseite THEN steht die verstrichene Zeile an ihrem Platz (nicht ganz oben, nicht am Ende), zeigt „Neues Datum“; WHEN sie gezogen wird THEN bleibt sie am Ablageort; Screenshot angehängt. Der Test prüft zu jeder Uhrzeit und überspringt sich nie (feste Uhr).

## Acceptance Criteria

- **AC-1:** Given beliebige Listen, deren Zeilen mit kommender Uhrzeit heute keinen früher gezogenen Platz tragen (siehe Known Limitations) / When die Uhrzeit einer Zeile heute verstreicht / Then ist die Reihenfolge von „Jetzt“ direkt vor und nach dem Verstreichen gleich und es wird nichts geschrieben. Test: Zufallstest mit festem Startwert in `NowOrderTests`.
- **AC-2:** Given eine heute verstrichene Zeile / When „Jetzt“ gebildet wird / Then ist sie kein Anker, lässt sich ziehen, und danach gilt ihr eigener Platz. Test: `NowOrderTests`, `NowMoveTests`.
- **AC-3:** Given ein Tageswechsel / When „Jetzt“ gebildet wird / Then steht eine verstrichene Zeile ohne eigenen Platz am Ende, die Ältesten zuerst; mit eigenem Platz bleibt er. Test: `NowOrderTests`.
- **AC-4:** Given beliebige Listen mit verstrichenen Zeilen / When irgendeine freie Zeile irgendwo abgelegt wird, auch neben oder zwischen verstrichenen und im Gleichstand / Then steht sie genau dort (ausgenommen die Grenze aus #1045: zwischen zwei Anker derselben Minute). Test: Zufallstest mit festem Startwert in `NowMoveTests`.
- **AC-5:** Given Listen mit und ohne verstrichene Zeilen / When `now` gebildet wird / Then bleiben Menge und Zahl von „Jetzt“ unverändert, und `now.order` für Claude, Uhr und Widget folgen derselben Reihenfolge wie `all`. Test: `NowOrderTests`.
- **AC-6:** Given der iPhone-Simulator mit der Saat `--ui-testing-now-passed` / When die Startseite steht und die verstrichene Zeile gezogen wird / Then steht sie an ihrem Platz, zeigt „Neues Datum“ und bleibt am Ablageort. Test: `StartNumberTests`, `./scripts/sim.sh test-proof StartNumberTests`.
- **AC-7:** Given der Mac / When ⌥↑ oder ⌥↓ auf eine verstrichene Zeile wirkt / Then verschiebt sie sich um eine Stelle. Test: Unit-Test über `NowKeyMove` und `moveNow` in `NowKeyMoveTests`.

## Definition of Done

- [ ] Alle ACs belegt; `NowOrderTests`, `NowMoveTests`, `NowKeyMoveTests`, voller Unit-Lauf und Skript-Tests grün
- [ ] Simulator-Beleg `./scripts/sim.sh test-proof StartNumberTests`, Screenshot geöffnet und beschrieben
- [ ] Doku: Nachtrag in `docs/project/00-entscheidungen.md` (ergänzt Nachtrag 2026-12-05), Zeile 12 in `docs/project/02-datenmodell-und-ansichten.md`, Absatz `ViewRules` in `CLAUDE.md`
- [ ] PR mit `Closes #1060`, CI grün, gemergt
- [ ] TestFlight-Auslieferung mit „Was testen“

## Abnahme

Stufe 1: Unit-Tests wie oben, voller Unit-Lauf. Stufe 2: iPhone-Simulator, `StartNumberTests` mit Screenshot. Die Abnahme endet nach Stufe 2. Stufe 3: **Kein Pfad der Geräteliste berührt** (`Shared/Models`, `Shared/Services`, `LooseEnds/Views`, `LooseEnds/App` stehen nicht in der Liste; `Shared/Persistence/`, `project.yml`, Entitlements und `Info.plist` bleiben unberührt). Henning bekommt keine Testpunkte.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine neue; ergänzt den Nachtrag 2026-12-05 zu ADR-17 in `docs/project/00-entscheidungen.md` („ohne `nowSlot` am Ende“ gilt nicht mehr für eine heute verstrichene Uhrzeit).
- **Rationale:** reine Regeländerung in `ViewRules` nach bestehendem Muster, ohne neue Abhängigkeit, ohne Feld, ohne Schema und ohne Modell; die PO-Entscheidung vom 2026-12-11 ändert nur eine Einzelheit der Festlegung aus #1044.

## Changelog

- 2026-12-11: Initial spec created
