# Ferrum Machina (FM)

Main unificato fino a M07 R2 per autorizzazione del proprietario. Build Windows
i386 e test console catalogo/FMP e script PowerShell superati. Collaudi manuali
delle ultime modifiche ancora pendenti; i vincoli sono nel report R2.

## M07 R5 — avvio elevato di PowerShell

Correzione: «Esegui» sui comandi PowerShell con privilegi amministrativi falliva con
`ShellExecuteExW fallito: 3` sui Windows a 64 bit. Il percorso `Sysnative` non viene
risolto dal servizio di elevazione: per `runas` ora si passa `System32`, che il servizio
apre nella vista a 64 bit. Avvii non elevati invariati. Collaudo UAC reale al proprietario.

## M07 R4 — kit chiavetta e revisione

`FM_Avvia.cmd` / `FM_Chiudi.cmd` per usare FM da chiavette exFAT/FAT32 (Ventoy)
tramite una copia di lavoro su NTFS locale; lavorazioni fino a 8 MiB per gli script
PowerShell estesi. [Note e verifiche](docs/M07_R4.md).
Build: task VS Code predefinito (kit copiato in `dist/i386-win32`); distribuzione:
`.\scripts\package-portable.ps1 [-Arsenal ..\Arsenal]` (dalla cartella `App` di Ferrum_Machina_AIO).

## M07 R2 — script PowerShell estesi

Passaggio automatico a file .ps1 UTF-8 BOM protetti, parser delle graffe corretto,
PowerShell nativo x64. [Report e vincoli](docs/M07_R2.md).
Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M07 R2\FerrumMachina.exe`.
Modalità file su NTFS locale da Vista in poi; chiudere PowerShell prima di uscire
da FM. Test console: `.\scripts\test-powershell-scripts.ps1 -Build`.

## M07 — catalogo e pacchetti

CATALOGO nel menu: editor comandi e playlist, import/export FMP con anteprima,
conflitti, backup e recupero. [Report/checklist](docs/M07_REPORT.md),
[formato FMP ed esempi](docs/FMP_FORMAT.md).
Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M07\FerrumMachina.exe`.
Test console pertinenti: `.\scripts\test-catalog-management.ps1 -Build`.
M06 consolidata a `f02ffea`; M07 e R2 integrate in main.
Le sezioni seguenti sono storiche.

## M06 — riepilogo TXT

Pulsante TXT operativo: stato corrente, comandi, note, esiti manuali e storico,
con scrittura protetta accanto al JSON. [Report e checklist](docs/M06_REPORT.md).
Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M06\FerrumMachina.exe`.
Test console mirato: `.\scripts\test-export.ps1 -Build`.
M05 consolidata su origin/main a `7e58697`; M06 su `feature/m06-export`,
senza commit/push/merge. Le sezioni seguenti documentano le versioni precedenti.

## M05 R2 — prerequisiti whoami

Corretto il parametro usato solo nei prerequisiti, anche su card già salvate.
[Report breve](docs/M05_R2.md). Portable:
`C:\Users\be_fr\ITHelper\dist\Ferrum Machina M05 R2\FerrumMachina.exe`.
Test console mirato: `.\scripts\test-prerequisites.ps1 -Build`.

## M05 — esecuzione esplicita Windows

CMD e Windows PowerShell, controlli preventivi, parametri e storico delle richieste.
Nessuna esecuzione automatica delle procedure, acquisizione output o assegnazione esito.
[Report/checklist](docs/M05_REPORT.md) · [Comportamento e limiti](docs/M05_EXECUTION.md).
Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M05\FerrumMachina.exe`.
Build/test console senza terminali: `.\scripts\test-execution.ps1 -Build`.
M04 consolidata su origin/main a `4d1923f`; M05 su `feature/m05-execution`,
senza commit/push/merge. Le sezioni successive sono storiche.

## M04 — catalogo reale

Cataloghi JSON aggiornabili in `Catalogo`, ricerca e procedure con compatibilità OS,
importazione di copie indipendenti nelle card. [Report e checklist](docs/M04_REPORT.md),
[schema e fonti](docs/M04_CATALOG.md).
Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M04\FerrumMachina.exe`.
Build/test console mirati: `.\scripts\test-catalog.ps1 -Build`.
M03 R2 approvata e consolidata su origin/main a `87f146c`; M04 su
`feature/m04-catalog`, senza commit/push/merge. Esegui resta disabilitato fino a M05.
Le sezioni successive documentano le revisioni precedenti.

## M03 R2

Anteprima verde/rossa durante il trascinamento e card compatte/espandibili con
stato persistente. [Report breve e checklist manuale](docs/M03_R2.md).
Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M03 R2\FerrumMachina.exe`.
Build i386 e test console superati; collaudo grafico R2 al proprietario.

## Completamento M03 precedente

Banco M03 su `feature/m03-completion`, disponibile per collaudo del proprietario.
[Nota sintetica e checklist](docs/M03_COMPLETION.md).
Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M03\FerrumMachina.exe`.
Test automatici senza GUI: `.\scripts\test-headless.ps1` (eseguibili già compilati).
I comandi e i report M01/M02 sotto sono riferimenti storici: il protocollo corrente
vieta all'agente di eseguire i test che aprono finestre. Nessun commit/push/merge del completamento.

Gestione lavorazioni M02, menu principale e prototipo tecnico M00a separato, Object Pascal / Lazarus LCL. Il tecnico decide, il software fornisce gli strumenti.

## Gestione lavorazioni M02

Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M02\FerrumMachina.exe`.
NUOVA e CARICA sono operativi: JSON UTF-8 in Lavorazioni, validazione, backup e
recupero confermato. Schermata temporanea con descrizione/note e autosalvataggio.
M01 approvata, consolidata e verificata su origin/main al checkpoint
`7ba3a052c102d04782d7ee0e1975d0a865aadcf1`. M02 su
`feature/m02-work-management`, senza commit, push o merge per revisione.

