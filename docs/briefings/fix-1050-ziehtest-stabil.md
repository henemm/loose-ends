# PO-Briefing: fix-1050-ziehtest-stabil

- **Spec:** docs/specs/bugfix/fix-1050-ziehtest-stabil.md
- **Issue:** #1050
- **Erstellt:** 2026-12-07

## Was gebaut wird

Die Ziehtests der Liste „Jetzt“ halten die Zeile länger gedrückt und fallen auf langsamen Testrechnern nicht mehr zufällig aus.

## Definition of Done

Nach der Umstellung bestehen alle drei Ziehtests in mindestens 20 Wiederholungen ohne einen Ausfall, und die reguläre Prüfstrecke ist grün.

## Wie geprüft wird

Wiederholungsmessungen vorher und nachher zählen Ausfälle, die Endreihenfolge wird weiter exakt geprüft.

## Kritische Anmerkungen

- Ursache ist nur am einen Fehllauf belegt; gelingt kein Nachstellen, wird trotzdem umgestellt und das offen so berichtet.
- Die Belege für Ursache, Haltedauer und Erfolg entstehen erst nach Freigabe in Messläufen; die Haltedauer steht vorab nicht fest.
- Ein zweiter ähnlicher Ausfall (Test mit durchgestrichener Zeile) bleibt bewusst ausgeklammert und bekommt ein eigenes Ticket.

## Freigabe-Frage

Keine – Ampel gruen.

## Ampel

Ampel: gruen
