> Documento storico precedente a R2. Vedere il documento corrente.

# Collaudo M00a — Ferrum Machina

**Stato: in attesa di collaudo manuale XP SP3 x86 e USB FAT32/exFAT.** Prove del 7 dicembre 2026 su Windows 11 Home x64 10.0.26300, NTFS. Per ogni nuovo collaudo registrare OS/build, CPU, filesystem/supporto, hash dell'eseguibile, risultati e messaggi. Non equiparare analisi statica e avvio reale.

## Risultati osservati

| Prova | Risultato |
|---|---|
| Build i386 con Lazarus 4.8/FPC 3.2.2 | Superata; rebuild con SHA-256 identico |
| Round-trip JSON/UTF-8 | Superato: accenti, Ω, giapponese, a capo e virgolette |
| Posizione e griglia | Automatico superato; drag GUI a 168,120 e riavvio verificati |
| TXT | Test automatico e pulsante GUI superati; caratteri conservati |
| Backup iniziale e versione precedente | Superati |
| Principale corrotto, backup preservato | Superato; hash confrontati anche nella GUI |
| Recupero confermato | Superato; file principale uguale al backup, backup invariato |
| Recupero annullato | Superato; file invariati e salvataggio bloccato |
| Schema futuro e UTF-8 invalido | Rifiutati dai test |
| Temporaneo residuo | Errore, nessuna sovrascrittura o caricamento silenzioso |
| Errore sostituzione a file aperto | Superato; principale conservato, temporaneo ripulito |
| Directory inesistente / destinazione occupata | Errori espliciti verificati |
| Directory non scrivibile | ACL Deny Write su cartella dedicata, errore osservato; ACL ripristinata |
| Spazi/Unicode in directory e nome file | Superati; eseguibili copiati e prove nella cartella Prova portable città Ω |
| GUI e appunti | Osservati tramite Computer Use; clipboard esattamente ver |
| CMD /D /K ver | Processo osservato; versione visibile e prompt aperto confermati dal proprietario |
| Windows PowerShell | Eseguibile rilevato; versione 5.1.26100.9818 verificata via CLI |
| Assenza dipendenze extra | Otto DLL statiche OS; campione moduli runtime i386 solo sotto Windows |
| Rete fisicamente assente | Pendente; nessuna modifica alle schede di rete |
| Sistema non invasivo | Revisione sorgenti e funzioni osservate; confronto completo con snapshot OS pendente |
| Temi chiaro/scuro, glifi e DPI legacy | Pendente; osservato soltanto il tema corrente |

Log automatici e osservazioni GUI sono nella cartella [evidence](evidence/). Il primo avvio CMD con ShellExecuteW ha dato finestra vuota e non è contato come successo; dopo correzione a nuova console, il proprietario ha confermato il risultato.

## Ripetizione dei test automatici

```powershell
.\scripts\build.ps1 -Cpu i386
.\dist\i386-win32\fm_storage_tests.exe
.\scripts\package.ps1
objdump -p .\dist\i386-win32\ferrum_machina_m00.exe
```

Il test crea una directory univoca `test dati città Ω <data-ora>` accanto all'eseguibile, lasciando gli artefatti per ispezione. Nessun comando di manutenzione o terminale avviato dai test. Eseguirlo con CWD diverso dalla cartella del programma; ripetere da una copia in un percorso con spazi e Unicode. Il test di negazione scrittura supporta `--expect-write-denied <directory-di-test>`: deve ricevere una directory predisposta dal collaudatore, senza ACL su directory utente o di sistema.

## Checklist sintetiche per il proprietario

### Windows 11

- [x] Avvio GUI della build i386 e lettura directory locali.
- [x] Trascinamento, autosalvataggio e posizione al riavvio.
- [x] Copia ver, JSON UTF-8 e TXT.
- [x] Annullamento e conferma recupero backup valido.
- [x] CMD con versione visibile e prompt aperto (conferma del proprietario).
- [ ] Ripetizione del pacchetto consegnato su macchina pulita senza Lazarus/FPC.
- [ ] Ripetizione senza rete, cambio tema e verifica font/DPI.

### Windows XP SP3 x86 — tutto pendente

- [ ] Registrare versione SP3, CPU, hash e filesystem; usare solo cartella dedicata scrivibile.
- [ ] Copiare distribuzione; avviare senza installare runtime e annotare eventuali DLL/API mancanti.
- [ ] GUI, colori/testo leggibili, drag/griglia e riavvio con stessa posizione.
- [ ] JSON/TXT UTF-8, spazi/Unicode nei percorsi, appunti.
- [ ] Backup valido con principale corrotto: Annulla non altera; Ripristina recupera.
- [ ] CMD /D /K ver: output visibile e finestra aperta, prompt/path Unicode e codepage registrati.
- [ ] Rilevamento PowerShell assente/presente; nessuna richiesta UAC da M00a.
- [ ] Annotare errori e blocchi di sicurezza, senza cambiare le protezioni.

### Chiavetta USB FAT32 reale — tutto pendente

- [ ] Usare supporto dedicato già FAT32; registrare modello, filesystem e lettera.
- [ ] Copiare distribuzione e test in cartella con spazi/Unicode; lasciare dati reali altrove.
- [ ] Ripetere test automatici e GUI; JSON, backup, temporanei e TXT tutti accanto all'eseguibile.
- [ ] Chiudere FM, espellere regolarmente, reinserire e verificare posizione e UTF-8.
- [ ] Provare corruzione JSON e temporaneo residuo soltanto con dati sacrificabili.
- [ ] Registrare errori di scrittura ed eventuali limiti dei permessi.

### Chiavetta USB exFAT reale — tutto pendente

- [ ] Ripetere integralmente checklist FAT32 su supporto dedicato già exFAT.
- [ ] Registrare OS e driver: XP può richiedere supporto exFAT specifico; non installarlo senza autorizzazione.
- [ ] Verificare persistenza dopo espulsione regolare e reinserimento, senza inferire atomicità.

Nessuna formattazione autorizzata. Nessun hypervisor o immagine Windows autorizzato. Prove di interruzione, rimozione durante scrittura e perdita alimentazione: esclusivamente su dati sacrificabili e supporto dedicato, ancora pendenti. Nessuna garanzia di resistenza ai guasti ricavata dai soli test NTFS.

## M00b — protocollo futuro

Sola pianificazione: Intel legacy/moderno e ARM64 con FPC 3.2.2 candidato; bundle .app con dati fuori dal bundle firmato; firma ad-hoc ARM64, Developer ID/notarizzazione se necessarie, quarantena, Gatekeeper, App Translocation e scrivibilità esterna. Provare Terminale via AppleScript con Automazione accettata/negata e alternativa .command; spazi, Unicode, permessi, FAT32/exFAT. Nessuna prova macOS eseguita.
