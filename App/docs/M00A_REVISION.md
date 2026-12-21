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