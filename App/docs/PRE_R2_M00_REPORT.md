> Documento storico precedente a R2. Vedere il documento corrente.

# Report M00a — Ferrum Machina (FM)

**7 dicembre 2026, Europe/Rome. Stato: IN ATTESA DI COLLAUDO MANUALE.** Toolchain installata, build e test automatici riusciti; GUI Windows 11 e funzioni essenziali osservate. Mancano XP SP3 x86 e USB reali FAT32/exFAT. M00a non è completata. M00b e M01 non iniziate; arresto per revisione.

La [revisione M00a](M00A_REVISION.md) divide la fattibilità Windows e macOS con criteri indipendenti. PowerPC escluso dal perimetro iniziale. Il [report iniziale](M00_INITIAL_REPORT.md) è conservato come storico.

## Toolchain installata e integrità

Host Windows 11 Home x64, versione 10.0.26300; repository `C:/Users/be_fr/ITHelper`, main, commit iniziale e8293ea. Riprese le modifiche M00 preesistenti. Nessun commit, push o merge.

Installati **Lazarus 4.8 Win32, Free Pascal 3.2.2 i386, LCL Win32** in `C:/Lazarus`, come autorizzato. Compiler build 2026/06/06. Installer `lazarus-4.8-fpc-3.2.2-win32.exe`, **196.699.304 byte**, dalla [directory ufficiale](https://download.lazarus-ide.org/Lazarus%20Windows%2032%20bits/Lazarus%204.8/); verificati [README](https://download.lazarus-ide.org/Lazarus%20Windows%2032%20bits/Lazarus%204.8/README.md) e [checksum](https://www.lazarus-ide.org/index.php?page=checksums).

SHA-256 pubblicato e calcolato: `81DA36A9AEAFEE55EAE29AAA636CCDB009F2BCEEE3215A87EC99F6F3F81B709E`. Authenticode **Valid** (enum 0 nel JSON), firmatario **Stichting Programming Free Pascal & Lazarus Foundation**, thumbprint `5A296935524B745F2D420794B55E7F8C93D26462`. Verifiche precedenti all'esecuzione; [evidenza](evidence/toolchain-integrity.json).

Installazione silenziosa autorizzata senza icone/task opzionali, nessun riavvio richiesto. `build/lazarus-install.log`: installazione e configurazione FPC riuscite, processo finale 0. Installer conservato in `build/downloads`, escluso da Git. Nessun altro software installato. PATH globale non contiene Lazarus; tool richiamati tramite percorso assoluto. Policy PowerShell e protezioni rimaste invariate.

## File e decisioni tecniche

Aggiornati README, AGENTS, PROJECT_SPECIFICATION, ROADMAP, COMPATIBILITY, TEST_PLAN, M00_REPORT; sorgenti/progetti `src/ferrum_machina_m00.lpr` e `.lpi`, `src/fm_main.pas`, `src/fm_storage.pas`, `src/fm_platform.pas`, test `.lpr`/`.lpi`, `scripts/build.ps1`, `.vscode/tasks.json`.

Aggiunti `scripts/package.ps1`, `scripts/inspect-runtime.ps1`, `docs/PORTABLE_README.txt`, `docs/M00A_REVISION.md`, `docs/M00_INITIAL_REPORT.md`, `docs/wireframes/README.md` e log/riepiloghi in `docs/evidence`. I file .gitignore/.gitattributes restano nel working tree insieme al lavoro M00. Wireframe originali assenti: da fornire prima di M01, nessuna ricostruzione inventata.

Monolite conservato: GUI, persistenza tecnica, piattaforma. Nessun catalogo, lavorazione finale, terminale integrato o manutenzione reale. Nessuna nuova implementazione macOS.

Correzioni emerse dal compilatore: LazUTF8Classes non disponibile in Lazarus 4.8 (TFileStream con RTL UTF-8 di LazUtils, verificato con nomi Unicode); collisioni Dragging/Text/Loaded; cattura mouse protetta (SetCaptureControl); flag MOVEFILE_WRITE_THROUGH non dichiarato nei binding FPC 3.2.2 (valore Win32 0x8); controllo FindInvalidUTF8Codepoint. Rimossi warning nelle concatenazioni Unicode. Build finale senza errori/warning applicativi; restano hint di parametri evento inutilizzati.

Finestra senza LFM, mostrata esplicitamente prima del caricamento checkpoint; MainFormOnTaskBar abilitato. Conferme Ripristina/Annulla ed Esci/Annulla in italiano.

Persistenza: validazione nuovo JSON, temporaneo nella stessa directory, flush, validazione dal disco, backup del principale solo dopo validazione, sostituzione controllata. Primo backup = stato iniziale; successivi backup = versione principale valida precedente. Principale corrotto non può aggiornare il backup; recupero solo previa conferma; annullamento blocca salvataggi. Residui .tmp segnalati senza caricamento/sovrascrittura silenziosa. Il nome storico WriteAtomicUTF8 non costituisce garanzia di atomicità hardware/filesystem.

Il primo lancio CMD con ShellExecuteW ha dato finestra vuota secondo il proprietario: prova fallita e corretta. La build consegnata usa CreateProcessW, CREATE_NEW_CONSOLE, bInheritHandles=False, comando fisso `/D /K ver` e CWD wide. Il proprietario ha poi confermato versione visibile e prompt aperto. Nessuna acquisizione output o elevazione. Rilevamento WindowsPowerShellPath/PowerShellAvailable separato; catalogo e gating definitivo rinviati alle milestone previste.

## Build e distribuzione

```powershell
.\scripts\build.ps1 -Cpu i386
.\dist\i386-win32\fm_storage_tests.exe
.\scripts\package.ps1
objdump -p .\dist\i386-win32\ferrum_machina_m00.exe
objdump -f .\dist\i386-win32\ferrum_machina_m00.exe
```

Script: C:/Lazarus/lazbuild.exe, FPC 3.2.2 i386, --cpu=i386 --os=win32 --widgetset=win32 e --pcp locale in build/lazarus-config; GUI e test. Debug disabilitato, simboli rimossi senza packer. Stesso comando/argomenti dell'attività VS Code verificato via CLI; Ctrl+Shift+B non automatizzato nell'editor.

[Build finale](evidence/build-windows-i386.log) e [rebuild](evidence/rebuild.txt) riusciti con SHA-256 identico per due build consecutive del sorgente finale.

Eseguibile consegnato:

`C:\Users\be_fr\ITHelper\dist\Ferrum Machina M00a\ferrum_machina_m00.exe`

**1.957.888 byte**, SHA-256 `FB0ECC6C79F3F78911D54BF896AC28C95252F05A4AA6D3D4CB6998EB5BB598BA`. Distribuzione: eseguibile, LEGGIMI.txt UTF-8, SHA256.txt; nessuna DLL allegata. Copia standalone provata in `build/Prova portable città Ω`; dati accanto all'eseguibile. Host con toolchain installata: macchina cliente pulita ancora da collaudare.

## Risultati effettivi

- [Persistenza automatica](evidence/persistence-tests.txt): JSON/UTF-8, griglia, posizione, TXT, backup iniziale/precedente, corruzione, schema futuro, UTF-8 invalido, recupero, residui ed errori I/O superati; codice 0.
- [Portable Unicode](evidence/unicode-portable-tests.txt): test superati da cartella con spazi/Unicode.
- [Scrittura negata](evidence/write-denied-test.txt): ACL temporanea esclusivamente su build/acl-test-dedicated, errore esplicito, ACL originale ripristinata.
- [GUI Windows 11](evidence/gui-windows11.txt): avvio, card leggibile, copia ver, drag a 168,120, autosalvataggio, TXT e riavvio con posizione ripristinata. Annullamento recupero e blocco salvataggi osservati; Ripristina ha recuperato principale e preservato hash backup.
- CMD finale: processo /D /K ver osservato; output e permanenza finestra confermati dal proprietario. PowerShell 5.1.26100.9818 rilevato e avviato separatamente per verificarne la versione.
- [PE](evidence/pe-summary.json): PE32 i386, sottosistema GUI 4.0, 441 importazioni in otto DLL OS, nessuna dipendenza runtime extra identificata. [Moduli runtime i386](evidence/runtime-modules-i386.json) solo da Windows, oltre a FM.

Nessuna importazione statica di GetTickCount64 o GetSystemWow64DirectoryA/W. Controllati i percorsi RTL/LCL per risoluzione dinamica e fallback tick/DPI. Analisi statica preliminare completata; nessun confronto con esportazioni di un XP SP3 reale. Non basta per dichiarare XP compatibile. Dettagli in COMPATIBILITY.md.

## Criteri e blocker residui

| Criterio M00a | Stato |
|---|---|
| Toolchain installata e identificata | Soddisfatto |
| Build Windows i386 riproducibile | Soddisfatto |
| Test automatici e backup | Soddisfatto |
| Prototipo avviabile Windows 11 | Soddisfatto |
| Analisi PE/dipendenze preliminari | Soddisfatto; runtime XP pendente |
| XP SP3 x86, avvio e funzioni | Pendente, nessun ambiente disponibile |
| USB reali FAT32 ed exFAT | Pendente, rilevati solo volumi NTFS Fixed |
| Portable | Copia sull'host verificata; macchina pulita/USB pendenti |
| Limiti documentati | Soddisfatto |

Pendenti anche rete fisicamente assente, confronto con snapshot sistema, tema/DPI, CMD/codepage e PowerShell assente sui legacy, guasti e interruzioni su supporto sacrificabile. Nessuna modifica alle schede di rete, formattazione, installazione hypervisor o immagini OS. Protezioni lasciate attive. Nessuna resistenza a guasti di alimentazione dichiarata.

Singola istanza per cartella come precondizione, nessun lock/journal; percorsi lunghi non garantiti. Nessun salvataggio alternativo se la distribuzione non è scrivibile. M00b richiede ancora bundle .app, firma/Gatekeeper/Translocation e prove macOS reali.

[Checklist sintetiche](TEST_PLAN.md) per XP, USB FAT32/exFAT e prove residue Windows 11. **M00a resta in attesa di collaudo manuale; nessuna approvazione presunta.** Nessun avvio M00b/M01, nessun commit/push/merge.
