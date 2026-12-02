# Context: chore-1039-imac-speicher (#1039)

## Request Summary
Der iMac (Runner `imac-testflight`, #839) verliert freien Platz auch ohne laufenden Job (17 → 12,1 GiB am 2026-12-02
vormittags). Unter 10 GiB bricht jeder TestFlight-Job ab. DoD: Ursache lesend finden; Platz dauerhaft > 25 GiB oder
Bereinigung nur von Wegwerfdaten; danach ein TestFlight-Lauf ohne `runner`-Eingabe grün.

## Messungen (2026-12-02, nur lesend, per `ssh imac`)
- Interne SSD 926 GiB, APFS-Container; `df` Data: 26,8 GiB frei um 10:07 MEZ, 23,5 GiB um 10:18 MEZ (Stichproben
  jede Minute in `scratchpad/df-samples.txt`, 90 min). Data-Volume „Capacity Consumed“ 935,4 → 936,0 GB in 11 min,
  **ohne** laufendes `xcodebuild`.
- Geschrieben wurde in 5 h fast nichts in den naheliegenden Orten (Summe Dateien > 5 MB, mmin −300): DerivedData 0,
  CoreSimulator 0, Caches 0,4 GiB, ~/Developer 0,3 GiB, Runner 0,2 GiB, tmp/var/folders 0,2 GiB.
- Home: Pictures 408 G, Library 211 G (CoreSimulator 21 G, iOS DeviceSupport 11 G, Caches 16 G), Movies 56 G,
  Developer 29 G, .lmstudio 26 G — private Daten Hennings, nie anfassen.
- **Time Machine:** Ziel `smb://…nas…/TimeMachine` (Netz). Bis 2026-12-01 22:21 stündlich abgeschlossene Sicherungen,
  seither **keine**. Laufende Sicherung seit 09:37 MEZ in Phase `Copying`, `totalBytes` 949,7 GB, 57,9 %, kopiert
  3,1 GB in ~40 min, Fortschritt kaum messbar. Lokale Schnappschüsse stündlich: 06:33, 07:35, 08:35, 09:37 (+ 21:50
  `dataless`). Ein APFS-Schnappschuss hält alles fest, was nach ihm gelöscht/überschrieben wird → Bau-Abfall
  (Archiv, DerivedData, Simulatoren) bleibt belegt, bis TM den Schnappschuss nach erfolgreicher Sicherung bzw. 24 h
  löscht. Arbeitshypothese: **die hängende/stockende Netzsicherung verhindert das Abräumen der Schnappschüsse**.
- Weitere APFS-Container auf der SSD: alte Simulator-Laufzeiten iOS 26.4 (17,5 GB), iOS 26.4.1 (17,5 GB),
  watchOS 26.2 (8,6 GB), watchOS 26.4 (8,8 GB) ≈ 52 GB; Ziel des Projekts ist 27 → Wegwerfdaten-Kandidat
  (`xcrun simctl runtime delete`, kein sudo nötig laut Doku; Fallstricke: Laufzeiten tauchen wieder auf, Forenberichte).
- Kein `sudo` auf dem iMac (Passwort). Swap 3,6 GB von 5 GB.
- Auf dem iMac laufen 5 Claude-Prozesse (herdr-Sitzungen anderer Epics), DerivedData je Worktree (gesamt 2,4 G).

## Related Files (Repo)
- `.github/workflows/testflight.yml` Z. 88 ff. und 487 ff.: Schritt „Free disk on the self-hosted runner“ (10-GiB-Grenze).
- `scripts/imac_runner.sh` (`status` zeigt `df -h $HOME`; `install`).
- `docs/reference/testflight.md` Z. 436–470: Runner-Abschnitt, „Platz-Wächter“, „Aufräumen“ (nur `build/`).
- `scripts/test_*.py` zu Runner/Workflow (Muster für Skript-Tests).

