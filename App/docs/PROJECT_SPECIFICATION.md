# Ferrum Machina — Project initialization & M00

## 1. Contesto

Stiamo sviluppando Ferrum Machina (nome definitivo, FM in breve), un'applicazione desktop portable per tecnici informatici, destinata alla manutenzione, diagnostica, riparazione e ottimizzazione dei computer.

La repository è già stata creata e aperta in Visual Studio Code.

L'applicazione deve essere semplice, leggera, affidabile e utilizzabile direttamente dalla chiavetta USB.

Non deve diventare una piattaforma gestionale o un assistente intelligente.

Principio fondamentale: il tecnico decide, il software fornisce gli strumenti.

## 2. Requisiti non negoziabili

- Funzionamento completamente offline.
- Nessuna intelligenza artificiale.
- Nessuna API esterna.
- Nessun server locale o remoto.
- Nessuna telemetria.
- Nessun account.
- Nessun database.
- Nessuna installazione sul dispositivo cliente.
- Nessuna dipendenza runtime da installare.
- Interfaccia e documentazione in italiano.
- Salvataggio dei dati nella cartella dell'applicazione.
- Compatibilità obiettivo con Windows XP, Vista, 7, 8, 8.1, 10 e 11.
- Compatibilità obiettivo con macOS legacy e moderno, Intel e Apple Silicon, con PowerPC escluso dal perimetro iniziale.
- Supporto alle architetture mediante build specifiche, senza pretendere un unico eseguibile universale.
- Nessuna dichiarazione di compatibilità senza verifica.

Le dipendenze necessarie esclusivamente alla compilazione sul computer di sviluppo sono consentite.

## 3. Stack candidato

- Free Pascal 3.2.2.
- Object Pascal.
- Lazarus 4.8 Win32 / LCL come candidato per M00a Windows.
- Compilazione mediante lazbuild.
- Visual Studio Code come ambiente di sviluppo.
- Backend Win32 per Windows.
- Backend Cocoa o Carbon per macOS, secondo compatibilità.
- JSON UTF-8 per la persistenza.
- TXT UTF-8 per le esportazioni.

Lo stack deve essere verificato prima di essere considerato definitivo.

Non sostituire autonomamente lo stack con Electron, Tauri, .NET moderno o altri framework che compromettono i requisiti legacy.

## 4. Specifiche funzionali definitive

### 4.1 Menu principale

Seguire il wireframe fornito dal proprietario del progetto.

Elementi:

- Titolo dell'applicazione nella parte superiore.
- Pulsante NUOVA.
- Pulsante CARICA.
- Pulsante EXIT in basso a destra.
- Versione e autore in basso a sinistra.

Non aggiungere dashboard, menu laterali o altre funzionalità.

### 4.2 Nuova lavorazione

Raccogliere esclusivamente:

- Numero identificativo della lavorazione, come stringa.
- Tipologia dispositivo: fisso o notebook.
- Famiglia del sistema operativo: Windows o Mac.
- Versione del sistema operativo.

Creare un file JSON identificato dal numero della lavorazione.

Prevedere gestione dei nomi non validi e protezione dalla sovrascrittura accidentale di lavorazioni esistenti.

### 4.3 Persistenza

Ogni lavorazione dispone di un file JSON nella sottocartella Lavorazioni, relativa alla cartella di distribuzione dell'applicazione.

Il JSON costituisce sia lo storico sia il checkpoint della lavorazione.

Conservare:

- Dati identificativi.
- Descrizione del problema.
- Cronologia e note generali modificabili.
- Procedure standard importate.
- Card presenti nell'area di lavoro.
- Comandi originali e personalizzati.
- Posizione delle card.
- Stati delle operazioni.
- Note individuali.
- Data e ora delle operazioni.
- Storico delle modifiche rilevanti.

Prevedere autosalvataggio e protezione contro scritture incomplete o corruzione.

Non salvare dati operativi in cartelle utente esterne alla directory dell'applicazione.

### 4.4 Area di lavorazione

Seguire il wireframe del proprietario.

Barra superiore:

- Breve descrizione del problema.
- Sezione espandibile e modificabile per cronologia e note generali.
- Ora attuale.
- Numero lavorazione.
- Dati essenziali del dispositivo e del sistema operativo.
- Pulsante di esportazione del riepilogo TXT.

