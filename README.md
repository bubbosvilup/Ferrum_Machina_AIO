# Ferrum Machina Arsenal

**Autore:** Nicco

Ferrum Machina Arsenal è il repository ufficiale dei pacchetti FMP importabili in Ferrum Machina. Il codice sorgente dell'applicazione è mantenuto separatamente in [ITHelper](https://github.com/bubbosvilup/ITHelper).

## Organizzazione

- `Windows/` e `macOS/` ospitano i comandi e le raccolte, organizzati in `Diagnostica`, `Riparazione`, `Ottimizzazione`, `Pulizia`, `Configurazione` e `OperazioniCritiche`.
- `Procedure/Windows/` e `Procedure/macOS/` ospitano le procedure standard per ciascun sistema.

Un **comando singolo** contiene una sola voce eseguibile. Una **raccolta** raggruppa più comandi utilizzabili singolarmente. Una **procedura** è una playlist ordinata di riferimenti a comandi e può includere nel pacchetto tutti i comandi necessari.

## Importazione in Ferrum Machina

1. Scarica il file `.fmp` dall'[indice dei pacchetti](INDEX.md).
2. In Ferrum Machina M07 o successiva apri la gestione del catalogo. Nella scheda **Importazione ed esportazione pacchetti**, scegli **Importa FMP/JSON** e seleziona il file.
3. Controlla l'anteprima, scegli come gestire eventuali conflitti e completa l'importazione. L'importazione aggiunge le voci al catalogo senza eseguire i comandi.

Prima di eseguire uno strumento, verifica versioni del sistema operativo, prerequisiti e stato di collaudo. Prova gli strumenti in laboratorio prima di usarli su sistemi operativi di lavoro.

Consulta la [specifica ufficiale FMP Schema 1](FMP_FORMAT.md). I documenti e gli esempi citati nella specifica sono nella [cartella docs di ITHelper al checkpoint 0e63556](https://github.com/bubbosvilup/ITHelper/tree/0e63556/docs).
