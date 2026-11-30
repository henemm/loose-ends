# Context: feat-996-store-bilder-ersetzen

## Request Summary

Issue #996 (erweitert 2026-11-30 aus #870): Das Store-Bilder-Werkzeug `scripts/asc_store_images.py` soll für die
nächste App-Store-Version taugen. Drei Teile:

1. **APPROVED gilt als bereit.** Apple übernimmt beim Anlegen einer neuen Version die Bilder der vorigen; im
   Asset-Katalog stehen sie dann `APPROVED`. `ready_images` verlangt heute `PREPARE_FOR_SUBMISSION` (`READY`) und
   bricht `hochladen` wie `platzieren` ab (Läufe 45453417607, 45453422934, nichts geschrieben).
2. **Ersetzen je Sprache, de-DE eingeschlossen.** Die neuen Bilder aus #1025 (de + en, iPhone/iPad/Mac, ohne „Neu“)
   tragen dieselben Dateinamen wie die alten. Heute: `hochladen` überspringt einen vorhandenen `referenceName`
   (die neuen Bytes kämen nie an), `platzieren` bricht bei fremder Platzierung ab (`check_existing`), und
   `platzieren` lehnt `de` ab (`main`, „de-DE wird nie beschrieben“).
3. **Ausrollen:** die neuen Bilder auf der nächsten bearbeitbaren iOS- und Mac-Version platzieren, Gegenprobe `lesen`.

## Related Files

| Datei | Relevanz |
|---|---|
| `scripts/asc_store_images.py` (354 Z.) | Kern: `plan` (Name `<sprache>-<gerät>-<datei>`), `upload` (überspringt vorhandene Namen), `ready_images` (nur `READY`), `check_existing` (fremd = Fatal), `create_missing`, `order_groups`, `verify` (de-DE unverändert), `main` (platzieren nur `en`) |
| `scripts/test_asc_store_images.py` (989 Z., 59 Tests) | `FakeClient` mit `get/post/delete`, Aufruflisten-Prüfungen „nie DELETE“, „nie de-DE schreiben“ |
| `scripts/asc_header_upload.py` | `READY`, `IMAGES`, `POLLS`, `put_bytes`, `wait_ready` (wartet auf `PREPARE_FOR_SUBMISSION`) |
| `scripts/asc_version_texts.py` | `editable_version`, `localizations` |
| `.github/workflows/asc-store-images.yml` | Eingaben `aktion`, `sprache`, `plattform`; Kopfkommentar „nie löschen“ |
| `scripts/asc_store_version.py` / `asc-store-version.yml` | `anlegen` legt die nächste iOS-/Mac-Version an (braucht gültigen Bau mit höherer Nummer) |
| `project.yml` | `MARKETING_VERSION: "1.0.3"` – die nächste Versionsnummer steht schon |
| `docs/store/screenshots/{de,en}/manifest.json` | Plan; iPhone 5, iPad 5, Watch 2, Mac 4 Bilder je Sprache |
| `CLAUDE.md` (Build-Abschnitt, Zeile zu `asc-store-images.yml`) | beschreibt „nie einreichen oder löschen“, `platzieren` nur `en`, de-DE nur gelesen – muss mitgezogen werden |

## Existing Patterns

- Jede Aktion: Vorabprüfung nur mit GET, Fatal vor dem ersten Schreibaufruf, danach Schreiben, Warten, Gegenprobe
  im selben Lauf.
- Idempotenz über `referenceName` (Bibliothek) bzw. „schon platziert, übersprungen“ (Platzierungen).
- Ordnen nur bei Abweichung (`appAssetLibraryPlacementOrderingRequests`).
- Tests ohne Netz über zustandsbehafteten `FakeClient`, Prüfung der Aufrufliste.

## Dependencies / Dependents

- Upstream: App Store Connect API Asset Library (API 4.5.0+): `appAssetLibraryImages`, `appAssetLibraryPlacements`
  (`POST`, `GET/DELETE /{id}`), `appStoreVersionLocalizations/{id}/placements`, Ordnungsaufträge.
