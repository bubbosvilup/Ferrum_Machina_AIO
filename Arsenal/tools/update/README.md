# FM Update Manager 1.0 — sorgenti

`Windows/Configurazione/FM_Update_Manager.fmp` è **generato**: non modificarlo a mano. Il comando `fm-win-update-manager` è incluso anche nelle procedure Preparazione PC nuovo e Tagliando PC.

## Uso

1. Collegare alimentatore e Internet, meglio via cavo: prima dell'accesso alcune reti Wi-Fi non si collegano.
2. Avviare da FM con **Esegui**, oppure con **Copia** e incolla in Windows PowerShell aperto come amministratore, e scegliere:
   - `1` **PC da preparare**: aggiornamenti e driver;
   - `2` **PC del cliente**: aggiornamenti; i driver vengono solo segnalati;
   - `3` **Solo controllo**: elenca cosa manca, senza installare.
3. Confermare premendo `S`. Da qui si possono chiudere la finestra, lanciare `FM_Chiudi.cmd` e togliere la chiavetta.
4. Alla fine il report `FM_Aggiornamenti_<PC>_<data>.html` è sul Desktop, visibile a tutti gli utenti.

Dopo un accesso si apre da sola una finestra con l'avanzamento. Rilanciando il comando da FM si può guardare, riprendere o fermare la lavorazione.

## Come funziona

Il motore viene copiato in `%ProgramData%\FerrumMachina\UpdateManager` ed eseguito da un'attività pianificata temporanea come SYSTEM: subito, a ogni avvio e a ogni accesso. Ripete ricerca → download → installazione → riavvio se richiesto, finché una ricerca non trova più nulla da installare. Usa le API native di Windows Update (WUA), un aggiornamento alla volta.

| Trovato | Comportamento |
|---|---|
| Aggiornamenti di Windows, .NET, antivirus | installati |
| Driver consigliati | modo 1 installati, modo 2 segnalati |
| Driver facoltativi | modo 1 solo se il dispositivo è senza driver |
| Anteprime e facoltativi | non installati |
| Nuove versioni di Windows, anche tramite pacchetto di abilitazione | solo segnalate |
| BIOS e firmware | solo segnalati |
| Aggiornamenti che chiedono risposte | solo segnalati |

## Protezioni

- **Riavvii infiniti:** al massimo 10 riavvii, 15 ricerche, 25 ripartenze e 24 ore. Dopo 2 riavvii a vuoto il riavvio in sospeso viene ignorato.
- **Esecuzioni duplicate:** blocco globale; l'attività non parte due volte.
- **Connessione persa:** nuovi tentativi per 60 minuti, poi si ferma con un report.
- **Aggiornamento fallito:** due tentativi, poi passa agli altri e lo segnala. Lo stesso vale per quelli che si ripresentano dopo l'installazione.
- **File di ripresa:** cartella scrivibile solo da SYSTEM e amministratori, impronta SHA-256 del motore, scrittura con scambio e copia precedente. Se lo stato non è leggibile non fa nulla ed elimina le attività.
- **Batteria sotto il 30%:** aspetta l'alimentatore per un'ora. **Meno di 5 GB liberi:** si ferma.
- **Pulizia:** alla fine elimina attività e motore. Se non ci riesce, Windows elimina le attività dopo tre giorni. Restano `stato.json` e `registro.txt`.

Non modifica criteri, servizi, pause o server di aggiornamento. Se BitLocker chiede un PIN all'accensione, avvisa che ogni riavvio aspetterà il tecnico.

## Uso da altri moduli

`stato.json` (`format: fm-update-manager`, `schema: 1`) è leggibile da tutti. La lavorazione è conclusa quando `status` vale `finito` o `fermato`; `items` elenca gli esiti, `left` ciò che è stato solo segnalato, `no_driver` i dispositivi scoperti.

## Rigenerare

```
python3 tools/update/build_fmp.py
python3 tools/setup/build_fmp.py
python3 tools/tagliando/build_fmp.py
pwsh -NoProfile -File tools/update/tests/Update.Tests.ps1
```

I test simulano Windows Update, riavvii, perdita di connessione e file rovinati. **Attività pianificate, permessi della cartella e Windows Update veri non sono stati provati:** il collaudo su PC reali resta del proprietario.
