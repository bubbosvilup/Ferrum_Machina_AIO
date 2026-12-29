# Automazione delle lavorazioni

Obiettivo: ridurre al minimo il tempo del tecnico davanti al PC, non la durata complessiva. Due flussi distinti, stessi moduli sottostanti.

| Passo | Preparazione PC (nuovi, ricondizionati, formattati) | Tagliando PC (PC dei clienti) |
|---|---|---|
| 1 | Update Manager: aggiornamenti e driver | Debloat automatico conservativo |
| 2 | Debloat automatico (solo voci sicure di BloatDB) | Update Manager: tutti gli aggiornamenti, driver e BIOS compresi |
| 3 | Allestimento software standard | Tagliando completo |
| 4 | Controllo avvio, dopo le installazioni | Report di fine lavorazione |
| 5 | Mini stress test | |
| 6 | Report di fine lavorazione | |

## Stato dei moduli

| Modulo | Stato |
|---|---|
| Update Manager | 1.2.0, corretto dopo la prima prova reale (si fermava troppo presto); da riprovare. [Sorgenti](../../Arsenal/tools/update/README.md) |
| Debloat automatico | Debloat Modern 3.4.0, provato su un PC reale; tolto il punto di ripristino automatico. Tasto 1 = PC nuovo, 2 = PC del cliente. [Sorgenti](../../Arsenal/tools/debloat/README.md) |
| Allestimento standard senza domande | Allestimento 1.5.0, provato su un PC reale; ora blocca Adobe Express: tasto 1, nessun'altra domanda. [Sorgenti](../../Arsenal/tools/setup/README.md) |
| Tagliando completo senza domande | Tagliando 1.1.2, provato solo in simulazione: tasto 1, nessun'altra domanda. [Sorgenti](../../Arsenal/tools/tagliando/README.md) |
| Mini stress test | Collaudo rapido 1.1.0, provato solo in simulazione (il carico su processore e memoria è stato eseguito davvero, su Linux): nessuna domanda. [Sorgenti](../../Arsenal/tools/collaudo/README.md) |
| Report unico | Report finale 1.1.0, provato solo in simulazione: nessuna domanda, ultimo passo di entrambe le procedure. [Sorgenti](../../Arsenal/tools/report/README.md) |
| Regia dei due flussi | Da fare: oggi il tecnico avvia ogni passo |

## Dotazione standard della Preparazione

7-Zip, LibreOffice, Google Chrome, Adobe Acrobat Reader, Visual C++ Redistributable x86 e x64, VLC, .NET Desktop Runtime 10 (LTS, supportato fino a novembre 2028; .NET 8 e 9 sono fuori supporto dal 10 novembre 2026). Acrobat arriva da winget, che usa l'installer offline di Adobe; le offerte McAfee stanno in quello web. Adobe Express Photos, che arriva con Acrobat, viene bloccato e tolto. Come controllo, l'Allestimento confronta i prodotti McAfee installati prima e dopo e segnala quelli comparsi.

## Mini stress test

Circa 6 minuti: dischi, driver, Internet, attivazione, antivirus, errori recenti, processore (3 min), parte della memoria (2 min), errori comparsi durante la prova. Intercetta i problemi evidenti, non certifica la stabilità. Windows non espone le temperature della CPU in modo affidabile: il giudizio si basa sui calcoli esatti e sulla velocità mantenuta, la temperatura è solo indicativa.

## Ripresa dopo i riavvii

Update Manager stabilisce lo schema da riusare: motore e stato in `%ProgramData%\FerrumMachina`, cartella scrivibile solo da amministratori, attività pianificata temporanea come SYSTEM, limiti espliciti, eliminazione alla fine. I passi che richiedono il profilo utente (winget) riprenderanno invece al login.
