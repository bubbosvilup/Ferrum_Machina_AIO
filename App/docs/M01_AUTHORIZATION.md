# Ferrum Machina — Consolidamento M00a R3 e implementazione M01

Il proprietario ha approvato la build R3 e autorizza il consolidamento del lavoro su main, seguito dall'implementazione di M01.

## 1. Approvazione M00a

La soluzione ShellExecuteW con verbo open è approvata.

L'esecuzione automatica e visibile del comando dal pulsante di Ferrum Machina è stata confermata dal proprietario su Windows 11.

BUG-001 e BUG-002 sono considerati risolti sul sistema di sviluppo.

Lo stack Free Pascal 3.2.2 i386, Lazarus 4.8 e LCL Win32 è approvato per proseguire lo sviluppo Windows.

Restano pendenti:

- Regressione R3 su Windows XP SP3.
- Regressione R3 su USB FAT32.
- Regressione R3 su USB exFAT.
- M00b: fattibilità macOS.

Il proprietario autorizza esplicitamente l'avanzamento nonostante questi collaudi pendenti.

Non dichiararli superati.

Aggiornare la documentazione distinguendo l'approvazione del proprietario dal completamento di tutti i collaudi previsti.

## 2. Consolidamento Git

Prima di implementare M01:

- Verificare lo stato della repository.
- Verificare il branch corrente.
- Verificare il remote origin.
- Ispezionare tutte le modifiche effettuate durante M00.
- Eseguire git diff --check.
- Verificare che non siano presenti credenziali, dati personali dei clienti, file temporanei o artefatti di compilazione da includere accidentalmente.
- Preservare sorgenti, documentazione, test, script ed evidenze pertinenti.
- Verificare che i wireframe originali siano presenti nella documentazione.
- Non inventare eventuali wireframe mancanti.
- Aggiornare README, ROADMAP, COMPATIBILITY e M00_REPORT con lo stato approvato.
- Eseguire la build e i test di regressione disponibili.

Il proprietario autorizza commit e push su main per il consolidamento M00a R3.

Messaggio commit suggerito:

feat: establish Ferrum Machina Windows foundation

Non utilizzare force push.

Non alterare la cronologia Git esistente.

Se il remote contiene modifiche inattese, fermarsi e riportare il problema.

Verificare che il commit sia effettivamente presente su origin/main.

Registrare l'hash del checkpoint.

## 3. Avvio M01

Dopo il consolidamento, creare il branch:

feature/m01-main-menu

Partire dal checkpoint appena verificato su origin/main.

Implementare esclusivamente M01.

## 4. Obiettivo M01

Realizzare la prima schermata reale di Ferrum Machina.

Seguire fedelmente il wireframe originale del menu principale fornito dal proprietario.

La schermata tecnica M00 deve essere preservata come strumento di collaudo separato, non come schermata iniziale dell'applicazione definitiva.

Non eliminare le funzionalità tecniche già verificate.

Riutilizzare le unità esistenti quando necessario, senza duplicare inutilmente il codice.

## 5. Interfaccia

Il menu principale deve contenere esclusivamente:

- Titolo FERRUM MACHINA nella parte superiore, centrato.
- Pulsante NUOVA, centrato.
- Pulsante CARICA, centrato sotto NUOVA.
- Pulsante EXIT in basso a destra.
- Versione e nome autore in basso a sinistra.

Utilizzare una finestra proporzionata al wireframe, orientata verticalmente.

Non utilizzare un'interfaccia massimizzata all'avvio.

Garantire:

- Layout coerente durante il ridimensionamento.
- Testo leggibile.
- Contrasto adeguato.
- Pulsanti facilmente identificabili.
- Posizionamento stabile degli elementi.
- Compatibilità con risoluzioni ridotte e sistemi legacy.
- Funzionamento con mouse e tastiera.

Utilizzare componenti LCL semplici.

Non introdurre framework grafici aggiuntivi.

Non aggiungere menu, toolbar, dashboard, sidebar, schermate di configurazione, animazioni o elementi non richiesti.

Lo stile grafico definitivo verrà eventualmente perfezionato dal proprietario dopo aver visto la prima implementazione.

## 6. Comportamento dei pulsanti

NUOVA:

Predisporre l'evento di apertura della futura schermata Nuova lavorazione.

CARICA:

Predisporre l'evento di apertura della futura selezione lavorazione.

Poiché la gestione delle lavorazioni appartiene a M02, in M01 questi due eventi possono mostrare un semplice messaggio temporaneo che identifichi la funzionalità prevista.

Non implementare anticipatamente M02.

EXIT:

Chiudere correttamente l'applicazione.

Verificare anche la chiusura mediante il pulsante nativo della finestra.

## 7. Identità dell'applicazione

Nome: Ferrum Machina.

Abbreviazione: FM.

Versione iniziale proposta: 0.1.0.

Firma autore provvisoria: Nicco.

Centralizzare nome, versione e autore in semplici costanti, modificabili senza intervenire sul layout.

Non inventare cognomi o altre informazioni personali.

L'eseguibile principale deve chiamarsi:

FerrumMachina.exe

Mantenere separato l'eseguibile del prototipo tecnico M00a.

## 8. Vincoli permanenti

- Offline only.
- Nessuna IA.
- Nessuna rete.
- Nessun database.
- Nessuna installazione sul dispositivo cliente.
- Nessuna nuova dipendenza runtime.
- Nessun cambio di stack.
- Preservare la compatibilità obiettivo con Windows XP SP3.
- Non modificare la soluzione ShellExecuteW approvata.
- Non compromettere la persistenza JSON già verificata.
- Nessuna architettura speculativa.

## 9. Verifiche

Compilare l'applicazione Windows i386.

Eseguire i test di regressione M00a.

Verificare:

- Avvio del menu principale.
- Posizionamento degli elementi.
- Ridimensionamento.
- Navigazione da tastiera.
- Funzionamento dei tre pulsanti.
- Chiusura corretta.
- Assenza di dipendenze runtime aggiuntive.

Ripetere l'analisi PE sull'eseguibile principale.

Predisporre una distribuzione portable M01 separata dalle distribuzioni precedenti.

Fornire uno screenshot della schermata effettivamente implementata, se gli strumenti disponibili lo consentono.

Non dichiarare superati test non effettuati.

## 10. Consegna

Fornire:

- Hash del commit M00a consolidato.
- Conferma effettiva del push su origin/main.
- Branch di sviluppo M01.
- File creati e modificati.
- Risultati della build.
- Risultati dei test.
- Dimensione dell'eseguibile.
- Percorso assoluto della distribuzione portable.
- Screenshot del menu principale, se disponibile.
- Limiti e collaudi pendenti.

Le modifiche M01 devono rimanere disponibili per la revisione del proprietario.

Non effettuare commit, push o merge delle modifiche M01 senza ulteriore autorizzazione.

Non iniziare M02.

Non iniziare M00b.

Fermarsi alla consegna di M01.