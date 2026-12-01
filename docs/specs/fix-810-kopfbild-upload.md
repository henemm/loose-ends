---
entity_id: fix-810-kopfbild-upload
type: bugfix
created: 2026-12-01
updated: 2026-12-01
status: draft
workflow: fix-810-kopfbild-upload
tags: [store, app-store-connect, kopfbild, werkzeug]
---

# Spec: #810 — Halbfertige Bibliotheksbilder heilen und fehlende Kopf-Kategorie klar melden

## Approval

- [ ] Approved (Henning)

## Purpose

Bricht ein Lauf von `asc_header_upload.py` oder `asc_store_images.py` zwischen Anlegen und Hochladen ab, bleibt bei Apple ein Bild
in `AWAITING_UPLOAD` oder `UPLOAD_COMPLETE` zurück. Beide Skripte überspringen es blind (gleicher `referenceName`) und scheitern
danach im Zustandscheck, bei jedem weiteren Lauf gleich. Diese Spec lässt ein solches Bild beim nächsten Lauf heilen und meldet
bei fehlender Kopf-Kategorie die wahre Ursache. Zwei Befunde (F001 mittel, F002 niedrig) aus dem Adversary-Dialog zu #772
(`docs/artifacts/fix-772-upload-api/adversary-dialog.md`); kein AC von #772 war verletzt.