Area centrale:

- Banco di lavoro digitale costituito da card comando indipendenti.
- Card liberamente trascinabili con aggancio a griglia.
- Area espandibile mediante scorrimento.
- Nessuna sovrapposizione delle card.
- Dimensioni standard delle card, senza ridimensionamento manuale.
- Salvataggio della posizione.

Area inferiore sinistra:

- Catalogo delle lavorazioni standard.
- Selezione e importazione di intere sequenze di comandi nell'area centrale.
- Posizionamento iniziale automatico e ordinato.
- Successivo riposizionamento manuale.

Area inferiore destra:

- Ricerca di comandi specifici.
- Ricerca per titolo, descrizione, sintomo e parole chiave.
- Importazione di singoli comandi nell'area centrale.

Richiedere conferma prima di importare duplicati.

Consentire la rimozione delle card previa conferma, con possibilità di annullare la rimozione.

La rimozione di una card già utilizzata non deve cancellare lo storico delle operazioni effettuate.

### 4.5 Card comando

Seguire il wireframe specifico.

Ogni card contiene:

- Titolo.
- Testo del comando, anche multilinea.
- Spiegazione di cosa fa il comando e come funziona.
- Indicazione del terminale appropriato.
- Indicazione dei privilegi richiesti.
- Pulsante Esegui.
- Pulsante Copia.
- Cerchio inferiore sinistro per espandere le note del tecnico.
- Freccia inferiore destra per espandere la selezione dell'esito.

Quattro stati:

1. Da eseguire.
2. Eseguito — OK.
3. Eseguito — Anomalia.
4. Saltato.

Gli stati vengono assegnati manualmente dal tecnico.

L'avvio di un comando non equivale al suo completamento o successo.

I comandi devono essere modificabili direttamente nella card.

### 4.6 Color coding

Utilizzare colori RGB fissi, indipendenti dal tema del sistema operativo.

Palette proposta:

- Azzurro: diagnostica.
- Viola: riparazione.
- Verde: ottimizzazione.
- Giallo: pulizia e debloating.
- Grigio: configurazione.
- Rosso scuro: operazioni critiche.

Garantire sempre contrasto e leggibilità del testo.

Il colore identifica la natura dell'operazione, non il suo esito.

Le categorie devono essere riconoscibili anche testualmente.

La mappatura cromatica potrà essere modificata in seguito dal proprietario.

### 4.7 Catalogo comandi

Il catalogo deve essere separato dalle lavorazioni e conservato in file JSON.

Deve poter essere aggiornato senza ricompilare l'applicazione.

Ogni comando deve avere:

- Identificativo univoco e stabile.
- Titolo.
- Descrizione.
- Comando o script.
- Categoria.
- Sistema operativo e versioni compatibili.
- Terminale richiesto.
- Prerequisiti.
- Privilegi amministrativi richiesti.
- Indicazione del rischio.
- Eventuale necessità di Internet.
- Parole chiave.
- Eventuali parametri sostituibili.

I comandi incompatibili devono essere visibili ma disabilitati.

Prevedere la possibilità futura di creare comandi personalizzati e lavorazioni standard personalizzate direttamente dall'applicazione.

### 4.8 Esecuzione dei comandi

Non sviluppare un terminale integrato.

Utilizzare i terminali nativi:

- CMD.
- Windows PowerShell, quando disponibile.
- Terminale macOS.

L'esecuzione deve essere sempre esplicitamente richiesta dal tecnico.

Aprire il terminale appropriato, eseguire il comando e mantenere visibile il risultato quando possibile.

Richiedere elevazione dei privilegi solo quando necessaria.

Windows XP non dispone del modello UAC introdotto con Vista: gestire le differenze tra piattaforme.

Su macOS rispettare i meccanismi di autorizzazione del sistema operativo.

Richiedere conferma esplicita per operazioni rischiose o distruttive.

Non acquisire automaticamente l'output del terminale nella prima versione.

Non eseguire automaticamente un'intera procedura standard.

### 4.9 Adattamento automatico dei comandi

Quando possibile, sostituire i parametri del comando con valori realmente rilevati sul dispositivo.

Esempi:

