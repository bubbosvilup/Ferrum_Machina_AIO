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
| Debloat automatico | Debloat Modern 3.2.0, provato solo in simulazione. Tasto 1 = PC nuovo, 2 = PC del cliente. [Sorgenti](../../Arsenal/tools/debloat/README.md) |
| Allestimento standard senza domande | Da fare: oggi è interattivo |
| Tagliando completo senza domande | Da fare: oggi pone le domande all'inizio |
| Mini stress test | Da fare |
| Report unico | Da fare: oggi ogni modulo ha il suo |
| Regia dei due flussi | Da fare: oggi il tecnico avvia ogni passo |

## Dotazione standard della Preparazione

7-Zip, LibreOffice, Google Chrome, Adobe Acrobat Reader, Visual C++ Redistributable x86 e x64, VLC, .NET Desktop Runtime (versioni supportate, secondo necessità). Rispetto all'Allestimento 1.2.0, LibreOffice e .NET passano da opzionali a standard. Per Acrobat usare il pacchetto di distribuzione ufficiale configurato senza componenti aggiuntivi: `--silent` di winget da solo non lo garantisce.

## Mini stress test

Circa 6 minuti: SMART (10 s), CPU con temperature (3 min), RAM parziale (2 min), Internet (10 s), dispositivi senza driver (10 s), errori hardware recenti (10 s), attivazione di Windows (5 s), antivirus attivo (5 s). Intercetta i problemi evidenti, non certifica la stabilità. Da verificare: Windows non espone le temperature della CPU in modo affidabile su tutti i PC.

## Ripresa dopo i riavvii

Update Manager stabilisce lo schema da riusare: motore e stato in `%ProgramData%\FerrumMachina`, cartella scrivibile solo da amministratori, attività pianificata temporanea come SYSTEM, limiti espliciti, eliminazione alla fine. I passi che richiedono il profilo utente (winget) riprenderanno invece al login.
