# #996 Ausrollen am Konto, 2026-11-30

Freigabe Henning (Anlegen 1.0.3): 2026-11-30, AskUserQuestion „Ja, anlegen“. Nichts eingereicht.

## Läufe

| Schritt | Run | Ergebnis |
|---|---|---|
| asc-store-version lesen | 46386978625 | keine bearbeitbare Version (iOS, Mac nur READY_FOR_SALE bis 1.0.2) |
| asc-store-version anlegen | 46387413174 | iOS und Mac 1.0.3 angelegt, Bau 146 zugeordnet, Gegenprobe gleich=ja |
| hochladen de ios | 46387707471 | 12 hochgeladen |
| hochladen en ios / de mac / en mac | 46389569725 / 46390201353 / 46390461600 | alle Bilder hochgeladen, danach Fehlalarm „fehlt in der Bibliothek“ (nur erste Seite gelesen) → Fix PR #1027 |
| hochladen de/en × ios/mac (nach Fix) | 46392761192 / 46392866067 / 46393875959 / 46394722196 | 0 hochgeladen, 12/12/4/4 übersprungen (keine Dubletten) |
| platzieren en ios ersetzen | 46394949349 | 12 angelegt, 12 gelöscht, Gegenprobe 5/5/2, de-DE und veröffentlichte Version unverändert |
| platzieren de ios ersetzen | 46395310032 | 12 angelegt, 12 gelöscht, Gegenprobe 5/5/2, en-US und veröffentlichte Version unverändert |
| platzieren en mac ersetzen | 46395627813 | 4 angelegt, 4 gelöscht, Gegenprobe MAC_PROFILE 4, de-DE und veröffentlichte Version unverändert |
| platzieren de mac ersetzen | 46396797974 | 4 angelegt, 4 gelöscht, Gegenprobe MAC_PROFILE 4, en-US und veröffentlichte Version unverändert |
| lesen de/en × ios/mac | 46397326894 / 46397764254 / 46398194847 / 46398399021 | alle Plan-Namen mit Prüfsumme vorhanden, 1.0.3 PREPARE_FOR_SUBMISSION |

## Gegenprobe (gefilterte Protokollzeilen)

```
== de-ios
version IOS 1.0.3 id=1ae1af34-b258-4a01-935b-2a34d189a0fb state=PREPARE_FOR_SUBMISSION
lokalisierung de-DE vorhanden
gruppe IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE vorhanden maxCount=10
gruppe IPAD_13_PROFILE vorhanden maxCount=10
gruppe WATCH_SERIES_10_PROFILE vorhanden maxCount=10
plan de-iphone-01-start-63a05120 vorhanden
plan de-iphone-02-erfassen-efae4532 vorhanden
plan de-iphone-03-neu-8016e81d vorhanden
plan de-iphone-04-detail-b59d0af7 vorhanden
plan de-iphone-05-erledigt-79ebd435 vorhanden
plan de-ipad-01-start-dd34bc59 vorhanden
plan de-ipad-02-erfassen-d8ed6f90 vorhanden
plan de-ipad-03-neu-4542afca vorhanden
plan de-ipad-04-detail-40507c30 vorhanden
plan de-ipad-05-erledigt-42b7ba1a vorhanden
plan de-watch-01-jetzt-12688977 vorhanden
plan de-watch-02-gespeichert-b933ea90 vorhanden
version MAC_OS 1.0.3 id=1022f995-c299-48f1-b777-d39cb11d1ead state=PREPARE_FOR_SUBMISSION
== en-ios
version IOS 1.0.3 id=1ae1af34-b258-4a01-935b-2a34d189a0fb state=PREPARE_FOR_SUBMISSION
lokalisierung en-US vorhanden
gruppe IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE vorhanden maxCount=10
gruppe IPAD_13_PROFILE vorhanden maxCount=10
gruppe WATCH_SERIES_10_PROFILE vorhanden maxCount=10
plan en-iphone-01-start-d1c81a58 vorhanden
plan en-iphone-02-erfassen-e9679550 vorhanden
plan en-iphone-03-neu-f978167b vorhanden
plan en-iphone-04-detail-b357997e vorhanden
plan en-iphone-05-erledigt-13c81ce6 vorhanden
plan en-ipad-01-start-47c1d06a vorhanden
plan en-ipad-02-erfassen-067549f9 vorhanden
plan en-ipad-03-neu-6ebd470f vorhanden
plan en-ipad-04-detail-78018655 vorhanden
plan en-ipad-05-erledigt-b98a54f2 vorhanden
plan en-watch-01-jetzt-b9c3e2ad vorhanden
plan en-watch-02-gespeichert-e0d0750e vorhanden
platzierung IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE 1 en-iphone-01-start-d1c81a58 zustand=ACTIVE
platzierung IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE 2 en-iphone-02-erfassen-e9679550 zustand=ACTIVE
platzierung IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE 3 en-iphone-03-neu-f978167b zustand=ACTIVE
platzierung IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE 4 en-iphone-04-detail-b357997e zustand=ACTIVE
platzierung IPHONE_DYNAMIC_ISLAND_MEDIUM_PROFILE 5 en-iphone-05-erledigt-13c81ce6 zustand=ACTIVE
platzierung IPAD_13_PROFILE 1 en-ipad-01-start-47c1d06a zustand=ACTIVE
platzierung IPAD_13_PROFILE 2 en-ipad-02-erfassen-067549f9 zustand=ACTIVE
platzierung IPAD_13_PROFILE 3 en-ipad-03-neu-6ebd470f zustand=ACTIVE
platzierung IPAD_13_PROFILE 4 en-ipad-04-detail-78018655 zustand=ACTIVE
platzierung IPAD_13_PROFILE 5 en-ipad-05-erledigt-b98a54f2 zustand=ACTIVE
platzierung WATCH_SERIES_10_PROFILE 1 en-watch-01-jetzt-b9c3e2ad zustand=ACTIVE
platzierung WATCH_SERIES_10_PROFILE 2 en-watch-02-gespeichert-e0d0750e zustand=ACTIVE
version MAC_OS 1.0.3 id=1022f995-c299-48f1-b777-d39cb11d1ead state=PREPARE_FOR_SUBMISSION
== de-mac
version MAC_OS 1.0.3 id=1022f995-c299-48f1-b777-d39cb11d1ead state=PREPARE_FOR_SUBMISSION
lokalisierung de-DE vorhanden
gruppe MAC_PROFILE vorhanden maxCount=10
plan de-mac-01-start-57ef31c5 vorhanden
plan de-mac-03-neu-352472a4 vorhanden
plan de-mac-04-detail-1f129a66 vorhanden
plan de-mac-05-erledigt-c6421386 vorhanden
== en-mac
version MAC_OS 1.0.3 id=1022f995-c299-48f1-b777-d39cb11d1ead state=PREPARE_FOR_SUBMISSION
lokalisierung en-US vorhanden
gruppe MAC_PROFILE vorhanden maxCount=10
plan en-mac-01-start-d371fd8d vorhanden
plan en-mac-03-neu-0298cf5e vorhanden
plan en-mac-04-detail-96ed1f60 vorhanden
plan en-mac-05-erledigt-ff1dd1d6 vorhanden
platzierung MAC_PROFILE 1 en-mac-01-start-d371fd8d zustand=ACTIVE
platzierung MAC_PROFILE 2 en-mac-03-neu-0298cf5e zustand=ACTIVE
platzierung MAC_PROFILE 3 en-mac-04-detail-96ed1f60 zustand=ACTIVE
platzierung MAC_PROFILE 4 en-mac-05-erledigt-ff1dd1d6 zustand=ACTIVE
```