- Laut Kontext 4c-2 (`docs/context/feat-842-s4c2-platzieren.md:38`): **Platzierung unveränderlich; Austausch =
  `DELETE` + neu + ordnen.** Also braucht Ersetzen ein `DELETE` auf Platzierungen (nicht auf Bibliotheksbilder).
- Downstream: `asc_store_submit.py pruefen` prüft Bilder je Locale vor dem Einreichen.

## Existing Specs

`docs/specs/feat-842-schnitt-4c-1-en-bibliothek.md`, `…-4c-2-en-platzieren.md`, `…-5b-mac-bilder.md` – alle mit AC
„nie DELETE, nie de-DE schreiben“. Diese Festlegungen fallen für den Ersetzen-Pfad.

## Risks

- **Grundsatz „nie löschen“ fällt teilweise:** Ersetzen geht nur mit `DELETE` alter Platzierungen. Muss eng sein:
  nur Platzierungen der bearbeitbaren Version, nur der Ziel-Locale und Plattform, nie Bibliotheksbilder, nie eine
  eingereichte/öffentliche Version.
- **Gleicher Name, neue Bytes:** Der `referenceName` muss den Inhalt unterscheiden (z. B. Prüfsummen-Anhang),
  sonst überspringt `hochladen` die neuen Bilder.
- **de-DE erstmals beschrieben:** de-DE war bisher Henning-Handarbeit (per Claude Desktop) und vom Werkzeug tabu.
- **Kein bearbeitbare Version heute:** 1.0.2 ist iOS und macOS `READY_FOR_SALE`. Teil 3 braucht `anlegen` mit einem
  gültigen 1.0.3-Bau. Ob/wann 1.0.3 erscheint, ist Produktentscheidung; das Platzieren hängt daran.
- Fehlplatzierung ist bis zum Einreichen korrigierbar (nichts ist öffentlich), aber nur per weiterem Löschen.
- Umfang: Skript + Tests + Workflow + CLAUDE.md; Testcode zählt nicht zum LoC-Limit.

## Analysis

### Type
Feature (Werkzeug-Änderung, kein Produktcode).

### Befunde (2026-11-30, nur GET)
- `lesen` (Lauf 46380590211): Alle Bibliotheksbilder früherer Versionen stehen `APPROVED`. Die deutschen Bilder
  hat Henning per Claude Desktop hochgeladen, Namen = Dateinamen (`01-start.png`); **Apple hängt bei gleichem
  `referenceName` ` (1)`, ` (2)` … an** – Namen sind nicht eindeutig. Englische Bilder `en-<gerät>-<datei>`, je 2
  Platzierungen (1.0.1, 1.0.2); deutsche je 3. Kopfbilder `hell-*`/`dunkel-*` ohne Endung stehen `PREPARE_FOR_SUBMISSION`.
- `asc-store-version lesen` (Lauf 46380896648): iOS und macOS 1.0, 1.0.1, 1.0.2 alle `READY_FOR_SALE`, keine
  bearbeitbare Version. `MARKETING_VERSION` = 1.0.3.
- Apple-Doku (JSON der Doku-Seiten): `DELETE /v1/appAssetLibraryPlacements/{id}` ist dokumentiert; Bildzustände
  u. a. AWAITING_UPLOAD, UPLOAD_COMPLETE, IN_REVIEW, ACCEPTED, APPROVED, REJECTED, FAILED, ARCHIVED („reuse across
  App Store surfaces through placements“). Keine Aussage zu Eindeutigkeit von `referenceName` oder Bedingungen fürs
  Löschen – die Dubletten-Endung ist beobachtet.
- Der echte `Client` (`asc_header_upload.py`) hat **kein `delete`**; nur der `FakeClient` der Tests.

