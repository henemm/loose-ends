# Context: feat-1042-jetzt-sortierbar

## Request Summary
Henning (#1042): „Jetzt“ soll sortierbar sein. Aufgaben mit Termin **mit Uhrzeit** bleiben feste Ankerpunkte in
zeitlicher Reihenfolge; alle anderen Zeilen (fällig heute ohne Uhrzeit, „Als Nächstes“, Liegengebliebene) lassen sich
davor, dazwischen und danach in eine eigene Reihenfolge ziehen, die bleibt. Ziel: z. B. acht Aufgaben in eine für ihn
sinnvolle Reihenfolge um die Fixpunkte herum bringen.

## Heute (Stand main e2635519)
- `Shared/Models/ViewRules.swift:155-205` — `NowTasks { knaeuel, today, lined, waiting }`, `all = today + lined + waiting`.
  `today` = fällig heute, Frist noch vor uns, sortiert Datum→Rang→Erfassung (`byDueThenRank`); `lined` = `nextRank != nil`
  (inkl. Liegengebliebener mit Rang), sortiert nach Rang; `waiting` = Liegengebliebene ohne Rang, älteste Frist zuerst.
  Knäuel steht immer davor in eigener Zeile (nicht in `all`, zählt aber in `count`).
- „Jetzt“ ist **eine Quelle** (`ViewRules.now`): Startseite (`LooseEnds/Views/StartZones.swift:85` `NowBlock`, in der
  `List` von `LooseEnds/Views/StartPage.swift:68`), Uhr (`LooseEndsWatch/WatchNowView.swift:25` `nowRows`), Widget
  (`Shared/Intents/NextUpWidgetIntents.swift`), Abschrift für Claude (`Shared/Services/TranscriptCodec.swift:50`, Reihenfolge
  der ids), Zahl auf dem Symbol (`nowCount`). Eine neue Reihenfolge wirkt also überall gleich, wenn sie in `ViewRules.now` sitzt.
- `NowBlock.limit` = 5: über fünf Zeilen faltet „N weitere“ (lokal, nicht gespeichert).
- Mac: Tasten wählen unter den sichtbaren „Jetzt“-Zeilen (`StartPage.macNowRow`, `RowKeyAction`, `.onMoveCommand` StartPage:228).

## Bestehende Muster
- Ziehen gibt es schon in „Als Nächstes“: `TaskListView.swift:439-443` `.onMove` nur für `kind == .next`, schreibt über
  `TaskActions.moveNext` (`Shared/Services/TaskActions.swift:81`) alle Ränge 1…n neu. `toggleNext` hängt hinten an.
- `TaskItem.nextRank: Double?` (`Shared/Models/TaskItem.swift:24`), `dueHasTime: Bool` (:68) unterscheidet Termin mit/ohne Uhrzeit.
- `RevisedField.nextRank` existiert (#622); Ränge werden in der Liste bisher ohne Revision geschrieben (`moveNext`).
- `nextRanks(in:)` zeigt den Platz in „Als Nächstes“ als Stern mit Zahl in jeder Liste (#509).

## Dependencies / Dependents
- Datenmodell + CloudKit: ein neues Feld (z. B. eigener „Jetzt“-Rang) braucht `cloudkit/schema.ckdb`
  (`scripts/test_cloudkit_schema.py`), Production nur additiv, Deploy in der CloudKit-Konsole vor dem TestFlight-Bau
  (Henning meldet sich nur an). Wiederverwendung von `nextRank` käme ohne Schemaänderung aus, verändert aber „Als Nächstes“.
- Uhr und Widget lesen nur; Ziehen ist eine Sache von iPhone, iPad, Mac.

## Existing Specs
- `docs/specs/feat-368-startseite-drei-zonen.md`, `feat-368-schnitt-1-regel-jetzt.md` (Regel „Jetzt“),
  `fix-637-zahl-symbol-jetzt.md` (eine Zahl überall), #703 (Knäuel zuerst), #518 (Liegengebliebene fragen nach neuem Datum).

## Risiken / offene Punkte für die Analyse
1. **Speicherform der Reihenfolge relativ zu Ankern:** Anker sind durch die Uhrzeit fest; freie Zeilen brauchen eine Position
   „vor/zwischen/nach“ Ankern, die stabil bleibt, wenn Anker dazukommen, wegfallen oder der Tag wechselt.
2. **nextRank wiederverwenden vs. eigenes Feld:** Wiederverwendung würde jede gezogene Zeile zu „Als Nächstes“ machen
   (Stern mit Zahl in allen Listen) — Produktfrage.
3. **Was zählt als Anker:** fällig heute mit Uhrzeit, Frist noch vor uns. Eine heute verstrichene Zeit macht sie schon zur
   Liegengebliebenen (#518) → kein Anker mehr.
4. **Faltung bei 5:** Ziehen im gefalteten Zustand, Ziehen über die Faltgrenze.
5. **Knäuel** bleibt vorn und nicht ziehbar (#703) — beibehalten.
6. **Mac:** Ziehen in `List` auf macOS plus Tastaturweg, verträglich mit `RowKeyAction`.
7. **Eine Zahl, überall (#637):** Reihenfolge ändert die Menge nicht; Test hält Symbolzahl = Zeilen.
8. **Umfang:** Modell + Regel + Ansicht + Tests sprengt vermutlich 250 LoC → in Schnitte teilen (Epic mit je einem Issue pro Schritt).
9. **Sichtbare Änderung:** Ziehgriff/Anker-Darstellung ist UI → Entwurf vor Spec (Artefakt, Heute vs. Entwurf, Alternative), ins Issue.

## Analysis

**Type:** Feature (hebt die frühere Festlegung „nur ‚Als Nächstes‘ ist von Hand sortierbar“ für „Jetzt“ auf:
`docs/project/02-datenmodell-und-ansichten.md:12`, `03-design-briefing.md:118`, ADR-17 in `00-entscheidungen.md:335`,
`01-user-story.md:55` müssen mitgezogen werden).

### Varianten (Bewertung Plan-Agent, Zahlen geschätzt)
| | V1 `nextRank` wiederverwenden | V2 `nowRank` + Anker-id | **V3 `nowSlot` in Minuten des Tages** | V4 nur im Speicher |
|---|---|---|---|---|
| Dateien | 3 | 5–6 | 5 | 3 |
| App-LoC | ~120 | ~260 | ~200 | ~100 |
| Schema | keins | 2 Felder | 1 Feld `CD_nowSlot DOUBLE` | keins |
| Anker kommt/geht | jede gezogene Zeile wird „Als Nächstes“ (Stern, #509) | verwaiste Anker-id | Schlüssel behält Sinn | Reihenfolge weg nach Neustart |
| Zwei Geräte | 1…n-Umnummerierung kollidiert | dazu Anker-Konflikte | ein Wert je Zeile, kein Massen-Umschreiben | kein Abgleich |
| Urteil | verworfen (koppelt an „Als Nächstes“) | möglich, brüchiger | **Empfehlung** | verworfen (Uhr/Widget/Claude sehen es nicht) |

### Technical Approach (V3)
- `TaskItem.nowSlot: Double?` + `CD_nowSlot DOUBLE` (additiv). Anker = `today`-Zeilen mit `dueHasTime` (Frist noch vor uns);
  ihr Schlüssel ist die Minute der Uhrzeit. Freie Zeilen (Rest von `today`, `lined`, `waiting`) mit Schlüssel werden nach
  Schlüssel einsortiert (Gleichstand: Anker zuerst); freie Zeilen **ohne** Schlüssel behalten die heutige Reihenfolge
  (Standard, offene PO-Frage 1).
- Mitgliedschaft und Zahl bleiben exakt wie heute (#637); `today/lined/waiting` bleiben als Gruppen, `all` wird die gemischte Folge.
- `TaskActions.moveNow`: neuer Schlüssel = Mitte der Nachbarn (oben: erster − 1, unten: letzter + 1); nur die gezogene Zeile
  wird geschrieben. Keine Revision (wie `moveNext`). Schlüssel fällt bei Erledigen, Parken, neuem Datum.
- Ansicht: `.onMove` auf das `ForEach` in `NowBlock`, Anker `.moveDisabled(true)`; Knäuel bleibt außerhalb (#703).
- Claude: `TranscriptCodec` + `server/src/mcp.ts` bauen die Zeilen heute aus `today+lined+waiting` → eigene Liste `order`
  nötig, sonst liest Claude die alte Reihenfolge (Befund gegen den ersten Plan).

### Schnitte (Epic #1042, je ein Issue)
- A Regel + Feld + Schema (TaskItem, schema.ckdb, ViewRules, Tests) ~110 LoC
- B Ziehen in „Jetzt“ (TaskActions.moveNow, StartZones, StartPage) ~120 LoC
- C Reihenfolge an Claude (TranscriptCodec, server mcp.ts) ~60 LoC — mit oder vor B ausliefern
- D (optional) Mac: Wahltaste+Pfeil verschiebt ~50 LoC
CloudKit-Feld vor dem ersten TestFlight-Bau nach Production (Henning meldet sich nur an).

### Risiken
- Verstrichene Uhrzeit macht einen Anker zur Liegengebliebenen (#518) → wird frei und ziehbar.
- Faltung bei 5: Ziehen nur innerhalb der sichtbaren Zeilen; über die Faltgrenze erst nach „N weitere“.
- `.onMove` mit `.moveDisabled` in iOS/macOS 27 unbelegt → UI-Test muss es zeigen; Mac: Konflikt mit Tippen/Wischen prüfen.

### Open Questions (PO)
1. Wohin kommt eine neue oder noch nie gezogene Aufgabe: ans Ende von „Jetzt“ (Empfehlung) oder an ihren bisherigen Platz?
2. Gilt die eigene Reihenfolge nur für heute (um Mitternacht zurück auf Standard) oder bleibt sie, bis man neu zieht?
3. Entwurf: wie Anker und Ziehen aussehen (Entwurfsseite vor der Spec).

## Übergabe-Stand (2026-12-05, vor der Spec)
- Entwurfsseite angelegt, noch leer: https://claude.ai/artifact/KPW7AcoraNZrmu2LdjUwDN (Typ Design/Canvas; Dateien unter
  `docs/artifacts/feat-1042-jetzt-sortierbar/project/` als `root` = `docs/artifacts/feat-1042-jetzt-sortierbar`).
  „Heute“-Bild liegt als `docs/artifacts/feat-1042-jetzt-sortierbar/heute-iphone.png` (Store-Bild iPhone, hell) → als Asset hochladen.
- Geplante Zeichenflächen (iPhone 390×848): Heute (Bild) · Entwurf A hell/dunkel (Ziehen per langem Druck, keine Griffe;
  Anker erkennbar an der roten Uhrzeit am Rand, beim Ziehen gehobene Zeile + Einfügelinie) · Alternative B hell/dunkel
  („Ordnen“ neben „Jetzt“ schaltet Griffe `line.3.horizontal` an freien Zeilen ein, Anker mit `pin` und ohne Griff).
  Beispiel (8 Aufgaben): Steuerbescheid prüfen (Heute) · Anna wegen Sonntag anrufen · 09:30 Zahnarzt · Rechnung Gärtner
  bezahlen (liegengeblieben) · 14:00 Telefonat Steuerberater · Fahrrad zur Werkstatt · Wäsche aufhängen (Als Nächstes) · 17:30 Elternabend.
- Farben: Paper #F4F3EE / #171816, Accent #0F6E73 / #5FC4C9, Quiet #77786F / #8E8F88, Rot systemRed #FF3B30 / #FF453A;
  Titel Serife (New York), Rand SF. Nur SF-Symbol-artige Zeichen (inline-SVG), kein Emoji.
- Danach: Bilder hell+dunkel rendern (Chrome headless), Seite + Bilder ins Repo (`git add -f`), Issue-Kommentar mit
  eingebetteten Bildern (Commit-Adresse) + Link; PO-Fragen 1–2 (oben) per AskUserQuestion mit Kontextblock.
- Erst nach Hennings Freigabe des Entwurfs: Spec; Epic-Schnitte A–D als Unter-Issues von #1042 anlegen.
- `.claude/` (settings.json + commands/) aus dem Hauptordner gehört in den ersten PR (Merker im Issue). Hook sperrt Shell-Kopien
  nach `.claude/` → mit Read/Write-Werkzeug übertragen.

## Freigabe Entwurf (Henning, 2026-12-05)
- Variante **A · Halten und ziehen** (B Ordnen-Modus, C Zeitschiene verworfen). Kein neuer sichtbarer Text, keine Griffe.
  Seite: `docs/artifacts/feat-1042-jetzt-sortierbar/entwurf.html`, Bilder `entwurf-{light,dark}.png` (Commit b3a90aed),
  Issue-Kommentare in #1042.
- PO-Frage 1: neue oder nie verschobene Aufgabe steht **am Ende** von „Jetzt“.
- PO-Frage 2: eigene Reihenfolge **bleibt**, bis neu geschoben oder erledigt, geparkt, neu datiert (kein Rückfall um Mitternacht).
- #1042 ist jetzt Epic mit Unter-Issues: #1044 S1 Regel + Feld (dieser Workflow), #1045 S2 Ziehen, #1046 S3 Claude, #1047 S4 Mac-Tasten.
