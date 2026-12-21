# Ferrum Machina Package — FMP schema 1

Formato di scambio **JSON UTF-8**, estensione `.fmp` oppure `.json`. Nessuna compressione,
firma eseguibile o connessione esterna. BOM UTF-8 facoltativo in lettura; massimo 4 MiB.
Il contenuto è descrittivo: importare, validare o visualizzare un pacchetto non esegue comandi.

M07 R2: nessun cambiamento allo schema. Gli script PowerShell estesi rimangono nel
campo command e FM genera automaticamente il file .ps1 protetto all'esecuzione.
Le normali graffe PowerShell non sono segnaposto: solo i token esatti `{{id}}`
conformi al formato degli ID usano la sintassi FM riservata. Per modalità file,
codifica, filesystem supportati e pulizia vedere [M07_R2.md](../App/docs/M07_R2.md).
Richiede FM M07 o successiva; non è il JSON di una lavorazione né un catalogo grezzo.

## Struttura obbligatoria

```json
{
  "format": "ferrum-machina-package",
  "schema": 1,
  "name": "Informazioni Windows",
  "version": "1.0",
  "commands": [],
  "procedures": []
}
```

`name` e `version` sono stringhe non vuote; `version` identifica il contenuto del pacchetto,
non lo schema. `schema` è il numero 1. Entrambi gli array sono obbligatori, anche se vuoti.
Sono ammessi comando singolo, raccolta, procedure con riferimenti al catalogo già installato,
oppure pacchetti autosufficienti. Per distribuire una procedura su un catalogo pulito,
includere ogni comando referenziato. Gli ID sono univoci nell'intero pacchetto, anche tra tipi.

## Comando

Campi obbligatori, salvo `sources`:

| Campo | Tipo e vincoli |
|---|---|
| id | Stringa stabile di 1–120 caratteri; regex `^[a-z0-9._-]{1,120}$`. Non cambiarla per aggiornare lo stesso comando. |
| title | Stringa non vuota, titolo leggibile. |
| description | Stringa non vuota, spiegazione del funzionamento. |
| category | Uno tra diagnostic, repair, optimization, cleanup, configuration, critical; palette FM esistente. |
| command | Stringa non vuota. Per righe multiple usare `\n` nel JSON. Non trasformare il testo in un array. |
| terminal | `cmd` o `powershell` per Windows; `terminal` per Mac. |
| os_family | Esattamente `Windows` o `Mac`. |
| os_versions | Array non vuoto di stringhe non vuote; versioni esplicite, senza wildcard/intervalli. |
| prerequisites | Array di stringhe non vuote, anche vuoto. |
| requires_admin | Booleano JSON `true`/`false`, non stringa. |
| requires_internet | Booleano JSON. Non attiva rilevamenti di rete di FM. |
| risk | Booleano JSON: `true` impone conferma preventiva del comando effettivo. |
| keywords | Array di parole/frasi non vuote, anche vuoto. |
| symptoms | Array di sintomi non vuoti, anche vuoto. |
| parameters | Array di oggetti parametro, anche vuoto. |
| sources | Facoltativo: array **non vuoto** di stringhe documentali. Se non ci sono fonti, omettere il campo. |

Non aggiungere campi di lavorazione (`instance_id`, note cliente, esiti, coordinate,
storico, comandi risolti o personalizzati). I campi extra a livello radice/comando/procedura
sono rifiutati, per evitare scambi di strutture incompatibili o dati operativi.

Retrocompatibilità in lettura: `risk: "low"` diventa false; `"medium"`, `"high"`,
`"critical"` diventano true. Non utilizzare valori legacy nei nuovi pacchetti.
I cataloghi salvati dall'editor e i pacchetti esportati dalla GUI usano booleani.
I comandi modificati dal tecnico richiedono comunque conferma, anche con risk=false.

### Versioni, prerequisiti e parametri

Windows: usare le etichette della lavorazione: `XP`, `Vista`, `7`, `8`, `8.1`, `10`, `11`.
Mac: usare l'etichetta completa, ad esempio `Snow Leopard 10.6`, `Ventura 13` o una
versione personalizzata esplicita. Il confronto delle versioni ignora maiuscole e spazi
esterni. Non elencare versioni senza verifica documentale. Una dichiarazione nel pacchetto
non è un collaudo di compatibilità runtime di FM; esecuzione Mac bloccata fino a M00b.

