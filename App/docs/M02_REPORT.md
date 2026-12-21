# Ferrum Machina — M02

## Checkpoint e ambito

Il proprietario ha verificato e approvato M01. Build e regressioni disponibili
sono state rieseguite prima del consolidamento; working tree ispezionato,
controllo artefatti/credenziali/dati cliente e `git diff --cached --check`
superati dopo normalizzazione dei terminatori dei log M01.

Commit M01: **7ba3a052c102d04782d7ee0e1975d0a865aadcf1**,
`feat: implement Ferrum Machina main menu`. Integrazione fast-forward in main,
push ordinario riuscito; `git ls-remote origin refs/heads/main` ha confermato
lo stesso hash. Nessuna riscrittura della cronologia. Un successivo fetch ha
riconfermato il checkpoint prima di creare `feature/m02-work-management`.

M02 è implementata su quel branch e lasciata senza commit, push o merge per
revisione. M03 e M00b non iniziate. Regressioni R3 XP/USB pendenti e non bloccanti
per autorizzazione del proprietario.

## Funzionamento

NUOVA apre una finestra compatta con numero, Fisso/Notebook, Windows/Mac e
versione coerente con la famiglia. Tutti i campi sono obbligatori, nessuna
selezione OS/dispositivo preimpostata. L'elenco Mac comprende le versioni
richieste fino a Tahoe 26 e Altra versione con campo manuale condizionale.
Cambiare famiglia azzera versione e testo manuale. Gli elenchi descrivono il
dispositivo oggetto della lavorazione, non il supporto runtime di FM.

Gli identificativi restano stringhe. Zeri iniziali e Unicode sono conservati;
nomi riservati, caratteri non validi, traversal, percorsi assoluti e percorsi
troppo lunghi vengono rifiutati. Un duplicato non viene sovrascritto: il
dialogo propone di caricare l'esistente oppure tornare al numero da modificare.

CARICA usa il dialogo nativo con filtro JSON e directory iniziale Lavorazioni,
creata se necessaria. Sono accettati soltanto file nella Lavorazioni della
distribuzione; per file esterni il tecnico deve copiarli esplicitamente lì.
Numero interno e nome file devono corrispondere. File mancanti, non leggibili,
corrotti, UTF-8 invalido e schemi incompatibili restituiscono errori espliciti.
Un backup valido viene proposto per recupero, soltanto dopo conferma.
Nessun comando contenuto nel JSON viene interpretato o eseguito.

La schermata temporanea mostra i dati identificativi, descrizione e note
modificabili, stato del salvataggio e Torna al menu. Autosalvataggio dopo
800 ms di pausa; salvataggio anche al ritorno e alla chiusura. Un errore
mantiene testo e stato non salvato nella finestra e impedisce la chiusura;
dopo aver corretto la causa si può riprovare tornando al menu o chiudendo.
Torna al menu riapre il menu; X della lavorazione termina l'applicazione dopo
un salvataggio riuscito. Le finestre M02 hanno una voce taskbar propria quando
il menu è nascosto, per poter ritrovare la finestra attiva.

La persistenza comune M00a è riutilizzata: piccola estensione con validatore
del contenuto e opzione di pubblicazione senza sostituzione. Il percorso
M00a mantiene i parametri predefiniti e le proprie verifiche. La logica di
backup M02 valida il principale prima di aggiornare il backup; legge e valida
anche il temporaneo prima della pubblicazione. [Schema e limiti](M02_SCHEMA.md).

`fm_main.pas`, `fm_platform.pas` e progetto/prototipo M00a sono invariati;
ShellExecuteW approvata non modificata. Distribuzioni M00a R3 e M01 precedenti
preservate. Non si dichiara che il prototipo ricompilato con l'estensione
condivisa abbia lo stesso hash del vecchio eseguibile.

## Verifiche svolte dall'agente su Windows 11

| Prova | Risultato |
|---|---|
| Build i386 di applicazione, prototipo e test | Superata |
| Creazione, directory corretta, backup iniziale, ricaricamento | Superata, test storage e clic reale NUOVA |
| Unicode, zeri iniziali, stato iniziale vuoto, timestamp | Superata |
| Identificativi non validi, nomi riservati e traversal | Superata |
| Protezione duplicati e creazione senza sostituzione | Superata nel test storage |
| Corruzione, schema futuro, UTF-8 invalido, nome discordante | Superata |
| Principale mancante, backup valido/invalido, recupero | Superata nel test storage |
| File non leggibile per lock esclusivo | Superata nel test storage |
| Errori di sostituzione, temporanei residui, conflitto con modifica esterna e riprova | Superata |
| Directory Lavorazioni non scrivibile (ACL di cartella sintetica) | Errore esplicito, nessun principale creato; ACL ripristinata |
| Percorsi con spazi e Unicode | Superata in cartelle dedicate con città Ω |
| Cambio OS, elenchi/versione manuale, Annulla senza creazione | Superata nel test LCL; Annulla anche osservata dalla GUI |
| Autosalvataggio Unicode, chiusura/riapertura, campi non modificati | Superata nel test LCL e nella GUI reale |
| Torna al menu con modifiche ancora da salvare | Superata con test modale e nella GUI corretta |
| Dialogo nativo CARICA, filtro e directory iniziale, annullamento | Verificata nella GUI reale |
| Recupero confermato dalla GUI | Principale ripristinato identico al backup |
| Errore durante autosalvataggio e tentativo di chiusura | Avviso osservato, finestra e testo conservati; riprova salvata |
| Chiusura X della lavorazione | Processo terminato |
| Regressioni M00a persistenza/layout e M01 layout | Superate |

