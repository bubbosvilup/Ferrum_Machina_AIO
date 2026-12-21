> Documento storico precedente a R2. Vedere il documento corrente.

# Compatibilità — Ferrum Machina

7 dicembre 2026. **M00a in attesa di collaudo manuale.** Host Windows 11 Home x64, versione 10.0.26300. Toolchain: Lazarus 4.8 Win32, FPC 3.2.2 i386, LCL Win32 in `C:/Lazarus`.

## Matrice effettiva

| Target | Toolchain disponibile | Build | Avvio / funzioni |
|---|---|---|---|
| XP SP3 x86 | i386 disponibile sull'host di sviluppo | Artefatto i386 prodotto | Non verificati su XP; nessun ambiente fornito o individuato |
| Vista | i386 disponibile; x64 non installato | Solo artefatto i386 | Non verificati |
| Windows 7 | Come sopra | Solo artefatto i386 | Non verificati |
| Windows 8 / 8.1 | Come sopra | Solo artefatto i386 | Non verificati |
| Windows 10 | Come sopra | Solo artefatto i386 | Non verificati |
| Windows 11 x64, processo i386/WOW64 | FPC 3.2.2 + Lazarus 4.8 LCL Win32 | Verificata, ripetuta con hash identico | GUI, card/griglia, JSON UTF-8, backup/recupero, TXT, appunti, directory; CMD confermato dal proprietario |
| Mac Intel legacy | Non presente, FPC/LCL/SDK da valutare | Non verificata | M00b non iniziata |
| Mac Intel moderno | Non presente; FPC 3.2.2 x86_64 + Cocoa candidato | Non verificata | OS minimo, SDK, firma e persistenza da collaudare |
| Apple Silicon | Non presente; FPC 3.2.2 aarch64 + Cocoa candidato | Non verificata | Firma ad-hoc ARM64 e avvio reale pendenti |
| PowerPC | Escluso dal perimetro iniziale | — | Eventuale futuro progetto separato |

Non verificato non significa incompatibilità dimostrata. Windows 11 è stato provato sul computer di sviluppo; una macchina pulita senza toolchain resta da collaudare. Nessun supporto XP o macOS dichiarato.

## Analisi PE del binario consegnato

Evidenze: [intestazioni e importazioni](evidence/pe-imports.txt), [architettura](evidence/pe-architecture.txt), [riepilogo](evidence/pe-summary.json).

PE32 i386, sottosistema Windows GUI **4.0**, valore prodotto dalla toolchain senza modifica manuale. Dimensione **1.957.888 byte**; SHA-256 `FB0ECC6C79F3F78911D54BF896AC28C95252F05A4AA6D3D4CB6998EB5BB598BA`.

**441 importazioni statiche** in otto DLL: kernel32, oleaut32, user32, gdi32, version, shell32, ole32, comctl32. Nessuna DLL runtime Lazarus/FPC/VC++/.NET nell'import table. [Moduli runtime i386 osservati](evidence/runtime-modules-i386.json): oltre all'eseguibile, solo moduli sotto Windows, nessuno dalla cartella Lazarus. Nessuna dipendenza aggiuntiva da distribuire identificata sull'host.

Nessuna importazione statica di GetTickCount64, GetSystemWow64DirectoryA/W, GetDpiForWindow o GetDpiForSystem. Sono importati GetTickCount e CreateProcessW. La revisione preliminare della lista non ha individuato API statiche note come esclusive post-XP; manca il confronto con le esportazioni di un XP SP3 reale. L'header 4.0 non certifica NT4, XP o altri OS.

Nei sorgenti installati FPC `rtl/win/sysutils.pp`, GetTickCount64 risolve dinamicamente la funzione solo con Win32MajorVersion >= 6 e usa GetTickCount prima di Vista. In LCL `win32int.pp`, le API DPI moderne sono risolte dinamicamente e verificate con fallback. Questi percorsi esaminati non certificano ogni caricamento dinamico o dipendenza transitiva su XP.

