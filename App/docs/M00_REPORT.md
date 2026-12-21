# Ferrum Machina — M00a R3: BUG-002

**7 dicembre 2026. M00a R3 approvata dal proprietario per proseguire Windows.** BUG-001/002 risolti sul sistema di sviluppo, ShellExecuteW/open e stack Windows approvati. Regressioni R3 XP SP3 e USB FAT32/exFAT pendenti; avanzamento espressamente autorizzato. Approvazione non equivale a completamento di tutti i collaudi. Autorizzato consolidamento M00a su main, poi esclusivamente M01 su branch separato; M00b non iniziata.

## Evidenze e risultato

Il proprietario comunica due prove manuali Windows 11, documentate da screenshot: B (`cmd.exe /d /k ver`) e C (avvio tramite START con titolo Ferrum Machina e `echo FERRUM MACHINA TEST OK & ver`). Entrambe mostrano output e prompt; versione dichiarata 10.0.26300.9974. Sono prove esterne a FM e non certificano il pulsante.

Prova distinta dell'applicazione: l'agente ha avviato la build i386 nella cartella con spazi/Unicode `build/M00a R3 ShellExecute prova città Ω` e premuto il vero pulsante **Apri terminale**. Log osservato: ShellExecuteW/open accettata, codice shell 42; processo CMD e command line diagnosticata osservati separatamente. Alla domanda sulla nuova finestra del pulsante, senza copia/incolla, il proprietario conferma: **“Sì, messaggio, versione e prompt visibili”**.

Questa conferma manuale del risultato visibile, distinta dai controlli dell'agente e dal codice della shell, soddisfa la prova Windows 11 del pulsante. [Registrazione dettagliata](evidence/r3-button-validation.md). Non viene estesa automaticamente a XP.

## Causa circoscritta e soluzione scelta

R2 creava CMD con CreateProcessW ma il proprietario vedeva la console vuota, anche con titolo identificativo; non era una confusione fra finestre. Le prove esterne B/C dimostrano che CMD e il comando sono utilizzabili sul sistema. Il confronto R3 dal pulsante dimostra che il percorso ShellExecuteW/open produce il risultato visibile atteso sull'host.

La correzione riguarda quindi l'integrazione di avvio da FM: sostituita la creazione manuale del processo con apertura tramite shell Windows e finestra proprietaria della GUI. Non si attribuisce senza ulteriore evidenza il difetto a un particolare bug interno di Windows Terminal, ai font o agli standard handle. Il confronto controllato identifica una modalità funzionante; non è una diagnosi interna del sistema operativo.

Soluzione unica inclusa: **ShellExecuteW, verbo open, SW_SHOWNORMAL**. START non è stato necessario e non è incluso. Nessun fallback multiplo, conhost forzato, simulazione di input o impostazione globale.

Parametri fissi temporanei:

```text
/D /K "echo FERRUM MACHINA TEST OK & ver"
```

L'interprete è il percorso assoluto ottenuto da GetSystemDirectoryW. lpFile e lpDirectory sono argomenti wide separati, non stringhe da interpolare nel comando; la directory resta quella della distribuzione. Solo il payload CMD è racchiuso tra virgolette. Verificate esistenza dell'interprete e della directory. La prova dal pulsante usa una directory con spazi e Unicode.

Gestione handle: passato l'HWND della finestra FM come proprietario; non viene chiuso. Il risultato di ShellExecuteW è un codice storico, non un handle di processo: nessun CloseHandle su quel valore e nessun PID inventato. Valori <=32 generano errore con codice shell, interprete, parametri e directory; valori >32 indicano solo richiesta accettata.

Log: richiesta di avvio, avvio accettato oppure errore dettagliato, avviso esplicito che accettazione non equivale a comando riuscito. Nessuna acquisizione automatica dell'output o assegnazione esito. Copia resta indipendente e continua a copiare `ver`; echo è soltanto il marcatore diagnostico temporaneo del terminale R3.

## Perimetro e file

Stack invariato: Lazarus 4.8 Win32, FPC 3.2.2 i386, LCL Win32 in C:/Lazarus. Host Windows 11 Home x64. Nessuna dipendenza o installazione nuova, nessuna modifica globale.

Sorgenti modificati soltanto in `fm_platform.pas` (avvio) e TerminalClick in `fm_main.pas` (HWND e messaggi log). **Layout, persistenza, schema JSON e test esistenti invariati.** Aggiornati percorso in `scripts/package.ps1`, README, istruzioni portable, report/checklist/compatibilità, roadmap e nota AGENTS per il test diagnostico autorizzato. Aggiunte evidenze R3 e copie storiche PRE_R3 della documentazione.