Queste sono verifiche dell'agente, non nuovi collaudi del proprietario.
La prova GUI usa una copia identica per hash della portable in una cartella
build con spazi/Unicode, con soli dati sintetici. Nessun dato di prova è
precaricato nella distribuzione M02 consegnata.

Durante il collaudo sono stati corretti tre difetti: testo iniziale del campo
Numero impostato da Name in LCL (ora svuotato esplicitamente); pannelli con
larghezza iniziale implicita che spostavano i controlli ancorati fuori margine
(ora limiti espliciti e test dei contenitori); azzeramento anticipato del flag
Torna al menu prima della CloseQuery modale (ora aggiornato soltanto quando
la chiusura è negata, con regressione ShowModal dedicata).

Log: [build](evidence/m02-build.log), [test M02](evidence/m02-jobs-tests.log),
[ACL](evidence/m02-write-denied.log), [M00a storage](evidence/m02-m00-storage.log),
[M00a layout](evidence/m02-m00-layout.log), [M01](evidence/m02-m01-menu.log).
Warning noto MainFormOnTaskBar non portabile nei programmi GUI Windows; nessun
errore di compilazione. Compilatore passato esplicitamente a lazbuild, senza
modifica del PATH globale; diagnostica fppkg senza fpc nel PATH non bloccante.

## Eseguibile e PE

Portable: **C:\Users\be_fr\ITHelper\dist\Ferrum Machina M02\FerrumMachina.exe**.
Dimensione **1.998.848 byte**, SHA-256
`E43878B366F70A87E15D99E6A7E253CA6E457FBCD2EDA675B6D66167F78414C5`.
Versione applicazione 0.1.0, autore Nicco; eseguibile non firmato.
Distribuzione con eseguibile, LEGGIMI.txt e SHA256.txt; Lavorazioni viene creata
quando necessaria, nessun runtime esterno allegato.

PE32 i386, Windows GUI 4.0, 449 import statici in nove DLL di Windows. Rispetto
a M01 si aggiungono API di file/directory, shell/COM e comdlg32.dll per il
dialogo nativo. Comdlg32 è una DLL del sistema operativo, non un runtime da
installare. Nessun import statico GetTickCount64/GetSystemWow64Directory.
[Import completi](evidence/m02-pe-imports.txt),
[architettura](evidence/m02-pe-architecture.txt),
[riepilogo e delta](evidence/m02-pe-summary.json).

Microsoft documenta [GetOpenFileNameW](https://learn.microsoft.com/en-us/windows/win32/api/commdlg/nf-commdlg-getopenfilenamew)
da Windows 2000 e [MoveFileExW](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-movefileexw)
per il percorso legacy. Per [FindFirstFileExW](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-findfirstfileexw),
FPC locale usa FindExInfoStandard su XP e flag aggiuntivi zero sul percorso
esaminato in rtl/win/sysutils.pp; le opzioni più recenti sono condizionate
dalla versione OS. Analisi statica/documentale, non certificazione runtime XP.

## File e revisione

Creati `src/fm_jobs.pas`, `src/fm_job_forms.pas`, progetti/test
`tests/fm_jobs_tests.*` e `tests/fm_job_forms_tests.*`, script test-jobs e
package-m02. Modificati fm_menu, fm_storage e script build. Aggiornati task
VS Code, README, ROADMAP, AGENTS, COMPATIBILITY e rinvio nel TEST_PLAN.
Documentazione nuova limitata a questo report, schema e LEGGIMI M02, con
evidenze e un esempio JSON sintetico effettivo.

[Screenshot Nuova](evidence/m02-new-job.jpg),
[screenshot lavorazione riaperta](evidence/m02-open-job.jpg),
[esempio JSON](evidence/m02-example-00010482.json).

Prima dell'approvazione il proprietario può ripetere: NUOVA/Annulla, creazione
di un numero con zeri iniziali, cambio OS e versione Mac manuale, duplicato,
modifica/riapertura, CARICA/Annulla, ritorno al menu e X. Prove M02 su XP SP3,
USB FAT32/exFAT e DPI/temi diversi pendenti; regressioni R3 ancora pendenti e
non bloccanti. Uso con un solo processo scrivente per cartella, massimo 1 MiB;
nessuna garanzia contro guasti di alimentazione. M03 e M00b non iniziate.

## Approvazione successiva

Il proprietario dichiara di avere collaudato e approvato M02 e autorizza commit,
integrazione e push su main, poi esclusivamente M03. Approvazione distinta dai
collaudi XP/USB pendenti. Il checkpoint verificato sar? registrato nel report M03.
