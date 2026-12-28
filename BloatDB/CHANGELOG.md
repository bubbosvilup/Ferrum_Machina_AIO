# Changelog

## 0.7.0 — WebAdvisor sotto falso nome, giochi e cloud

- McAfee WebAdvisor: riconosciuto anche come `WebAdvisor by McAfee` e `McAfee SiteAdvisor`.
- Giochi promozionali, Solitaire e Clipchamp: tolta l'avvertenza, si rimuovono anche sui PC dei clienti.
- Dropbox, ASUS WebStorage, Acer Portal, Microsoft 365 (hub) e Companions: non più consigliati per la rimozione, si conservano.

## 0.6.0 — avvertenze per i PC dei clienti

- 49 voci consigliate hanno ora un'avvertenza: giochi con progressi, app che il cliente potrebbe usare, programmi con file o licenze. Restano consigliate sui PC nuovi; il debloat automatico di Debloat Modern 3.2 non le tocca sui PC dei clienti.
- Driver Support / Driver Easy: la nota sui driver passa dall'avvertenza al motivo, perché non è un rischio della rimozione.

## 0.5.0 — McAfee riconosciuto in tutte le varianti

- McAfee: i nomi dei prodotti diventano prefissi, così vengono riconosciute anche le varianti con edizione, anno o simboli (`McAfee® Total Protection`, `McAfee LiveSafe 2025`…). Aggiunti Multi Access, Smart AV, `McAfee Web Advisor` e Web Boost, l'AppX `McAfeeWPSSparsePackage` e il publisher `McAfee`.
- IObit: prefisso `IObit Smart Defrag` e publisher `IObit Information Technology`.
- Il client Debloat Modern 3.1 confronta i nomi senza ® ™ © e i publisher senza punteggiatura e forma societaria (`McAfee`, `McAfee, LLC` e `McAfee, Inc.` coincidono): vedi SCHEMA.md.

## 0.4.0 — identità verificate su fonti Microsoft

- 327 voci (+30). Identità ricavate dai manifest ufficiali del Microsoft Store (`storeedgefd.dsx.mp.microsoft.com`, nome del pacchetto AppX e voce Programmi e funzionalità) e dall'indice winget pubblicato da Microsoft (`winget-pkgs`).
- Correzioni che impedivano il riconoscimento:
  - ExpressVPN: publisher reale `Expressco Services, LLC`.
  - Lenovo Ready For: nomi `Smart Connect` / `Ready For Assistant / Smart Connect` e publisher Motorola.
  - CCleaner: nome versionato `CCleaner 7`.
  - App Surface: il pacchetto reale è `Microsoft.SurfaceHub`.
- AppX aggiunte a voci esistenti: Samsung (account, Cloud, Device Care, Smart Switch, Galaxy Connect, Find, Update), LG Update, MSI Center S, Intel Graphics Command Center Beta, Avast, Alienware Digital Delivery, Royal Revolt.
- Nuove voci:
  - HP: Display Center, Programmable Key, Accessory Center, Quick Pair, Cloud Recovery Tool.
  - ASUS: Keyboard Hotkeys, ProArt Creator Hub, Splendid (AppX), TUF Aura Core, ROG GameVisual.
  - Acer: PredatorSense.
  - Dell: PremierColor/CinemaColor, Touchpad Assistant, SmartByte.
  - Lenovo: Display Control Center, Accessories and Display Manager, Pen Settings.
  - Altri produttori: Killer Intelligence Center, MSI Creator Center, Galaxy Buds, LG PowerManager e TroubleShooting, Huawei Histen, dynabook Support Utility, MEDION Erazer Control Center.
  - Software: Avast Cleanup, One Calendar, Hulu, Microsoft Loop, Bing Wallpaper.
- Ancora da collaudare sul campo.

## 0.3.0 — copertura HP / ASUS / Lenovo

- 297 voci (+27). Seconda ricerca centrata sui marchi venduti: HP, ASUS, Lenovo.
  - HP: AI Companion, Smart Support / WXP Insights, Sure Run / Sure Sense / ProtectTools nella suite Wolf, AppX Sure Shield AI, telemetria legacy (Customer Experience, Odometer), utility dismesse (Velocity, Sure Connect, Battery Recall), ePrint, System Default Settings, MAC Address Manager.
  - ASUS: ExpertWidget (tasti F1-F4 ExpertBook), Armoury Crate e AURA completi, ROG CustomHotKey, GameFirst, DriverHub, AI Suite, GPU Tweak, Sonic Studio/Radar, vecchie app promozionali.
  - Lenovo: Qira, Smart Storage, Ready For, Service Bridge, Quick Clean, Dock Manager, Legion Accessory Central, X-Rite Color Assistant, componenti Smart Meeting/Smart Appearance, app legacy (Solution Center, Companion, Reach…).
  - Altri: Razer (Synapse, Cortex), GIGABYTE/AORUS, Dirac, Intelligo, Dolby Digital Plus OEM, Intel ME status; varianti di publisher MSI e Samsung confermate da winget-pkgs.
- Identità ricavate da script di debloat pubblici e manifest winget; ancora da collaudare sul campo.

## 0.2.0 — BDB M01/M02

- Schema 2: `match.desktop_name_prefixes` (prefisso + publisher esatto) per prodotti con nome variabile (lingue Office, versioni Norton, WildTangent…); vincolo formale famiglia/modello → produttore.
- `tools/build.py`: validazione completa (chiavi duplicate, identità uniche tra le voci, prefissi generici, ambiti, fonti, versione comune) e generazione dell'aggregato.
- Prima popolazione: 270 voci.
  - Microsoft: app MSN/Bing, Cortana, Suggerimenti, Solitaire, Clipchamp, Teams personale, Copilot, Widget, Outlook nuovo, Dev Home, Power Automate, Xbox, Office in prova, OneDrive, PC Health Check e altre.
  - Terze parti: giochi e app sponsorizzate (Candy Crush, Gameloft, Spotify, Netflix, TikTok…), McAfee, Norton, Avast/AVG, Avira, TotalAV, PUP (Wave, OneLaunch, ByteFence, Segurazo, Driver Support, IObit, toolbar…), WildTangent, Dropbox OEM, ExpressVPN, CyberLink, Corel.
  - OEM: HP, Dell, Lenovo, ASUS, Acer, MSI, Samsung, Toshiba/Dynabook, Fujitsu, Huawei, LG, Surface, Intel, Realtek, Dolby, Waves, Nahimic.
- Identità da ricerca, in attesa di collaudo sul campo.

## 0.1.0 — BDB M00

- Contratto JSON schema 1 e struttura iniziale.
- Database aggregato vuoto; ricerca e popolamento previsti nelle milestone successive.
