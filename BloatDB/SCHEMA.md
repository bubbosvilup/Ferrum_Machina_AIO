# BloatDB schema 2

UTF-8 JSON senza BOM, massimo 4 MiB, massimo 5000 voci. Radice: `format` = `ferrum-machina-bloatdb`, `schema` = 2, `version` (versione del contenuto, `X.Y.Z`), `entries`. Nessun campo extra, nessuna chiave JSON duplicata. Tipi, enumerazioni e limiti: [schema.json](schema.json).

Novità rispetto allo schema 1: `match.desktop_name_prefixes` (obbligatorio, anche vuoto) e vincolo formale famiglia/modello → produttore.

## Identificazione

ID globalmente univoci e stabili (`^[a-z0-9._-]{1,120}$`). Confronti case-insensitive dopo trim degli spazi esterni. Nessun regex, wildcard o comando proveniente dal database.

Da Debloat Modern 3.1 il client normalizza entrambi i lati prima del confronto desktop:
- **nomi:** rimuove ® ™ © e compatta gli spazi;
- **publisher:** rimuove inoltre punteggiatura (`. , "`) e forma societaria finale (Inc, LLC, Ltd, Corp, Co, GmbH, AG, PLC, S.A., S.r.l., S.p.A., s.r.o., B.V., Pte).

Un solo publisher per azienda è quindi sufficiente; elencare le varianti resta utile ai client precedenti.

- **AppX**: nome del pacchetto esatto (`Name` di `Get-AppxPackage` / `DisplayName` di `Get-AppxProvisionedPackage`), mai il PackageFullName versionato.
- **Desktop**: `DisplayName` esatto (`desktop_names`) **oppure** che inizia con un prefisso (`desktop_name_prefixes`, minimo 5 caratteri), **e** `Publisher` esatto in `publishers`. Il publisher è sempre obbligatorio: un prefisso senza publisher non esiste.
- I prefissi servono solo per prodotti con nome variabile (lingua, versione, edizione: `Microsoft 365 - it-it`, `Norton 360 …`, `WildTangent Games App (…)`). Prefissi che coincidono con il nome di un produttore (`HP`, `Dell`, `Microsoft`…) sono vietati.
- Ogni identità (AppX, coppia nome/publisher, coppia prefisso/publisher) appare in una sola voce. Le combinazioni nome × publisher di una voce devono essere tutte sicure; altrimenti separare le voci.

## Ambito

`os_versions` obbligatorio (`10`/`11`). `manufacturers`, `families`, `models`: array vuoto = nessun vincolo; altrimenti almeno un valore deve corrispondere. Dimensioni in AND. Famiglia/modello richiedono un produttore esplicito; produttore, famiglia o modello sconosciuti non soddisfano vincoli specifici.

Produttori normalizzati dal client: `HP`, `ASUS`, `Lenovo`, `Dell`, `Acer`, `MSI`, `Samsung`, `LG`, `Microsoft`, `Huawei`, `Toshiba`, `Fujitsu`, `Other`. Modello: `Win32_ComputerSystem.Model` e `Win32_ComputerSystemProduct.Version` (nome commerciale Lenovo). Famiglia: `Win32_ComputerSystem.SystemFamily`.

Le voci OEM sono organizzate per produttore nei file `Database/OEM/`, ma di norma **non** restringono `manufacturers`: l'identità è già ancorata al publisher esatto, e così il software viene riconosciuto anche su PC con produttore non identificato o assemblati. Restringere l'ambito solo quando la stessa identità ha significati diversi su macchine diverse.

## Classificazione

| category | Significato | Preselezione |
|---|---|---|
| `promotion` | Promozioni, registrazioni, giochi e app sponsorizzate, PUP | ammessa |
| `optional_app` | App opzionali (Microsoft o terze parti) | ammessa |
| `oem_utility` | Utility del produttore non legate all'hardware, telemetria | mai |
| `security_trial` | Antivirus e suite di sicurezza (in prova o no) | mai |
| `windows_integration` | Componenti integrati in Windows (Widget, Copilot, Collegamento al telefono) | mai |
| `hardware_utility` | Tasti funzione, audio, energia, ventole, display, penna, aggiornamento driver | mai |

`recommended` è solo un suggerimento: il client decide localmente e chiede conferma. `reason` spiega cosa è e perché si propone; `warning` descrive effetti collaterali e casi in cui non rimuovere. In caso di voci sovrapposte: un solo candidato, categoria più restrittiva, avvisi uniti, preselezione solo se tutte la consentono.

## Protezioni del client

Il client mantiene protezioni locali che prevalgono sempre (driver, firmware, runtime, .NET, WebView2, Defender, Store, framework AppX, pacchetti di sistema, `NoRemove`, componenti di ripristino). Una voce del database non può renderli rimovibili.

## Distribuzione

Il client scarica esclusivamente `database.json` dal percorso HTTPS fisso, senza token, con timeout e limite dimensionale, senza inviare dati. Valida l'intero contenuto e usa la copia incorporata se il download fallisce, il contenuto non è valido o è più vecchio della copia incorporata. Le fonti sono riferimenti documentali, mai endpoint interrogati durante la scansione. Nessun campo viene usato per costruire comandi: la disinstallazione usa solo i dati registrati localmente.

## Manutenzione

I file sotto `Database/` hanno la stessa radice e la stessa versione; `database.json` è l'unione ordinata per id. Usare sempre `python3 tools/build.py` (validazione completa + aggregato) e pubblicare sorgenti e aggregato nello stesso commit. Le evidenze di un modello non provano che tutte le macchine di quel modello abbiano le stesse app.
