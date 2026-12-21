# Ferrum Machina (FM)

## M07 R4 - 14 dicembre 2026

Il proprietario ha chiesto il kit chiavetta (FM_Avvia/FM_Chiudi), la sua inclusione nella
build e una revisione completa del codice, con push diretto su main. Vedere docs/M07_R4.md.
Verifiche svolte su cross-build Linux (FPC 3.2.2 i386-win32, LCL Lazarus 3.0) e test console
Linux; build con lo stack approvato, test Windows e collaudi manuali restano al proprietario.

## Consolidamento corrente - 8 dicembre 2026

Il proprietario autorizza commit, integrazione di tutti i rami e push ordinario
su main, comprese le modifiche M07/R2. Questa autorizzazione supera i divieti
storici di commit/push/merge riportati sotto. Conservare cronologia e rami;
nessun force push. Main raccoglie M01-M07 R2; M08 e M00b non iniziate.
Resta obbligatorio il protocollo a basso consumo: nessun Computer Use,
interazione desktop, screenshot, avvio GUI o comando reale del catalogo nei test.
Build i386 e test console catalogo/FMP e PowerShell estesi superati.
Collaudi GUI, UAC reale, regressioni XP/USB e whoami manuale restano pendenti.

## Protocollo corrente — M07

Queste regole prevalgono sulle precedenti istruzioni di collaudo grafico:
- M06 approvata dal proprietario dopo l'esclusione dal TXT di coordinate/eventi di spostamento delle card; dati operativi JSON preservati. Autorizzati commit/integrazione/push ordinari M06, verifica remota e feature/m07-catalog-management. Nessun force push.
- Autorizzata M07: editor catalogo/procedure separato dal banco, pacchetti FMP offline, rischio booleano con lettura prudente legacy, backup/recupero. Nessun commit/push/merge M07; M08 e M00b non iniziate. Solo build e test console, nessun comando di catalogo avviato durante importazione o test.
- M07 R2 autorizzata per script PowerShell estesi e parser FM: -File UTF-8 BOM in distribuzione, protezioni e pulizia legate alla durata dell'interprete; Sysnative per PowerShell nativo da i386. Non aggirare policy; bloccare posizioni non proteggibili. Test soltanto console con avvio/UAC simulati. Vedere docs/M07_R2.md; nessun commit/push/merge, M08 non iniziata.
- M06 verificata su origin/main: f02ffea26dfacf95d855570d9bf5c86f11419d13; branch corrente feature/m07-catalog-management. Leggere docs/FMP_FORMAT.md e docs/M07_REPORT.md. Una sola istanza modificante per catalogo; non cancellare journal incompleti senza recupero validato. Il TXT resta privo di coordinate/eventi di spostamento.
- M05 collaudata positivamente dal proprietario, eccetto whoami corretto in R2: relativo collaudo manuale ancora pendente. Autorizzati commit, integrazione e push ordinario M05 dopo build e test console mirato, poi feature/m06-export dal checkpoint remoto verificato. Nessun force push.
- Autorizzata soltanto M06: riepilogo TXT offline dallo stato in memoria, nella cartella del JSON, senza effetti su JSON/stati. Nessun commit/push/merge M06; non iniziare M07 o M00b. Le autorizzazioni M06 prevalgono sui divieti storici sotto.
- Checkpoint M05 verificato su origin/main: 7e5869738506960fa045efdecea794f704b8d5f0; branch corrente feature/m06-export. Leggere docs/M06_REPORT.md. Esportazione da snapshot senza FlushHistory/SavePending, riutilizzare la scrittura protetta, nessun evento/esito aggiunto per la sola esportazione.
- M04 approvata dal proprietario: autorizzati commit, integrazione e push ordinario su main, quindi feature/m05-execution dal checkpoint remoto verificato. Nessun force push o riscrittura della cronologia.
- Autorizzata soltanto M05: esecuzione nativa esplicita Windows, parametri, controlli e storico; riutilizzare ShellExecuteW approvata. Nessun commit/push/merge M05; M06 e M00b non iniziate. Nessuna esecuzione reale di comandi amministrativi o di manutenzione nei test; solo console mirate senza avviare terminali/GUI.
- Checkpoint M04 verificato su origin/main: 4d1923f2b910a1fe64faca77ca5b3aaadd75393a. Branch corrente feature/m05-execution, modifiche M05 per revisione. Leggere docs/M05_EXECUTION.md e docs/M05_REPORT.md. ShellExecuteW/open riutilizzata per l'avvio normale; ExW/runas solo per l'elevazione e relativo rifiuto. Mac bloccato fino a M00b; nessun esito assegnato automaticamente.
- Vietati Computer Use, interazione automatica con il desktop, simulazione di mouse/tastiera e acquisizione di screenshot.
- Non avviare GUI per collaudi, neppure tramite test automatici che mostrano finestre.
- Collaudi grafici e funzionali manuali esclusivamente al proprietario.
- Eseguire soltanto compilazione e test automatici rapidi e pertinenti senza GUI; evitare regressioni ridondanti ed evidenze/report eccessivi.
- M03 R2 collaudata e approvata dal proprietario: autorizzati commit, integrazione e push ordinario su main, preservando il checkpoint locale becd81b e senza riscrivere la cronologia.
- Autorizzazione storica M04, superata dalla M05 sopra: cataloghi JSON esterni, validazione, ricerca, compatibilità, procedure e importazione con snapshot indipendenti, inizialmente senza commit/push/merge.
- Checkpoint M03 R2 verificato su origin/main: 87f146caa4f9a2f423d19b775a78fe75bad88767 (include becd81b). Branch storico feature/m04-catalog; docs/M04_CATALOG.md e docs/M04_REPORT.md descrivono quella revisione. M04 ora approvata e consolidata come indicato sopra.
- Non ripetere i collaudi manuali M03 già registrati; documentare sinteticamente verifiche automatiche e limiti residui.

