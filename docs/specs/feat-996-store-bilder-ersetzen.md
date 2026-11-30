---
entity_id: feat-996-store-bilder-ersetzen
type: feature
created: 2026-11-30
updated: 2026-11-30
status: draft
workflow: feat-996-store-bilder-ersetzen
---

# Spec: #996 — Store-Bilder auf der nächsten App-Store-Version ersetzen (APPROVED gilt als bereit, Name mit Prüfsumme, Platzierungen tauschen, de-DE eingeschlossen)

## Approval

- [ ] Approved

Die neuen Store-Bilder aus #1025 (de und en, iPhone, iPad, Mac, ohne „Neu“) tragen dieselben Dateinamen wie die alten, die auf den veröffentlichten Versionen stehen. Damit sie auf die nächste Version (1.0.3) kommen, muss das Werkzeug Platzierungen der bearbeitbaren Version tauschen und erstmals auch de-DE beschreiben können. Das ist eine Abkehr von „nie löschen“ und „de-DE nie“ aus früheren Schnitten, eng begrenzt und nur mit ausdrücklichem Schalter. `approved` gibt die Umsetzung frei.

## Purpose

`scripts/asc_store_images.py` kann heute neue Bilder nicht an die Stelle der alten setzen: `hochladen` überspringt einen vorhandenen `referenceName` (die neuen Bytes kämen nie an), `platzieren` bricht bei fremder Platzierung ab, lehnt `de` ab und verlangt den Bildzustand `PREPARE_FOR_SUBMISSION`, obwohl Apple beim Anlegen einer neuen Version die Bilder der vorigen als `APPROVED` übernimmt (Läufe 45453417607 und 45453422934 brachen deshalb ab, nichts geschrieben). Dieser Schnitt macht das Werkzeug für die nächste Version tauglich: `APPROVED` gilt als bereit, der Bildname trägt eine Prüfsumme der Bytes, und `platzieren … ersetzen` tauscht die fremden Platzierungen der Zielgruppen in der bearbeiteten Lokalisierung der bearbeitbaren Version gegen die Plan-Bilder, für `en` und `de`. Ein Schutz liest vor und nach dem Lauf die Platzierungen der veröffentlichten Version und bricht bei jeder Abweichung ab.

Für Henning ändert sich nichts, bis die nächste Version angelegt wird; danach zeigen deren Store-Seiten (deutsch und englisch, iPhone, iPad, Mac) die neuen Bilder ohne „Neu“. Er muss nichts tun; eingereicht wird nur auf sein Wort.

Nicht in diesem Schnitt: Einreichen, Löschen von Bibliotheksbildern, das Anlegen der Version 1.0.3 (eigener Schritt im Ausrollen unten), die Watch-Bilder inhaltlich (sie bekommen nur den neuen Namen), Produktcode.

Ohne Modell geht es nicht: nicht relevant. Betriebsskript gegen die ASC-API, Regelweg.

## Source

- **File:** `scripts/asc_store_images.py`, `scripts/asc_header_upload.py`
- **Identifier:** `plan`, `ready_images`, `upload`, `lesen`, `check_existing`, `create_missing`, `order_groups`, `german_counts`, `verify`, `platzieren`, `main` (alle `asc_store_images.py`); `Client` (`asc_header_upload.py`)

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `Client`, `READY`, `IMAGES`, `POLLS`, `put_bytes`, `wait_ready` (`scripts/asc_header_upload.py`) | Modul | `Client` bekommt `delete`; `wait_ready` nach frischem Hochladen bleibt auf `PREPARE_FOR_SUBMISSION` |
| `app_versions`, `editable_version`, `localizations` (`scripts/asc_version_texts.py`) | Modul | bearbeitbare Version und Lokalisierungen; unverändert. Die neueste `READY_FOR_SALE`-Version der Plattform wird aus `app_versions` gelesen |
| `ASC_LOCALES` (`scripts/asc_locales.py`), `SPRACHEN` (`scripts/asc_store_images.py`) | Modul | Zuordnung `de`→de-DE, `en`→en-US; unverändert |
| `docs/store/screenshots/{de,en}/manifest.json` | Quelle | Plan je Sprache (iPhone 5, iPad 5, Watch 2, Mac 4 Bilder); nur gelesen |
| App Store Connect API 4.5.0, `DELETE /v1/appAssetLibraryPlacements/{id}` | Fremdschnittstelle | in Apples Doku beschrieben; Bedingungen fürs Löschen und die Eindeutigkeit von `referenceName` nicht dokumentiert (Dublettenendung ` (n)` beobachtet) |
| Spec 4c-2 und 5b (`docs/specs/feat-842-schnitt-4c-2-en-platzieren.md`, `…-5b-mac-bilder.md`) | Vorlage | Ablauf Vorabprüfung, Anlegen, Warten, Ordnen, Gegenprobe; wird fortgesetzt |
| `docs/context/feat-996-store-bilder-ersetzen.md` | Beleg | Befunde 2026-11-30 (Läufe 46380590211 und 46380896648), Varianten, gewählter Ansatz D |

