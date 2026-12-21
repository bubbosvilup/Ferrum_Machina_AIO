> Documento storico R2, precedente alla correzione R3.

# Compatibilità — M00a R2

**M00a non completata: BUG-002 aperto e regressione R2 da validare sul parco legacy.** Toolchain invariata: Lazarus 4.8 Win32, FPC 3.2.2 i386, LCL Win32. Windows 11 Home x64 10.0.26300 è l'host dell'agente.

## Matrice con provenienza

| Target/supporto | Build precedente: collaudo del proprietario | R2: osservazioni e limiti |
|---|---|---|
| Windows 11 | Funzioni generali OK, CMD malfunzionante/non verificato | Build i386, test persistenti/layout e GUI verificati dall'agente; CMD non dichiarato riuscito |
| XP SP3 x86 | Avvio e funzioni essenziali OK; esecuzione comandi esclusa | Nessun nuovo collaudo XP dell'agente; resize e CMD R2 da ripetere |
| USB FAT32 reale | Avvio e salvataggio OK | Collaudo del proprietario accettato; regressione R2 ancora da ripetere |
| USB exFAT reale | Avvio e salvataggio OK | Collaudo del proprietario accettato; regressione R2 ancora da ripetere |
| Senza Internet | Funzionamento OK dichiarato dal proprietario | Regressione R2 non ancora dichiarata |
| NTFS C: | Test automatici e GUI dell'agente | Test persistenza, Unicode, ACL di test e layout R2 superati |
| Vista, Windows 7/8/8.1/10 | Nessun collaudo comunicato | Nessun supporto verificato; nessun target x64 compilato |
| macOS Intel/Apple Silicon | Non verificato | M00b non iniziata, solo pianificazione |
| PowerPC | Escluso | Eventuale futuro progetto separato |

La dichiarazione positiva su XP non include CMD. Gli OK su USB non dimostrano atomicità né resistenza a guasti di alimentazione. Hardware, dettagli delle copie USB e hash delle copie collaudate non sono stati comunicati. [Registrazione del proprietario](evidence/owner-manual-validation-r2.md).

## Analisi PE R2

[Intestazioni/importazioni complete](evidence/bugfix-pe-imports.txt), [architettura](evidence/bugfix-pe-architecture.txt), [riepilogo e confronto R1](evidence/bugfix-pe-summary.json).

PE32 i386, Windows GUI, sottosistema **4.0** generato dalla toolchain. **441 import statici in otto DLL OS**, identici alla build precedente: kernel32, oleaut32, user32, gdi32, version, shell32, ole32, comctl32. Nessuna nuova API importata staticamente, nessuna DLL runtime aggiunta. Nessun packer, nessuna modifica della versione PE. Il sottosistema 4.0 non certifica compatibilità di esecuzione.

Nessun import statico GetTickCount64, GetSystemWow64DirectoryA/W, GetDpiForWindow o GetDpiForSystem. Il percorso CreateProcessW già esistente viene mantenuto. Modifiche LCL di Align/Anchors e diagnostica non introducono un'API post-XP nella tabella degli import. Occorre comunque ripetere il collaudo R2 su XP: il confronto statico non sostituisce avvio, shell e interazioni reali.

L'analisi precedente dei fallback RTL tick e LCL DPI resta valida; [documentazione precedente](PRE_R2_COMPATIBILITY.md). Microsoft documenta [CreateProcessW](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-createprocessw), [STARTUPINFO](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/ns-processthreadsapi-startupinfow) e [flag di creazione](https://learn.microsoft.com/en-us/windows/win32/procthread/process-creation-flags). Sono usati percorso assoluto, command line wide modificabile, CREATE_NEW_CONSOLE, SW_SHOWNORMAL, handle non ereditati e nessuna elevazione.

## BUG-001: layout

Pannello superiore alTop, log alBottom e banco alClient; card ancorata a sinistra/in alto, senza resize. Le assegnazioni manuali di Range sono state rimosse: nel sorgente Lazarus 4.8 `TControlScrollBar.SetRange` disabilita AutoScroll. AutoScroll ora regola le scrollbar in base a contenuto e viewport.

Test nativo LCL: normale, resize, massimizzata/ripristinata, coordinate card invariate anche dopo scorrimento e salvataggio. Proprietà Left/Top già logiche nella LCL: nessun offset di scroll sommato ai dati. Regressione XP da verificare manualmente.

## BUG-002: stato reale e diagnosi

Segnalazione del proprietario: comando non autonomamente visibile su Windows 11 e XP. Riproduzione sull'host: l'handler scatta; il processo CMD viene creato con interprete assoluto e `/D /K ver`; nessun errore API di avvio. Il proprietario riferisce finestra vuota. Non si può derivare il successo del comando dalla sola creazione.

Diagnostica esterna, non incorporata in FM e senza lettura del testo della console: [buffer/cursore](evidence/bug002-console-metadata.json) e [finestra associata](evidence/bug002-console-window.json). La sessione diretta è associata a PseudoConsoleWindow, rettangolo 0×0, cursore avanzato. Indica attività della console e delega all'host, ma non prova che il testo sia leggibile nel frontend.

Un confronto con l'host locale conhost ha prodotto ConsoleWindowClass con dimensioni reali ([metadati](evidence/bug002-host-comparison.json)), ma il proprietario non ha confermato il risultato visibile. Il percorso di confronto non è incluso nella build R2: non è una correzione dimostrata. La causa completa del problema visivo non è identificata; l'ipotesi di sola delega non è sufficiente. La causa specifica su XP è ancora da diagnosticare sul suo sistema.

R2 mantiene CreateProcessW semplice e aggiunge verifiche dei percorsi, titolo console “Ferrum Machina - verifica CMD”, cattura immediata del codice API e log distinti di richiesta/creazione/errore, con PID, interprete, parametri e directory. Il log ricorda che creazione non equivale a comando riuscito. Nessuna cattura output, simulazione di input, assegnazione esito o automatismo sul pulsante Copia.

JSON UTF-8 e codepage CMD restano distinti; nessun cambio globale o chcp. `/D` riguarda AutoRun solo della nuova sessione; `/K` conserva la console. XP non ha UAC; da Vista l'elevazione è un meccanismo separato. M00a non la richiede. PowerShell è solo rilevato, non requisito del test CMD; disponibilità assente/presente da ricollaudare sui legacy.

## Sicurezza e perimetro

Eseguibile non firmato, avvio di interpreti e supporti USB possono incontrare falsi positivi antivirus, reputazione o criteri aziendali. Protezioni e criteri non sono stati modificati; nessuna elusione o offuscamento. Un blocco del sistema deve essere registrato. Nessuna formattazione, installazione hypervisor o immagine OS. Nessuna nuova dipendenza runtime da installare.

M00b resta sola pianificazione: bundle .app, dati fuori dal bundle firmato nella directory che lo contiene; firma ad-hoc ARM64, Gatekeeper/quarantena/Translocation e Terminale da collaudare realmente. Nessun cambiamento macOS oltre all'adeguamento della firma della funzione condivisa; nessuna funzionalità M00b implementata. M01 non iniziata.
