# Adversary Dialog — feat-1060-abgelaufen-bleibt
Spec: docs/specs/feat-1060-abgelaufen-bleibt.md
Datum: 2026-12-11 14:24

## Checkliste
- [x] **AC-1:** Given beliebige Listen, deren Zeilen mit kommender Uhrzeit heute keinen früher gezogenen Platz tragen (siehe Known Limitations) / When die Uhrzeit einer Zeile heute verstreicht / Then ist die Reihenfolge von „Jetzt“ direkt vor und nach dem Verstreichen gleich und es wird nichts geschrieben. Test: Zufallstest mit festem Startwert in `NowOrderTests`.
- [x] **AC-2:** Given eine heute verstrichene Zeile / When „Jetzt“ gebildet wird / Then ist sie kein Anker, lässt sich ziehen, und danach gilt ihr eigener Platz. Test: `NowOrderTests`, `NowMoveTests`.
- [x] **AC-3:** Given ein Tageswechsel / When „Jetzt“ gebildet wird / Then steht eine verstrichene Zeile ohne eigenen Platz am Ende, die Ältesten zuerst; mit eigenem Platz bleibt er. Test: `NowOrderTests`.
- [x] **AC-4:** Given beliebige Listen mit verstrichenen Zeilen / When irgendeine freie Zeile irgendwo abgelegt wird, auch neben oder zwischen verstrichenen und im Gleichstand / Then steht sie genau dort (ausgenommen die Grenze aus #1045: zwischen zwei Anker derselben Minute). Test: Zufallstest mit festem Startwert in `NowMoveTests`.
- [x] **AC-5:** Given Listen mit und ohne verstrichene Zeilen / When `now` gebildet wird / Then bleiben Menge und Zahl von „Jetzt“ unverändert, und `now.order` für Claude, Uhr und Widget folgen derselben Reihenfolge wie `all`. Test: `NowOrderTests`.
- [x] **AC-6:** Given der iPhone-Simulator mit der Saat `--ui-testing-now-passed` / When die Startseite steht und die verstrichene Zeile gezogen wird / Then steht sie an ihrem Platz, zeigt „Neues Datum“ und bleibt am Ablageort. Test: `StartNumberTests`, `./scripts/sim.sh test-proof StartNumberTests`.
- [x] **AC-7:** Given der Mac / When ⌥↑ oder ⌥↓ auf eine verstrichene Zeile wirkt / Then verschiebt sie sich um eine Stelle. Test: Unit-Test über `NowKeyMove` und `moveNow` in `NowKeyMoveTests`.

## Dialog

Prüfer: `implementation-validator` (liest Spec, Diff, Belege; kein eigener Testlauf). Antworten: Hauptsitzung. Der volle Unit-Lauf steht in `test-run-output.txt`.

### Runde 1
**Adversary:** Code gegen die Schlüsselregel der Spec.
1. Schlüsselregel umgesetzt? `passed` = `left` mit `dueHasTime`, ohne `nowSlot`, am Kalendertag von `now`; der Tageswechsel ergibt sich daraus (AC-3). Code reference: Shared/Models/ViewRules.swift:213
2. Gleichstand: Anker und verstrichene Zeilen gemeinsam nach `byDueThenRank`, Rang 0, freie Zeilen mit `nowSlot` Rang 1; beim Verstreichen ändert sich kein Schlüssel (AC-1). Code reference: Shared/Models/ViewRules.swift:227
3. Schreibt `now` etwas? Nein, kein Schreibzugriff in `now`, `mix`, `nowKey`. Code reference: Shared/Models/ViewRules.swift:197
4. Rechnet `moveNow` mit denselben Schlüsseln? Ja, `anchors.union(passedIDs)`; gesperrt sind nur Anker. Code reference: Shared/Services/TaskActions.swift:108
5. Aufrufer: 
   Code reference: LooseEnds/Views/StartZones.swift:208 (Ziehen)
   Code reference: LooseEnds/Views/StartPage.swift:299 (⌥↑/⌥↓)
6. Saat: Code reference: LooseEnds/App/LooseEndsApp.swift:174 („Bäcker“ 00:01, „Blumen gießen“ mit Platz 0, nur unter dem Testargument).
7. Durchgespielt: verstrichene Zeile mit `nextRank` (in `left` und `lined`, einmal in der Folge), blockierte Zeile (nie Anker, kein Platz), gestern mit und ohne `nowSlot`. Kein Befund.
**Implementierer:** Zustimmung; die Punkte decken `passingChangesNothing` (300 Zufallslisten, vor und nach jeder Uhrzeit, samt blockierter Zeile), `nextDay` (100) und `aroundPassedRows` ab.

### Runde 2
**Adversary:** Angriffe.
1. Fälligkeiten mit Sekundenanteil: eine verstrichene und eine kommende Zeile in derselben Minute; siehe F001 und F002.
2. Bildet der Zufallstest zum Ziehen Gleichstände verstrichener Zeilen ab? Vom Prüfer nicht gelesen.
3. Geänderte Erwartung in `testPassedTimeKeepsItsPlaceAndCanBeDragged`: berechtigt, keine Abschwächung. Die alte Fassung („genau ein newDate_“) hing an der Tageszeit, weil die Randmarke `Date()` liest; die neue prüft je Zeile und unabhängig von der Uhrzeit, die Reihenfolge-Prüfungen sind unverändert.
4. Bilder geöffnet: `now-passed-keeps-place` zeigt Blumen gießen, Bäcker („New date“), Zahnarzt, Anna anrufen, Telefonat, „2 more“, Zahl 7; `now-passed-dragged` zeigt Blumen gießen, Zahnarzt, Anna anrufen, Bäcker („New date“), Telefonat, Zahl 7.
**Implementierer:**
1. Geprüft: Die App selbst setzt Fälligkeiten auf volle Minuten (Auswahl, Kalenderfrage; „in 20 Minuten“ rechnet `DueDateRule` ab der vollen Minute). Sekunden kämen nur über einen Auftrag von Claude mit krummer Uhrzeit. Dazu muss in genau dieser laufenden Minute gezogen werden. Als Grenze angenommen, im Issue vermerkt.
2. Ja: `NowMoveAnyListTests.randomList` zieht die Uhrzeiten mit Zurücklegen aus vier Minuten (570, 600, 840, 840) und die Plätze aus Werten, die 570, 600 und 840 enthalten; um 12:00 sind 570 und 600 verstrichen, Gleichstände kommen also vor. Dazu benannt `aroundPassedRows` (zwei Zeilen 09:00, abgelegt dazwischen).

### Nachtrag der Hauptsitzung (nach Runde 2)
Der volle Unit-Lauf war einmal rot: `DueTodayTests.badgeCountsEachTaskOnce` hielt noch die alte Regel fest (verstrichene Uhrzeit zuletzt). Weder Umsetzung noch Prüfer hatten das vorher bemerkt. Erwartung an die Spec angeglichen. Seit der Prüfung im App-Code nur Kommentare geändert, von der Hauptsitzung am Diff geprüft, nicht vom Prüfer:
Code reference: Shared/Models/NewDateRule.swift:7
Code reference: Shared/Models/ViewRules.swift:60
Danach `test-proof StartNumberTests` neu: 14:35 12 von 13 (`testAnchorDoesNotMove` griff unter Last die Nachbarzeile, derselbe Code), 14:43 13 von 13.

## Herkunft der Vorbedingungen

| Bedingung | Woher im Produkt | Bedingung davor | Test für diesen Weg |
|---|---|---|---|
| `nowSlot` gesetzt | einzig `TaskActions.moveNow`; fällt bei Erledigen, Parken, Datumsänderung (#1044 AC-7) | Nutzer zieht oder drückt ⌥↑/⌥↓ | `NowMoveTests`, `NowKeyMoveTests` |
| `dueHasTime` mit Uhrzeit heute | Auswahl, Kalenderfrage, Regel aus dem Text, Wiederholung, Auftrag von Claude | Uhrzeit gesetzt | Zufallslisten setzen das Feld direkt |
| Uhrzeit verstrichen | nur die Uhr, `ViewRules.now(in:now:)` | Fälligkeit heute vor `now` | `passingChangesNothing`, UI-Test |
| `nextRank` an verstrichener Zeile | Nutzer reiht unter „Als Nächstes“ | vor dem Verstreichen gereiht | `passingChangesNothing`, `aroundPassedRows` |
| Uhr 08:00 im UI-Test | `ViewRules.clock()` nur unter `--ui-testing-now-order` | Testargument | `StartNumberTests` |

## Findings

Finding:
  ID: F001
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Services/TaskActions.swift:274
  Description: Zwei verstrichene Zeilen und ein Anker in derselben Minute (nur mit Sekundenanteil): zwischen den beiden verstrichenen abgelegt, ergibt `spread` Schrittweite 0; die Zeile und die zweite verstrichene stehen danach hinter dem Anker. Nur am Code gerechnet.
  Remediation: Angenommen als Grenze (siehe Runde 2, Antwort 1).

Finding:
  ID: F002
  Severity: LOW
  Category: edge_case
  Code reference: Shared/Services/TaskActions.swift:263
  Description: Zwischen verstrichener und kommender Zeile derselben Minute (Sekundenanteil) abgelegt, steht die Zeile hinter der kommenden; entspricht der Grenze aus #1045.
  Remediation: Angenommen als Grenze.

## Confirmations

Confirmation:
  AC: AC-1
  Code reference: Shared/Models/ViewRules.swift:227
  Evidence: `passingChangesNothing`, 300 Zufallslisten
  Status: CONFIRMED

Confirmation:
  AC: AC-2
  Code reference: Shared/Services/TaskActions.swift:108
  Evidence: `passedTimeIsFree`, `aroundPassedRows`
  Status: CONFIRMED

Confirmation:
  AC: AC-3
  Code reference: Shared/Models/ViewRules.swift:213
  Evidence: `nextDay`, 100 Zufallslisten
  Status: CONFIRMED

Confirmation:
  AC: AC-4
  Code reference: Shared/Services/TaskActions.swift:108
  Evidence: `NowMoveAnyListTests.anyDrag`, 600 Fälle; Vorbehalt F001/F002
  Status: CONFIRMED

Confirmation:
  AC: AC-5
  Code reference: Shared/Models/ViewRules.swift:197
  Evidence: `passingChangesNothing` prüft Zahl, `nowRows` und `now.order`
  Status: CONFIRMED

Confirmation:
  AC: AC-6
  Code reference: LooseEnds/App/LooseEndsApp.swift:174
  Evidence: `test-proof StartNumberTests` 13/13, Bilder geöffnet
  Status: CONFIRMED

Confirmation:
  AC: AC-7
  Code reference: LooseEnds/Views/StartPage.swift:299
  Evidence: `passedRowMovesOnePlace`, `anyTakenKeyMovesOnePlace` 600 Fälle
  Status: CONFIRMED

## Verdict
**VERIFIED**

Basis: base_commit 9a7c70e567b2bc31015b22fad005fd1df76e34b1

## Geprüfte Dateien

- sha256:b2a992d57b292207eb1a6da9cc3f876ef84726b8296cd117198f6bcce5ba4b50  LooseEnds/App/LooseEndsApp.swift
- sha256:3e10947052610ba1100052b1dbf1cce0279fa368d499312123ce549625dd6c3a  LooseEnds/Views/StartPage.swift
- sha256:eeecd2de3a6160ccc9e165d39dc1f2a789877a3e1665bd36b3d863b4676259e3  Shared/Models/ViewRules.swift
- sha256:0ea5a30f220661848bebbe17f83623b4ccdd4407cc4f2e74dfb0b96c792ebaa7  Shared/Services/TaskActions.swift

## Prüfbasis

- base: 9a7c70e567b2bc31015b22fad005fd1df76e34b1
- blob:94c4641afbc1c5aca9662a3624817bb76640479f  LooseEnds/App/LooseEndsApp.swift
- blob:02476bb4abcec0e036ca229625f4ce77b89eee3c  LooseEnds/Views/StartPage.swift
- blob:aaade099bcd22fca9cb43a4810ed150e14d57dd0  Shared/Models/ViewRules.swift
- blob:b6c22dee0da39f6086fb5c2daf8068b6050a4d60  Shared/Services/TaskActions.swift
- fp:dd62381b5ea4c40e20ef11757101dc996d1fe8e4b29e65fb0d575500aa813bd6  LooseEnds/App/LooseEndsApp.swift
- fp:1092c211d172895309a8ef84773e5fa521330938b581ba6e4c1de9b88fe2e360  LooseEnds/Views/StartPage.swift
- fp:80867215b3a8cf362ec5914371cf894e6755d901e5e9c7d57929e7882f59cb77  Shared/Models/ViewRules.swift
- fp:40890da257d560d5a510d21dda015c56e2b8821dc1f32996133c87b0ffa63aa4  Shared/Services/TaskActions.swift

## Geprüfte Dateien

- sha256:b2a992d57b292207eb1a6da9cc3f876ef84726b8296cd117198f6bcce5ba4b50  LooseEnds/App/LooseEndsApp.swift
- sha256:3e10947052610ba1100052b1dbf1cce0279fa368d499312123ce549625dd6c3a  LooseEnds/Views/StartPage.swift
- sha256:fbdccb53042ba7d32c9a2c1dccc6d8a0a429edc97c4844aa30d8b593564d0f81  Shared/Models/ViewRules.swift
- sha256:0ea5a30f220661848bebbe17f83623b4ccdd4407cc4f2e74dfb0b96c792ebaa7  Shared/Services/TaskActions.swift

## Prüfbasis

- base: 9a7c70e567b2bc31015b22fad005fd1df76e34b1
- blob:94c4641afbc1c5aca9662a3624817bb76640479f  LooseEnds/App/LooseEndsApp.swift
- blob:02476bb4abcec0e036ca229625f4ce77b89eee3c  LooseEnds/Views/StartPage.swift
- blob:b98a2a7365ed0416a350ef096a2799453648071d  Shared/Models/ViewRules.swift
- blob:b6c22dee0da39f6086fb5c2daf8068b6050a4d60  Shared/Services/TaskActions.swift
- fp:dd62381b5ea4c40e20ef11757101dc996d1fe8e4b29e65fb0d575500aa813bd6  LooseEnds/App/LooseEndsApp.swift
- fp:1092c211d172895309a8ef84773e5fa521330938b581ba6e4c1de9b88fe2e360  LooseEnds/Views/StartPage.swift
- fp:269d5462d4d578573844261aa3f567165af02f08ad496ab2dfa5df9aa53754f6  Shared/Models/ViewRules.swift
- fp:40890da257d560d5a510d21dda015c56e2b8821dc1f32996133c87b0ffa63aa4  Shared/Services/TaskActions.swift

## Geprüfte Dateien

- sha256:b2a992d57b292207eb1a6da9cc3f876ef84726b8296cd117198f6bcce5ba4b50  LooseEnds/App/LooseEndsApp.swift
- sha256:3e10947052610ba1100052b1dbf1cce0279fa368d499312123ce549625dd6c3a  LooseEnds/Views/StartPage.swift
- sha256:3a9dc69b8c4d7ea624c569d80a29dfb6c60e0a2de56ed30a37fb1c8173714130  LooseEnds/Views/StartZones.swift
- sha256:d240ca488014a436ce3287c03530658e7aeb51fa68dde00493f9b8c74dfc66a0  Shared/Models/NewDateRule.swift
- sha256:fbdccb53042ba7d32c9a2c1dccc6d8a0a429edc97c4844aa30d8b593564d0f81  Shared/Models/ViewRules.swift
- sha256:0ea5a30f220661848bebbe17f83623b4ccdd4407cc4f2e74dfb0b96c792ebaa7  Shared/Services/TaskActions.swift

## Prüfbasis

- base: 9a7c70e567b2bc31015b22fad005fd1df76e34b1
- blob:94c4641afbc1c5aca9662a3624817bb76640479f  LooseEnds/App/LooseEndsApp.swift
- blob:02476bb4abcec0e036ca229625f4ce77b89eee3c  LooseEnds/Views/StartPage.swift
- blob:a3c28a00b6a1859e388c1eb00b4681b23bde032d  LooseEnds/Views/StartZones.swift
- blob:3be8c75ca8718abd0c946f3674f5e2bfe8924c1c  Shared/Models/NewDateRule.swift
- blob:b98a2a7365ed0416a350ef096a2799453648071d  Shared/Models/ViewRules.swift
- blob:b6c22dee0da39f6086fb5c2daf8068b6050a4d60  Shared/Services/TaskActions.swift
- fp:dd62381b5ea4c40e20ef11757101dc996d1fe8e4b29e65fb0d575500aa813bd6  LooseEnds/App/LooseEndsApp.swift
- fp:1092c211d172895309a8ef84773e5fa521330938b581ba6e4c1de9b88fe2e360  LooseEnds/Views/StartPage.swift
- fp:a2bb9f5da7b552bea1fd4cb29aebb4616e95ae6a8f10039d47235904c6a96483  LooseEnds/Views/StartZones.swift
- fp:055921d9941f6af6cdc4098237eb0a3a70482d107140310f653f54e9b1b31ad3  Shared/Models/NewDateRule.swift
- fp:269d5462d4d578573844261aa3f567165af02f08ad496ab2dfa5df9aa53754f6  Shared/Models/ViewRules.swift
- fp:40890da257d560d5a510d21dda015c56e2b8821dc1f32996133c87b0ffa63aa4  Shared/Services/TaskActions.swift
