# FM Debloat Modern 3.1.1 — sorgenti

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
6. Comandi: numeri e intervalli, `P` consigliati, `T` tutti, `N` nessuno, `D n` dettagli e fonti, `U` software del produttore non classificato (per migliorare BloatDB), `V` protetti, `A` avanti, `Q` esci.
7. Conferma `Sei sicuro? (s/n)`, poi `Crea punto di ripristino? (s/n)`.
8. Rimozione: prima le AppX (per tutti gli utenti, con fallback per l'utente corrente e deprovisioning), poi MSI (`msiexec /x {GUID} /passive /norestart`, con nuovi tentativi se è in corso un'altra installazione) ed EXE. Per gli EXE usa la `QuietUninstallString` registrata dal produttore, altrimenti il disinstallatore interattivo. L'eseguibile deve essere locale, in Program Files, ProgramData o nell'AppData dell'utente, non un launcher generico, e con firma valida (se non è valida chiede conferma).
9. Verifica finale, ricontrollo dei disinstallatori rimasti aperti e riepilogo. Il riavvio non viene mai avviato dallo script.