**Hat es bisher funktioniert?** Der Normalfall ja (#772, #1027). Nur der Wiederholungslauf nach einem Abbruch ging nie: der
Abbruchpfad war nicht bedacht und der Test `test_waiting_image_from_broken_run_fails_second_run` hält ihn als Soll fest.

### Root Cause

- **F001:** `scripts/asc_header_upload.py:93-95` überspringt jeden vorhandenen `referenceName`; `check_state` (`:114-115`) verlangt
  danach `PREPARE_FOR_SUBMISSION` und bricht mit Fatal ab. Dasselbe Muster in `scripts/asc_store_images.py:141-144` mit
  `ready_images` (`:164-165`).
- **F002:** `match_specs` (`scripts/asc_header_upload.py:43-53`) verknüpft „Kategorie fehlt“ und „Maß passt nicht“ zu einem Zweig;
  `upload` (`:83-86`) meldet nur „Keine Spec …“, obwohl die Maße passen.

### Reproduktion (2026-12-01, Attrappe)

- Kopfbild `hell-16x9` in `AWAITING_UPLOAD` (und `UPLOAD_COMPLETE`): Lauf 1 und Lauf 2 enden mit Fatal „Bild hell-16x9 ist
  AWAITING_UPLOAD, nicht PREPARE_FOR_SUBMISSION“, Lauf 2 mit 0 Schreibaufrufen. Store-Bilder gleich.
- `acceptsAssetCategories` leer oder fehlend: „Keine Spec für hell-16x9 (5244x2950) … vorhanden: S169 5000-5300x2900-3000
  PRODUCT_PAGE_HEADER_ASSET“, die Spec passt sichtbar, die Ursache bleibt verschwiegen.

### Recherche (2026-12-01) und Regelweg

- Apple, Uploading and managing image assets (https://developer.apple.com/documentation/appstoreconnectapi/uploading-and-managing-image-assets):
  Zustände `AWAITING_UPLOAD` → (PATCH `uploaded: true`) `UPLOAD_COMPLETE` → `PREPARE_FOR_SUBMISSION`, sonst `FAILED`; dazu `APPROVED`,
  `ARCHIVED`. Bei `FAILED`: Bild löschen und neu reservieren. `DELETE /v1/appAssetLibraryImages/{id}` → 204, mit Platzierungen
  409 `STATE_ERROR.ASSET_HAS_PLACEMENTS`.
- Apple, Uploading assets to App Store Connect (https://developer.apple.com/documentation/appstoreconnectapi/uploading-assets-to-app-store-connect):
  Upload-URLs laufen ab (`Expires`, „innerhalb einer Woche“); danach „delete the asset reservation and begin again“. Dass ein GET
  die `uploadOperations` erneut liefert, ist nirgends dokumentiert; ein Forenbericht nennt hängende Reservierungen mit leerem
  `uploadOperations: []` (https://developer.apple.com/forums/thread/731006).

Folge: Bytes nachholen ist auf Apples Wegen nicht belegbar; der dokumentierte Weg ist Löschen und neu Anlegen. Reine
Schnittstellenarbeit, kein Sprachverstehen, kein Modell. Ohne Regel geht es nicht anders als mit Regel: es ist eine Zustandstabelle.

## Source

- **Identifier:** `match_specs`, `upload`, `wait_ready`, `check_state`, `Client.delete` in `scripts/asc_header_upload.py`;
  `upload`, `check_ready` in `scripts/asc_store_images.py`
- **Neu:** eine gemeinsame Funktion in `scripts/asc_header_upload.py` (Arbeitsname `reconcile_existing`), die ein vorhandenes Bild
  gleichen Namens nach Zustand behandelt; `asc_store_images.py` importiert sie (wie schon `put_bytes`, `wait_ready`)

## Dependencies

| Entity | Type | Purpose |
|--------|------|---------|
| `scripts/asc_wait_build.py` | Skript | `Fatal`, Token, Konfiguration; unverändert |
| `scripts/asc_store_images.py` | Skript | importiert `IMAGES, POLLS, REFDATA, Client, put_bytes, wait_ready` aus dem Kopfbild-Skript; Signaturen bleiben |
| `.github/workflows/asc-header-upload.yml`, `asc-store-images.yml` | Workflow | einzige Aufrufer (Hand-Workflows); unverändert |
| App Store Connect API 4.5.0 | extern | Asset-Bibliothek, Zustände, DELETE, Platzierungen |

## Scope

### Affected Files

| Datei | Änderung | Beschreibung |
|---|---|---|
| `scripts/asc_header_upload.py` | MODIFY | gemeinsame Funktion für vorhandene Bilder, Vorprüfung, F002-Meldung, Docstring, Kommentar an `Client.delete` (~45 LoC) |
| `scripts/asc_store_images.py` | MODIFY | Funktion statt blindem Überspringen, Fehler mit `{name}: ` präfixiert, Docstring (~12 LoC) |
| `scripts/test_asc_header_upload.py` | MODIFY | `FakeClient.delete`, Tests je Zustand und F002 |
| `scripts/test_asc_store_images.py` | MODIFY | Test `:510` auf Heilen umgeschrieben, `FakeClient.delete` nur für `AWAITING_UPLOAD`-Bilder |
| `CLAUDE.md` | MODIFY | eine Zeile: die eine Ausnahme vom Nie-Löschen (~8 LoC) |

Fünf Dateien. Nicht-Testcode ~65 LoC (Limit ±250, nur App-Code zählt; hier ist alles Werkzeug), Tests ~120 LoC.
Wird der Umfang größer, wird die Store-Bilder-Umstellung abgespalten.

**Geräteliste berührt:** nein. Kein App-Code, kein Pfad der Geräteliste. „Kein Pfad der Geräteliste berührt.“ Es gibt keine
Gerätepunkte für Henning und keinen Simulator-Durchlauf: die Änderung betrifft nur zwei Hand-Skripte, die gegen Apples API laufen
und in der App nichts verändern. Der Nachweis ist die Attrappe in Apples Form.

**Side-Effects:** keine Änderung an `project.yml`, Info.plist, Entitlements, Katalogen, AppStorage, Schema. Neu ist ein
Schreibaufruf: DELETE einer Bibliotheksreservierung in `AWAITING_UPLOAD`, sonst nie.

### Nicht in diesem Ticket

- Upload per GET der `uploadOperations` fortsetzen (nicht dokumentiert, siehe Alternativen).
- Löschen eines Bildes in einem anderen Zustand als `AWAITING_UPLOAD`.
- Echter Lauf gegen Apple (nicht Teil der Abnahme).

## Implementation Details

**Vorprüfung vor jedem Schreiben.** Vor dem ersten POST, DELETE oder PATCH dieses Laufs werden alle vorhandenen Bilder mit einem
Namen aus unserem Manifest geprüft. Fatal (kein Schreibaufruf, auch nicht für die anderen Bilder) bei: mehr als einem Bild gleichen
`referenceName`; Zustand `FAILED`, `ARCHIVED` oder unbekannt; `AWAITING_UPLOAD` mit Platzierung (je ein
`GET appAssetLibraryImages/{id}/placements` vor dem Löschen).

**Danach je vorhandenes Bild nach Zustand** (die gemeinsame Funktion):

| Zustand | Verhalten |
|---|---|
| `PREPARE_FOR_SUBMISSION`, `APPROVED` | übersprungen wie heute |
| `UPLOAD_COMPLETE` | `wait_ready`, dann weiter |
| `AWAITING_UPLOAD`, ohne Platzierung | `DELETE` (404 = schon weg, weiter), dann normal neu anlegen (POST, Bytes, PATCH, warten); Ausgabe `bild <name> war AWAITING_UPLOAD, Reservierung gelöscht, neu angelegt` |
| `AWAITING_UPLOAD`, mit Platzierung | Fatal vor jedem Schreiben |
| `FAILED`, `ARCHIVED`, unbekannt | Fatal vor jedem Schreiben mit Name und Zustand (gleiche Bytes würden wieder scheitern) |

**Schlussprüfung.** `check_state` im Kopfbild-Skript nimmt `APPROVED` wie `PREPARE_FOR_SUBMISSION` als bereit (wie
`READY_STATES` im Store-Bilder-Skript); sonst endete ein Lauf mit übersprungenem `APPROVED`-Bild entgegen AC-1 mit Fatal.

**DELETE.** `Client.delete` macht bei 409 schon Fatal ohne Wiederholung; der Aufrufer stellt den Bildnamen voran. Schreibaufrufe
werden nie wiederholt (Regel bleibt).

**F002.** `match_specs` gibt zusätzlich zurück, ob dem Platzierungstyp `PRODUCT_PAGE_HEADER_ASSET` die akzeptierte Kategorie fehlt.
`upload` meldet dann „Platzierungstyp PRODUCT_PAGE_HEADER_ASSET nennt keine akzeptierte Kategorie“ vor jedem Schreiben, statt „Keine
Spec …“.

**Store-Bilder.** `asc_store_images.upload` ruft dieselbe Funktion; Fehler daraus bekommen `{name}: ` vorangestellt. Das dortige
`check_ready` mit `READY_STATES` bleibt.

**Ausnahme dokumentiert.** Die Doku-Köpfe beider Skripte („Platziert nie, reicht nie ein, löscht nie“), der Kommentar an
`Client.delete` und eine Zeile in `CLAUDE.md` nennen die eine Ausnahme: nur eine Reservierung in `AWAITING_UPLOAD` ohne Platzierung,
die laut Apple noch keine Bytes trägt.

## Expected Behavior

- **Input:** `hochladen` mit Bildern in beliebigem Zustand in der Bibliothek.
- **Output:** Wiederholungslauf nach Abbruch endet mit allen Bildern in `PREPARE_FOR_SUBMISSION` oder einer Fatal-Meldung mit Namen
  und Zustand, ohne dass vorher etwas geschrieben wurde.
- **Side effects:** höchstens ein DELETE je Reservierung in `AWAITING_UPLOAD`; nie Platzierung, nie Einreichung.

## Known Limitations

- Ob Apple das DELETE einer `AWAITING_UPLOAD`-Reservierung ohne Platzierung in der Praxis immer mit 204 beantwortet, zeigt erst
  ein echter Lauf; die Attrappe folgt der Dokumentation. Antwortet Apple anders, endet der Lauf mit Fatal samt Bildnamen, nichts wird
  wiederholt.
- Ein `FAILED`- oder `ARCHIVED`-Bild gleichen Namens bleibt bewusst stehen und wird gemeldet; es zu löschen wäre eine eigene Entscheidung.

## Alternativen

- **A (verworfen): Upload fortsetzen** per GET der `uploadOperations`. Nicht dokumentiert, der Forenbericht zeigt eine leere Liste,
  die URLs laufen ab. Hielte dafür die Regel „löscht nie“ unangetastet. Gekippt würde keine ADR.
- **C (verworfen): nur klare Meldung.** Liest sich besser, heilt aber nichts; der nächste Lauf scheitert wieder und jemand müsste in
  App Store Connect von Hand löschen. Das macht Henning nicht (kein manueller Schritt für ihn).
- **D (verworfen): nur fürs Kopfbild.** Spart ~90 LoC, lässt das gleiche Muster in `asc_store_images.py` stehen, dasselbe Ziel
  („halbfertiges Bild heilt beim nächsten Lauf“) würde auf zwei Tickets verteilt.
- **Gewählt: B**, Löschen und neu Anlegen nach Apples dokumentiertem Weg, mit Platzierungsprüfung und Duplikat-Fatal.

## Definition of Done

- [ ] Jedes Acceptance Criterion unten ist durch einen automatischen Test gegen die Attrappe belegt
- [ ] Bestehende Skript-Tests grün (Regressionslauf `scripts/run_script_tests.py`)
- [ ] Docstrings beider Skripte und `CLAUDE.md` nennen die Ausnahme

## Acceptance Criteria

- **AC-1:** Given ein vorhandenes Bild in `PREPARE_FOR_SUBMISSION` oder `APPROVED` / When `upload` läuft / Then wird es übersprungen, ohne DELETE, POST oder PATCH für dieses Bild
  - Test: `scripts/test_asc_header_upload.py::test_ready_and_approved_images_are_skipped`
- **AC-2:** Given ein vorhandenes Bild in `UPLOAD_COMPLETE` / When `upload` läuft / Then wird `wait_ready` abgewartet, bis `PREPARE_FOR_SUBMISSION` erreicht ist, ohne DELETE und ohne neues POST für dieses Bild
  - Test: `scripts/test_asc_header_upload.py::test_upload_complete_image_is_waited_for`
- **AC-3:** Given ein vorhandenes Bild in `AWAITING_UPLOAD` ohne Platzierung / When `upload` läuft / Then folgen in dieser Reihenfolge `GET …/placements`, `DELETE`, POST, Bytes, PATCH `uploaded: true`, Warten bis `PREPARE_FOR_SUBMISSION`, und die Ausgabe enthält `bild <name> war AWAITING_UPLOAD, Reservierung gelöscht, neu angelegt`
  - Test: `scripts/test_asc_header_upload.py::test_awaiting_upload_image_is_deleted_and_recreated`
- **AC-4:** Given ein Bild in `AWAITING_UPLOAD` mit mindestens einer Platzierung / When `upload` läuft / Then bricht es mit Fatal ab, bevor irgendein POST, DELETE oder PATCH dieses Laufs geschah, auch für die übrigen Bilder
  - Test: `scripts/test_asc_header_upload.py::test_awaiting_upload_with_placements_is_fatal_before_any_write`
- **AC-5:** Given ein vorhandenes Bild in `FAILED`, `ARCHIVED` oder einem unbekannten Zustand / When `upload` läuft / Then bricht es mit Fatal ab, die Meldung nennt Bildname und Zustand, und vorher geschah kein Schreibaufruf
  - Test: `scripts/test_asc_header_upload.py::test_failed_archived_unknown_state_is_fatal_before_any_write`
- **AC-6:** Given mehr als ein Bild gleichen `referenceName` in der Bibliothek / When `upload` läuft / Then bricht es mit Fatal ab, die Meldung nennt Namen und Zustände, und vorher geschah kein Schreibaufruf
  - Test: `scripts/test_asc_header_upload.py::test_duplicate_reference_name_is_fatal_before_any_write`
- **AC-7:** Given das DELETE einer `AWAITING_UPLOAD`-Reservierung antwortet 404 / When `upload` läuft / Then gilt sie als schon weg, das Bild wird neu angelegt und der Lauf geht weiter
  - Test: `scripts/test_asc_header_upload.py::test_delete_404_means_already_gone`
- **AC-8:** Given das DELETE antwortet 409 / When `upload` läuft / Then bricht es mit Fatal ab, die Meldung beginnt mit dem Bildnamen, und das DELETE wird nicht wiederholt (genau ein Aufruf)
  - Test: `scripts/test_asc_header_upload.py::test_delete_409_is_fatal_with_image_name_and_no_retry`
- **AC-9:** Given `acceptsAssetCategories` für `PRODUCT_PAGE_HEADER_ASSET` ist leer oder fehlt, die Maße passen / When `upload` läuft / Then lautet die Meldung „Platzierungstyp PRODUCT_PAGE_HEADER_ASSET nennt keine akzeptierte Kategorie“ (nicht „Keine Spec …“), ohne Schreibaufruf
  - Test: `scripts/test_asc_header_upload.py::test_missing_category_gets_its_own_message`
- **AC-10:** Given ein Bild in `AWAITING_UPLOAD` im Store-Bilder-Skript / When `asc_store_images.upload` zweimal nacheinander läuft / Then heilt es dieselbe Funktion (Lauf 2 endet mit allen Bildern in `PREPARE_FOR_SUBMISSION`), jeder Fehler daraus ist mit `{name}: ` präfixiert, und `test_waiting_image_from_broken_run_fails_second_run` ist auf Heilen umgeschrieben
  - Test: `scripts/test_asc_store_images.py::test_waiting_image_from_broken_run_heals_on_second_run`
- **AC-11:** Given beide Attrappen (`FakeClient`) / When ein DELETE für ein Bild in einem anderen Zustand als `AWAITING_UPLOAD` eintrifft / Then bricht die Attrappe den Test ab, damit kein Test ein Löschen anderer Zustände unbemerkt durchlässt
  - Test: `scripts/test_asc_header_upload.py::test_fake_client_rejects_delete_outside_awaiting_upload` und das Gegenstück in `scripts/test_asc_store_images.py`
- **AC-12:** Given die Docstrings beider Skripte und `CLAUDE.md` / When sie gelesen werden / Then nennen sie die eine Ausnahme vom Nie-Löschen (nur `AWAITING_UPLOAD`, ohne Platzierung)
  - Test: `scripts/test_asc_header_upload.py::test_docs_name_the_delete_exception` (prüft die drei Texte auf die Ausnahme-Formulierung)

## Test Plan

### Automated Tests (TDD RED)

- [ ] GIVEN Bild in `AWAITING_UPLOAD` ohne Platzierung WHEN `upload` zweimal läuft THEN Lauf 1 löscht und legt neu an, Lauf 2 überspringt alle Bilder (AC-3, AC-1)
- [ ] GIVEN Bild in `UPLOAD_COMPLETE` WHEN `upload` läuft THEN Warten bis bereit, kein DELETE (AC-2)
- [ ] GIVEN eines von vier Bildern in `FAILED` WHEN `upload` läuft THEN Fatal und `writes()` ist leer (AC-5)
- [ ] GIVEN `AWAITING_UPLOAD` mit Platzierung WHEN `upload` läuft THEN Fatal und `writes()` ist leer (AC-4)
- [ ] GIVEN zwei Bilder gleichen Namens WHEN `upload` läuft THEN Fatal und `writes()` ist leer (AC-6)
- [ ] GIVEN DELETE 404 beziehungsweise 409 WHEN `upload` läuft THEN weiter beziehungsweise Fatal mit Bildname, ein Aufruf (AC-7, AC-8)
- [ ] GIVEN leere Kategorie WHEN `upload` läuft THEN eigene Meldung, kein Schreibaufruf (AC-9)

Vor dem Umbau laufen die neuen Tests gegen die alten Skripte und müssen fehlschlagen (RED). Die Attrappe liefert Apples
dokumentierte Form (Unterpfade, Zustände, 204/404/409).

Abnahme: `python3 scripts/run_script_tests.py` beziehungsweise `python3 -m unittest scripts/test_asc_header_upload.py
scripts/test_asc_store_images.py`, dazu der Regressionslauf aller Skript-Tests. Stufe Simulator und Gerät entfallen (kein App-Code):
„Kein Pfad der Geräteliste berührt.“ Henning bekommt nichts zu tun.

## Architektur-Entscheidung (ADR)

- **ADR-Nr.:** keine — berührt keine ADR; Hand-Skripte für Store-Assets, keine Änderung der App-Architektur, Regelweg ohne Modell.
- **Rationale:** Schnittstellenverhalten nach Apples Dokumentation; die Ausnahme vom Nie-Löschen steht in den Docstrings und in `CLAUDE.md`, nicht in einer ADR.

## Changelog

- 2026-12-01: Initial spec created
- 2026-12-01 (RED): Schlussprüfung nimmt `APPROVED` als bereit (folgt aus AC-1); Store-Test `test_errors_from_existing_images_carry_the_name` für das Präfix aus AC-10