- Unità di sistema.
- Directory Windows.
- Directory temporanea.
- Profilo utente.
- Directory home.
- Percorsi dell'applicazione.
- Volume di avvio.

Utilizzare API native e informazioni locali.

Gestire correttamente spazi, caratteri speciali, Unicode e quoting specifico del terminale.

Non presumere che Windows sia sempre installato su C:.

Non presumere che il profilo dell'utente corrente sia necessariamente quello del cliente.

Non selezionare arbitrariamente dischi, partizioni o profili quando esistono più candidati.

Se un parametro necessario non può essere risolto con certezza, richiedere intervento manuale e impedire l'esecuzione fino alla risoluzione.

Non modificare silenziosamente i percorsi quando una lavorazione viene caricata su un'altra macchina.

Registrare il comando effettivamente utilizzato.

### 4.10 Esportazione TXT

Il pulsante di esportazione genera localmente un riepilogo testuale della lavorazione.

Il file viene salvato nella stessa cartella del JSON.

Nome indicativo: NUMERO_riepilogo.txt.

Sovrascrivere il riepilogo precedente a ogni esportazione riuscita.

Includere:

- Numero lavorazione.
- Dispositivo.
- Sistema operativo.
- Versione OS.
- Data e ora.
- Descrizione del problema.
- Procedure importate.
- Comandi effettivamente utilizzati.
- Stati ed esiti.
- Note individuali.
- Cronologia e note generali.
- Operazioni ancora da eseguire.
- Operazioni saltate.
- Eventuali anomalie documentate.

Il riepilogo sarà utilizzato manualmente dal tecnico per richiedere assistenza attraverso applicazioni esterne come ChatGPT.

Ferrum Machina non deve effettuare connessioni, caricamenti o integrazioni con tali servizi.

### 4.11 Prima lavorazione standard

Tagliando PC.

Obiettivi:

- Verifica della salute generale del dispositivo.
- Manutenzione e riparazione.
- Pulizia e debloating.
- Ottimizzazione delle prestazioni.

Le operazioni devono essere specifiche per versione del sistema operativo.

Il catalogo effettivo sarà costruito in una milestone successiva.

Non inventare adesso un catalogo completo.

## 5. Regole architetturali

Mantenere una struttura monolitica semplice.

Separare logicamente:

- Interfaccia grafica.
- Gestione lavorazioni.
- Catalogo.
- Esecuzione nativa dei comandi.
- Persistenza ed esportazione.

Non introdurre:

- Microservizi.
- Motori di workflow.
- Dependency injection complessa.
- Plugin engine.
- Sistemi di autenticazione.
- Processi permanenti in background.
- Comunicazioni di rete.
- Astrazioni speculative.
- Framework non indispensabili.

Le differenze tra sistemi operativi devono essere isolate nella misura strettamente necessaria.

## 6. Roadmap e verifica di fattibilità aggiornata

La revisione M00a seguente sostituisce roadmap, criteri di compatibilità e protocollo M00 iniziali; le specifiche funzionali dei paragrafi precedenti rimangono valide. M00a è esclusivamente Windows. M00b è solo documentazione nel task corrente. PowerPC è escluso dal perimetro iniziale.

# Ferrum Machina — Revisione M00 e implementazione M00a

La revisione progettuale ha evidenziato alcuni rischi tecnici aggiuntivi.

Le specifiche funzionali esistenti rimangono valide. Questo documento aggiorna esclusivamente la roadmap iniziale, i requisiti di compatibilità e il protocollo di collaudo.

## 1. Revisione della roadmap

Suddividere la verifica di fattibilità in:

- M00a: fattibilità Windows.
- M00b: fattibilità macOS.

M00a e M00b hanno criteri di completamento indipendenti.

Il completamento e l'approvazione di M00a permetteranno di avviare M01 per Windows, anche se M00b non è ancora completata.

M00b non deve essere dichiarata completata senza collaudo effettivo su macOS.

Escludere PowerPC dal perimetro iniziale. Eventuale supporto futuro sarà valutato separatamente.

## 2. Task corrente

Implementare esclusivamente M00a.

Autorizzo esplicitamente il download e l'installazione della toolchain necessaria sul computer di sviluppo.

Stack candidato:

- Lazarus 4.8 Win32.
- Free Pascal 3.2.2 i386.
- Lazarus LCL con backend Win32.
- Directory di installazione preferita: C:\Lazarus.