### Varianten
| Variante | Neue Bytes kommen an | Gelöscht wird | App-LoC | Risiko |
|---|---|---|---|---|
| A klassische `appScreenshotSets` | ja | Screenshots | ~150+ | zweite Pipeline neben der Bibliothek; fällt Entscheidung „Bibliothek vor Platzierung“ (Spec 4c-1) |
| B Bibliotheksbilder löschen/archivieren | ja | Bilder | ~60 | Bilder hängen an der Live-Seite 1.0.2 – verworfen |
| C Namen behalten, Platzierung tauschen | **nein** (`hochladen` überspringt) | Platzierung | ~80 | unbrauchbar |
| **D Name mit Prüfsumme + Platzierung tauschen** | ja | nur Platzierungen der bearbeitbaren Version | ~100 | mittel, mit Schutz beherrschbar |

Empfehlung **D**. Fällt: die AC „nie DELETE“ und „de-DE nie beschreiben“ aus Specs 4c-2/5b (keine ADR-Nummer).

### Technical Approach (D)
1. **Bereit = `PREPARE_FOR_SUBMISSION` oder `APPROVED`** (Positivliste) in `ready_images`; `wait_ready` nach frischem
   Hochladen bleibt bei `PREPARE_FOR_SUBMISSION`.
2. **Name `<sprache>-<gerät>-<datei>-<sha256[:8]>`** aus den Bytes; nur wo Dateien gelesen werden (`hochladen`,
   `platzieren`), `lesen` verträgt fehlende Dateien. Alte Namen gelten als fremd. Watch bekommt einmalig neue Namen
   (unveränderte Bytes, harmlos).
3. **`Client.delete`** in `asc_header_upload.py` (404 = schon weg).
4. **Ersetzen nur mit Schalter** (`ersetzen` als 4. Argument / Workflow-Eingabe, nur für `platzieren`): Reihenfolge
   anlegen → warten bis ACTIVE → fremde Platzierungen der Zielgruppen löschen → ordnen → Gegenprobe; vorher
   `Bestand + fehlend ≤ maxCount` je Gruppe, sonst Fatal vor dem ersten Schreiben. Ohne Schalter bricht fremder
   Bestand wie heute ab und nennt ihn (Trockenprobe). Gelöscht werden nur Platzierungen, die die Lokalisierung der
   bearbeitbaren Version liefert; nie Bibliotheksbilder. Doppelt platziertes Plan-Bild bleibt Fatal.
5. **`de` darf platzieren**; die jeweils andere Sprache wird nur gelesen und muss nach Namen und Reihenfolge gleich
   bleiben (bisher nur Zahl für de-DE).
6. **Schutz der Live-Seite:** Platzierungen je Gruppe der neuesten `READY_FOR_SALE`-Version (Ziel-Locale) vor und nach
   dem Lauf nur gelesen; Abweichung = Fatal. Beobachtet: Platzierungen gehören je Version (en: 2 je Bild).
7. Workflow-Eingabe `ersetzen` (Standard nein), Kopfkommentar, CLAUDE.md-Zeile.

### Affected Files
| Datei | Change |
|---|---|
| `scripts/asc_store_images.py` | MODIFY (~80–100 LoC) |
| `scripts/asc_header_upload.py` | MODIFY (`delete`, ~8 LoC) |
| `.github/workflows/asc-store-images.yml` | MODIFY (Eingabe `ersetzen`) |
| `CLAUDE.md` | MODIFY (eine Zeile) |
| `scripts/test_asc_store_images.py` | MODIFY (Tests, zählen nicht) |

### Scope / Risk
4 Dateien + Tests, ~110 LoC App-/Werkzeugcode. Risiko mittel: erstes Löschen (nur Platzierungen) und erstes
Beschreiben von de-DE, beides nur an einer nicht eingereichten Version.

### Ausrollen (DoD Teil 3)
Braucht eine bearbeitbare 1.0.3: `asc-store-version anlegen` mit gültigem 1.0.3-Bau (legt nur Entwürfe an, reicht
nichts ein). Danach `hochladen de|en [mac]`, `platzieren … ersetzen`, Gegenprobe `lesen`. Einreichen bleibt
Hennings Wort (#893).

### Open Questions
Keine für den PO: die Bilder selbst hat er mit #870 abgenommen; Einreichen ist nicht Teil dieses Tickets.