## Scope

### Affected Files
| File | Change Type | Description |
|------|-------------|-------------|
| scripts/asc_store_images.py | MODIFY | Bereit-Positivliste, Name mit Prüfsumme, Schalter `ersetzen`, Löschen fremder Platzierungen, Kapazitätsprüfung, `de` erlaubt, Wächter für die andere Sprache und die veröffentlichte Version (ca. +95 LoC) |
| scripts/asc_header_upload.py | MODIFY | `Client.delete` (ca. +8 LoC) |
| .github/workflows/asc-store-images.yml | MODIFY | Eingabe `ersetzen` (Standard aus), Aufruf, Kopfkommentar (ca. +10 LoC) |
| CLAUDE.md | MODIFY | eine Zeile zu `asc-store-images.yml` im Build-Abschnitt (ca. ±1 LoC) |
| scripts/test_asc_store_images.py | MODIFY | Tests je AC, `FakeClient` mit veröffentlichter Version, Bytes und Prüfsummen (Testcode, zählt nicht zum Limit) |
| docs/specs/feat-996-store-bilder-ersetzen.md | NEW | diese Spec |

### Estimated Changes
- Dateien: **4** Produktions-/Werkzeugdateien plus Tests (Grenze 4–5 eingehalten).
- LoC: ca. **+110** Werkzeugcode (Skript ca. 95, Client 8, Workflow 10, CLAUDE.md 1), unter der 250er-Grenze; Tests zusätzlich.
- Produktcode: keiner. Keine Berechtigung, keine `Info.plist`, kein Schema.
- „Kein Pfad der Geräteliste berührt.“

## Implementation Details

**1. Bereit ist `PREPARE_FOR_SUBMISSION` oder `APPROVED`** (Positivliste `READY_STATES`) in `ready_images`; jeder andere Zustand ist Fatal mit Zustandsnamen. `wait_ready` nach einem frischen Hochladen bleibt unverändert bei `PREPARE_FOR_SUBMISSION` (ein neu hochgeladenes Bild wird nie `APPROVED`).

**2. Name mit Prüfsumme.** `<sprache>-<gerät>-<datei ohne .png>-<sha256 der Dateibytes, erste 8 Hex>`. `plan` bekommt einen Schalter, der die Bytes liest und den Namen bildet; `hochladen` und `platzieren` setzen ihn, nachdem die Dateien geprüft sind (Vorabprüfung). `lesen` verträgt fehlende Dateien: es gibt je Plan-Bild den Namen mit Prüfsumme, wenn die Datei da ist, sonst die Zeile `plan <sprache>-<gerät>-<datei> datei fehlt`. Alte Namen (ohne Prüfsumme oder Apples Dubletten ` (n)`) passen nie auf einen Plan-Namen und gelten als fremd, in der Bibliothek wie bei Platzierungen. Die Watch-Bilder bekommen einmalig neue Namen bei unveränderten Bytes, harmlos.