Fonte ufficiale:

https://download.lazarus-ide.org/

Verificare la disponibilità effettiva del pacchetto, la provenienza e l'integrità mediante le informazioni ufficialmente disponibili.

Non installare software non pertinente.

Non modificare globalmente PATH, policy PowerShell, antivirus o impostazioni di sicurezza se non strettamente necessario e previa autorizzazione.

Registrare le versioni effettivamente utilizzate.

## 3. Compilazione

Riprendere i sorgenti M00 esistenti.

- Compilare il prototipo Windows i386.
- Compilare ed eseguire i test di persistenza.
- Correggere gli errori effettivamente riscontrati.
- Verificare gli script di compilazione da VS Code.
- Mantenere una struttura monolitica semplice.

Non sostituire autonomamente il linguaggio, il compilatore o il framework grafico.

Se lo stack fallisce un requisito fondamentale, documentare il problema, proporre alternative e fermarsi per revisione.

Non aggirare i test per ottenere artificialmente un risultato positivo.

## 4. Analisi della compatibilità Windows

Analizzare l'eseguibile mediante objdump.

Verificare:

- Architettura PE i386.
- Versione minima dichiarata dal sottosistema.
- DLL importate.
- API importate staticamente.
- Dipendenze runtime esterne.
- Dimensione del binario.
- Eventuali incompatibilità con Windows XP SP3.

Prestare particolare attenzione alle API introdotte dopo Windows XP, come GetTickCount64 e GetSystemWow64Directory.

Non modificare semplicemente la versione PE dichiarata per mascherare incompatibilità reali.

Considerare la verifica statica un requisito preliminare, non una prova sufficiente di compatibilità.

## 5. Persistenza e protezione dei dati

Mantenere JSON UTF-8 nella directory di distribuzione.

Integrare la protezione minima dei salvataggi mediante:

- File temporaneo nella stessa directory.
- Flush dei dati prima della sostituzione.
- Validazione del JSON.
- Conservazione di un file .bak contenente l'ultima versione valida.
- Sostituzione controllata del file principale.
- Gestione esplicita degli errori.

Non sovrascrivere un backup valido con un JSON corrotto.

In presenza di un file principale non valido, consentire il recupero dal backup valido previa conferma.

Non introdurre database, journal complessi o motori di persistenza.

Predisporre prove per:

- NTFS.
- FAT32.
- exFAT.
- Directory non scrivibile.
- Supporto rimovibile.
- File temporaneo residuo.
- JSON corrotto.
- Backup valido con JSON principale corrotto.
- Errore durante una scrittura.
- Percorsi con spazi e caratteri Unicode.

Non presumere atomicità o resistenza alle interruzioni di alimentazione senza evidenza.

Eseguire le prove potenzialmente distruttive esclusivamente con dati di test su un supporto dedicato.

Non formattare dischi o chiavette dell'utente senza autorizzazione.

Se un supporto USB non è disponibile, lasciare il relativo collaudo come pendente.

## 6. Terminale Windows

Verificare apertura del CMD nativo con un comando innocuo.

Testare:

- Apertura della finestra.
- Esecuzione del comando ver.
- Permanenza della finestra dopo l'esecuzione.
- Percorsi con spazi.
- Caratteri Unicode.
- Differenze tra UTF-8 del JSON e codepage del terminale.

Documentare le limitazioni di CMD sulle versioni legacy.

Non modificare globalmente la codepage del sistema.

PowerShell non deve essere considerato disponibile su tutte le versioni Windows.

Predisporre una verifica della sua effettiva disponibilità.

I comandi che richiedono PowerShell devono risultare incompatibili quando il relativo interprete non è disponibile.

Documentare le differenze tra esecuzione amministrativa su XP ed elevazione UAC da Vista in poi.

Non implementare ancora il motore definitivo di esecuzione.

## 7. Sicurezza operativa

Documentare in COMPATIBILITY.md:

- Possibili falsi positivi antivirus.
- Esecuzione da supporto rimovibile.
- Eseguibili non firmati.
- Lancio di CMD e PowerShell da parte dell'applicazione.
- Limitazioni imposte da criteri aziendali.

Non disattivare antivirus, Defender, UAC o altri sistemi di protezione.

