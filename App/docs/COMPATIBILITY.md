# Compatibilità — M00a R3

**M00a R3 e stack Windows approvati dal proprietario per proseguire M01.** BUG-001/002 risolti sul sistema di sviluppo. Regressioni R3 XP SP3 e USB FAT32/exFAT pendenti, non dichiarate superate; avanzamento espressamente autorizzato. Stack approvato: Lazarus 4.8 Win32, FPC 3.2.2 i386, LCL Win32. M00b non iniziata.

## Matrice con provenienza

| Target/supporto | Evidenza precedente del proprietario | Evidenza R3 |
|---|---|---|
| Windows 11 | Test B/C Win+R riusciti, separati dall'app | Clic FM dell'agente; messaggio diagnostico, versione e prompt confermati visivamente dal proprietario |
| XP SP3 x86 | Avvio e funzioni essenziali OK, CMD escluso | API di avvio compatibile documentalmente; nuovo collaudo runtime CMD pendente |
| USB FAT32 / exFAT | Avvio e salvataggio OK | Regressione R3 del terminale dalla copia USB pendente |
| Offline | Funzionamento OK sulla build precedente | Nessuna rete introdotta; regressione R3 da confermare |
| NTFS C: dell'host | Test diretti dell'agente | Build, persistenza, layout, Unicode e ACL di test superati |
| Vista, Windows 7/8/8.1/10 | Nessun collaudo comunicato | Nessun nuovo supporto dichiarato |
| macOS Intel / Apple Silicon | Non verificato | Solo pianificazione M00b, nessuna implementazione |
| PowerPC | Escluso | Eventuale futuro progetto separato |

Gli OK precedenti non certificano la nuova modalità di esecuzione su XP. [Collaudo precedente](evidence/owner-manual-validation-r2.md), [prova R3 dal pulsante](evidence/r3-button-validation.md).

## PE e dipendenze

[Importazioni complete](evidence/r3-pe-imports.txt), [architettura](evidence/r3-pe-architecture.txt), [riepilogo/delta R2](evidence/r3-pe-summary.json).

PE32 i386, sottosistema Windows GUI **4.0**, **441 import statici in otto DLL OS**: kernel32, oleaut32, user32, gdi32, version, shell32, ole32, comctl32. Nessuna nuova DLL. Rispetto a R2: **ShellExecuteW aggiunta, CreateProcessW rimossa**. Nessun import statico GetTickCount64/GetSystemWow64Directory introdotto. Nessuna versione PE alterata manualmente, nessun packer o runtime aggiuntivo allegato.

ShellExecuteW è [documentata da Microsoft per Windows XP](https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shellexecutew). Il codice usa solo open, HWND proprietario, argomenti UTF-16 e SW_SHOWNORMAL. La compatibilità delle API è un requisito preliminare: non sostituisce la prova reale della R3 su XP, shell/configurazione locale compresa.

Il valore >32 restituito da ShellExecuteW non è un handle di processo o un esito del comando; non viene chiuso né interpretato come successo di ver. Errori <=32 registrati con codice shell e dettagli di interprete/parametri/directory. Nessun PID inventato. L'HWND della GUI è solo passato come proprietario.

Eseguibile R3: **1.960.448 byte**, SHA-256 `F89A2602014D3790DC9D8B03B5574F35084D482240334C87FCBB52654EEC5C7E`. Non firmato. Analisi dei fallback RTL tick/LCL DPI e limiti legacy invariati rispetto alla [documentazione R2](PRE_R3_COMPATIBILITY.md).

## Avvio CMD

La R2 creava CMD ma il proprietario vedeva il terminale vuoto. La R3 adotta il percorso shell Windows già risultato funzionante nel test dal pulsante, senza attribuire una causa interna del sistema operativo non dimostrata.