Microsoft indica Vista come minimo per [GetTickCount64](https://learn.microsoft.com/en-us/windows/win32/api/sysinfoapi/nf-sysinfoapi-gettickcount64). [GetSystemWow64DirectoryW](https://learn.microsoft.com/en-us/windows/win32/api/wow64apiset/nf-wow64apiset-getsystemwow64directoryw) è documentata da XP e fallisce su Windows 32 bit con ERROR_CALL_NOT_IMPLEMENTED: va controllata per comportamento/architettura, non trattata automaticamente come API introdotta dopo XP. La variante GetSystemWow64Directory2 è differente. La funzione non è importata staticamente da FM.

Analisi statica completata come requisito preliminare; loader, API dinamiche, temi, shell e funzioni reali restano da provare su XP SP3. Nessun hypervisor installato o immagine Windows scaricata.

## Persistenza e filesystem

| Supporto | Evidenza | Stato |
|---|---|---|
| NTFS fisso C: | Test automatici, ACL di test, GUI e copia standalone Unicode | Verificato sull'host |
| USB FAT32 reale | Nessun supporto dedicato disponibile nella rilevazione | Pendente |
| USB exFAT reale | Nessun supporto dedicato disponibile nella rilevazione | Pendente |
| Supporto rimovibile | Volumi rilevati come Fixed e NTFS | Pendente |
| Directory non scrivibile | ACL Deny Write solo su cartella test, poi ripristinata | Errore esplicito verificato |

Temporaneo nella stessa directory, flush e sostituzione non dimostrano atomicità o resistenza a guasti di controller/filesystem/alimentazione. `.bak` conserva l'ultimo principale valido prima del salvataggio; al primo salvataggio contiene lo stato iniziale. Principale corrotto: backup non sovrascritto e recupero proposto solo se valido, previa conferma. `.tmp` residuo non caricato né sovrascritto silenziosamente. Singola istanza per cartella come precondizione; nessun lock o journal. Percorsi lunghi oltre limiti legacy non garantiti.

## CMD, PowerShell e privilegi

Il primo avvio ShellExecuteW ha prodotto una finestra vuota secondo il proprietario: prova fallita e corretta. La build consegnata usa CreateProcessW, CREATE_NEW_CONSOLE, handle non ereditati, comando fisso `/D /K ver` e directory di lavoro wide con spazi/Unicode. `/D` disabilita AutoRun solo per quella sessione. Versione visibile e prompt aperto confermati dal proprietario sulla nuova console. FM non cattura output né assegna uno stato di successo.

Su Windows 11 x64 FM i386 avvia il CMD di sistema a 32 bit tramite la normale redirezione WOW64. Non disabilita la redirezione né forza terminali alternativi. Differenze con comandi di manutenzione a 64 bit da valutare in M05.

JSON è UTF-8; CMD usa la codepage della console, spesso OEM sui sistemi legacy. Non assumere che un file UTF-8 sia uno script CMD compatibile o che glifi, redirezioni e quoting si comportino allo stesso modo tra XP e sistemi moderni. Il comando M00a è ASCII; il percorso di lavoro viene passato in UTF-16. Nessun `chcp` né cambiamento globale. Font, prompt Unicode e script legacy richiedono collaudo specifico.

Windows PowerShell non è garantito su XP o su ogni Windows. `WindowsPowerShellPath` e `PowerShellAvailable` verificano l'eseguibile nella directory di sistema, senza dedurlo dall'OS o dal PATH. Sull'host è stata verificata versione **5.1.26100.9818**. La presenza non garantisce autorizzazione all'avvio o moduli. Il futuro catalogo/motore dovrà rendere incompatibili i comandi PowerShell se il prerequisito è assente; qui il catalogo non è ancora implementato. Prova con interprete assente e versioni legacy pendente.

XP non ha UAC: un'operazione amministrativa richiederà contesto amministrativo o meccanismi di credenziali legacy da collaudare. Da Vista in poi l'elevazione UAC è distinta dall'avere un account amministratore e andrà richiesta solo per il singolo comando necessario. M00a non eleva alcun comando e non implementa il motore definitivo.

## Sicurezza operativa

Eseguibile non firmato, distribuzione USB e avvio di CMD/PowerShell possono causare falsi positivi antivirus, avvisi reputazionali, blocchi SmartScreen o restrizioni aziendali (AppLocker/WDAC, policy dei supporti e dei processi figli). Una firma valida dell'installer della toolchain non firma il binario FM. Nessun blocco di sicurezza incontrato nei test osservati; ciò non garantisce l'assenza di blocchi su altri computer.

Non disattivare antivirus, Defender, UAC, filtri o criteri per far partire FM. Registrare il blocco e richiedere revisione secondo le regole del cliente. Nessun packer, offuscamento o meccanismo di elusione introdotto. La rimozione dei simboli di debug è un'opzione standard di compilazione.

## M00b — sola pianificazione

Intel legacy/moderno e Apple Silicon; FPC 3.2.2 primo candidato. Bundle `.app`, directory dati = cartella contenente il bundle; cataloghi modificabili fuori dal bundle firmato. Verificare firma ad-hoc ARM64, Developer ID/notarizzazione se necessari, quarantena, Gatekeeper, App Translocation, scrivibilità e avvio da FAT32/exFAT. Posizione translocata o non scrivibile: errore chiaro senza salvataggio alternativo. Non disattivare Gatekeeper.

Terminale via AppleScript: autorizzazioni Automazione, rifiuto e comportamento; alternativa `.command`, permessi rimovibili, quarantena e spazi/Unicode. Nessun collaudo macOS eseguito. I sorgenti Mac originari non soddisfano ancora il packaging richiesto e non costituiscono supporto approvato. Carbon 32 bit eventualmente per Intel legacy, con OS/SDK da fissare; niente Carbon da macOS 10.15.

Fonti: [installer ufficiale Win32 4.8](https://download.lazarus-ide.org/Lazarus%20Windows%2032%20bits/Lazarus%204.8/README.md), [checksum ufficiali](https://www.lazarus-ide.org/index.php?page=checksums), [FPC 3.2.2 e aarch64-darwin](https://lists.freepascal.org/fpc-pascal/2021-May/059653.html), [Cocoa/Carbon](https://wiki.freepascal.org/Portal%3AMac). Nessuna fonte documentale sostituisce un collaudo FM.
