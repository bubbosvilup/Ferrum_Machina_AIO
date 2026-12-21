# M00a R3 — verifica dal pulsante

7 dicembre 2026. Host Windows 11 Home x64, build 10.0.26300; il proprietario comunica revisione 9974 nei suoi test.

## Test esterni comunicati dal proprietario

Test B: `cmd.exe /d /k ver` tramite Win+R, riuscito.
Test C: `cmd.exe /d /c start "Ferrum Machina" cmd.exe /d /k "echo FERRUM MACHINA TEST OK & ver"` tramite Win+R, riuscito.
Il proprietario dichiara screenshot a documentazione. Questi risultati non sono prove dal pulsante di FM.

## Prova distinta dal pulsante di FM

L'agente ha avviato la build i386 nella directory `build/M00a R3 ShellExecute prova città Ω` e premuto il vero pulsante Apri terminale tramite Computer Use.
Log della GUI osservato: ShellExecuteW(open), codice shell 42; interprete assoluto C:/WINDOWS/system32/cmd.exe; parametri `/D /K "echo FERRUM MACHINA TEST OK & ver"`; directory Unicode della distribuzione di prova.
Processo figlio CMD i386 osservato mediante Win32_Process: PID 18248, parent 7740; comando con payload diagnostico quotato. Dato di creazione, non prova dell'output.

Alla domanda specifica sulla nuova finestra aperta dal pulsante FM, senza incollare nulla, il proprietario ha risposto:

“Sì, messaggio, versione e prompt visibili”.

Il risultato visibile è quindi confermato manualmente dal proprietario su Windows 11, distinto dalla pressione del pulsante e dalle verifiche di processo effettuate dall'agente. Nessun output terminale acquisito da FM. START non necessario e non incluso nella soluzione.

XP SP3 e copie USB della nuova R3: ancora da collaudare. Nessuna estensione automatica dell'OK XP precedente alla nuova esecuzione comandi.