Interprete assoluto ricavato da GetSystemDirectoryW; parametri separati `/D /K "echo FERRUM MACHINA TEST OK & ver"`; lpDirectory wide separata con la directory della distribuzione. Il payload è costante, senza percorsi o input utente interpolati. Verificata la prova dal pulsante in cartella con spazi e Unicode. Nessun START, conhost forzato o fallback aggiuntivo: non necessari per il risultato confermato.

Su Windows 11 x64 la build FM i386 avvia il CMD di sistema tramite la normale redirezione WOW64. Nessuna disattivazione della redirezione; differenze per futuri comandi di manutenzione a 64 bit restano fuori ambito.

JSON UTF-8 e codepage CMD rimangono distinti. Il marcatore diagnostico è ASCII; nessun chcp o modifica globale. Unicode nel prompt dipende anche da console/font e va ricollaudato sul sistema legacy. `/D` riguarda AutoRun solo della sessione; `/K` conserva la finestra. Nessuna acquisizione output o assegnazione esito. Copia resta indipendente e copia ver.

XP non ha UAC; da Vista l'elevazione è distinta dal contesto amministrativo. R3 usa open, mai runas, e non richiede elevazione. Windows PowerShell rimane solo rilevato e non è requisito di questo test.

## Vincoli preservati

Layout e persistenza non modificati in R3; backup, temporanei ed errori I/O ricollaudati. Nessun database, servizio, rete o dipendenza runtime da installare. Risultati USB non dimostrano atomicità né resistenza alla perdita di alimentazione.

Eseguibile non firmato, avvio di interpreti e USB possono incontrare antivirus/reputazione o criteri aziendali. Nessuna protezione o policy modificata; nessun meccanismo di elusione. Registrare eventuali blocchi. Nessuna formattazione, installazione hypervisor o immagine OS.

Pianificazione macOS invariata: bundle .app, dati fuori dal bundle firmato nella directory che lo contiene; firma ARM64, Gatekeeper/quarantena/Translocation e Terminale da collaudare realmente. Nessun supporto macOS dichiarato.

## M01 ? menu principale separato

Build i386 Windows 11 verificata dall'agente: avvio normale, pulsanti e messaggi,
navigazione da tastiera, chiusura EXIT/X, massimizzazione/ripristino. Test LCL del
layout superato anche a 320?360 e 800?600; non ? una prova su un monitor XP.
PE32 i386 GUI 4.0: 426 import, otto DLL OS, nessun nuovo import rispetto a R3.
Nessun runtime esterno o API introdotta dal codice del menu; nessuna modifica
ai componenti M00a. [Dettagli PE e limiti](M01_REPORT.md).

M01 su XP SP3 e USB reali non ancora collaudata. Le regressioni R3 XP/USB
restano pendenti e non bloccanti. DPI/temi diversi non verificati.

## M02 ? gestione lavorazioni

Build Windows i386 e test dell'agente su Windows 11 superati, comprese
regressioni M00a/M01. PE32 GUI 4.0, 449 import in nove DLL di Windows:
si aggiunge comdlg32.dll per il dialogo nativo. Nessuna dipendenza runtime da
installare. Nessun import statico GetTickCount64/GetSystemWow64Directory.
[Delta completo e limiti](M02_REPORT.md), [PE](evidence/m02-pe-summary.json).

La piccola estensione della persistenza condivisa conserva il percorso M00a
con i valori predefiniti; i suoi test restano superati. Il codice ShellExecuteW
non cambia. Nessuna nuova prova CMD attribuita a M02.

Gli elenchi Windows/Mac identificano il dispositivo della lavorazione: non
certificano il supporto di FM. M02 su XP SP3 e USB FAT32/exFAT ancora pendente;
regressioni R3 pendenti e non bloccanti. DPI/temi diversi non verificati.
Massimo JSON 1 MiB, percorso 240 caratteri UTF-16, una sola istanza scrivente;
nessuna garanzia contro perdita di alimentazione o rimozione del supporto.