**3. `Client.delete(path)`** in `asc_header_upload.py`: `DELETE` über denselben Weg wie die anderen Verben (frisches Token, `send`); Rückgabe `True` bei Erfolg, `False` bei 404 (schon weg); jeder andere Fehler wird wie bei den anderen Verben zu `Fatal` (ohne Token oder Antworttext, nur Verb, Pfad ohne Query, Code).

**4. Ersetzen nur mit Schalter.** Das Wort `ersetzen` steht hinter Sprache und Plattform (`platzieren en ios ersetzen`, `platzieren de mac ersetzen`; ohne Plattform nur `platzieren en ersetzen`, dann iOS). Mit `lesen` oder `hochladen` ist es ein Aufrufhinweis (Ausgang 2, kein Aufruf gegen Apple). Ablauf von `platzieren`, in dieser Reihenfolge:

1. Alle GET-Prüfungen: Vorabprüfung (Version, Lokalisierung, Dateien, Maß, Gruppe, `maxCount`, Kategorie), Bilder bereit (Punkt 1), Bestand je Gruppe der Ziel-Lokalisierung, Wächter (Punkte 5 und 6), je Gruppe Bestand plus fehlende Plan-Bilder ≤ `maxCount`, sonst Fatal vor jedem Schreiben.
2. Fehlende Plan-Platzierungen anlegen (wie heute).
3. Warten, bis jede neue Platzierung `ACTIVE` oder `PARENT_*` ist.
4. Mit Schalter: die fremden Platzierungen der Zielgruppen löschen (`DELETE /v1/appAssetLibraryPlacements/{id}`), und zwar nur Platzierungen, die die Platzierungsliste der Ziel-Lokalisierung der bearbeitbaren Version liefert. Nie ein Bibliotheksbild, nie eine andere Sprache oder Plattform, nie eine andere Version.
5. Ordnen nur bei Abweichung, Gegenprobe (je Gruppe Namen und Reihenfolge gleich Plan, die gelöschten sind weg).

Ohne Schalter bricht fremder Bestand wie heute vor jedem Schreiben ab, nennt aber alle fremden Platzierungen (Trockenprobe) und den Hinweis, dass `ersetzen` sie löschen würde. Ein Plan-Bild, das mehr als einmal in einer Gruppe platziert ist, bleibt auch mit Schalter Fatal.

**5. `platzieren de` ist erlaubt** (die Abweisung in `main` entfällt). Die jeweils andere Sprache derselben Version (bei `de` also en-US, bei `en` de-DE) wird nur gelesen: je Zielgruppe die Platzierungs-IDs in Anzeigereihenfolge, vor dem ersten Schreiben und nach dem Lauf; jede Abweichung ist Fatal. `german_counts` und `verify` werden dazu verallgemeinert (bisher nur Anzahl für de-DE).

**6. Schutz der veröffentlichten Seite.** Beobachtet: Platzierungen gehören je Version (englische Bilder tragen je zwei, 1.0.1 und 1.0.2; deutsche je drei), nicht dokumentiert. Deshalb liest jeder `platzieren`-Lauf vor dem ersten Schreiben und nach dem Lauf, nur mit GET, je Zielgruppe die Platzierungen der Ziel-Lokalisierung der neuesten `READY_FOR_SALE`-Version der Plattform (höchste Versionsnummer); jede Abweichung der ID-Listen ist Fatal („veröffentlichte Version verändert“, mit Gruppe und Zahlen). Gibt es keine solche Version oder hat sie die Lokalisierung nicht, wird das als Hinweis ausgegeben und der Schutz entfällt für diesen Lauf.

**7. Workflow und Dokumentation.** Eingabe `ersetzen` (boolean, Standard aus); der Aufruf hängt `ersetzen` nur an, wenn sie gesetzt ist. Kopfkommentar des Workflows und die Zeile zu `asc-store-images.yml` in `CLAUDE.md` nennen: löscht nur Platzierungen der bearbeitbaren Version und nur mit `ersetzen`, `de` erlaubt, nie einreichen, nie Bibliotheksbilder löschen.

