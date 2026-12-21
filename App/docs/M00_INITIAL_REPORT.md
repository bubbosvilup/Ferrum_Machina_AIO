> Report storico precedente alla revisione M00a. Non descrive lo stato corrente; vedere M00_REPORT.md.

# Report M00 — Ferrum Machina (FM)

Data: **7 dicembre 2026** (Europe/Rome).

**Stato effettivo: M00 incompleta; compilazione e collaudo runtime bloccati per toolchain non rilevata.** Prototipo e documentazione predisposti. Non è stato generato né eseguito alcun binario FM; lo stack non è ancora approvato come definitivo. M01 non iniziata. Arresto per revisione del proprietario.

## Ispezione iniziale e toolchain

Repository `C:/Users/be_fr/ITHelper`, branch `main`, commit iniziale `e8293ea`, working tree inizialmente pulito. Unico file applicativo preesistente: README con intestazione ITHelper, aggiornato al nome definitivo. Nessun contenuto sorgente preesistente cancellato. `.git` preservata; nessun commit, push o merge.

Host: Windows 11 Home x64, versione **10.0.26300**. Shell PowerShell. Python disponibile in `C:/Python314/python.exe`; Git in `C:/Program Files/Git/cmd/git.exe`; `objdump` in `C:/mingw64/bin/objdump.exe`. `dumpbin` non nel PATH.

`fpc`, `lazbuild`, `lazarus`, `ppc386`, `ppcx64`: non trovati nel PATH. Non presenti `C:/lazarus`, `C:/FPC`, `C:/FreePascal` o `%LOCALAPPDATA%/Programs/Lazarus`; nessuna cartella con nome Lazarus/Pascal rilevata nelle due directory Program Files. Ricerca non esaustiva: un'installazione in un percorso personalizzato potrebbe esistere. Nessun software scaricato o installato.

Mancano una toolchain FPC/Lazarus/LCL individuata e configurata, le unità target i386, una release Lazarus verificata e ambienti di collaudo legacy/Mac. Il compilatore C/C++ eventualmente presente con MinGW non sostituisce FPC/LCL.

## File creati e modificati

Modificato: `README.md` (nome definitivo, istruzioni build, stato reale e limiti).

Creati:

- `AGENTS.md`: vincoli, semplicità, retrocompatibilità e confini della roadmap.
- `docs/PROJECT_SPECIFICATION.md`: testo integrale dell'allegato con sostituzione del nome e qualifica di nome definitivo.
- `docs/ROADMAP.md`: M00 e milestone successive, tutte queste ultime non iniziate.
- `docs/COMPATIBILITY.md`: matrice per piattaforma, fonti, analisi binaria da svolgere.
- `docs/M00_REPORT.md`: questo report.
- `docs/TEST_PLAN.md`: protocollo automatico e manuale, risultati attesi e prove pendenti.
- `src/ferrum_machina_m00.lpr` e `.lpi`: programma e progetto Lazarus LCL minimale.
- `src/fm_main.pas`: finestra tecnica, card a colore fisso, trascinamento, pulsanti e log.
- `src/fm_storage.pas`: JSON, validazione, griglia, lettura UTF-8 e scrittura sostitutiva JSON/TXT.
- `src/fm_platform.pas`: directory locali, CMD/Terminal e soli comandi innocui.
- `tests/fm_storage_tests.lpr` e `.lpi`: test della persistenza effettiva, da compilare ed eseguire.
- `scripts/build.ps1` e `scripts/build-macos.sh`: procedure candidate senza installazioni automatiche.
- `.vscode/tasks.json`: attività build e test Windows i386.
- `.gitignore`: esclusione artefatti build, distribuzione e sessioni IDE.
- `.gitattributes`: convenzioni delle terminazioni di riga.

## Decisioni tecniche

Object Pascal, FPC 3.2.2 e Lazarus LCL restano lo stack candidato. Backend Win32 per Windows; Cocoa per macOS 64 bit; Carbon solo per valutazioni legacy 32 bit. Build specifiche per CPU/OS, senza un eseguibile universale. Nessuna migrazione di stack.

Monolite con tre unità strettamente necessarie: GUI, persistenza tecnica, piattaforma. Nessun catalogo, database, rete, server, processo residente o infrastruttura aggiuntiva. Nessun terminale integrato.

Card unica 264×96 px, RGB(173,216,230), testo nero, categoria diagnostica testuale. Posizione su griglia 24 px tra 0 e 480. Il limite è del prototipo; il banco di lavoro definitivo e la gestione delle collisioni appartengono a M03.

Dati di prova `fm-m00.json` e `fm-m00_riepilogo.txt` nella directory dell'eseguibile. Nota di prova con Unicode e posizione; non è lo schema definitivo delle lavorazioni. Scrittura su `.tmp` nella medesima directory, flush e sostituzione (MoveFileExW su Windows, rename su macOS). Nessuna cancellazione preventiva del JSON. Errori visibili, nessun fallback esterno. Caricamento corrotto blocca sovrascritture fino a rilettura valida. Autosalvataggio al rilascio del mouse e alla chiusura, oltre al pulsante esplicito.

