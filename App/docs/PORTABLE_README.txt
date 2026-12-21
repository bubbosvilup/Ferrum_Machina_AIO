Ferrum Machina (FM) — prototipo M00a R3, Windows i386

Correzione BUG-002: ShellExecuteW con verbo open.
Dal pulsante Apri terminale, su Windows 11 il proprietario ha confermato messaggio diagnostico,
versione e prompt visibili automaticamente. Nessun copia/incolla necessario.
La prova R3 su XP SP3 x86 e sulle copie USB resta da effettuare.

Comando temporaneo di collaudo: echo FERRUM MACHINA TEST OK & ver.
CMD viene aperto con /D /K e directory di lavoro uguale alla distribuzione.
START non incluso: non necessario per il test riuscito.
Il log distingue richiesta, avvio accettato o errore con codice shell e dettagli.
Un avvio accettato non prova da solo il risultato: verificare messaggio, versione e prompt.
Nessuna cattura output, elevazione, input simulato o assegnazione esito.
Copia resta indipendente e copia ver.

Layout/persistenza invariati: banco adattivo, pulsanti in alto, log in basso, card a dimensioni fisse.
Avviare da cartella scrivibile, una sola istanza per cartella.
Dati JSON, .bak e riepilogo TXT accanto all'eseguibile; nessun fallback esterno.
I dati di R1/R2 non sono stati modificati dal confezionamento di R3.

Ripetere da questa distribuzione, su XP e USB: clic Apri terminale e lettura automatica del risultato.
Controllare anche posizione dopo salvataggio/riavvio, Copia e TXT, senza formattare supporti.
Eseguibile non firmato; nessun runtime aggiuntivo allegato. Registrare eventuali blocchi del sistema.
M00a in revisione; M01 e M00b non iniziate. Report e checklist nella repository.