**Fallende Festlegungen.** Die AC „nie `DELETE`“ und „de-DE nie beschreiben“ aus den Specs 4c-2 und 5b gelten nur noch für Läufe ohne `ersetzen` (und „de-DE nie“ gilt weiter für `lesen` und `hochladen` mit Ausnahme der Bibliothek). Keine ADR betroffen.

**Geänderte bestehende Tests** (sie bleiben für Läufe ohne `ersetzen` gültig, werden aber angepasst): `test_plan_names_and_groups` (Namen mit Prüfsumme), `test_ready_check_requires_ready_and_allows_placement` (`APPROVED` jetzt bereit), `test_german_is_refused_without_any_call` (`de` wird nicht mehr abgewiesen), `test_main_platform_argument` (der Teil `platzieren de mac` Ausgang 1 entfällt), `test_never_deletes_submits_or_writes_german` und `test_never_deletes_submits_or_writes_german_on_mac` (gelten für Läufe ohne `ersetzen`), `test_workflow_offers_platzieren_and_serializes` und `test_workflow_offers_plattform` (neue Eingabe), `test_existing_names_of_other_language_are_untouched` (Namen mit Prüfsumme). Der `FakeClient` bekommt Dateibytes mit Prüfsummen, eine `READY_FOR_SALE`-Version mit Platzierungen und ein zustandsbehaftetes `delete`.

### Alternativen

| Variante | Neue Bytes kommen an | Gelöscht wird | Werkzeug-LoC | Urteil |
|---|---|---|---|---|
| A klassische `appScreenshotSets` | ja | Screenshots | ca. 150+ | zweite Pipeline neben der Bibliothek; fällt „Bibliothek vor Platzierung“ (Spec 4c-1) |
| B Bibliotheksbilder löschen oder archivieren | ja | Bilder | ca. 60 | verworfen: Die Bilder hängen an der Live-Seite 1.0.2 |
| C Namen behalten, Platzierung tauschen | nein (`hochladen` überspringt) | Platzierung | ca. 80 | unbrauchbar |
| **D Name mit Prüfsumme und Platzierung tauschen (gewählt)** | ja | nur Platzierungen der bearbeitbaren Version | ca. 110 | mittleres Risiko, mit Schalter, Kapazitätsprüfung und Wächter beherrschbar |

Fallen: die AC „nie DELETE“ und „de-DE nie“ aus 4c-2 und 5b (keine ADR-Nummer).

## Test Plan

### Automated Tests (TDD RED)

Alle in `scripts/test_asc_store_images.py` (`unittest`, ohne Netz, `FakeClient` mit Aufrufliste). RED: Schalter, Prüfsumme, `delete`, Wächter und `APPROVED` existieren noch nicht.