Percorsi Windows tramite API wide e stream UTF-8. Directory del sistema tramite GetSystemDirectoryW e profilo corrente tramite SHGetFolderPathW; nessuna presunzione di unità C: o di identità del cliente. macOS mostra `/System` e la home corrente, senza selezionare volumi o profili. L'avvio del terminale non assegna esiti e non acquisisce output. Non è presente alcun comando di manutenzione reale.

## Comandi di compilazione e verifica

```powershell
.\scripts\build.ps1 -Cpu i386
.\dist\i386-win32\fm_storage_tests.exe
.\dist\i386-win32\ferrum_machina_m00.exe
objdump -p .\dist\i386-win32\ferrum_machina_m00.exe
objdump -f .\dist\i386-win32\ferrum_machina_m00.exe
```

Lo script richiama lazbuild con `--build-all --cpu=i386 --os=win32 --widgetset=win32` sui due progetti `.lpi`. I comandi per test, GUI e analisi sono istruzioni successive, **non eseguite**. Configurazione VS Code e percorso lazbuild alternativo nel README. Procedure macOS candidate documentate, non eseguite.

## Risultati effettivi

| Verifica | Risultato osservato |
|---|---|
| Stato iniziale Git e inventario | Eseguiti; solo README e working tree pulito |
| Rilevazione host/toolchain | Eseguita; Windows 11 x64, toolchain Pascal non rilevata |
| Tentativo `powershell -NoProfile -File scripts/build.ps1` | Fallito con codice 1 e messaggio `lazbuild non trovato`; interruzione prima della compilazione |
| Parsing script PowerShell con parser PowerShell | Superato; nessun errore sintattico |
| `bash -n scripts/build-macos.sh` con Git Bash | Superato; sola sintassi shell, non prova su Mac |
| Parsing `tasks.json` e XML dei due `.lpi` con Python | Superato; anche i file principali referenziati esistono |
| Specifiche rispetto all'allegato | Uguaglianza integrale dopo sostituzione prevista del nome e normalizzazione delle terminazioni |
| Decodifica UTF-8 dei file generati | Superata; nessun carattere sostitutivo né vecchio nome |
| `git diff --check` | Superato dopo normalizzazione LF |
| Revisione statica delle unità applicative | Nessuna unità di rete esplicita, nessuna scrittura operativa esterna prevista; non è una prova runtime |
| Compilazione Pascal/LCL | Non effettuata: manca lazbuild/toolchain |
| Test Pascal JSON, Unicode, posizione, TXT ed errori I/O | Predisposti, non eseguiti |
| GUI, drag, appunti, terminale, directory, offline, assenza modifiche invasive | Protocollo predisposto, prove runtime non eseguite |
| Dipendenze runtime e API PE | Non analizzabili senza eseguibile |
| Collaudo XP/7/10/11/macOS/PowerPC | Non effettuato su alcun target |

I controlli su JSON/XML di progetto non provano il round-trip del JSON applicativo. La decodifica dei sorgenti non prova la conservazione UTF-8 a runtime. Il parser PowerShell e `bash -n` non provano una build riproducibile riuscita.

## Compatibilità verificata e limiti

**Compatibilità FM verificata: nessuna.** È verificato solo l'ambiente di sviluppo rilevato. Windows XP SP3 x86, Vista, 7, 8, 8.1, 10, 11, Mac Intel legacy/moderno, Apple Silicon e PowerPC restano non collaudati; PowerPC è ancora da valutare. La documentazione FPC/LCL suggerisce percorsi candidati, riportati con fonti nella matrice; nessuna dichiarazione di supporto FM ne deriva automaticamente.

Limiti espliciti del prototipo: singola istanza per cartella come precondizione, nessun lock; nessun backup o recupero automatico di un `.tmp` residuo; resistenza a guasti USB/alimentazione non provata; percorsi lunghi Windows oltre i limiti legacy non garantiti; script macOS non collaudato; distribuzione Mac come eseguibile semplice, senza bundle `.app`; nessun wireframe finale implementato. Un supporto di distribuzione non scrivibile causa errore anziché scrivere altrove.

## Blocker e criteri di completamento

| Criterio | Stato |
|---|---|
| Specifiche documentate | Soddisfatto |
| Sorgenti prototipo predisposti | Soddisfatto; compilabilità ancora da dimostrare |
| Build riproducibile riuscita almeno sul target di sviluppo | Non soddisfatto |
| Test runtime eseguibili effettuati | Non soddisfatto |
| Limiti di compatibilità espliciti | Soddisfatto |
| Nessuna milestone successiva introdotta | Soddisfatto |

Per proseguire occorre individuare una toolchain esistente oppure ottenere autorizzazione a installare FPC/Lazarus sul computer di sviluppo; l'allegato vieta installazioni senza autorizzazione. Poi compilare, correggere eventuali errori rilevati dal compilatore, eseguire il protocollo, analizzare il binario e aggiornare questa evidenza. Nessuna autorizzazione all'installazione è stata presunta. Non iniziare M01 prima della revisione del proprietario.
