# Kontext: Spike #839 — TestFlight-Bau über Xcode Cloud statt GitHub

## Request Summary
Henning (2026-11-04): „GitHub ist teilweise sehr langsam.“ Probelauf: TestFlight-Bau (iOS + macOS) über
Xcode Cloud, gemessen gegen den GitHub-Weg; Ergebnis ist eine Empfehlung „umstellen oder bleiben“.
Tests bleiben bei GitHub.

## Basis: GitHub-Verlauf (gemessen 2026-12-02, `gh api …/testflight.yml/runs`, Job-Zeiten)
| Lauf | Start → fertig | reine Arbeit | Wartezeit auf Runner |
|---|---|---|---|
| 146 (27.11.) | 77 min | ~20 min | 56 min (Schema-Job) |
| 145 (27.11.) | 73 min | ~22 min | 52 min (Mac-Archiv) |
| 142 (24.11.) | 21 min | ~21 min | ~0 |
| 141 (19.11.) | 56 min | ~23 min | 17 + 16 min |
| 140 (16.11.) | 64 min | ~22 min | 10 + 35 min |
| 131 (04.11., Issue) | 90 min | — | ~45 min + Upload-Timeout |

Befund: Die Arbeit selbst dauert stabil ~20 min. Die Streuung (21–90 min) ist fast nur Warten auf
einen `xcode-27`-Runner. Das Xcode-27-Image ist seit 2026-10-16 „generally available“ (GitHub-Changelog),
die Wartezeiten bestehen trotzdem fort.

## Related Files
- `.github/workflows/testflight.yml` (710 Zeilen): Jobs `schema-check` → `upload` (iOS) → `upload-mac` →
  `confirm`/`confirm-mac`. Schritte, die ein Xcode-Cloud-Lauf nachbilden müsste:
  - XcodeGen installieren + `xcodegen generate` (Projekt nicht versioniert)
  - `plutil -replace LEApsEnvironment -string production` (iOS und macOS) — **ohne das gehen Weckrufe
    im TestFlight-Bau an die falsche APNs-Umgebung (#795 S5c-2b)**
  - Archivprüfung: 27er SDK, Minimum 27.0, Version/Build, dSYM, Datenschutztexte, `LEAccountEnabled`,
    `aps-environment`, kein On-Device-Modell (`nm`/`otool`, #982 S3b), Datenschutzmanifest
  - CloudKit `schema-check` vor dem Archiv (#268, „no way around it“)
  - „Was testen“ nach `VALID` per `scripts/asc_what_to_test.py`
  - Build-Nummer = `github.run_number` (zuletzt 146)
- `project.yml` (`MARKETING_VERSION` 1.0.3, `CURRENT_PROJECT_VERSION` 1)
- `docs/reference/testflight.md` (Einrichtung, „Was der Workflow tut“, Notweg)
- `scripts/asc_*.py` (App-Store-Connect-API mit dem vorhandenen Schlüssel)

## Recherche Xcode Cloud (2026-12-02)
- Produkt anlegen (Onboarding) geht **nur in Xcode** mit Apple-Anmeldung; die API kann `ciProducts` nur
  lesen/löschen (Apple-Doku Products; Forum 839723). Workflows lassen sich danach per API anlegen
  (`POST /v1/ciWorkflows`), Läufe per `POST /v1/ciBuildRuns` starten.
- GitHub-Zugriff für das Repo wird beim Onboarding im Browser erteilt.
- Generiertes Projekt: `ci_scripts/ci_post_clone.sh` mit XcodeGen ist der übliche Weg; Xcode Cloud prüft
  Projektpfad/Schemata aber teils vor den Skripten (Tuist-Fall „no branches available“, Forum 821480).
- Xcode 27 in Xcode Cloud: Forenberichte über zeitweise fehlendes Xcode 27 und Export-Fehler mit
  Beta 5 (Forum 838116, 842294); Xcode 27.0 ist inzwischen veröffentlicht.
- Kontingent 25 Rechenstunden/Monat im Programm enthalten.

## Existing Patterns / Alternativen
- Self-hosted Runner: Der iMac steht im Tailnet und hostet bereits Sitzungen; ein GitHub-Runner dort
  (Label z. B. `imac-xcode-27`) beseitigt die Warteschlange ohne Apple-Onboarding und ohne Nachbau der
  Prüfungen. Keine bestehende ADR dagegen; Zielkonflikt: iMac-Last (Sitzungen, Testsperre).
- Weiter GitHub, nur Wiederholung des Uploads bei Timeout (Lauf 131) — betrifft nur den Fehlerfall.

## Dependencies / Risks
- Onboarding braucht Hennings Apple-Anmeldung in Xcode → widerspricht „Henning hat mit CI nichts zu tun“
  (CLAUDE.md global); nur über einen von Claude vorbereiteten, einmaligen Klickweg oder Computer-Use.
- Doppelte Build-Nummern: Xcode-Cloud-Startnummer > GitHub-Nummer setzen.
- Prüfungen, die nur im GitHub-Workflow stehen, fehlen im Probelauf → Probe-Bau darf nicht an Henning
  als „Alltags-Bau“ gehen, bevor APNs-Umgebung und Archivprüfungen nachgebildet sind.

## Analysis

**Type:** Spike (Werkzeug/CI, kein Produktcode)

**Kernbefund:** Der Engpass ist Warten auf einen GitHub-Runner (0–56 min je Lauf), nicht die Bauzeit (~20 min).
Jede Lösung muss die Wartezeit beseitigen, ohne die Prüfungen des GitHub-Wegs (APNs-Umgebung, Archivprüfungen,
Schema-Check, „Was testen“) zu verlieren.

| Variante | Henning nötig | Wartezeit | Nachbau der Prüfungen | Dateien | Risiko |
|---|---|---|---|---|---|
| A Xcode Cloud (Issue-Plan) | ja, einmal Anmeldung in Xcode + GitHub-Zugriff | unbekannt, Kontingent 25 h/Monat (~1 h je Lauf iOS+Mac) | ja: ci_post_clone (XcodeGen, APNs), ci_post_xcodebuild (Prüfungen), Build-Nummer > 146 | 3–4 neu | mittel: Xcode-27-Berichte im Forum, generiertes Projekt |
| B Eigener Runner auf dem iMac (`testflight.yml` `runs-on` umstellen) | nein | keine (Rechner gehört uns) | keiner, derselbe Workflow | 1–2 (+ Einrichtung auf dem iMac) | niedrig–mittel: iMac-Last (16 GB, 10 Kerne, Sitzungen), öffentliches Repo → Runner nur für dispatch/Tag-Workflows mit eigenem Label, Xcode 27.0 neben 27.2 installieren |
| C Bei GitHub bleiben | nein | bleibt | — | 0 | Status quo |

**Empfehlung:** B. Löst das gemessene Problem ohne Schritt für Henning und ohne zweite Pipeline; A bleibt, falls B
am iMac scheitert. Fällt dafür: Hennings Festlegung 2026-11-04 „Probelauf Xcode Cloud“ → PO-Frage.

**Open Questions:** Weg A (mit Hennings einmaliger Anmeldung), B oder C — PO-Entscheidung, weil sie seine
Festlegung im Issue ändert und A seine Mitwirkung braucht.