- [ ] `test_ready_states_are_prepare_and_approved`: GIVEN Bilder im Zustand `PREPARE_FOR_SUBMISSION`, `APPROVED` und je einmal `AWAITING_UPLOAD`, `IN_REVIEW`, `FAILED`, `ARCHIVED` WHEN `platzieren` THEN laufen die ersten beiden, jeder andere Zustand ist Fatal mit Zustandsnamen und ohne Nicht-GET; nach frischem Hochladen wartet `wait_ready` weiter nur auf `PREPARE_FOR_SUBMISSION`.
- [ ] `test_reference_name_carries_sha256_prefix`: GIVEN zwei Dateien mit gleichem Namen und verschiedenen Bytes WHEN `plan` mit Bytes THEN enden die Namen auf `-` plus die ersten 8 Hex von SHA-256 und unterscheiden sich; `hochladen` legt das Bild mit dem neuen Namen an, auch wenn der alte Name ohne Prüfsumme (oder `… (1)`) in der Bibliothek steht, und fasst die alten nicht an.
- [ ] `test_lesen_tolerates_missing_files`: GIVEN `lesen` mit fehlender Datei WHEN es läuft THEN Ausgang 0, Aufrufliste nur GET, Zeile `datei fehlt` für das fehlende, Name mit Prüfsumme für vorhandene; `hochladen` und `platzieren` brechen bei fehlender Datei vor jedem Schreiben ab.
- [ ] `test_client_delete_handles_404_and_errors`: GIVEN `Client.delete` mit gestelltem HTTP 204, 404 und 500 WHEN aufgerufen THEN `True`, `False`, `Fatal` (Meldung ohne Token und Antworttext, nur Verb, Pfad ohne Query, Code).
- [ ] `test_ersetzen_argument_only_for_platzieren`: GIVEN `main` mit `lesen en ios ersetzen`, `hochladen de mac ersetzen`, `platzieren en foo ersetzen` und `platzieren en ersetzen extra` THEN Ausgang 2 ohne Aufruf; GIVEN `platzieren en ersetzen`, `platzieren de mac ersetzen` und `platzieren de` THEN laufen sie (ersetzen an bzw. aus, Plattform ios bzw. mac).
- [ ] `test_without_switch_foreign_aborts_naming_all_and_never_deletes`: GIVEN fremder Bestand in zwei Gruppen WHEN `platzieren en` ohne `ersetzen` THEN Fatal, die Meldung nennt alle fremden Platzierungen und den Hinweis auf `ersetzen`, kein Nicht-GET, kein `DELETE`; GIVEN dasselbe Plan-Bild doppelt platziert THEN Fatal auch mit `ersetzen`, ohne Nicht-GET.
- [ ] `test_capacity_aborts_before_any_write`: GIVEN Bestand plus fehlende Plan-Bilder größer als `maxCount` in einer Gruppe WHEN `platzieren … ersetzen` THEN Fatal mit Gruppe und Zahlen, kein Nicht-GET.
- [ ] `test_replace_order_and_scope_of_deletes`: GIVEN alte Platzierungen in en-US der bearbeitbaren Version, dazu Platzierungen derselben Bilder in der veröffentlichten Version und in de-DE WHEN `platzieren en ios ersetzen` THEN die Aufrufliste zeigt erst alle GET, dann die POST der fehlenden Plan-Platzierungen, dann das Warten, dann `DELETE` genau der fremden Platzierungen aus der Liste der Ziel-Lokalisierung, dann höchstens ein Ordnungsauftrag je Gruppe, dann die Gegenprobe (Namen und Reihenfolge gleich Plan, gelöschte weg); kein `DELETE` auf `appAssetLibraryImages` und auf keine ID aus den anderen Lokalisierungen oder der veröffentlichten Version.
- [ ] `test_place_de_and_other_language_unchanged`: GIVEN `platzieren de ios ersetzen` WHEN es läuft THEN alle Schreibaufrufe nennen de-DE der bearbeitbaren Version; en-US wird nur gelesen und danach mit gleichen IDs in gleicher Reihenfolge gemeldet; GIVEN `platzieren en … ersetzen` THEN gilt dasselbe umgekehrt für de-DE; GIVEN der Fake ändert die andere Sprache während des Laufs THEN Fatal.
- [ ] `test_live_guard_reads_before_and_after_and_aborts_on_difference`: GIVEN eine `READY_FOR_SALE`-Version mit Platzierungen WHEN `platzieren … ersetzen` THEN liest der Lauf deren Zielgruppen vor dem ersten Schreiben und nach dem Lauf nur mit GET; GIVEN die Listen unterscheiden sich vorher gegenüber nachher THEN Fatal „veröffentlichte Version verändert“; GIVEN keine `READY_FOR_SALE`-Version THEN Hinweis und Lauf geht weiter.
- [ ] `test_second_run_with_switch_changes_nothing`: GIVEN der Lauf aus `test_replace_order_and_scope_of_deletes` ist durch WHEN `platzieren en ios ersetzen` erneut THEN kein POST, kein `DELETE`, kein Ordnungsauftrag, Gegenprobe grün; ein Teilabbruch nach dem Anlegen wird beim nächsten Lauf ohne Doppelanlage fortgesetzt.
- [ ] `test_workflow_offers_ersetzen`: GIVEN die Workflow-Datei THEN hat sie die boolesche Eingabe `ersetzen` mit Standard aus, der Aufruf hängt `ersetzen` nur bei gesetzter Eingabe an, `de` bleibt wählbar, Python-Tests laufen zuerst, der Schlüssel wird nie ausgegeben, `concurrency` ohne `cancel-in-progress` bleibt, der Kopfkommentar enthält nicht mehr „nie löschen“ und nennt `ersetzen`.

