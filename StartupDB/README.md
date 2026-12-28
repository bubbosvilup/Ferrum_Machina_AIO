# Ferrum Machina StartupDB

Database dei programmi che partono con Windows, per **FM Controllo avvio** (Windows 10/11). Per ogni programma dice una cosa sola: si può **spegnere** dall'avvio (`safe: true`) oppure va **lasciato** (`safe: false`), con il motivo e cosa si perde. Contiene solo dati JSON e documentazione: nessun codice eseguito sui PC, nessun dato cliente.

- [Contratto dati (schema 1)](SCHEMA.md) · [Database aggregato](database.json) · [Regole](AGENTS.md) · [Cronologia](CHANGELOG.md)

## Contenuto

| File | Contenuto |
|---|---|
| `Database/Windows.json` | Componenti Microsoft: OneDrive, Edge, Teams, Sicurezza di Windows, Collegamento al telefono, Copilot… |
| `Database/Software.json` | Browser e aggiornamenti, chat e videochiamate, cloud, musica e video, launcher di giochi, utilità, stampanti, assistenza remota, antivirus e VPN, software indesiderato (PUP) |
| `Database/Hardware.json` | Audio (Realtek, Waves, Conexant, Nahimic, DTS, Dolby), touchpad (Synaptics, ELAN, Alps), Intel, AMD, NVIDIA, periferiche (Logitech, Razer, Corsair, SteelSeries, HyperX, Wacom, Elgato), RGB |
| `Database/OEM/*.json` | Software dei produttori: HP, Lenovo, Dell, ASUS, Acer, MSI, Samsung, Huawei, LG, Toshiba/Dynabook, MEDION, Fujitsu, Microsoft Surface |

Le identità AppX dei produttori sono le stesse di [BloatDB](../BloatDB): le utility legate all'hardware (tasti, audio, ventole, display) sono «da lasciare», le utility di assistenza e promozione sono «da spegnere» (restano installate e si aprono a mano).

## Regola di classificazione

**Da spegnere** solo se, spento dall'avvio, il programma continua a funzionare quando il cliente lo apre e non si perde niente di importante: chat, launcher di giochi, musica, precaricamento dei browser, assistenti dei produttori, software indesiderato.

Una voce con id che finisce in `-extra` contiene gli eseguibili dal nome generico dello stesso programma, riconosciuti solo nella loro cartella.

**Da lasciare** se fa qualcosa che serve anche quando nessuno lo apre: sicurezza e VPN, aggiornamenti automatici, sincronizzazione cloud, backup pianificati, driver audio e touchpad, tasti funzione, ventole, profili delle periferiche, assistenza remota, stampanti e scanner.

Lo strumento preseleziona solo le voci da spegnere; il tecnico decide e la modifica si annulla in qualsiasi momento.

## Aggiornare il database

```
python3 tools/build.py              # valida e rigenera database.json
python3 tools/build.py --check      # verifica senza scrivere
python3 tools/build.py --version 1.2.0
```

FM Controllo avvio scarica `database.json` dal `main` di Ferrum_Machina_AIO appena c'è rete: per aggiungere programmi basta aggiornare questa cartella. Per aggiornare la copia incorporata nel pacchetto FMP vedere [Arsenal/tools/avvio](../Arsenal/tools/avvio).

## Fonti e stato

Guide Microsoft e dei produttori (Dell, ASUS, Lenovo, Acer, MSI, Huawei, HP), documentazione Adobe, AMD, Corsair e Logitech, analisi di file e processi (Windows Report, Gridinsoft, MalwareTips, Winaero), guide di Computer Hope, The Windows Club e Make Tech Easier. Dalla 1.1.0 anche log diagnostici pubblici (Trojaner-Board), da cui si prendono solo nomi di voci, eseguibili e cartelle, e le schede di file.net. Ogni voce riporta le proprie fonti.

Stato: identità (nomi di eseguibili, voci del registro, attività pianificate, pacchetti AppX) ricavate dalla ricerca, **non ancora verificate su PC reali**. Una voce con un'identità sbagliata non riconosce nulla e non spegne niente. Le correzioni arrivano dal collaudo in laboratorio, in particolare dall'elenco dei programmi «non classificati» del Controllo avvio.