Leggere `docs/PROJECT_SPECIFICATION.md`, `docs/ROADMAP.md` e `docs/M00_REPORT.md` prima di intervenire.

- Nome definitivo: Ferrum Machina; abbreviazione FM.
- M00a R3 e stack Windows approvati dal proprietario per proseguire: BUG-001/002 risolti sul sistema di sviluppo. Regressioni R3 XP SP3 e USB FAT32/exFAT pendenti, avanzamento espressamente autorizzato. Dopo checkpoint M00a verificato su origin/main è autorizzata esclusivamente M01 su feature/m01-main-menu. M02 e M00b vietate; PowerPC escluso.
- Applicazione portable, offline, italiana, senza AI, API, rete, server, account, database, telemetria o installazioni sul cliente.
- Dati operativi esclusivamente nella cartella di distribuzione. Nessun fallback in AppData, home o directory temporanee esterne.
- Il tecnico decide: esecuzione solo esplicita, stato assegnato manualmente. Il prototipo permette soltanto `ver` e `sw_vers`.
- Mantenere Object Pascal, Free Pascal e Lazarus LCL come stack candidato; niente sostituzioni autonome con altri framework.
- Monolite semplice con separazione logica tra GUI, lavorazioni, catalogo, esecuzione e persistenza. Niente infrastruttura speculativa.
- Retrocompatibilità come obiettivo, mai come dichiarazione senza collaudo: distinguere build, avvio e funzionalità per ogni OS/architettura/toolchain.
- Stack approvato: Lazarus 4.8 Win32/FPC 3.2.2 i386/LCL Win32, installazione esistente C:/Lazarus. Nessun altro software, hypervisor o immagine Windows autorizzato. Non modificare globalmente PATH, policy PowerShell o protezioni. Autorizzati commit e push ordinari su main soltanto per consolidare M00a R3, senza riscrivere la cronologia. Modifiche M01 senza commit/push/merge per revisione.
- Non cancellare contenuti preesistenti. Documentare limiti, test realmente svolti e blocker; non presentare una revisione statica come test runtime.
- Dipendenze runtime da installare vietate. Tool di sviluppo consentiti previa autorizzazione all’installazione.
- Il prototipo tecnico non rappresenta il menu reale. Per M01 il proprietario ha autorizzato esplicitamente la descrizione testuale come riferimento anche senza wireframe originale.
- Persistenza M00a: validare il nuovo JSON e il principale prima di aggiornare `.bak`. Mai sovrascrivere un backup valido con JSON corrotto. Recupero solo previa conferma; temporanei residui segnalati.
- M00a richiede prove su XP SP3 x86 e USB reali FAT32/exFAT. Quando manca l'hardware, registrare "in attesa di collaudo manuale". Non dichiarare completamento anticipato.
- M00b: bundle `.app`, dati fuori dal bundle firmato e directory di distribuzione esterna. Il codice/script macOS ereditato da M00 resta sperimentale, non approvato. Non eseguirlo in M00a.
- Nessuna formattazione di supporti, installazione di hypervisor o immagini Windows autorizzata. Non disattivare protezioni per collaudare.
- Collaudo del proprietario: XP SP3 x86 essenziale, USB FAT32/exFAT e offline OK sulla build precedente. CMD escluso dagli OK; non estendere i risultati alle modifiche R2 senza regressione. BUG-002 resta aperto finché il risultato non è leggibile automaticamente.
- M00a R3 autorizza temporaneamente `echo FERRUM MACHINA TEST OK & ver` per il collaudo del terminale. Avvio dal pulsante con ShellExecuteW/open confermato visivamente dal proprietario su Windows 11; regressione R3 su XP ancora necessaria. Non dedurre il successo dal codice restituito dalla shell.
- M01: usare la descrizione testuale autorizzata; originali eventualmente aggiunti dal proprietario in docs/wireframes. Menu verticale compatto con soli titolo centrato, NUOVA/CARICA grandi e uguali, spazio libero, EXIT piccolo in basso a destra, versione/autore in basso a sinistra. Prototipo tecnico separato e preservato.
- Identità M01 centralizzata: Ferrum Machina (FM), versione 0.1.0, autore provvisorio Nicco. Eseguibile FerrumMachina.exe. NUOVA/CARICA solo messaggi temporanei M02; EXIT chiude.
- Non modificare ShellExecuteW approvata o persistenza JSON. Non confondere approvazione progettuale con superamento di tutti i collaudi.