## Acceptance Criteria

- **AC-1:** Given Bilder in der Bibliothek, When `platzieren` läuft, Then gelten `PREPARE_FOR_SUBMISSION` und `APPROVED` als bereit, jeder andere Zustand ist Fatal mit Zustandsnamen vor jedem Schreiben, und `wait_ready` nach frischem Hochladen wartet unverändert nur auf `PREPARE_FOR_SUBMISSION`. Belegt durch `test_ready_states_are_prepare_and_approved`.
- **AC-2:** Given zwei Dateien mit gleichem Namen und verschiedenen Bytes, When `hochladen` und `platzieren` den Plan bilden, Then lautet der Bildname `<sprache>-<gerät>-<datei ohne .png>-<sha256 der Bytes, erste 8 Hex>`, `hochladen` legt bei neuem Namen ein neues Bild an, und Bilder mit altem Namen (ohne Prüfsumme oder Dublette ` (n)`) werden weder wiederverwendet noch angefasst und gelten als fremd. Belegt durch `test_reference_name_carries_sha256_prefix`.
- **AC-3:** Given `lesen` mit fehlender Plan-Datei, When es läuft, Then endet es mit Ausgang 0, ruft nur GET und meldet die Datei als fehlend; `hochladen` und `platzieren` brechen bei fehlender Datei vor jedem Schreiben ab. Belegt durch `test_lesen_tolerates_missing_files`.
- **AC-4:** Given `Client.delete`, When Apple 204, 404 oder einen anderen Fehler liefert, Then ergibt das `True`, `False` (schon weg) und `Fatal` ohne Token und Antworttext. Belegt durch `test_client_delete_handles_404_and_errors`.
- **AC-5:** Given das Argument `ersetzen`, When `main` mit `lesen` oder `hochladen` oder mit falscher Argumentfolge aufgerufen wird, Then Ausgang 2 ohne Aufruf gegen Apple; mit `platzieren` (auch `de`) läuft es mit gesetztem Schalter. Belegt durch `test_ersetzen_argument_only_for_platzieren`.
- **AC-6:** Given fremder Bestand in der Ziel-Lokalisierung, When `platzieren` ohne `ersetzen` läuft, Then bricht es vor jedem Nicht-GET-Aufruf ab, nennt alle fremden Platzierungen und löscht nie; ein doppelt platziertes Plan-Bild bleibt auch mit `ersetzen` Fatal. Belegt durch `test_without_switch_foreign_aborts_naming_all_and_never_deletes`.
- **AC-7:** Given Bestand plus fehlende Plan-Bilder übersteigt in einer Gruppe `maxCount`, When `platzieren … ersetzen` läuft, Then Fatal mit Gruppe und Zahlen vor dem ersten Schreiben. Belegt durch `test_capacity_aborts_before_any_write`.
- **AC-8:** Given alte Platzierungen in der Ziel-Lokalisierung der bearbeitbaren Version, When `platzieren … ersetzen` läuft, Then legt es die fehlenden Plan-Platzierungen an, wartet auf `ACTIVE` oder `PARENT_*`, löscht erst danach genau die fremden Platzierungen aus der Liste dieser Lokalisierung, ordnet nur bei Abweichung und prüft gegen; kein `DELETE` trifft ein Bibliotheksbild, eine andere Sprache, Plattform oder Version. Belegt durch `test_replace_order_and_scope_of_deletes`.
- **AC-9:** Given `platzieren de`, When es läuft, Then wird de-DE der bearbeitbaren Version beschrieben und die andere Sprache nur gelesen; ihre Platzierungs-IDs je Zielgruppe in Reihenfolge sind vor und nach dem Lauf gleich, sonst Fatal (für `en` umgekehrt mit de-DE). Belegt durch `test_place_de_and_other_language_unchanged`.
- **AC-10:** Given eine `READY_FOR_SALE`-Version der Plattform, When `platzieren` läuft, Then liest es vor dem ersten Schreiben und nach dem Lauf nur mit GET deren Platzierungen der Zielgruppen in der Ziel-Lokalisierung und bricht bei jeder Abweichung ab; ohne solche Version gibt es einen Hinweis. Belegt durch `test_live_guard_reads_before_and_after_and_aborts_on_difference`.
- **AC-11:** Given ein abgeschlossener Lauf, When `platzieren … ersetzen` erneut läuft, Then entsteht weder POST noch `DELETE` noch Ordnungsauftrag und die Gegenprobe ist grün. Belegt durch `test_second_run_with_switch_changes_nothing`.
- **AC-12:** Given die Workflow-Datei, When sie geprüft wird, Then bietet sie die boolesche Eingabe `ersetzen` (Standard aus), hängt `ersetzen` nur bei gesetzter Eingabe an, lässt `de` wählbar, führt die Python-Tests zuerst aus, gibt den Schlüssel nie aus, trägt `concurrency` ohne `cancel-in-progress` und beschreibt im Kopf `ersetzen` statt „nie löschen“. Belegt durch `test_workflow_offers_ersetzen`.
- **AC-13:** Given die Änderung berührt nur `scripts/`, `.github/workflows/`, `CLAUDE.md` und `docs/`, When der Schnitt abgenommen wird, Then endet die Abnahme nach Stufe 2 mit dem Satz „Kein Pfad der Geräteliste berührt.“; `python3 -m unittest scripts/test_asc_store_images.py` und die übrigen Skript-Tests (`test_asc_header_upload.py`, `test_asc_version_texts.py`, `test_asc_store_probe.py`) sind grün, und die Zeile zu `asc-store-images.yml` in `CLAUDE.md` nennt `ersetzen`, `de` erlaubt, Löschen nur von Platzierungen der bearbeitbaren Version, nie einreichen, nie Bibliotheksbilder löschen. Belegt durch Dateiliste des Diffs, die Testläufe und die Textstelle in `CLAUDE.md`.

