# JSON lavorazione — schema 1

Percorso: `Lavorazioni/NUMERO.json`, relativo alla directory dell'eseguibile.
Il numero è una stringa, con zeri iniziali preservati. La famiglia OS descrive
il dispositivo e non certifica la compatibilità di Ferrum Machina.

| Campo | Tipo e significato |
|---|---|
| schema | Numero 1; versioni diverse rifiutate, nessuna migrazione automatica |
| app | Stringa `Ferrum Machina` |
| document_type | Stringa `work_order`, distingue le lavorazioni dal prototipo M00a |
| number | Identificativo obbligatorio, coincidente con il nome del JSON senza estensione |
| device | `Fisso` oppure `Notebook` |
| os_family | `Windows` oppure `Mac` |
| os_version | Versione Windows dell'elenco; per Mac anche versione manuale non vuota |
| created_at | Data/ora locale di creazione, `YYYY-MM-DDTHH:MM:SS`, senza indicazione UTC |
| modified_at | Data/ora locale dell'ultimo salvataggio con modifiche |
| description | Stringa UTF-8, inizialmente vuota |
| notes | Stringa UTF-8, inizialmente vuota |
| history | Array, inizialmente vuoto |
| procedures | Array, inizialmente vuoto |
| cards | Array, inizialmente vuoto; nessun comando eseguito dal caricamento |
| checkpoint | Oggetto, inizialmente vuoto; riservato allo stato futuro |

Tutti i campi sono obbligatori. Le collezioni sono riservate alle milestone
successive: M02 ne controlla il tipo e le conserva senza interpretarne il
contenuto. Campi aggiuntivi dello schema 1 sono conservati. Caricare o chiudere
senza modifiche non riscrive il JSON né aggiorna le date. Solo descrizione,
note e modified_at cambiano quando il tecnico modifica i campi corrispondenti.

## File e protezione

Limite 1 MiB per documento UTF-8. Numero massimo 80 caratteri, senza spazi
iniziali/finali, punti finali, caratteri di controllo, caratteri non validi
Windows/macOS, nomi riservati o separatori di percorso. Percorso JSON massimo
240 caratteri UTF-16 per mantenere margine per `.bak.tmp` sul target legacy.
Non vengono corretti o normalizzati silenziosamente gli identificativi.

La creazione non sostituisce file esistenti: il backup iniziale viene creato
senza sostituzione, poi il principale viene pubblicato senza sostituzione.
Un principale mancante con backup/temporanei esistenti richiede verifica o
recupero, mai una nuova creazione sullo stesso numero.

Per un aggiornamento si validano nuovo documento e principale letto dal disco.
Se il principale differisce dalla copia caricata, si rifiuta la sovrascrittura.
Il contenuto precedente valido viene scritto in `.json.bak`, poi il nuovo
principale viene pubblicato tramite il meccanismo M00a: temporaneo nella stessa
directory, flush, validazione rileggendo il temporaneo e MoveFileExW.
Nessun backup valido viene aggiornato leggendo un principale corrotto.
Temporanei residui provocano un errore esplicito, non una cancellazione automatica.

Il recupero valida `.json.bak` e lo copia nel principale soltanto dopo conferma
GUI. Non cambia backup, campi o date. Non viene conservata automaticamente una
seconda copia del file corrotto: il dialogo informa del ripristino nel principale.

CARICA accetta solo JSON nella cartella Lavorazioni della distribuzione:
file esterni vanno copiati esplicitamente dal tecnico in tale cartella.
Collegamenti/reparse point nella cartella Lavorazioni e nei file coinvolti
sono rifiutati per evitare scritture attraverso collegamenti fuori destinazione.

Una sola istanza scrivente per cartella. Il controllo della copia caricata
riduce i conflitti, non è un protocollo transazionale tra processi. Backup,
flush e sostituzione non costituiscono garanzia contro guasti di alimentazione
o rimozione del supporto, soprattutto su FAT32/exFAT.

[Esempio effettivamente generato e riaperto](evidence/m02-example-00010482.json),
con soli dati sintetici. Le stringhe descrizione/note dell'esempio sono state
inserite nell'applicazione dall'agente; non sono dati di un cliente.
