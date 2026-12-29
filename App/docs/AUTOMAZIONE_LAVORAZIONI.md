# Automazione delle lavorazioni

Obiettivo: ridurre al minimo il tempo del tecnico davanti al PC, non la durata complessiva. Due flussi distinti, stessi moduli sottostanti.

| Passo | Preparazione PC (nuovi, ricondizionati, formattati) | Tagliando PC (PC dei clienti) |
|---|---|---|
| 1 | Update Manager: aggiornamenti e driver | Debloat automatico conservativo |
| 2 | Debloat automatico (solo voci sicure di BloatDB) | Update Manager: aggiornamenti, driver solo segnalati |
| 3 | Allestimento software standard | Tagliando completo |
| 4 | Mini stress test | Report di fine lavorazione |
| 5 | Report di fine lavorazione | |

## Stato dei moduli

| Modulo | Stato |
|---|---|
| Update Manager | 1.0.2, provato solo in simulazione. [Sorgenti](../../Arsenal/tools/update/README.md) |
| Debloat automatico | Debloat Modern 3.3.0, provato solo in simulazione. Tasto 1 = PC nuovo, 2 = PC del cliente. [Sorgenti](../../Arsenal/tools/debloat/README.md) |
| Allestimento standard senza domande | Allestimento 1.3.0, provato solo in simulazione: tasto 1, nessun'altra domanda. [Sorgenti](../../Arsenal/tools/setup/README.md) |
| Tagliando completo senza domande | Tagliando 1.1.0, provato solo in simulazione: tasto 1, nessun'altra domanda. [Sorgenti](../../Arsenal/tools/tagliando/README.md) |
| Mini stress test | Collaudo rapido 1.0.0, provato solo in simulazione (il carico su processore e memoria è stato eseguito davvero, su Linux): nessuna domanda. [Sorgenti](../../Arsenal/tools/collaudo/README.md) |
| Report unico | Report finale 1.0.0, provato solo in simulazione: nessuna domanda, ultimo passo di entrambe le procedure. [Sorgenti](../../Arsenal/tools/report/README.md) |
| Regia dei due flussi | Da fare: oggi il tecnico avvia ogni passo |

## Dotazione standard della Preparazione

7-Zip, LibreOffice, Google Chrome, Adobe Acrobat Reader, Visual C++ Redistributable x86 e x64, VLC, .NET Desktop Runtime 10 (LTS, supportato fino a novembre 2028; .NET 8 e 9 sono fuori supporto dal 10 novembre 2026). Acrobat arriva da winget, che usa l'installer offline di Adobe; le offerte McAfee stanno in quello web. Come controllo, l'Allestimento confronta i prodotti McAfee installati prima e dopo e segnala quelli comparsi.

## Mini stress test

Circa 6 minuti: dischi, driver, Internet, attivazione, antivirus, errori recenti, processore (3 min), parte della memoria (2 min), errori comparsi durante la prova. Intercetta i problemi evidenti, non certifica la stabilità. Windows non espone le temperature della CPU in modo affidabile: il giudizio si basa sui calcoli esatti e sulla velocità mantenuta, la temperatura è solo indicativa.

## Ripresa dopo i riavvii

Update Manager stabilisce lo schema da riusare: motore e stato in `%ProgramData%\FerrumMachina`, cartella scrivibile solo da amministratori, attività pianificata temporanea come SYSTEM, limiti espliciti, eliminazione alla fine. I passi che richiedono il profilo utente (winget) riprenderanno invece al login.