## Existing Patterns
- Aufräumen nur von `build/` im Arbeitsordner, nie unter `$HOME` (DerivedData anderer Sitzungen).
- Login-Schlüsselbund unberührt (#1037) — gleiche Haltung für Hennings Systemeinstellungen (Time Machine).

## Dependencies / Dependents
- Hennings Datensicherung (Time Machine aufs NAS) — sein Produktthema, nicht nur CI.
- Andere Sitzungen auf dem iMac (Simulatoren, DerivedData).

## Risks
- Lokale Schnappschüsse sind bei hängender Netzsicherung Hennings einzige frische Sicherung: nicht ohne Not löschen.
- Ohne sudo sind `tmutil thinlocalsnapshots`/`deletelocalsnapshots` evtl. nicht möglich.
- Alte Simulator-Laufzeiten könnten noch von anderen Projekten auf dem iMac gebraucht werden (prüfen).
- Messungen über Platten-Durchsuchung werden vom Wächter #462 abgebrochen: gezielt je Ordner messen.

## Quellen
- https://eclecticlight.co/2026/08/24/arent-snapshots-purgeable/ · https://eclecticlight.co/2026/08/27/why-can-purging-snapshots-fail/
- https://support.apple.com/guide/mac-help/mh35933/mac (lokale Schnappschüsse, 24 h / bei Platzbedarf)
- https://zenn.dev/alohayos/articles/2080d94aa36fc8 · https://developer.apple.com/forums/thread/812992 (simctl runtime delete)

## Analysis

**Type:** Bug (Betrieb/CI), Ursache lesend gefunden.

**Ursache (belegt 2026-12-02):**
1. *Schwankung:* Time Machine (NAS) schließt seit 2026-12-01 22:21 MEZ keine Sicherung ab; die laufende kopiert
   ~5 MB/min (3,079 → 3,152 GB in ~45 min). Die stündlichen lokalen APFS-Schnappschüsse (5, alle `purgeable`) halten
   gelöschten Bau-Abfall fest → freier Platz schwankt (12–27 GiB), obwohl in 5 h < 1,5 GiB in Home-Ordner geschrieben
   wurde. Schnappschüsse sind Hennings einzige frische Sicherung → nicht anfassen. TM-Stocken ist Hennings
   Sicherungsthema → eigenes Issue in `henemm-infra`, Befund an Henning.
2. *Niedrige Grundlinie:* SSD zu 98 % belegt (private Daten, nicht anfassen). Wegwerfdaten: 29 Simulatorgeräte ohne
   installierte Laufzeit = 9,5 GiB (`xcrun simctl delete unavailable`, kein sudo); `iOS DeviceSupport` für iPhone17,1
   26.2.1/26.3 = 11 GiB (Symbolcache, entsteht beim Anschließen neu; Gerätearbeit läuft am MacBook Pro).
   Nicht Wegwerf: installierte Laufzeiten iOS/watchOS 26.x (~52 GB, andere Projekte), `go-build` 5,2 G (fremdes
   Projekt-Cache, nur Bericht), Papierkorb.

**Variants (Plan/Sonnet):**
| Variante | Gewinn | dauerhaft > 25 GiB | Aufwand | Risiko |
|---|---|---|---|---|
| A: `clean` (unavailable + alte DeviceSupport) + Job ruft nur `simctl delete unavailable` | +20,5 GiB Grundlinie | ja, solange TM räumt (Schwankung ~15 GiB) | ~170 LoC | gering |
| B: Schwelle 10 → 6 GiB | 0 | nein | klein | Archiv scheitert mitten im Bau |
| C: eigenes APFS-Volume für CI (außerhalb Data-Schnappschüssen) | Abfall nie festgehalten | ja | braucht Admin-Passwort | mittel; kippt „kein sudo“ aus #839 |
| D: zurück zu GitHub-Hosted (`runner=github`) | – | ja | 0 | kippt #839 (Wartezeit 0–56 min) |

**Empfehlung:** A, dazu `status` zeigt lokale Schnappschüsse und letzte TM-Sicherung (Frühwarnung); TM-Stocken als
eigenes Issue (henemm-infra) + Hinweis an Henning. C bleibt Alternative, falls TM dauerhaft stockt.

**Affected Files:** `scripts/imac_runner.sh` (MODIFY: `clean`, `status`), `.github/workflows/testflight.yml`
(MODIFY: Aufräumschritt vor beiden Platz-Wächtern), `docs/reference/testflight.md` (MODIFY), `scripts/test_imac_runner.py`
(CREATE: Attrappen für xcrun/HOME). ~4 Dateien, ~170 LoC.

**Technical Approach:** `clean [--device-support]`: immer `xcrun simctl delete unavailable`; mit `--device-support`
Ordner unter `~/Library/Developer/Xcode/{iOS,watchOS} DeviceSupport`, deren iOS-Version nicht die neueste je Gerät ist
— festgelegt: Unterordner älter als 90 Tage (mtime). Gibt freien Platz vorher/nachher aus. Job: `imac_runner.sh clean` vor dem
Wächter (nur unavailable). Einmalig von Hand: `clean --device-support`. Danach TestFlight-Lauf ohne `runner`-Eingabe.

**Open Questions:** keine an den PO (technisch); Befund TM an Henning melden.
