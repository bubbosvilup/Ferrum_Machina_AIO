# Ferrum Machina BloatDB

Database pubblico di bloatware per **FM Debloat Modern** (Windows 10/11). Contiene solo dati JSON e documentazione: nessun codice eseguito sui PC, nessun token, nessun dato cliente.

- [Contratto dati (schema 2)](SCHEMA.md) · [Schema JSON](schema.json) · [Database aggregato](database.json)
- [Regole di manutenzione](AGENTS.md) · [Cronologia](CHANGELOG.md)

## Contenuto

| File | Contenuto |
|---|---|
| `Database/Universal.json` | Promozioni e giochi di terze parti, antivirus in prova, PUP/bundleware, Office/OneDrive/Teams |
| `Database/Windows10.json` | App Microsoft opzionali nate con Windows 10 (valide anche su 11 aggiornati) |
| `Database/Windows11.json` | App Microsoft introdotte con Windows 11 o distribuite di recente |
| `Database/OEM/*.json` | Software dei produttori: HP, Dell, Lenovo, ASUS, Acer, MSI, Samsung, Toshiba/Dynabook, Fujitsu, Huawei, LG, Razer, GIGABYTE/AORUS, Microsoft Surface, componenti Intel/Realtek/Dolby/Dirac |
| `Database/Models/` | Regole per famiglie e modelli specifici (vuoto: da popolare con evidenze) |

## Aggiornare il database

```
python3 tools/build.py --version 0.3.0
```

Valida ogni file (schema, chiavi duplicate, identità uniche, prefissi, ambiti, fonti), aggiorna la versione e rigenera `database.json`. `--check` verifica senza scrivere. Il client scarica `BloatDB/database.json` dal `main` di Ferrum_Machina_AIO e usa la nuova versione appena il commit è su `main`; per aggiornare anche la copia incorporata nel pacchetto FMP vedere [Arsenal/tools/debloat](../Arsenal/tools/debloat).

## Fonti

Gli identificativi provengono da documentazione Microsoft e dei produttori, dai progetti pubblici [Win11Debloat](https://github.com/Raphire/Win11Debloat) (MIT), [RemoveBloat di Andrew Taylor](https://github.com/andrew-s-taylor/public), [BRU](https://github.com/arcadesdude/BRU), [Windows10Debloater](https://github.com/Sycnex/Windows10Debloater) e [Debloat-Windows-10](https://github.com/W4RH4WK/Debloat-Windows-10), e dai criteri PUA di Microsoft Defender. Da questi progetti sono stati ripresi solo i nomi dei pacchetti, non il codice. Classificazioni, motivazioni e avvertenze sono di Ferrum Machina. Ogni voce riporta le proprie fonti.

Stato: identità ricavate dalla ricerca, non ancora verificate su PC reali. Le voci con identità errate non abbinano nulla e non causano rimozioni. Le correzioni arrivano dal collaudo in laboratorio, in particolare dall'elenco «non classificati» (tasto U) del Debloat.
