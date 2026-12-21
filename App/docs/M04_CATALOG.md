# Cataloghi M04 — schema 1

Riferimento funzionale: PROJECT_SPECIFICATION.md, §4.4, §4.7. Nessuna riscrittura delle specifiche.
File UTF-8 (BOM facoltativo), massimo 1 MiB ciascuno, in `Catalogo` accanto all'eseguibile:
`windows.json`, `macos.json`, `procedure.json`. Riletti ad ogni apertura di una lavorazione;
gli aggiornamenti non richiedono ricompilazione. Nessun fallback ai dati DEMO o alla rete.

Radice comandi: `{"schema":1,"commands":[...]}`; radice procedure:
`{"schema":1,"procedures":[...]}`. Campi obbligatori dei comandi:

| Campo | Tipo / significato |
|---|---|
| id | Stringa stabile, 1–120 caratteri tra a-z, 0-9, punto, trattino e underscore; univoca nei tre file |
| title, description, command | Stringhe non vuote; `command` conserva le righe con `\n` |
| category | diagnostic, repair, optimization, cleanup, configuration, critical; palette M03 invariata |
| terminal | cmd o powershell per Windows; terminal per Mac |
| os_family | Windows nel file windows.json; Mac in macos.json |
| os_versions | Array non vuoto di versioni esplicite; confronto esatto senza distinzione di maiuscole, spazi esterni ignorati |
| prerequisites | Array di stringhe, anche vuoto; prerequisiti dichiarati, non eseguiti né rilevati automaticamente |
| requires_admin, requires_internet | Booleani |
| risk | low, medium, high, critical |
| keywords, symptoms | Array di stringhe, anche vuoti, inclusi nella ricerca |
| parameters | Array, anche vuoto, di oggetti con name, description, required (booleano), default (stringa) |
| sources | Facoltativo: array non vuoto di URL documentali; presente nelle voci iniziali |

Parametri: nomi con lo stesso formato degli ID, univoci nel comando. I segnaposto
`{{nome}}` devono riferirsi a parametri dichiarati. Rimangono letterali nelle card:
nessuna sostituzione o adattamento di percorsi in M04. Esegui resta disabilitato.

Procedure: `id`, `name`, `description`, `os_family`, `os_versions`, `command_ids`
(array non vuoto di ID in ordine, eventualmente ripetuti previa conferma duplicati).
Le versioni Windows della lavorazione sono XP, Vista, 7, 8, 8.1, 10, 11;
per Mac usare l'etichetta della lavorazione, ad esempio `Snow Leopard 10.6` o `Ventura 13`.
Non sono supportati intervalli o wildcard: una versione non elencata è disabilitata
con spiegazione. La compatibilità riguarda l'OS della lavorazione, non l'host FM;
disponibilità dell'interprete e prerequisiti non certificati da M04.

Caricamento: un file mancante, corrotto, con campi/tipi errati o ID duplicati viene
segnalato ed escluso interamente; gli altri file validi restano utilizzabili.
Ordine di validazione: Windows, Mac, procedure; un duplicato tra file esclude il
file successivo. Riferimenti a comandi mancanti o di altra famiglia sono segnalati;
la procedura rimane consultabile e all'importazione si segnalano e saltano i comandi
mancanti/incompatibili. Nessuna lavorazione viene riscritta per questi errori.

Ricerca: sottostringa locale in titolo, comando, descrizione, keywords e symptoms;
confronto Unicode senza distinzione di maiuscole, solo famiglia selezionata.
Le righe incompatibili sono grigie, selezionabili per leggere il motivo, con importazione disabilitata.

Importazione: copie indipendenti di tutti i dati del comando e della procedura,
ID istanza nuovi, posizionamento M03, stato iniziale manuale pending e note vuote.
La procedura salva anche gli ID ordinati delle istanze effettivamente importate.
Lavorazioni schema 1 M02/M03 e card DEMO già presenti restano leggibili senza
ricollegamento al catalogo. Comandi personalizzati, note, esiti, compact, coordinate
e storico non vengono aggiornati dal catalogo.

## Insieme iniziale e fonti consultate l'8 dicembre 2026

Copertura prudente, documentale: non un collaudo runtime di FM o dei comandi.

| ID | Versioni ammesse iniziali | Fonte |
|---|---|---|
| win-ver | XP, 10, 11 | [Windows XP in a Nutshell](https://www.oreilly.com/library/view/windows-xp-in/0596002491/re326.html), [Microsoft ver](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/ver) |
| win-whoami | 10, 11 | [Microsoft whoami](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/whoami) |
| mac-sw-vers | Snow Leopard 10.6, Ventura 13 | [Man page OS X 10.6](https://www.manpagez.com/man/1/sw_vers/), [University of Michigan, esempio 13.2.1](https://teamdynamix.umich.edu/TDClient/47/LSAPortal/KB/Article/1484/Getting-macOS-version-and-system-details-from-the-command-line) |
| mac-kernel | Snow Leopard 10.6 | [Man page uname OS X 10.6](https://www.manpagez.com/man/1/uname/osx-10.6.php) |

Tutte le voci sono informative, senza amministratore, Internet o modifiche al sistema.
Procedure `std-win-info` (ver, whoami) e `std-mac-info` (sw_vers, uname multilinea).
Su XP la prima importa solo ver; su Ventura la seconda importa solo sw_vers,
segnalando la compatibilità non documentata delle altre voci. Nessun Tagliando PC completo.