## Build e regressioni

```powershell
.\scripts\build.ps1 -Cpu i386
.\dist\i386-win32\fm_storage_tests.exe
.\scripts\test-layout.ps1
.\scripts\package.ps1
```

| Prova | Risultato |
|---|---|
| Build i386 GUI e test | Riuscita |
| Persistenza/backup, JSON UTF-8, posizione, TXT, errori I/O | Superata |
| Layout normale/resize/massimizzato/ripristinato, scroll e coordinate | Superata |
| Copia dei test in percorso con spazi/Unicode | Superata |
| Scrittura negata su ACL di cartella test | Superata, ACL ripristinata |
| Clic sul pulsante della build R3 | Eseguito dall'agente |
| Messaggio diagnostico, versione e prompt visibili automaticamente | Confermati dal proprietario su Windows 11 |
| Esecuzione R3 su XP SP3 x86 | Pendente |

Log: [build](evidence/r3-shell-build.log), [persistenza](evidence/r3-persistence-test.log), [layout](evidence/r3-layout-test.log), [Unicode](evidence/r3-unicode-test.log), [scrittura negata](evidence/r3-write-denied.log). Resta il warning di portabilità MainFormOnTaskBar nel test layout Windows, senza errori di compilazione.

## PE e distribuzione

[PE completo](evidence/r3-pe-imports.txt), [architettura](evidence/r3-pe-architecture.txt), [riepilogo/delta R2](evidence/r3-pe-summary.json): PE32 **i386**, sottosistema Windows GUI **4.0** generato dalla toolchain. **441 import statici, otto DLL OS**. Unico delta: aggiunta ShellExecuteW da shell32.dll, rimossa CreateProcessW da kernel32.dll. Nessuna nuova DLL runtime; nessuna API post-XP introdotta dall'avvio. [Microsoft documenta ShellExecuteW su XP](https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shellexecutew). Non equivale a collaudo runtime XP.

Eseguibile portable:

`C:\Users\be_fr\ITHelper\dist\Ferrum Machina M00a R3\ferrum_machina_m00.exe`

**1.960.448 byte**, SHA-256 `F89A2602014D3790DC9D8B03B5574F35084D482240334C87FCBB52654EEC5C7E`. Cartella distinta da R2/R1 per preservare dati esistenti; eseguibile, LEGGIMI.txt, SHA256.txt. Nessuna DLL/test/runtime allegato, binario non firmato e senza packer.

## Collaudi pendenti e arresto

Conservati i precedenti OK dichiarati dal proprietario su XP essenziale, USB FAT32/exFAT e offline ([registrazione](evidence/owner-manual-validation-r2.md)). Non provano la nuova modalità di esecuzione R3. Ripetere la [checklist R3](TEST_PLAN.md), soprattutto CMD su XP e dalla distribuzione USB. Nessuna garanzia di atomicità o resistenza a guasti di alimentazione.

BUG-002 risolto e verificato sul percorso Windows 11 osservato, non collaudato con R3 su tutti i target. Il proprietario ha ora approvato R3 e autorizzato consolidamento e M01; le regressioni pendenti restano esplicite. Il marcatore echo e la soluzione approvata sono preservati nel prototipo separato. [Report R2](PRE_R3_M00_REPORT.md) conservato come storico.

## Consolidamento autorizzato

Origin verificato: https://github.com/bubbosvilup/ITHelper.git. Prima del checkpoint HEAD e origin/main coincidono con e8293eadcaf2a7d2ac53c43f0f1e845273f91379; nessuna modifica remota inattesa dopo fetch. Hash del nuovo checkpoint e verifica remota registrati nella consegna successiva al commit, senza autoreferenze nel commit stesso.

Wireframe originale assente al controllo iniziale: docs/wireframes contiene solo la nota. Non inventarlo per M01. Build e distribuzioni locali escluse dal checkpoint; sorgenti, test, script ed evidenze pertinenti preservati.

## Stato dopo M01

Checkpoint consolidato e verificato su origin/main:
`6fb1dd915999ec4d16f6642cd151f46eb9c80145`.
M01 implementata separatamente sul branch feature/m01-main-menu, senza commit,
push o merge M01. Sorgenti e test M00a invariati; regressioni automatiche
rieseguite con esito positivo. La conferma CMD del proprietario R3 resta quella
qui registrata, nessuna nuova conferma su XP/USB. [Report M01](M01_REPORT.md).
