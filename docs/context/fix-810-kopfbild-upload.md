# Context: fix-810-kopfbild-upload (#810)

## Request Summary

Zwei Befunde aus dem Adversary-Dialog zu #772 (`docs/artifacts/fix-772-upload-api/adversary-dialog.md`), kein AC verletzt:

- **F001 (mittel):** `scripts/asc_header_upload.py` überspringt ein vorhandenes Bild gleichen `referenceName`
  ohne Blick auf seinen Zustand (`upload`, Zeile ~93: `if item["reference"] in existing: … continue`). Hängt es in
  `AWAITING_UPLOAD` (Abbruch zwischen POST und PATCH) oder `UPLOAD_COMPLETE` (Abbruch beim Warten), bricht
  `check_state` (Zeile ~115) mit Fatal ab, und jeder weitere Lauf scheitert gleich. Soll: `UPLOAD_COMPLETE` abwarten,
  `AWAITING_UPLOAD` Bytes und PATCH nachholen.
- **F002 (niedrig):** Fehlt dem Platzierungstyp `PRODUCT_PAGE_HEADER_ASSET` die akzeptierte Kategorie
  (`acceptsAssetCategories` leer/fehlt), meldet `upload` „Keine Spec für …; vorhanden: …“, obwohl die Maße passen;
  die wahre Ursache wird nicht genannt (`match_specs`, Zeile ~43–53).

DoD laut Issue: je Befund ein Test gegen die Attrappe in Apples Form, bestehende Tests grün. Abnahme nach Stufe 2,
kein Pfad der Geräteliste berührt.

## Related Files

