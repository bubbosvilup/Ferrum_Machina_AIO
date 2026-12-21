> Documento storico R2, precedente alla correzione R3.

# Ferrum Machina — M00a R2, collaudo e bug

**7 dicembre 2026. Stato: revisione richiesta; BUG-001 corretto, BUG-002 aperto. M00a non completata.** M01 e M00b non iniziate; nessun commit, push o merge.

## Collaudo del proprietario

Registrati come risultati dichiarati dal proprietario, distinti da prove automatiche e osservazioni dell'agente:

- OK: avvio, trascinamento, griglia, JSON, riavvio con posizione ripristinata, appunti, TXT, funzionamento offline.
- OK: avvio e salvataggio da USB FAT32 ed exFAT reali.
- OK: avvio e funzionalità essenziali Windows XP SP3 x86.
- CMD: NON VERIFICATO / MALFUNZIONANTE. Il proprietario precisa che il problema riguarda Windows 11 e XP.

[Registrazione completa](evidence/owner-manual-validation-r2.md). I risultati riguardano il prototipo precedente a R2; non sono attribuiti all'agente e non certificano la regressione della nuova build. L'OK su XP **esclude l'esecuzione comandi**. Gli OK USB non dimostrano resistenza a guasti di alimentazione.

## BUG-001 — causa e correzione

Confermato direttamente sulla distribuzione originale: massimizzando, banco e log restavano nelle dimensioni iniziali. Causa: SetBounds fissi senza allineamento al contenitore. Ulteriore causa delle scrollbar superflue: Range impostati manualmente; `TControlScrollBar.SetRange` di Lazarus 4.8 disabilita AutoScroll.

Correzione nativa LCL: pannello pulsanti alTop, banco alClient, log alBottom, margini equivalenti al prototipo; card ancorata a sinistra/in alto e non ridimensionata. Rimossi i Range manuali, AutoScroll attivo. Dimensione minima per tenere accessibili i pulsanti.

Nessun cambiamento dello schema JSON o del modulo di persistenza. Left/Top sono già coordinate logiche LCL e vengono salvate senza aggiungere offset del viewport. Una prima compensazione proposta durante il lavoro è stata bocciata dal test e rimossa prima della consegna.

Verifiche: test automatico nativo LCL su normale, resize, massimizzazione/ripristino, scrollbar, coordinate 480,480 e salvataggio attraverso il vero handler. Superato; osservate anche normale/massimizzata/ripristinata nella GUI. Riconferma della nuova build su XP ancora pendente.

## BUG-002 — diagnosi reale, nessuna falsa chiusura

Ispezionati `fm_platform.pas` e TerminalClick. L'eseguibile originale nella distribuzione ha SHA-256 `FB0ECC6C79F3F78911D54BF896AC28C95252F05A4AA6D3D4CB6998EB5BB598BA`, uguale alla build R1 presente nella repository: non rilevato un disallineamento tra queste due copie.

Riproduzione Windows 11: clic del vero pulsante, handler attivato e processo figlio CMD creato. Percorso assoluto ricavato da GetSystemDirectoryW; command line wide modificabile e correttamente quotata, `/D /K ver`; CREATE_NEW_CONSOLE, SW_SHOWNORMAL, handle non ereditati. Nessun errore di CreateProcessW nella riproduzione. Il proprietario conferma **finestra vuota**: la creazione del processo non soddisfa da sola il requisito.

Diagnostica esterna limitata a metadati, senza lettura del testo della console e senza acquisizione introdotta in FM: buffer 120×30, attributi 7, cursore 49,3; sessione associata a PseudoConsoleWindow con rettangolo 0×0. Ciò distingue attività della console e frontend visibile, ma non dimostra l'esito di ver. [Metadati buffer](evidence/bug002-console-metadata.json), [finestra](evidence/bug002-console-window.json).

Confronto con host locale conhost: ConsoleWindowClass con dimensioni reali, ma risultato visibile non confermato dal proprietario. La prova non ha dimostrato una soluzione ed è stata rimossa dal prodotto. Non viene attribuita la causa completa alla sola delega Windows Terminal. La causa effettiva del risultato vuoto resta da isolare; su XP non è stato eseguito dall'agente alcun nuovo test del terminale.

