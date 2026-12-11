# Messung: Ziehen in „Als Nächstes“ auf dem Mac (#1053, 2026-12-11)

Heutiger Code, Zeilen als `NavigationLink`, kein Umbau. Runs: https://github.com/henemm/loose-ends/actions/runs/48829006105
(rote Testphase) und https://github.com/henemm/loose-ends/actions/runs/48837135744 (Messlauf), Wegwerf-Zweig, nie gemergt.

- **Ziehen geht, an jeden Platz, nach oben und unten.** 25 Züge über Ablagepunkte, 30 über Haltedauer (0 bis 1,0 s) und drei
  Tempi: jeder landete dort, wo der Einfügestrich ihn hinstellt; keiner öffnete die Aufgabe.
- **Wo der Strich umspringt:** nur etwa das oberste Viertel der Zielzeile (bis 8 von 44 pt) heißt „davor“, ab 11 pt „dahinter“.
- **Die Diagnose aus #1047 (`nextup` 0/2) war ein Messfehler:** Sie hatte zwei Zeilen und legte „Wäsche“ 15 pt unter der
  Oberkante von „Anna anrufen“ ab, also dahinter, an ihrer alten Stelle. Das las sie als „nicht bewegt“.
- Die Annahme der Spec (der `NavigationLink` nimmt den Mausdruck) ist damit widerlegt; Variante A wird nicht gebaut.

Rohzeilen (`landed` = Platz nach dem Zug, 0 = oben):

```
PROBE up-to-first from=2 onto=0 offset=1 hold=0.5 end=0.5 speed=-20.0 landed=0 opened=false
PROBE up-to-first from=2 onto=0 offset=4 hold=0.5 end=0.5 speed=-20.0 landed=0 opened=false
PROBE up-to-first from=2 onto=0 offset=8 hold=0.5 end=0.5 speed=-20.0 landed=0 opened=false
PROBE up-to-first from=2 onto=0 offset=11 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE up-to-first from=2 onto=0 offset=15 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE up-to-first from=2 onto=0 offset=19 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE up-to-first from=2 onto=0 offset=23 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE up-to-first from=2 onto=0 offset=30 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE up-to-first from=2 onto=0 offset=40 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE up-to-middle from=2 onto=1 offset=4 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE up-to-middle from=2 onto=1 offset=15 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE up-to-middle from=2 onto=1 offset=23 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE up-to-middle from=2 onto=1 offset=30 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE up-to-middle from=2 onto=1 offset=40 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE down-to-last from=0 onto=2 offset=4 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE down-to-last from=0 onto=2 offset=15 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE down-to-last from=0 onto=2 offset=23 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE down-to-last from=0 onto=2 offset=30 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE down-to-last from=0 onto=2 offset=40 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE down-to-last from=0 onto=2 offset=60 hold=0.5 end=0.5 speed=-20.0 landed=2 opened=false
PROBE down-to-middle from=0 onto=1 offset=4 hold=0.5 end=0.5 speed=-20.0 landed=0 opened=false
PROBE down-to-middle from=0 onto=1 offset=15 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE down-to-middle from=0 onto=1 offset=23 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE down-to-middle from=0 onto=1 offset=30 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE down-to-middle from=0 onto=1 offset=40 hold=0.5 end=0.5 speed=-20.0 landed=1 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.0 end=0.2 speed=-20.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.0 end=0.2 speed=-20.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.05 end=0.2 speed=-20.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.05 end=0.2 speed=-20.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.15 end=0.2 speed=-20.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.15 end=0.2 speed=-20.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.3 end=0.2 speed=-20.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.3 end=0.2 speed=-20.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=1.0 end=0.2 speed=-20.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=1.0 end=0.2 speed=-20.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.0 end=0.2 speed=-10.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.0 end=0.2 speed=-10.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.05 end=0.2 speed=-10.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.05 end=0.2 speed=-10.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.15 end=0.2 speed=-10.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.15 end=0.2 speed=-10.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.3 end=0.2 speed=-10.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.3 end=0.2 speed=-10.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=1.0 end=0.2 speed=-10.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=1.0 end=0.2 speed=-10.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.0 end=0.2 speed=-30.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.0 end=0.2 speed=-30.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.05 end=0.2 speed=-30.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.05 end=0.2 speed=-30.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.15 end=0.2 speed=-30.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.15 end=0.2 speed=-30.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=0.3 end=0.2 speed=-30.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=0.3 end=0.2 speed=-30.0 landed=0 opened=false
PROBE hold-down from=0 onto=2 offset=40 hold=1.0 end=0.2 speed=-30.0 landed=2 opened=false
PROBE hold-up from=2 onto=0 offset=4 hold=1.0 end=0.2 speed=-30.0 landed=0 opened=false
```
