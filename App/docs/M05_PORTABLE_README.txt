Ferrum Machina - M05

Avviare FerrumMachina.exe da una cartella scrivibile. Dati/backup in Lavorazioni,
cataloghi in Catalogo. I batch creati dal pulsante Esegui restano in Esecuzioni
nella distribuzione, con nomi univoci; non vengono cancellati automaticamente.

Esegui agisce sulla macchina corrente, soltanto dopo i controlli previsti.
CMD e Windows PowerShell (se presente), singola card: nessuna esecuzione della
procedura intera, nessuna acquisizione output o assegnazione automatica esito.
Le richieste e il risultato di avvio della shell sono registrati nel JSON.
Avvio accettato NON significa comando completato o riuscito: leggere il terminale.

Parametri: i valori rilevabili sono adattati sulle nuove importazioni. Il profilo
cliente e i valori non risolti richiedono inserimento/conferma esplicita.
Le lavorazioni riaperte conservano i percorsi originali: nessun aggiornamento
silenzioso. Se un valore salvato non è valido, reinserire {{nome_parametro}} nel
comando della card e premere Esegui per correggerlo esplicitamente.

High/critical, testo modificato e prerequisiti non verificati richiedono conferma
del comando completo. Internet viene solo segnalato, senza collegamenti di FM.
Elevazione Vista+: richiesta nativa del singolo comando; rifiuto registrato.
XP: nessun UAC presunto; per requires_admin è necessario un account già amministrativo.

CMD multilinea usa sintassi batch (%% per le variabili FOR). Win10/11: UTF-8;
legacy: OEM, con blocco dei caratteri non rappresentabili. La codepage cambia
solo nella nuova console, senza modifiche globali. Per Unicode legacy usare un
comando singolo o PowerShell effettivamente disponibile. Le policy restano intatte.
PowerShell usa EncodedCommand UTF-16LE con NoExit, senza cambiare ExecutionPolicy.
Un comando che contiene exit può chiudere deliberatamente il proprio terminale.

Build i386 e test console con avviatore fittizio superati; terminali visibili,
UAC e regressioni XP/USB da collaudare personalmente. macOS non eseguibile (M00b).
