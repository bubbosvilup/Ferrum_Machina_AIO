# Collaudo dichiarato dal proprietario

Fonte: messaggio diretto del proprietario, 7 dicembre 2026. Non sono prove automatiche né collaudo eseguito dall'agente. Risultati riferiti al prototipo precedente a R2; hash delle copie USB e hardware non forniti.

| Prova | Risultato dichiarato |
|---|---|
| Avvio eseguibile | OK |
| Trascinamento e aggancio a griglia | OK |
| Salvataggio JSON | OK |
| Chiusura/riapertura con ripristino posizione | OK |
| Copia negli appunti | OK |
| Apertura CMD ed esecuzione comando | NON VERIFICATO / MALFUNZIONANTE |
| Esportazione TXT | OK |
| Funzionamento senza Internet | OK |
| Avvio e salvataggio USB FAT32 | OK |
| Avvio e salvataggio USB exFAT | OK |
| XP SP3 x86: avvio e funzionalità essenziali | OK, esecuzione comandi esclusa |

Sul sistema interessato da BUG-002 il proprietario ha risposto: «Entrambi i sistemi» (Windows 11 e XP SP3).

Nella riproduzione Windows 11 il proprietario ha indicato finestra vuota dopo l'avvio diretto di CMD e anche dopo il confronto con l'host locale. Il confronto non costituisce una correzione riuscita. La precedente conferma positiva sul CMD nei documenti R1 è superata per lo stato corrente da questa nuova segnalazione; non viene estesa a XP.

Regressione R2 su XP e USB ancora da ripetere. Nessuna garanzia di atomicità o resistenza alla perdita di alimentazione dedotta da avvio/salvataggio FAT32/exFAT.
