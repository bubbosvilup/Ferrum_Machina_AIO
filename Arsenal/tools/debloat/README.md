# FM Debloat Modern 3.4.0 — sorgenti

`Windows/Pulizia/FM_Debloat_OEM.fmp` è **generato**: non modificarlo a mano.

| File | Ruolo |
|---|---|
| `FM_Debloat_Modern.ps1` | Motore (Windows PowerShell 5.1). Il marcatore `__FM_EMBEDDED_DB__` viene sostituito dal database. |
| `build_fmp.py` | Incorpora BloatDB (gzip + Base64) e scrive il pacchetto FMP (ID stabile `fm-win-oem-debloat`). |
| `tests/Engine.Tests.ps1` | Validazione del database, abbinamento, protezioni, ambiti, righe di disinstallazione, fallback online. |
| `tests/Session.Tests.ps1` | Sessione interattiva completa su un PC simulato: nessuna operazione reale. |

## Rigenerare il pacchetto

```
python3 tools/debloat/build_fmp.py          # usa ../BloatDB/database.json
python3 tools/setup/build_fmp.py   # aggiorna anche la procedura "Preparazione PC nuovo"
pwsh -NoProfile -File tools/debloat/tests/Engine.Tests.ps1
pwsh -NoProfile -File tools/debloat/tests/Session.Tests.ps1
```

Rigenerare quando cambia il motore o per aggiornare la copia incorporata. Il motore scarica comunque l'ultima versione di `BloatDB/database.json` dal `main` di Ferrum_Machina_AIO quando c'è rete: per aggiungere bloatware basta aggiornare BloatDB, non serve reimportare il pacchetto in Ferrum Machina.

## Comportamento

1. Controlla amministratore, PowerShell 5.1 a 64 bit e Windows 10/11.
2. Identifica produttore, famiglia e modello (WMI, solo in locale).
3. Scarica `database.json` (HTTPS, 8 s, massimo 4 MiB, senza inviare dati) e lo valida integralmente. Usa la copia incorporata se manca la rete, se il file non è valido o se è più vecchio.
4. Fa l'inventario dei programmi (HKLM 64/32 bit e profili utente caricati) e delle app AppX (installate e di provisioning).
5. Abbina i programmi a BloatDB con nomi senza ® ™ © e publisher senza punteggiatura né forma societaria (`McAfee`, `McAfee, LLC` e `McAfee, Inc.` coincidono). Mostra **solo** il software riconosciuto, raggruppato per categoria, con preselezione dei soli elementi sicuri. Protezioni locali per driver, runtime, Store, framework e pacchetti di sistema.
6. Mostra cosa toglierebbe e fa **una sola domanda**, a tasto singolo. `1` e `2` partono subito e non chiedono altro.

| Tasto | Uso | Cosa toglie |
|---|---|---|
| `1` | PC nuovi, ricondizionati, formattati | Tutte le voci consigliate di BloatDB e gli antivirus in prova |
| `2` | PC dei clienti | Solo le voci consigliate **senza avvertenza** e McAfee |
| `3` | Scelgo io | Quelle selezionate a mano, come nella 3.1 |

## Modo automatico (1 e 2)

- Non crea punti di ripristino, che possono durare ore: blocca anche quelli che Windows Installer crea da solo, e alla fine rimette l'impostazione com'era. Con `3` si può chiedere.
- Rimuove le AppX per tutti gli utenti, poi gli MSI (`msiexec /x {GUID} /qn /norestart`), poi gli EXE.
- EXE: solo senza finestre, con la `QuietUninstallString` del produttore o con l'opzione silenziosa di Inno Setup (`unins000.exe` con il suo `.dat`) e NSIS (firma `NullsoftInst` nel file). Tutto il resto, comprese le firme non valide, finisce in "Da togliere a mano".
- Un disinstallatore fermo da 10 minuti non viene chiuso: si passa oltre e il report lo segnala.
- **McAfee**: sempre rimosso, per primo.
  - La suite usa lo strumento ufficiale MCPR, scaricato da mcafee.com e controllato nella firma. Chiede un codice a video e rifiuta l'uso silenzioso, quindi il tecnico resta davanti al PC circa un minuto; la pulizia prosegue da sola. Senza rete si apre il disinstallatore di McAfee.
  - I servizi e i driver della suite non vengono eliminati a mano: si rischia un PC senza rete o che non parte.
  - WebAdvisor va via con `/s`. I residui (servizio, processi, cartella, estensioni imposte a Chrome ed Edge) vengono eliminati, al riavvio se in uso.
- **Norton, Avast/AVG, Avira, TotalAV**: rimossi solo sui PC nuovi, subito dopo McAfee; se serve si apre la loro finestra. Sui PC dei clienti sono solo segnalati, perché possono essere pagati.
- L'elenco degli antivirus rimovibili è nel motore (`$FMAutoAv`), non nel database online.
- Dopo la rimozione di un antivirus il report dice se Microsoft Defender è attivo.
- HP Wolf Security, utility del produttore, funzioni hardware e integrazioni di Windows non vengono mai toccati: sono elencati in "Lasciati: da valutare".
- Report `FM_Debloat_<PC>_<data>.html` sul Desktop pubblico, riscritto dopo ogni rimozione. `FM_Chiudi.cmd` lo copia sulla chiavetta.
- Spegne le app promozionali che Windows installa da solo e i suggerimenti in Start e Impostazioni, per gli utenti con accesso effettuato: sono interruttori di Impostazioni, si possono riaccendere. Chi crea un nuovo utente dopo li ritrova accesi.
- Se non c'è bloatware chiede solo se spegnere questi suggerimenti; il report viene salvato comunque.
- Il riavvio non viene mai avviato dallo script; se serve, è indicato.

## Modo manuale (3)

Numeri e intervalli, `P` consigliati, `T` tutti, `N` nessuno, `D n` dettagli e fonti, `U` software del produttore non classificato, `V` protetti, `A` avanti, `Q` esci. Poi conferma e punto di ripristino facoltativo, a tasto singolo. Gli EXE senza riga silenziosa aprono il disinstallatore del produttore; una firma non valida chiede conferma. Alla fine ricontrollo dei disinstallatori rimasti aperti, riepilogo e report.
