# FM Controllo avvio 1.1 — sorgenti

`Windows/Ottimizzazione/FM_Controllo_Avvio.fmp` è **generato**: non modificarlo a mano.

| File | Ruolo |
|---|---|
| `FM_Controllo_Avvio.ps1` | Motore (Windows PowerShell 5.1). Il marcatore `__FM_EMBEDDED_DB__` viene sostituito da StartupDB. |
| `build_fmp.py` | Incorpora StartupDB (gzip + Base64) e scrive il pacchetto FMP (ID stabile `fm-win-startup-check`). |
| `tests/Avvio.Tests.ps1` | Validazione del database, lettura dei comandi, abbinamento, byte di StartupApproved, sessione interattiva simulata. |

## Rigenerare il pacchetto

```
python3 tools/avvio/build_fmp.py      # usa ../StartupDB/database.json
python3 tools/setup/build_fmp.py      # aggiorna anche la procedura "Preparazione PC nuovo"
pwsh -NoProfile -File tools/avvio/tests/Avvio.Tests.ps1
```

Il motore scarica comunque l'ultima versione di `StartupDB/database.json` dal `main` di Ferrum_Machina_AIO quando c'è rete: per aggiungere programmi basta aggiornare StartupDB.

## Comportamento

1. Controlla amministratore, PowerShell 5.1 a 64 bit e Windows 10/11.
2. Scarica `database.json` (HTTPS, 8 s, massimo 4 MiB, senza inviare dati) e lo valida. Usa la copia incorporata se manca la rete, se il file non è valido o se è più vecchio.
3. Legge gli elementi di avvio: voci `Run` di HKLM (64 e 32 bit) e di ogni profilo con accesso effettuato, cartelle Esecuzione automatica (tutti gli utenti e ogni profilo), attività pianificate all'accesso o all'avvio fuori da `\Microsoft\`, attività di avvio delle app dello Store. Per ognuna indica se è accesa o già spenta.
4. Abbina ogni elemento a StartupDB (eseguibile e cartella, nome della voce o prefisso, pacchetto AppX). In caso di più voci vale la più prudente. Raggruppa in **DA SPEGNERE**, **DA LASCIARE** e **NON CLASSIFICATI**.
5. Fa **una sola domanda**, a tasto singolo: `1` spegne subito tutti gli elementi sicuri, `2` apre l'elenco completo, `Q` esce. Preseleziona solo gli elementi da spegnere. Gli antivirus e i componenti nella cartella di Windows sono bloccati. Gli elementi da lasciare e quelli non classificati si possono scegliere a mano, con avviso.
6. Con `2`: numeri e intervalli, `P` solo sicuri, `N` nessuno, `D n` dettagli (cosa è, cosa si perde, fonti), `R` riattiva elementi spenti, `A` avanti, `Q` esci.
7. Con `2` chiede una conferma, con avviso se tra i selezionati ci sono elementi da lasciare.
8. Spegnimento reversibile, come Gestione attività: per registro e cartelle scrive il valore `StartupApproved` (primo byte `03` + data), per le attività pianificate usa `Disable-ScheduledTask`, per le app dello Store imposta `State = 1`. Nulla viene cancellato o disinstallato. Ogni modifica viene riletta per verificarla.
9. Riepilogo e report sempre salvato sul Desktop (`FM_Avvio_<PC>_<data>.txt`), che `FM_Chiudi.cmd` riporta sulla chiavetta insieme ai report della Radiografia.

I profili utente senza accesso effettuato non vengono letti. Il collaudo reale su PC resta del proprietario.