**AC-13 ist ein Abnahme-Nachweis außerhalb des Test Plans** (wie bei 4c-2 und 5b): Beleg sind Dateiliste, Testläufe und die Textstelle, kein eigener Python-Test. Das Ausrollen am echten Konto steht bewusst nicht als AC, sondern in der Definition of Done, weil es von einer bearbeitbaren Version 1.0.3 abhängt und das QA-Gate keinen Aufschub kennt.

**Abnahmeweg.** Stufe 1: Python-Tests (AC-1 bis AC-12). Stufe 2: Trockenläufe gegen Apple mit `lesen` und `platzieren` ohne `ersetzen` vom Zweig aus, soweit eine bearbeitbare Version existiert (heute keine, siehe Risiken). Stufe 3 greift nicht.

## Definition of Done

- [ ] Die Tests waren vor dem Skript vorhanden (RED) und sind danach grün; die übrigen Skript-Tests bleiben grün.
- [ ] PR gemergt, CI grün; #996 kommentiert mit dem Stand.
- [ ] **Ausrollen** (hängt an einer bearbeitbaren Version 1.0.3, nur Claude, nie Henning): Workflow „ASC Store Version“ `anlegen` (legt iOS und Mac 1.0.3 an, braucht einen gültigen Bau mit höherer Nummer), dann „ASC Store Images“ `hochladen` für `de` und `en`, je `ios` und `mac`, dann `platzieren … ersetzen` für `de` und `en`, je `ios` und `mac`, danach `lesen` als Gegenprobe (Namen mit Prüfsumme, Platzierungen je Sprache, Plattform und Gruppe gleich Plan, veröffentlichte Version unverändert). Run-IDs und zitierte Protokollzeilen unter `docs/artifacts/feat-996-store-bilder-ersetzen/`. **Nie einreichen**; Einreichen bleibt Hennings Wort (#893). Ist noch kein gültiger 1.0.3-Bau da, bleibt #996 offen und der Stand steht im Issue.

## Seiteneffekte

- Geänderte Dateien: die vier oben plus Tests und Spec.
- Bei Apple (erst im Ausrollen): neue Bibliotheksbilder mit Prüfsummen-Namen, neue Platzierungen auf der bearbeitbaren Version und das Löschen der alten Platzierungen dieser Version. Veröffentlichte Versionen und alle Bibliotheksbilder bleiben unberührt, es wird nichts eingereicht.
- Die alten Bilder (ohne Prüfsumme) bleiben als ungenutzte Bibliotheksbilder zurück; sie hängen an den veröffentlichten Versionen.
- Erste Schreibzugriffe auf de-DE durch das Werkzeug (bisher Handarbeit per Claude Desktop) und erstes `DELETE` einer Platzierung.
- Keine neuen Berechtigungen, keine `Info.plist`, keine `project.yml`-Änderung, keine AppStorage-Schlüssel, keine Audio-Dateien, keine neuen Dependencies, kein Produktcode.

## Risiken

- **Löschen an der falschen Stelle.** Gegenmaßnahmen: Schalter nur ausdrücklich, nur IDs aus der Liste der Ziel-Lokalisierung der bearbeitbaren Version, nie Bibliotheksbilder, Kapazität vorab, Wächter auf der veröffentlichten Version vor und nach dem Lauf. Fehlplatzierung ist bis zum Einreichen korrigierbar (nichts ist öffentlich).
- **Platzierungen sind je Version, nicht dokumentiert.** Beobachtet (zwei Platzierungen je englischem Bild); der Wächter fängt das Gegenteil ab, indem er jede Veränderung der veröffentlichten Seite zum Abbruch macht. Zeigt sich im ersten Echtlauf eine Kopplung der Versionen, wird nicht gelöscht und das Verfahren überarbeitet.
- **Keine bearbeitbare Version heute.** 1.0.2 ist iOS und Mac `READY_FOR_SALE`; das Ausrollen braucht `anlegen` mit gültigem 1.0.3-Bau. Bis dahin sind nur die Tests und Lese-Läufe möglich.
- **Gleicher Name, neue Bytes** ist durch die Prüfsumme gelöst; eine Namensdublette von Apple (` (n)`) wird nie als Plan-Bild erkannt, sondern als fremd.
- **Umfang.** Ca. +110 LoC Werkzeugcode; über 250 LoC wird vor dem Weiterbauen gefragt.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine neue — Betriebswerkzeug ohne Produktcode. Gefallen sind Festlegungen aus Specs, keine ADR: die AC „nie DELETE“ und „de-DE nie beschreiben“ in `feat-842-schnitt-4c-2-en-platzieren.md` und `feat-842-schnitt-5b-mac-bilder.md` (sie gelten nur noch für Läufe ohne `ersetzen`).
- **Rationale:** Variante D setzt den Weg „Bibliothek vor Platzierung“ fort, tauscht nur Platzierungen (Apple dokumentiert `DELETE` dafür) und löscht keine Bibliotheksbilder, die an der Live-Seite hängen; ein zweiter Mechanismus (A) oder Eingriffe in veröffentlichte Bilder (B) sind nicht nötig. Die Wahl ist eine technische Frage des Werkzeugs.

## Changelog

- 2026-11-30: Initial spec created (#996: `APPROVED` gilt als bereit, Bildname mit Prüfsumme, `Client.delete`, `platzieren … ersetzen` mit engem Löschbereich, `de` erlaubt, Wächter für die andere Sprache und die veröffentlichte Version, Workflow-Eingabe, CLAUDE.md-Zeile, Ausrollen als Definition-of-Done-Punkt).
