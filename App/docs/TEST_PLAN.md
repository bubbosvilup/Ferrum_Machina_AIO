# M00a R3 — checklist di collaudo

**Windows 11: prova dal pulsante riuscita, output confermato dal proprietario. R3 su XP e supporti portable ancora da confermare.** M00a non dichiarata completata su tutti i target.

## Evidenze separate

- Test B/C tramite Win+R: eseguiti dal proprietario, esterni a FM; documentano CMD funzionante su Windows 11, non il pulsante.
- Test dal pulsante: clic eseguito dall'agente sulla build ShellExecuteW/open; proprietario conferma messaggio **FERRUM MACHINA TEST OK**, versione e prompt visibili senza copia/incolla. [Registrazione](evidence/r3-button-validation.md).
- Test automatici R3: persistenza, backup/errori, layout/scroll/coordinate, Unicode e scrittura negata superati. Non leggono output CMD e non attribuiscono esiti alle card.

## Riproduzione delle regressioni

```powershell
.\scripts\build.ps1 -Cpu i386
.\dist\i386-win32\fm_storage_tests.exe
.\scripts\test-layout.ps1
.\scripts\package.ps1
```

[Build](evidence/r3-shell-build.log), [persistenza](evidence/r3-persistence-test.log), [layout](evidence/r3-layout-test.log), [Unicode](evidence/r3-unicode-test.log), [ACL di test](evidence/r3-write-denied.log), [PE](evidence/r3-pe-summary.json).

## Checklist breve per il proprietario

Usare **Ferrum Machina M00a R3**, verificando SHA-256 in SHA256.txt. Non confondere la nuova build con R1/R2.

- [x] Windows 11, build R3 dal pulsante: output diagnostico, versione e prompt confermati manualmente durante il lavoro.
- [ ] Ripetere dalla cartella portable consegnata: premere soltanto Apri terminale, senza aprire CMD o incollare comandi manualmente.
- [ ] Verificare che compaiano **FERRUM MACHINA TEST OK**, versione Windows e prompt aperto. Annotare OS, hash ed eventuale messaggio del log.
- [ ] Ripetere su **Windows XP SP3 x86**. I precedenti OK XP non includono questa modalità di esecuzione.
- [ ] Ripetere da USB FAT32 ed exFAT, anche con percorso contenente spazi/Unicode; nessuna formattazione necessaria.
- [ ] Provare Copia indipendentemente: deve copiare `ver`, senza aprire il terminale.
- [ ] Regressione essenziale: spostare la card, ridimensionare, salvare/chiudere/riaprire; posizione invariata e TXT disponibile.
- [ ] Ripetere un ciclo offline, conservando il precedente risultato positivo come collaudo della build precedente.

Il codice shell >32 e il log “Avvio accettato” non sono prova di output visibile. Per un errore conservare codice shell, interprete, parametri e directory riportati; non modificare protezioni o impostazioni globali. START non è incluso: l'alternativa semplice è già risultata funzionante.

Nessuna cattura output, input simulato o attribuzione automatica esito. Layout/persistenza invariati in R3; marcatore echo temporaneo per questo collaudo. Nessun M01/M00b. [Checklist R2](PRE_R3_TEST_PLAN.md) conservata come storico.

## Menu M01 separato

La [checklist M01](M01_TEST_PLAN.md) distingue verifiche GUI dell'agente e test
LCL automatici dalle prove pendenti del proprietario. M00a conserva la sua
distribuzione e questa checklist; nessuna prova M01 sostituisce le regressioni
R3 XP/USB ancora pendenti.

## M02

[Test eseguiti e checklist per revisione](M02_REPORT.md). I test M02 usano
soltanto dati sintetici in cartelle dedicate; i risultati non sostituiscono
le regressioni R3 XP/USB pendenti. Nessuna prova del proprietario M02 ancora
registrata.