Oggetto parametro obbligatorio per ciascuna voce di `parameters`:

```json
{"name":"app_dir","description":"Directory FM corrente","required":true,"default":""}
```

Il nome ha lo stesso formato degli ID ed è univoco nel comando. `description` non vuota,
`required` booleano, `default` stringa anche vuota. Ogni `{{nome}}` nel **comando** deve
avere una definizione. Collocare i segnaposto fuori dalle virgolette: FM applica il quoting.
I valori obbligatori non risolti richiedono il tecnico e bloccano l'avvio fino alla soluzione.

Prerequisiti rilevabili: `interpreter`, `file:percorso`, `directory:percorso`.
Esempio JSON: `"file:{{system_dir}}\\whoami.exe"`. I parametri nativi system_drive,
windows_dir, system_dir, temp_dir e app_dir possono comparire solo nei prerequisiti,
senza dichiarazione in parameters. Il profilo cliente non viene scelto automaticamente:
user_profile richiede un valore esplicitamente confermato. I prerequisiti testuali liberi
restano non verificati automaticamente e richiedono conferma. Valgono i limiti M05
su codifica legacy, caratteri dei parametri CMD, policy e percorsi UNC.

## Procedura standard

```json
{
  "id": "std-win-info",
  "name": "Verifica informativa Windows",
  "description": "Versione e account corrente, senza esecuzione automatica.",
  "os_family": "Windows",
  "os_versions": ["XP", "10", "11"],
  "command_ids": ["win-ver", "win-whoami"]
}
```

Tutti i campi sono obbligatori, le stringhe non vuote, gli array non vuoti. `command_ids`
contiene ID ordinati, non copie o indici dei comandi. Gli ID devono esistere nel risultato
finale (pacchetto più catalogo), avere la stessa famiglia e almeno una versione compatibile
con la procedura. Le versioni possono essere parzialmente coperte: il banco mantiene il
comportamento M04 e segnala/salta i comandi incompatibili con la lavorazione specifica.
Ripetere un ID nella playlist è consentito, con conferma nell'editor. Non si esegue mai
automaticamente la sequenza.

## Duplicati, conflitti e pubblicazione

- L'ID identifica l'elemento: titolo uguale con ID diverso non provoca sovrascrittura.
- Identico: stessi campi/valori, ignorando ordine delle chiavi JSON e normalizzando il rischio
  legacy. L'ordine negli array e il testo dei comandi restano significativi.
- Conflitto: stesso ID e contenuto diverso. Si può mantenere, aggiornare oppure esaminare
  ogni comando/procedura. Collisioni tra tipi diversi sono bloccate.
- La scelta viene applicata a una copia; **tutto** il risultato viene validato prima di salvare.
  Un riferimento mancante o incompatibile blocca l'intera importazione.
- L'esportazione di procedure aggiunge i comandi necessari una sola volta; il pacchetto
  esportato è autosufficiente. Non contiene dati delle lavorazioni o cronologia di esecuzione.

Cataloghi: Catalogo/windows.json, macos.json e procedure.json, schema 1, massimo 1 MiB
per file. Una sola istanza modificante per cartella. Backup `.bak` validati prima della
pubblicazione e copia di recupero `.fm-catalog-transaction.json` con le tre versioni precedenti.
In caso di errore si tenta il rollback; se incompleto, i lettori bloccano il catalogo e
CATALOGO propone il recupero esplicito. Un catalogo corrotto non viene salvato sopra un
backup valido. Nessuna atomicità assoluta su più file o garanzia su interruzioni di corrente.
I contenuti nuovi diventano disponibili alla successiva apertura di una lavorazione;
le card esistenti conservano i propri snapshot.

## Esempi completi validi

- [Un comando](../App/docs/examples/M07_comando.fmp).
- [Raccolta di due comandi](../App/docs/examples/M07_raccolta.fmp).
- [Procedura autosufficiente con entrambi i comandi](../App/docs/examples/M07_procedura_completa.fmp).

Per generare pacchetti con strumenti esterni, usare questa struttura completa, conservare
gli ID negli aggiornamenti e includere sempre tutti i campi obbligatori. Nessuna integrazione
di FM con tali strumenti è prevista o necessaria.