Modifiche consegnate per diagnosi e correttezza: controlli di esistenza interprete/directory, titolo “Ferrum Machina - verifica CMD”, cattura immediata del codice GetLastError, dettagli di API/percorso/parametri/directory e PID. Log separato prima della richiesta, dopo creazione riuscita e in caso di errore. Esplicito che esecuzione/esito vanno verificati nel terminale. Nessun copia-incolla automatico, input simulato, output catturato, esito assegnato o dipendenza esterna. Copia resta indipendente.

**BUG-002 non è dichiarato corretto.** Il codice mantiene l'API semplice già compatibile come superficie Win32 con XP; la funzionalità va dimostrata visivamente e ricollaudata su XP prima di chiudere M00a.

## Build, test e analisi

Stack invariato: Lazarus 4.8 Win32, FPC 3.2.2 i386, LCL Win32 in C:/Lazarus. Host Windows 11 Home x64 10.0.26300. Nessuna installazione nuova o modifica di PATH/policy/protezioni.

```powershell
.\scripts\build.ps1 -Cpu i386
.\dist\i386-win32\fm_storage_tests.exe
.\scripts\test-layout.ps1
.\scripts\package.ps1
```

| Verifica R2 | Risultato |
|---|---|
| Build i386 GUI, persistenza e test layout | Riuscita |
| Test persistenti esistenti | Superati |
| Test layout/scroll/coordinate/JSON | Superati |
| Test da percorso con spazi/Unicode | Superati |
| Scrittura negata su ACL di cartella dedicata | Superata; ACL ripristinata |
| Normale/massimizzata/ripristinata | Osservate nella GUI; invarianti finali testate automaticamente |
| CMD, creazione processo | Verificata |
| CMD, versione leggibile automaticamente | Non superata/confermata; bug aperto |
| XP e USB sulla nuova build | Regressione manuale pendente |

Evidenze: [build](evidence/bugfix-build.log), [persistenza](evidence/bugfix-persistence-test.log), [layout](evidence/bugfix-layout-test.log), [Unicode](evidence/bugfix-unicode-test.log), [ACL](evidence/bugfix-write-denied.log).

[PE R2](evidence/bugfix-pe-summary.json): PE32 i386, Windows GUI 4.0, **441 import statici in otto DLL OS**, identici a R1. Nessuna nuova API statica, nessuna DLL aggiuntiva; nessuna modifica della versione PE. Nessun import statico GetTickCount64/GetSystemWow64Directory. Analisi preliminare, non sostituisce il collaudo R2 su XP. Eseguibile non firmato, senza packer.

## Distribuzione e file

Nuovo eseguibile portable:

`C:\Users\be_fr\ITHelper\dist\Ferrum Machina M00a R2\ferrum_machina_m00.exe`

Dimensione **1.960.448 byte**; SHA-256 `2C9710BC2968C8D2A7F804736C62BC8B15720A80C678C993F057322946480349`. Cartella distinta per preservare distribuzione precedente e dati del proprietario. Contiene eseguibile, LEGGIMI.txt, SHA256.txt; nessun test o runtime aggiuntivo allegato.

Modificati `src/fm_main.pas`, `src/fm_platform.pas`, `scripts/build.ps1`, `scripts/package.ps1`, `.vscode/tasks.json`, README, questo report, TEST_PLAN, COMPATIBILITY e indicazioni di stato. Aggiunti test layout `.lpr`/`.lpi`, `scripts/test-layout.ps1`, evidenze R2 e copia storica PRE_R2 dei documenti precedenti. `fm_storage.pas` e relativo schema invariati.

## Passi di revisione

[Checklist breve](TEST_PLAN.md): resize e posizione/riavvio, console visibile e automatica, log di errore/creazione, appunti/TXT, regressione XP/USB/offline. Per BUG-002 servono titolo effettivo della finestra, PID del log e osservazione del risultato; non ripetere una dichiarazione di successo basata sul solo processo.

Nessun inizio M01/M00b. Nessun commit, push o merge. [Report precedente](PRE_R2_M00_REPORT.md) conservato; le sue dichiarazioni di stato non sostituiscono questo report.
