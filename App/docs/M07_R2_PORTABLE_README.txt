Ferrum Machina - M07 R2

Script PowerShell estesi: passaggio automatico da EncodedCommand a -File,
senza modificare il pacchetto FMP. File UTF-8 con BOM in EsecuzioniPS nella
distribuzione, creato dal testo effettivo dopo risoluzione/conferme.
Conservati elevazione, controlli, storico completo ed esiti manuali.
Nessuna modifica o bypass di ExecutionPolicy: eventuali blocchi vanno letti
nel terminale e restano soggetti alle impostazioni amministrative.

MODALITA FILE: serve una cartella locale su NTFS e Windows Vista o successivo.
FAT32/exFAT/UNC/XP non consentono questa modalità protetta: avvio bloccato
con errore esplicito, senza fallback esterni. I comandi brevi restano invariati.
File e percorso sono bloccati finché l'interprete non termina. Con -NoExit
occorre chiudere PowerShell prima di tornare al menu/uscire da FM.
FM impedisce la propria chiusura normale mentre protegge un file in uso.
I residui dopo un arresto forzato non vengono riutilizzati o cancellati
automaticamente: verificarli solo dopo aver chiuso gli interpreti interessati.

Interprete nativo x64 selezionato tramite Sysnative dalla build i386.
Parser corretto: normali graffe PowerShell non diventano segnaposto FM;
la sintassi esatta {{id}} rimane riservata ai parametri dichiarati.
Restano i limiti di spazio dei JSON di catalogo/lavorazione e dello storico.

Build i386 e test console con avviatore fittizio superati; apertura reale del
terminale/UAC/policy da collaudare personalmente. Nessun comando diagnostico
o di manutenzione eseguito dall'agente. M08 non iniziata.