Non introdurre tecniche di offuscamento, packer o meccanismi di elusione.

Un blocco imposto dal sistema deve essere riportato come tale.

## 8. Collaudo Windows

Eseguire tutti i test disponibili sul computer di sviluppo.

Predisporre una distribuzione portable minima.

Fornire il percorso assoluto dell'eseguibile.

Preparare una checklist sintetica per il collaudo manuale su:

- Windows 11.
- Windows XP SP3 x86.
- Chiavetta USB FAT32.
- Chiavetta USB exFAT.

Se non è disponibile una macchina virtuale o fisica con XP, lasciare il test pendente.

Non installare hypervisor o scaricare immagini Windows senza autorizzazione.

## 9. Specifiche future di M00b — Solo documentazione

Aggiornare la pianificazione macOS, senza implementare M00b nel task corrente.

Target da valutare:

- macOS Intel legacy.
- macOS Intel moderno.
- macOS Apple Silicon.

Free Pascal 3.2.2 rimane il primo candidato anche per ARM64.

Valutare versioni differenti della toolchain soltanto in presenza di incompatibilità documentate e previa approvazione.

### Packaging

Prevedere distribuzione mediante bundle .app.

La directory di distribuzione deve essere identificata come la cartella contenente il bundle, non Contents/MacOS.

I dati operativi e i cataloghi modificabili devono risiedere fuori dal bundle firmato.

### Firma e Gatekeeper

Verificare:

- Firma ad-hoc per binari ARM64.
- Avvio su Apple Silicon.
- Eventuale necessità di firma Developer ID.
- Eventuale necessità di notarizzazione.
- Quarantena.
- App Translocation.
- Accesso alla cartella di distribuzione.
- Avvio da supporti FAT32 ed exFAT.

Se l'applicazione viene eseguita da una posizione translocata o non scrivibile, deve mostrare un errore chiaro senza salvare silenziosamente altrove.

Non disattivare Gatekeeper o altre protezioni del sistema.

### Terminale macOS

Valutare e collaudare:

- Apertura del Terminale mediante AppleScript.
- Autorizzazioni di Automazione.
- Comportamento in caso di autorizzazione negata.
- Alternativa mediante file .command.
- Permessi di esecuzione su supporti rimovibili.
- Quarantena dei file.
- Gestione di percorsi con spazi e Unicode.

M00b dovrà dimostrare la fattibilità della persistenza portable e dell'esecuzione nativa prima di dichiarare supportato macOS.

## 10. Wireframe

Predisporre una directory docs/wireframes.

Non inventare o ricostruire autonomamente i disegni mancanti.

Se le immagini originali non sono ancora presenti nella repository, documentare che devono essere fornite dal proprietario prima di M01.

## 11. Aggiornamento documentazione

Aggiornare:

- README.md
- AGENTS.md
- docs/PROJECT_SPECIFICATION.md
- docs/ROADMAP.md
- docs/COMPATIBILITY.md
- docs/TEST_PLAN.md
- docs/M00_REPORT.md

Mantenere esplicita la distinzione tra risultati osservati, ipotesi e test pendenti.

## 12. Criteri di completamento M00a

- Toolchain installata e identificata.
- Build Windows i386 riuscita e riproducibile.
- Test automatici di persistenza superati.
- Meccanismo di backup verificato.
- Prototipo avviabile su Windows 11.
- Analisi PE e dipendenze completata.
- Avvio ed esercizio delle funzionalità essenziali verificati su Windows XP SP3.
- Persistenza verificata su supporto USB reale FAT32 ed exFAT.
- Distribuzione portable verificata.
- Limitazioni residue documentate.

Se alcuni test richiedono l'intervento del proprietario, indicare M00a come in attesa di collaudo manuale.

Non dichiararla completata anticipatamente.

## 13. Consegna

Fornire un report con:

- Versioni installate.
- File modificati.
- Risultati della compilazione.
- Risultati dei test.
- Analisi dell'eseguibile.
- Dimensione del binario.
- Percorso dell'eseguibile.
- Test manuali necessari.
- Blocker residui.
- Stato effettivo di M00a.

Non effettuare commit, push o merge.

Non iniziare M00b.

Non iniziare M01.

Fermarsi per revisione.