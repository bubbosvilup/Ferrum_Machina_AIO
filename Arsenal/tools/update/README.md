# FM Update Manager 1.2 — sorgenti

`Windows/Configurazione/FM_Update_Manager.fmp` è **generato**: non modificarlo a mano. Il comando `fm-win-update-manager` è incluso anche nelle procedure Preparazione PC nuovo e Tagliando PC.

## Uso

1. Collegare alimentatore e Internet, meglio via cavo: prima dell'accesso alcune reti Wi-Fi non si collegano.
2. Avviare da FM con **Esegui**, oppure con **Copia** e incolla in Windows PowerShell aperto come amministratore, e scegliere:
   - `1` **Aggiorna tutto**;
   - `2` **Solo controllo**: elenca cosa manca, senza installare.
3. Confermare premendo `S`. Da qui si possono chiudere la finestra, lanciare `FM_Chiudi.cmd` e togliere la chiavetta.
4. Alla fine il report `FM_Aggiornamenti_<PC>_<data>.html` è sul Desktop, visibile a tutti gli utenti.

Dopo un accesso si apre da sola una finestra con l'avanzamento. Rilanciando il comando da FM si può guardare, riprendere o fermare la lavorazione.

## Come funziona

Il motore viene copiato in `%ProgramData%\FerrumMachina\UpdateManager` ed eseguito da un'attività pianificata temporanea come SYSTEM: subito, a ogni avvio e a ogni accesso. Ripete ricerca → download → installazione → riavvio se richiesto, finché non resta nulla. Usa le API native di Windows Update (WUA), un aggiornamento alla volta.

| Trovato | Comportamento |
|---|---|
| Aggiornamenti di Windows, .NET, antivirus, anteprime e facoltativi | installati |
| Altri prodotti Microsoft | installati: attiva l'opzione "Ricevi aggiornamenti per altri prodotti Microsoft", che resta attiva |
| Driver, anche facoltativi | installati |
| Nuove versioni dello stesso Windows | installate |
| BIOS e firmware | installati per ultimi, solo con l'alimentatore collegato |
| Passaggio da Windows 10 a 11 | solo segnalato |
| Aggiornamenti che chiedono risposte | solo segnalati |

All'inizio sincronizza l'orologio, spesso sbagliato sui PC nuovi, e chiede allo Store di aggiornare le app. Quest'ultima parte la completa Windows in sottofondo: non compare nel report e non se ne aspetta la fine.

Finché lavora, Debloat, Allestimento, Controllo avvio, Tagliando e Collaudo non partono: il PC potrebbe riavviarsi.

Quando è finito davvero:

1. se qualcosa aspetta un riavvio, anche installato da Windows per conto suo, riavvia e ricomincia;
2. se una ricerca è vuota ma si è installato qualcosa, fa un riavvio di verifica;
3. poi servono tre ricerche vuote di fila, a 5 minuti l'una dall'altra. Un PC già aggiornato richiede quindi circa 10 minuti.

Senza `DeploymentAction` la ricerca di Windows restituisce solo gli aggiornamenti non facoltativi: per questo le ricerche sono due.

## Protezioni

- **Riavvii infiniti:** al massimo 15 riavvii, 40 ricerche, 40 ripartenze e 24 ore. Dopo 2 riavvii a vuoto il riavvio in sospeso viene ignorato.
- **Esecuzioni duplicate:** blocco globale; l'attività non parte due volte.
- **Connessione persa:** nuovi tentativi per 60 minuti, poi si ferma con un report. Se Internet c'è ma un solo file non arriva, dopo 3 minuti lo segna e passa agli altri.
- **Nuove versioni di Windows e BIOS:** partono solo dopo il riavvio degli aggiornamenti precedenti. Prima del BIOS BitLocker viene sospeso fino al riavvio; se non si riesce, il BIOS non viene toccato.
- **Windows Update bloccato:** dopo tre errori riavvia e riprova, al massimo due volte.
- **Aggiornamento fallito:** tre tentativi, con un riavvio in mezzo, poi passa agli altri e lo segnala. Lo stesso vale per quelli che si ripresentano dopo l'installazione. Se Windows non propone più un aggiornamento fallito, perché sostituito, non viene segnalato.
- **File di ripresa:** cartella scrivibile solo da SYSTEM e amministratori, impronta SHA-256 del motore, scrittura con scambio e copia precedente. Se lo stato non è leggibile non fa nulla ed elimina le attività.
- **Batteria sotto il 30%, o BIOS da aggiornare a batteria:** aspetta l'alimentatore per un'ora. **Meno di 5 GB liberi:** si ferma.
- **Pulizia:** alla fine elimina attività e motore. Se non ci riesce, Windows elimina le attività dopo tre giorni. Restano `stato.json` e `registro.txt`.

Non modifica criteri, pause o server di aggiornamento. Se BitLocker chiede un PIN all'accensione, avvisa che ogni riavvio aspetterà il tecnico.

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
