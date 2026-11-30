---
spec_file: docs/specs/fix-959-sperrprobe.md
spec_sha256: e675c3fe1b1bf50ae94788a39e92ac18d36642d80920a580ad0308b9de7c23a5
spec_frozen_sha256: 17e083553e94e945469c32600a327707ec65a13beb34daf4e3430fcf49f35177
---

# PO-Briefing: fix-959-sperrprobe

- **Spec:** docs/specs/fix-959-sperrprobe.md
- **Issue:** #959
- **Erstellt:** 2026-11-30

## Was gebaut wird

Die Tests des Claude-Dienstes laufen auf dem Mac auch unter Last stabil grün, ohne zufällige Fehlschläge.

## Definition of Done

Zehn volle Testläufe hintereinander sind auf dem Mac grün, ebenso ein Lauf unter künstlicher Last, und die Prüfung auf GitHub ist grün.

## Wie geprüft wird

Die Tests laufen vorher rot und nachher grün unter künstlicher Last; sie beweisen Stabilität, nicht, dass der Dienst schneller startet.

## Kritische Anmerkungen

- Abweichung: Die im Ticket vermutete Sperrprobe wird nicht geändert, da sie seit #963 behoben ist; stattdessen wird eine andere Zeitgrenze erhöht.
- Die Zeitgrenze für das Prozessende steigt von 5 auf 30 Sekunden; echte Hänger werden später erkannt.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
