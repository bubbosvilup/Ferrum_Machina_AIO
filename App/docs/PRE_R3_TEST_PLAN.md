> Documento storico R2, precedente alla correzione R3.

# M00a R2 — verifica delle correzioni

**BUG-001 corretto e verificato sull'host Windows 11. BUG-002 ancora aperto: processo creato, risultato visibile non confermato. M00a non completata.**

## Provenienza dei risultati

Il [collaudo del proprietario](evidence/owner-manual-validation-r2.md) conferma sulla build precedente: avvio, drag/griglia, JSON, riavvio e posizione, appunti, TXT, offline, avvio/salvataggio USB FAT32/exFAT, avvio e funzioni essenziali XP SP3 x86. CMD è escluso dai risultati positivi, su XP e Windows 11. Non sono prove automatiche né osservazioni dell'agente. La regressione R2 va ripetuta.

## Prove automatiche R2

```powershell
.\scripts\build.ps1 -Cpu i386
.\dist\i386-win32\fm_storage_tests.exe
.\scripts\test-layout.ps1
.\scripts\package.ps1
```

- [Persistenza](evidence/bugfix-persistence-test.log): superata; JSON UTF-8, posizione/griglia, TXT, backup, recupero, corruzione, residui ed errori I/O.
- [Layout](evidence/bugfix-layout-test.log): superato; normale, ingrandita, massimizzata e ripristinata; area centrale/log adattivi; scrollbar necessarie/superflue; coordinate 480,480 e dimensioni card invariate; salvataggi attraverso il vero handler.
- [Unicode](evidence/bugfix-unicode-test.log): superato da copia in cartella con spazi/Unicode.
- [Scrittura negata](evidence/bugfix-write-denied.log): errore esplicito su ACL di cartella test dedicata; ACL ripristinata.
- [PE](evidence/bugfix-pe-summary.json): stessi 441 import statici della build precedente; nessuna nuova DLL/API importata.

Il test layout usa un eseguibile separato, escluso dalla distribuzione. Lo script crea una cartella nuova in build e conserva gli artefatti. Non avvia CMD. Il test di negazione scrittura supporta `--expect-write-denied <directory-di-test>` e va usato solo con cartelle dedicate.

## Osservazioni dirette dell'agente

Normale, massimizzazione e ripristino osservati tramite Computer Use. Pulsanti in alto, log in basso, banco esteso. Rimuovere i Range manuali conserva AutoScroll: nella LCL impostare Range disattiva AutoScroll. Persistenza e coordinate anche sotto scorrimento verificate dal test nativo LCL.

CMD: clic del vero pulsante, handler attivato, processo figlio e parametri `/D /K ver` osservati. Diagnostica esterna limitata a metadati console, senza leggerne il testo: cursore avanzato, buffer valido; ciò non prova leggibilità del risultato. Il proprietario riferisce finestra vuota. Nessuna acquisizione output introdotta in FM.

## Checklist manuale limitata a correzioni e regressioni

Usare l'eseguibile della cartella **Ferrum Machina M00a R2**. Registrare OS e SHA-256; le verifiche seguenti riguardano R2, conservando gli OK già dichiarati per la build precedente.

- [ ] Windows 11: normale → ingrandita → massimizzata → ripristinata; banco usa lo spazio disponibile, pulsanti in alto e log in basso.
- [ ] Spostare la card, scorrere se necessario, ridimensionare, salvare/riaprire: stessa posizione e JSON; card non ridimensionata.
- [ ] Apri terminale: nessun copia/incolla; console identificabile come “Ferrum Machina - verifica CMD”, versione Windows e prompt aperto. Annotare titolo effettivo e PID del log.
- [ ] Log distinto tra richiesta, creazione processo o errore dettagliato. Creazione processo non equivale a comando riuscito.
- [ ] Copia indipendente dal terminale; provare appunti e un'esportazione TXT dopo resize.
- [ ] Ripetere resize, posizione/riavvio e soprattutto CMD su XP SP3 x86. L'OK XP precedente non copre il terminale o le modifiche R2.
- [ ] Un ciclo sposta/salva/chiudi/riapri da ciascuna USB FAT32/exFAT già collaudata, senza formattarla.
- [ ] Ripetere il ciclo senza Internet; prova di regressione, non primo collaudo offline.

Prove di alimentazione/rimozione improvvisa non necessarie per questa regressione e non svolte. M00b e M01 non iniziate. [Protocollo precedente](PRE_R2_TEST_PLAN.md) conservato come storico.
