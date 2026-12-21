# Collaudo M01

Il riferimento è la descrizione testuale autorizzata dal proprietario in assenza del wireframe originale. Risultati dell'agente su Windows 11; non sono un collaudo del proprietario.

| Verifica | Esito dell'agente |
|---|---|
| Portable: avvio verticale compatto, non massimizzato, soli elementi richiesti | Superata, screenshot effettivo salvato |
| NUOVA con mouse | Messaggio temporaneo Nuova lavorazione/M02 visibile |
| Tab da NUOVA a CARICA e attivazione con Spazio | Messaggio temporaneo Carica lavorazione/M02 visibile |
| Tab verso EXIT, Maiusc+Tab verso CARICA | Focus verificato tramite accessibilità |
| EXIT con mouse | Processo terminato |
| Secondo avvio e chiusura nativa X | Processo terminato |
| GUI massimizzata e ripristinata | Verifica visiva superata |
| Layout LCL: normale, minimo 320×360, 800×600, massimizzata, ripristinata | Test automatico superato: centratura, dimensioni uguali, spazio libero, nessun controllo fuori finestra, margini EXIT |
| Regressioni automatiche M00a persistenza e layout | Superate |
| Analisi PE del nuovo eseguibile | i386, GUI 4.0, 426 import, otto DLL OS, nessun import aggiunto rispetto a R3 |

Il ridimensionamento minimo è collaudato dal test LCL sulla macchina Windows 11, non su un monitor fisico legacy. DPI/temi diversi e sistemi legacy non verificati.

## Checklist per la revisione del proprietario

- [ ] Aprire `dist/Ferrum Machina M01/FerrumMachina.exe` e valutare proporzioni, leggibilità e spazio libero.
- [ ] Ridimensionare, massimizzare e ripristinare: titolo e pulsanti centrati, versione/autore a sinistra ed EXIT a destra in basso.
- [ ] Provare NUOVA e CARICA con mouse e Tab/Spazio: solo i messaggi temporanei, nessun dato creato.
- [ ] Provare EXIT e, dopo riavvio, la X nativa.
- [ ] Collaudo M01 su XP SP3 e USB reali FAT32/exFAT: pendente, non bloccante per la consegna.

Le regressioni R3 XP/USB restano separate e pendenti nella [checklist M00a](TEST_PLAN.md). Nessuna nuova prova CMD è attribuita a M01, che non avvia comandi. M02 e M00b non iniziate.
