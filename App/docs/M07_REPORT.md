# M07 — gestione catalogo e pacchetti

- M06 approvata dal proprietario dopo l'esclusione dal TXT di coordinate/eventi card_moved. JSON operativo preservato, test export superato. Consolidata con commit, fast-forward e push ordinario; checkpoint `f02ffea26dfacf95d855570d9bf5c86f11419d13` verificato su origin/main tramite fetch e ls-remote. Creato feature/m07-catalog-management. La precedente portable M06 aperta dal proprietario non è stata terminata né sovrascritta; la nuova distribuzione M07 include la revisione TXT.
- CATALOGO nel menu, editor separati dal banco per comandi/procedure e pacchetti. Campi ordinari e opzioni avanzate strutturate, ID automatici/stabili, duplicazione con nuovo ID, eliminazione confermata e blocco dei riferimenti. Playlist ordinata con categorie cromatiche, Su/Giu e conferma duplicati.
- Rischio booleano in editor e catalogo iniziale; M05 legge ancora low=false, medium/high/critical=true. Conferma obbligatoria per risk=true e testo modificato, senza modifica delle lavorazioni esistenti.
- FMP/JSON validati, anteprima e conflitti di entrambi i tipi, tre politiche; risultato intero validato prima della pubblicazione. Export selezioni/procedure autosufficienti/intero catalogo, nessun dato delle lavorazioni. [Specifica e tre esempi](FMP_FORMAT.md).
- Salvataggi coordinati sui tre JSON con backup prima delle modifiche, rilettura di verifica e rollback. Se un errore interrompe anche il rollback, journal conservato e catalogo bloccato fino a recupero esplicito. Backup corrotti non promossi a validi. Una sola istanza modificante; nessuna promessa di atomicità multipla o resistenza garantita a perdita di alimentazione.
- Build Windows i386 riuscita, Lazarus 4.8/FPC 3.2.2/LCL Win32, solo warning preesistente MainFormOnTaskBar non portabile. Nessuna dipendenza aggiuntiva.
- fm_catalog_management_tests superato: CRUD/ID/campi, riferimenti e compatibilità/ordine/duplicati playlist, rischio bool e quattro legacy/conferme M05, FMP singolo/raccolta/procedura, identici/conflitti/scelte, invalidi/mancanti, export multiplo e reimportazione in catalogo vuoto, Unicode/multilinea, backup/read-only/rollback/recupero/corruzione/residui/conflitti esterni, indipendenza delle lavorazioni. Avviatore nativo mai chiamato. Riproduzione: `scripts/test-catalog-management.ps1 -Build`.
- Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M07\FerrumMachina.exe`, Catalogo, Pacchetti (specifica FMP ed esempi), LEGGIMI e SHA256. Nessuna GUI, Computer Use o screenshot durante il collaudo dell'agente. Nessun commit/push/merge M07; M08 non iniziata.

## Checklist manuale

1. CATALOGO: creare, modificare e duplicare un comando multilinea Unicode; controllare opzioni avanzate/parametri e rischio, poi eliminare con conferma. Verificare che un riferimento da procedura blocchi l'eliminazione e mostri il nome della procedura.
2. Creare/modificare/duplicare una playlist: ricerca, categorie, ordine Su/Giu e duplicati. Importarla nel banco alla successiva apertura della lavorazione, senza esecuzione automatica.
3. Importare i tre FMP, ripetere per identici e modificare una copia per conflitti comando/procedura; provare mantieni, aggiorna ed esame singolo. File corrotto/riferimento mancante devono bloccare senza modifiche parziali.
4. Esportare selezioni e procedure complete, reimportare in una copia pulita. Controllare le conferme M05 con rischio booleano e una vecchia lavorazione; verificare snapshot delle card invariati.

Limiti: collaudo grafico/funzionale M07 al proprietario; XP/USB e whoami R2 manuale restano pendenti. Cataloghi già corrotti richiedono recupero da backup valido prima dell'editor; non vengono corretti arbitrariamente. Nessuna nuova voce di manutenzione o catalogo completo aggiunto.