## Autorizzazione successiva M01/M02

Il proprietario ha verificato e approvato M01 e autorizza commit, integrazione e
push ordinario su main per consolidarla. Dopo verifica remota creare
feature/m02-work-management. Autorizzata solo M02: nuova/carica, validazione,
JSON con backup in Lavorazioni, schermata temporanea descrizione/note con
autosalvataggio. Riutilizzare la persistenza M00a senza riscriverla inutilmente.
M02 senza commit/push/merge; M03 e M00b non iniziate. Questa autorizzazione
sostituisce i precedenti divieti relativi a M02 e al consolidamento M01.

## Stato operativo M02

M01 consolidata e verificata su origin/main al checkpoint
7ba3a052c102d04782d7ee0e1975d0a865aadcf1. Branch attuale M02:
feature/m02-work-management. Leggere docs/M02_REPORT.md e docs/M02_SCHEMA.md.
M02 implementata per revisione, nessun commit/push/merge M02 autorizzato.
NUOVA/CARICA ora operativi; i messaggi temporanei M01 sono storici.
M03 e M00b non iniziate. M00a tecnico e ShellExecuteW approvata preservati.

## Autorizzazione M02/M03 (prevale sui divieti precedenti)

M02 collaudata e approvata dal proprietario: autorizzati commit, integrazione
e push ordinario su main, quindi feature/m03-workspace dal checkpoint verificato.
M03 autorizzata anche su descrizione testuale senza originali: banco, card,
trascinamento, collisioni, note/stati, demo, importazione/rimozione e persistenza.
M03 senza commit/push/merge; M04 e M00b non iniziate. Preservare ShellExecuteW
approvata; esecuzione generica, catalogo reale ed esportazione definitiva esclusi.
