# Context: feat-1045-jetzt-ziehen

## Request Summary

#1045 (Epic #1042, Schnitt 2): In „Jetzt“ eine Zeile lange halten und an eine andere Stelle ziehen, auf iPhone, iPad und Mac.
Freigegebener Entwurf A (Henning, 2026-12-05, Kommentar an #1042): kein neuer Text, keine Griffe; die Zeile hebt sich, eine
Einfügelinie in Akzentfarbe zeigt den Zielplatz. Zeilen mit Uhrzeit (Anker: heute fällig, Zeit noch vor uns) lassen sich nicht
anfassen. Nur die gezogene Zeile bekommt einen neuen `nowSlot` (`TaskActions.moveNow`). Knäuel bleibt zuoberst, nicht ziehbar.
Grundlage S1 (#1044) ist gemergt: Feld `TaskItem.nowSlot` (Minuten des Tages, Double), Regel `ViewRules.now` / `mix`.

## Related Files

| Datei | Relevanz |
|---|---|
| `LooseEnds/Views/StartZones.swift:85-176` | `NowBlock`: `ForEach(expanded ? tasks : prefix(5))` in einer `List`; hier `.onMove` + `.moveDisabled` für Anker |
| `LooseEnds/Views/StartPage.swift:68-80, 140-170` | `List` der Startseite, `nowRow` mit `swipeActions`, `contextMenu`, `macNowRow` (Mac-Tasten #480) |
| `LooseEnds/Views/SidebarView.swift:114` | zweiter Nutzer von `NowBlock` (Seitenleiste Mac / breites iPad, `previewRow`) |
| `Shared/Services/TaskActions.swift:84-90` | Vorbild `moveNext` (Liste umstellen, Ränge neu); `moveNow` kommt daneben |
| `Shared/Models/ViewRules.swift:190-223` | `now(in:)`, `mix(anchors:free:calendar:)`: Schlüssel Anker = Minute, freie = `nowSlot`, Gleichstand Anker zuerst, ohne Slot ans Ende |
| `LooseEnds/Views/TaskListView.swift:439-443, 615` | bestehendes Ziehen in „Als Nächstes“ (`.onMove` nur für `.next`, danach `actions.save("reorder")`) |
| `LooseEnds/App/LooseEndsApp.swift:~179` | Seed `--ui-testing-now-order` (Zahnarzt 09:30, Anna Slot 600, Telefonat 14:00, Steuerbescheid, Wäsche), feste Uhr 08:00 |
| `LooseEndsTests/NowOrderTests.swift` | Unit-Tests der Regel S1 |
| `LooseEndsUITests/StartNumberTests.swift` | `testDefaultOrderPutsTimedAppointmentsFirst` (S1-UI-Test) |
| `docs/specs/feat-1042-s1-jetzt-reihenfolge.md` | Feldsemantik: S2 darf am Rand „erster − 1“ / „letzter + 1“ schreiben; keine Revision für `nowSlot` |

## Existing Patterns

- Reorder über `List` + `ForEach.onMove`, reine Funktion in `TaskActions`, danach `actions.save("reorder")`, keine Revision (Lage-Zustand wie `nextRank`).
- `nowSlot` wird schon genullt bei Erledigen, Parken, Löschen, neuem Datum (S1).

## Dependencies / Dependents

- Abhängig: `ViewRules.now(in:)`/`mix` (Schlüssel der Nachbarn), `TaskItem.nowSlot`.
- Nutzer der Reihenfolge: Startseite, Seitenleiste, Uhr (`nowRows`), Widget. Claude-Abschrift folgt in #1046, Mac-Tasten in #1047.

## Risks / offene Punkte für die Analyse

1. **Lange drücken ist schon belegt:** `nowRow` hat `.contextMenu` (Langdruck öffnet das Menü) und Wischaktionen. Ob iOS/macOS 27 `onMove`
   ohne Bearbeiten-Modus neben `contextMenu` sauber startet, muss recherchiert und im Simulator gezeigt werden.
2. **Schwanz ohne Slot:** Zeilen ohne `nowSlot` stehen am Ende. Wird eine Zeile *zwischen* zwei Zeilen ohne Slot abgelegt, setzt ein
   eigener Slot sie vor den ganzen Schwanz — sie springt. „Nur die gezogene Zeile bekommt einen Slot“ hält dort nicht; Lösung in der Analyse
   festlegen (z. B. Vorgänger im Schwanz mitnummerieren, oder Schwanz-Ablage = Slot nil).
3. **Gleichstand:** Anker gewinnt bei gleichem Schlüssel → neuer Slot muss echt zwischen den Nachbarn liegen (Mittelwert), am Rand ±1.
4. **Gefaltete Liste:** nur 5 Zeilen sichtbar; `onMove`-Indizes beziehen sich auf die sichtbare Teilfolge (Nachbarn daraus lesen).
5. **Anker nicht ziehbar**, aber andere Zeilen dürfen vor/zwischen/nach Anker. Knäuel liegt außerhalb des `ForEach`.
6. **Mac:** `macNowRow`/`keyed` (Pfeiltasten, Auswahl) und Ziehen in derselben `List`; Konflikt prüfen. Seitenleiste: ziehen dort oder nicht?
7. UI-Test für Ziehen in `List` (XCUITest `press(forDuration:thenDragTo:)`) ist auf iOS bekannt wackelig — robust bauen.

## Analysis

**Type:** Feature (Epic #1042, Schnitt 2; Entwurf A freigegeben 2026-12-05).

**Befund, der die Tabelle oben korrigiert:** Auf dem iPhone (und schmalen iPad) steht „Jetzt“ in `SidebarView` (Zweig `isCompact`,
`List(selection:)`, Zeilen `previewRow` mit Kennung `nowRow_`), nicht in `StartPage`. `StartPage` (`startNowRow_`) ist Mac und breites
iPad. Beide Hosts müssen das Ziehen bekommen; `NowBlock` ist die gemeinsame Stelle.

### Affected Files

| Datei | Change | ca. LoC |
|---|---|---|
| `Shared/Services/TaskActions.swift` | MODIFY: `moveNow(_ rows:from:to:calendar:) -> Bool` (+ Helfer für den Schlüssel der Ablage) | 45 |
| `Shared/Models/ViewRules.swift` | MODIFY: Schlüssel einer Zeile (`nowKey`) aus `mix` herausziehen, verhaltensneutral | 10 |
| `LooseEnds/Views/StartZones.swift` | MODIFY: `NowBlock` bekommt `onReorder`, `.onMove` auf dem `ForEach`, `.moveDisabled` für Anker | 20 |
| `LooseEnds/Views/SidebarView.swift` | MODIFY: Schließt `onReorder` an (`moveNow` + Speichern) | 6 |
| `LooseEnds/Views/StartPage.swift` | MODIFY: dasselbe | 6 |
| `LooseEndsTests/NowOrderTests.swift` (oder neue `NowMoveTests.swift`) | Tests, zählt nicht | ~120 |
| `LooseEndsUITests/StartNumberTests.swift` | UI-Test Ziehen, zählt nicht | ~50 |

App-Code ≈ 90 LoC in 5 Dateien (an der Grenze 4–5, innerhalb ±250).

### Technical Approach

1. **`TaskActions.moveNow` auf der ganzen Liste `now.all`**, auch wenn nur 5 Zeilen sichtbar sind (die Indizes der sichtbaren Vorderfolge
   sind dieselben wie in `all`; Ablage hinter der 5. Zeile liegt vor `all[5]`). Liste umstellen, neue Stelle `i` der gezogenen Zeile, dann:
   - gezogene Zeile ist Anker → nichts (Abwehr; `.moveDisabled` verhindert es schon), Rückgabe `false`;
   - Folge unverändert (Ablage auf eigenen Platz) → nichts, `false`, kein Speichern;
   - Schlüssel der Nachbarn: Anker = Minute, freie Zeile = `nowSlot`, ohne Slot = keiner.
   - **Oben und unten verschlüsselt:** Mittelwert. Liegt er nicht echt dazwischen (gleiche Schlüssel), `hi.nextDown` – so steht die Zeile vor
     einem Anker gleichen Schlüssels nie hinter ihm (Gleichstand gewinnt der Anker). Zwei Anker derselben Minute: Ablage dazwischen landet hinter
     beiden (kein Wert passt dazwischen); akzeptiert, im Test festgehalten.
   - **Oben Rand:** erster Schlüssel − 1. **Unten keiner, oben verschlüsselt:** letzter + 1.
   - **Variante (b), Schwanz ohne Slot:** steht über der Ablage eine Zeile ohne Slot, bekommen die slotlosen Zeilen oberhalb der Ablage
     fortlaufend `letzter Schlüssel + 1 … + k`, die gezogene `+ k + 1`. Die darunter bleiben ohne Slot und folgen in alter Folge. So bleibt die
     Zeile genau, wo sie abgelegt wurde. (Abweichung von „nur die gezogene Zeile“ aus dem Issue-Text: der ist technischer Hinweis, Hennings
     Vorgabe ist „bleibt, wo ich sie hinschiebe“.)
   - Kein Revisionseintrag (Lage-Zustand wie `nextRank`), danach `actions.save("reorder")` im Host, nur bei `true`.
2. **Ansicht:** `NowBlock(onReorder:)` reicht `(IndexSet, Int)` an den Host; `.onMove` nur, wenn `onReorder` gesetzt ist. Anker-Zeilen
   `.moveDisabled(true)`. Knäuel und „N more“ bleiben außerhalb des `ForEach`.
3. **Plattformen:** iOS-Liste ohne Bearbeiten-Modus. Forum (Apple, Thread 757659) berichtet, dass Zeilen mit `onMove` per langem Drücken
   ohne Edit-Mode verschiebbar sind; andere Berichte (Thread 714612) nennen `moveDisabled`-Fehler. Neben `.contextMenu` ist es unbelegt.
   → **Erster Schritt in /40 und /50: im Simulator zeigen**, dass langes Drücken + Bewegen zieht und langes Drücken ohne Bewegen weiter das
   Menü öffnet. Mac: Ziehen in `List` ist nativ; prüfen, dass `Button`/`onTapGesture` in `macNowRow` den Zug nicht schlucken.

### Alternativen

- **Technisch:** `.draggable`/`.dropDestination` statt `onMove` (ca. +40 LoC, eigene Einfügelinie nötig) – Rückfall, falls der Simulator
  zeigt, dass `onMove` neben dem Kontextmenü nicht startet. Keine ADR betroffen.
- **Variante (a)** nur die gezogene Zeile: falsch, wenn zwischen zwei nie verschobene Zeilen abgelegt (sie springt nach oben). Verworfen.
- **Variante (c)** alle freien Zeilen neu nummerieren: hält Zeilen fest, die sonst nach Rang/Datum mitwandern würden. Verworfen.
- **Produkt:** Ordnen-Modus (B) und Zeitschiene (C) hat Henning am 2026-12-05 verworfen.

### Tests

Unit (`moveNow`, geprüft an `ViewRules.now(...).all`): Mittelwert zwischen zwei Slots; oberer Rand; unterer Rand; vor einem Anker mit
Gleichstand; zwischen zwei slotlosen Zeilen (b); Ende einer ganz slotlosen Liste; Ablage auf eigenen Platz → `false`, nichts geschrieben;
Anker gezogen → `false`; gefaltete Liste (Ablage an Index 5 der ganzen Liste); Zahl über „Jetzt“ unverändert.
UI (iPhone, Seed `--ui-testing-now-order`): Wäsche lang halten und über Anna ziehen → Folge nach `minY`; Zahnarzt (Anker) ziehen → bleibt;
langes Drücken ohne Bewegen öffnet weiter das Menü; Screenshot. Mac-Ziehen über die Galerie-CI nur, wenn ohne Mehraufwand; Mac-Tasten sind #1047.

### Risks

- Hauptrisiko: `onMove` ohne Edit-Mode neben `.contextMenu`/`.swipeActions` (iOS 27) – zuerst belegen.
- XCUITest-Ziehen kann wackeln: lange Haltezeit, Folge über Lage prüfen.
- Uhr/Widget/Claude lesen dieselbe Folge (`nowRows`); Claude-Abschrift ist #1046.

### Open Questions

Keine Produktfrage offen (Verhalten in #1042 freigegeben).