[Report e checklist M02](docs/M02_REPORT.md), [schema](docs/M02_SCHEMA.md),
[JSON effettivamente generato](docs/evidence/m02-example-00010482.json),
[screenshot Nuova](docs/evidence/m02-new-job.jpg) e
[screenshot lavorazione](docs/evidence/m02-open-job.jpg).

```powershell
.\scripts\build.ps1 -Cpu i386
.\scripts\test-jobs.ps1
.\scripts\package-m02.ps1
```

Regressioni M00a/M01 disponibili superate. XP e USB reali restano da collaudare;
le regressioni R3 pendenti sono non bloccanti. M03 e M00b non iniziate.
Gli script di packaging M01 restano riferiti al checkpoint M01: non usarli per
etichettare l'attuale binario M02 come una distribuzione M01.

## Menu principale M01 (checkpoint approvato)

Distribuzione: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M01\FerrumMachina.exe`.
Versione 0.1.0, autore Nicco. NUOVA e CARICA mostrano messaggi temporanei M02; EXIT chiude. Menu verticale, minimale e adattivo, basato sulla descrizione testuale esplicitamente autorizzata dal proprietario. Nessuna lavorazione creata o caricata in M01.

[Screenshot effettivo](docs/evidence/m01-menu.jpg), [report e file modificati](docs/M01_REPORT.md), [checklist M01](docs/M01_TEST_PLAN.md). Build i386, verifiche GUI Windows 11, regressioni M00a e analisi PE superate. Nessun commit/push/merge M01; branch `feature/m01-main-menu` dal checkpoint `6fb1dd915999ec4d16f6642cd151f46eb9c80145`, già verificato su origin/main.

**M00a R3 approvata dal proprietario per proseguire lo sviluppo Windows.** BUG-001/002 risolti sul sistema di sviluppo; soluzione ShellExecuteW/open e stack FPC 3.2.2 i386/Lazarus 4.8/LCL Win32 approvati. Regressioni R3 XP SP3 e USB FAT32/exFAT pendenti, avanzamento espressamente autorizzato. Approvazione e completamento dei collaudi restano distinti. M01 autorizzata dopo consolidamento Git; M00b non iniziata.

## Eseguibile portable R3

`C:\Users\be_fr\ITHelper\dist\Ferrum Machina M00a R3\ferrum_machina_m00.exe`

1.960.448 byte; SHA-256 in SHA256.txt. Cartella distinta da R1/R2 per preservare i dati esistenti. Eseguibile non firmato, LEGGIMI.txt e SHA256.txt; nessuna DLL o runtime da installare. JSON/backup/TXT accanto all'eseguibile, una sola istanza per cartella.

## Build e regressioni

Toolchain esistente: Lazarus 4.8 Win32, FPC 3.2.2 i386, LCL Win32 in C:/Lazarus; PATH/policy invariati.

```powershell
.\scripts\build.ps1 -Cpu i386
.\dist\i386-win32\fm_storage_tests.exe
.\scripts\test-layout.ps1
.\dist\i386-win32\fm_menu_tests.exe
.\scripts\package.ps1
.\scripts\package-m01.ps1
```

VS Code: Ctrl+Shift+B per la build; attività separate per persistenza, layout e distribuzione. Nessuna installazione automatica. Test persistenti, layout/scroll/coordinate, Unicode e scrittura negata superati. PE i386, GUI 4.0, otto DLL OS; unica sostituzione di import rispetto a R2: CreateProcessW → ShellExecuteW.

## Terminale diagnostico temporaneo

Apri terminale usa l'interprete CMD assoluto e `/D /K "echo FERRUM MACHINA TEST OK & ver"`. Il proprietario ha confermato **messaggio, versione e prompt visibili automaticamente dopo il clic in FM**, senza copia/incolla. I test Win+R sono documentati separatamente e non sono usati come prova del pulsante.

Log distinto fra richiesta, avvio accettato o errore shell dettagliato. Accettazione non equivale a comando riuscito. Nessuna cattura output, input simulato o attribuzione automatica esito; Copia continua a copiare ver indipendentemente. START non incluso perché la soluzione semplice è risultata funzionante.

Layout e persistenza invariati in R3. I precedenti OK del proprietario su XP essenziale, USB FAT32/exFAT e offline restano registrati; non certificano il nuovo avvio su XP. Il marcatore echo è temporaneo per il collaudo richiesto.

- [Report R3](docs/M00_REPORT.md)
- [Checklist per il proprietario](docs/TEST_PLAN.md)
- [Compatibilità](docs/COMPATIBILITY.md)
- [Prova dal pulsante e conferma manuale](docs/evidence/r3-button-validation.md)
- [Specifiche](docs/PROJECT_SPECIFICATION.md), [roadmap](docs/ROADMAP.md), [wireframe](docs/wireframes/README.md)

Nessuna AI, server, account, database, telemetria o manutenzione reale nel prototipo. PowerPC escluso dal perimetro iniziale. Consolidamento M00a su main autorizzato ed eseguito; modifiche M01 lasciate senza commit, push o merge.

M01 verificata e approvata dal proprietario: consolidamento su main autorizzato,
seguito da M02 sul nuovo checkpoint verificato. Le modifiche M02 resteranno
senza commit, push o merge per revisione. M03 e M00b non autorizzate.

M02 collaudata e approvata dal proprietario: consolidamento autorizzato su main,
poi M03 su feature/m03-workspace. M03 senza commit/push/merge per revisione.
M04 e M00b non autorizzate.