| Datei | Rolle |
|---|---|
| `scripts/asc_header_upload.py` (245 Z.) | `match_specs`, `wait_ready`, `put_bytes`, `upload`, `check_state`, `Client` (paginiert seit #1027) |
| `scripts/test_asc_header_upload.py` (270 Z.) | `FakeClient` mit Zustandsmaschine AWAITING_UPLOAD → (PATCH) UPLOAD_COMPLETE → 2 Polls → PREPARE_FOR_SUBMISSION/FAILED |
| `scripts/asc_store_images.py` | importiert `IMAGES, POLLS, REFDATA, Client, put_bytes, wait_ready` von hier; **dasselbe Muster** in `upload` (Z. 141–144: vorhanden → übersprungen, ohne Zustand), danach `check_ready` mit `READY_STATES = (PREPARE_FOR_SUBMISSION, APPROVED)` |
| `scripts/test_asc_store_images.py` | Tests dazu |
| `.github/workflows/asc-header-upload.yml`, `asc-store-images.yml` | einzige Aufrufer (manueller Lauf, `aktion=lesen|hochladen`) |
| `docs/specs/fix-772-upload-api.md`, `docs/specs/feat-772-kopfbild.md` | Ursprungsspecs |

## Existing Patterns

- Schreibaufrufe nie wiederholt, nie DELETE auf Bibliotheksbilder (Doku-Kopf: „Platziert nie, reicht nie ein, löscht nie“).
- Tests: `FakeClient` bricht bei unbekanntem Pfad; `writes()` prüft, dass bei Fatal nichts geschrieben wurde.
- Meldungen geben nur Namen, Maße, Zustände aus, nie Token.

## Dependencies / Dependents

- `asc_store_images.py` hängt an `put_bytes`/`wait_ready` dieses Moduls; eine Änderung an deren Signatur wirkt dort.
- Ob dasselbe Heilen auch in `asc_store_images.upload` gehört: gleiches Ziel („halbfertiges Bild heilt beim nächsten
  Lauf“), Entscheidung in der Analyse (Folgearbeit nach Ziel bündeln).

## Offene Fragen für die Analyse (Recherche zuerst)

- Liefert `GET /v1/appAssetLibraryImages/{id}` für ein Bild in `AWAITING_UPLOAD` wieder `uploadOperations`
  (wie bei `appScreenshots`)? Sind die Upload-URLs nach Stunden noch gültig? Sonst bleibt nur eine klare Meldung.
- Welche Zustände kennt Apple für Bibliotheksbilder (AWAITING_UPLOAD, UPLOAD_COMPLETE, PROCESSING?, FAILED, …)?

## Risks

- Bytes an eine abgelaufene Upload-URL senden → Fehler; muss als klare Meldung enden, nicht als Schleife.
- Ein FAILED-Bild gleichen Namens bleibt hängen (kein DELETE erlaubt) → Meldung, kein Neuanlegen unter gleichem Namen.
- Echter Lauf gegen Apple ist nicht Teil der Abnahme (nur Attrappe); keine Gerätepfade.

## Analysis

**Type:** Bugfix (Werkzeug, kein Produktcode, kein Pfad der Geräteliste)

### Recherche (2026-12-01)

- Apple, „Uploading and managing image assets“ (https://developer.apple.com/documentation/appstoreconnectapi/uploading-and-managing-image-assets):
  Zustände AWAITING_UPLOAD → (PATCH `uploaded: true`) UPLOAD_COMPLETE → PREPARE_FOR_SUBMISSION, sonst FAILED; dazu
  APPROVED, ARCHIVED. FAILED: „delete the image and start over with a new reservation“. `DELETE
  /v1/appAssetLibraryImages/{id}` → 204; mit Platzierungen 409 `STATE_ERROR.ASSET_HAS_PLACEMENTS`.
- Apple, „Uploading assets to App Store Connect“ (https://developer.apple.com/documentation/appstoreconnectapi/uploading-assets-to-app-store-connect):
  begrenzte Zeit für den Upload (`Expires` in der URL, „plan to finish an upload within a week“); läuft sie ab:
  „delete the asset reservation and begin again“. Dass ein GET die `uploadOperations` wieder liefert, ist **nirgends
  dokumentiert**; ein Forenbericht nennt hängende AWAITING_UPLOAD-Reservierungen mit leerem `uploadOperations: []`
  (https://developer.apple.com/forums/thread/731006).

Folge: „Bytes nachholen“ aus dem Issue ist auf Apples Wegen nicht belegbar. Der dokumentierte Weg für eine hängende
Reservierung ist Löschen und neu Anlegen.

### Ursache (file:line)

- F001: `scripts/asc_header_upload.py:93-95` überspringt jeden vorhandenen `referenceName`; `check_state`
  (`:114-115`) verlangt danach PREPARE_FOR_SUBMISSION → Fatal, bei jedem Lauf gleich. Dasselbe Muster in
  `scripts/asc_store_images.py:141-144` mit `ready_images` (`:164-165`).
- F002: `match_specs` (`scripts/asc_header_upload.py:43-53`) verknüpft „Kategorie fehlt“ und „Maß passt nicht“ zu
  einem Zweig; `upload` (`:83-86`) meldet dann nur „Keine Spec …“.

### Reproduktion (2026-12-01, Attrappe, Skript im Scratchpad `repro_810.py`)

- Header, vorhandenes `hell-16x9` in AWAITING_UPLOAD: Lauf 1 `FATAL Bild hell-16x9 ist AWAITING_UPLOAD, nicht
  PREPARE_FOR_SUBMISSION` (die drei anderen Bilder hochgeladen), Lauf 2 gleiche Meldung, 0 Schreibaufrufe. Ebenso
  UPLOAD_COMPLETE.
- Header, `acceptsAssetCategories: []` oder fehlend: `FATAL Keine Spec für hell-16x9 (5244x2950), …; vorhanden: S169
  5000-5300x2900-3000 PRODUCT_PAGE_HEADER_ASSET; …` – die Spec passt sichtbar, Ursache verschwiegen.
- Store-Bilder: AWAITING_UPLOAD/UPLOAD_COMPLETE gleich (`… nicht PREPARE_FOR_SUBMISSION oder APPROVED`), Lauf 2
  identisch. `scripts/test_asc_store_images.py:510` `test_waiting_image_from_broken_run_fails_second_run` hält den
  Abbruch heute als Soll fest → wird umgeschrieben. F002 trifft die Store-Bilder nicht (eigene Meldung `:128`).

### Technical Approach (Empfehlung)

Eine gemeinsame Funktion in `asc_header_upload.py`, die ein vorhandenes Bild gleichen Namens nach Zustand behandelt;
beide Skripte rufen sie statt des blinden Überspringens:

| Zustand | Verhalten |
|---|---|
| PREPARE_FOR_SUBMISSION, APPROVED | übersprungen wie heute |
| UPLOAD_COMPLETE | `wait_ready` (abwarten), dann weiter |
| AWAITING_UPLOAD | Reservierung löschen (`DELETE`, 404 = schon weg) und normal neu anlegen (POST, Bytes, PATCH, warten); Ausgabe `bild <name> unvollständig, neu angelegt` |
| FAILED, ARCHIVED, unbekannt | Fatal vor jedem Schreiben mit Name und Zustand (kein Löschen, gleiche Bytes würden wieder scheitern) |

Enge Ausnahme von „löscht nie ein Bibliotheksbild“: nur eine Reservierung in AWAITING_UPLOAD, die laut Apple noch
keine Bytes trägt und nicht platziert sein kann; Docstrings beider Skripte und CLAUDE.md-Zeile entsprechend.

F002: `match_specs` gibt zusätzlich zurück, ob die Kategorie fehlt; `upload` meldet dann „Platzierungstyp
PRODUCT_PAGE_HEADER_ASSET nennt keine akzeptierte Kategorie“ vor jedem Schreiben.

### Strategische Bewertung (Plan, 2026-12-01) → Variante B übernommen

Ergänzungen zur Tabelle, beide Fatal **vor jedem Schreiben**:
- Vor jedem DELETE ein GET `appAssetLibraryImages/{id}/placements`; gibt es Platzierungen → Fatal (die Annahme
  „AWAITING_UPLOAD kann nicht platziert sein“ ist nicht dokumentiert, daher geprüft statt angenommen).
- Mehr als ein Bild gleichen `referenceName` in der Bibliothek → Fatal mit Name und Zuständen (ein Dict würde das zweite
  still überschreiben).
- 409 beim DELETE: `Client.delete` macht schon Fatal ohne Wiederholung; der Aufrufer stellt den Bildnamen voran.
- Ausgabe: `bild <name> war AWAITING_UPLOAD, Reservierung gelöscht, neu angelegt`.
- Reihenfolge: F002 → gemeinsame Funktion (`existing_state`/`reconcile`) mit Tests und FakeClient-`delete` (Bilder nur
  in AWAITING_UPLOAD, 404-Fall, 409 bei Platzierungen) → `asc_store_images.upload` umstellen (Fehler mit `{name}: `
  präfixen; dortiger FakeClient-`delete`-Assert bewusst nur für AWAITING_UPLOAD-Bilder lockern; Test `:510` umschreiben)
  → Docstrings beider Skripte, Kommentar an `Client.delete`, CLAUDE.md.
- Umfang: Nicht-Testcode ~65 LoC, Tests ~120 (zählen nicht ins Limit), 5 Dateien. Wird es mehr, Store-Bilder abspalten.

| Variante | Dateien | LoC ca. | heilt | Risiko |
|---|---|---|---|---|
| A Plan ohne Zusatzprüfungen | 5 | 230 | ja | doppelte Namen offen |
| **B A + Platzierungs-GET + Duplikat-Fatal** | 5 | 250 | ja | niedrig |
| C nur Meldung | 4 | 110 | nein | jemand muss von Hand löschen |
| D B nur fürs Kopfbild | 3 | 160 | nur Kopfbilder | Muster bleibt in Store-Bildern |

### Alternativen

- **A (verworfen): Upload fortsetzen** per GET der `uploadOperations` — nicht dokumentiert, Forenbericht zeigt leere
  Liste, URLs laufen ab. Hielte dafür die Regel „löscht nie“ unangetastet.
- **B: Nur klare Meldung** statt Heilen — läse sich besser, heilt aber nichts; der nächste Lauf scheitert wieder und
  jemand müsste in App Store Connect von Hand löschen (Henning macht so etwas nicht).
- Empfohlen: Tabelle oben (dokumentierter Apple-Weg).

### Affected Files

| Datei | Change |
|---|---|
| `scripts/asc_header_upload.py` | MODIFY: Zustandsbehandlung vorhandener Bilder, F002-Meldung (~50 LoC) |
| `scripts/asc_store_images.py` | MODIFY: dieselbe Funktion statt Überspringen (~8 LoC) |
| `scripts/test_asc_header_upload.py` | MODIFY: FakeClient mit `delete`, Tests je Zustand, F002 |
| `scripts/test_asc_store_images.py` | MODIFY: Test AWAITING_UPLOAD/UPLOAD_COMPLETE |
| `CLAUDE.md` | eine Zeile (Ausnahme vom Nie-Löschen) |

**Scope/Risk:** 5 Dateien, Nicht-Testcode ~65 LoC (Skripte, siehe Bewertung), Risiko niedrig: nur manueller Workflow-Lauf, keine Gerätepfade.
Abnahme: Skript-Tests gegen die Attrappe; Stufe 2 entfällt sinnvoll (kein App-Code) — „Kein Pfad der Geräteliste berührt.“

### Open Questions

Keine für den PO (rein technische Werkzeugarbeit).
