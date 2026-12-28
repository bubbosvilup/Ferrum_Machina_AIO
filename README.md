# Ferrum Machina AIO

**Autore:** Nicco

Repository unico di Ferrum Machina (FM): applicazione, pacchetti e database. Sostituisce i repository separati ITHelper, FerrumMachina-Arsenal e FerrumMachina-BloatDB, di cui conserva l'intera cronologia.

| Cartella | Contenuto | Era |
|---|---|---|
| [App/](App) | Applicazione Ferrum Machina (Free Pascal / Lazarus), documentazione delle milestone, kit chiavetta `FM_Avvia.cmd` / `FM_Chiudi.cmd` | ITHelper |
| [Arsenal/](Arsenal) | Pacchetti FMP importabili in FM e i loro sorgenti PowerShell in `Arsenal/tools/` — [indice](Arsenal/INDEX.md) | FerrumMachina-Arsenal |
| [BloatDB/](BloatDB) | Database del bloatware per FM Debloat Modern | FerrumMachina-BloatDB |
| [StartupDB/](StartupDB) | Database dei programmi in avvio automatico per FM Controllo avvio: da spegnere o da lasciare | nuovo |

## Come si collegano

- **Debloat Modern** scarica `BloatDB/database.json` e **Controllo avvio** scarica `StartupDB/database.json` dal `main` di questo repository; entrambi hanno una copia incorporata per lavorare senza rete. Per aggiornare i riconoscimenti basta un commit su `main`.
- I pacchetti FMP si generano da `Arsenal/tools/*/build_fmp.py`, che leggono i database da `../BloatDB` e `../StartupDB`.
- `App/scripts/package-portable.ps1 -Arsenal ..\Arsenal` copia i pacchetti nella distribuzione portable.
- I report di Radiografia, Controllo avvio e Tagliando salvati sul Desktop vengono riportati sulla chiavetta da `FM_Chiudi.cmd`.

## Verifica

```
tools/verifica.sh
```

Valida i due database, controlla tutti i pacchetti FMP (struttura, riferimenti, INDEX) e, se `pwsh` è installato, esegue i test PowerShell di tutti gli strumenti. Non esegue comandi di manutenzione. Build e test dell'applicazione Pascal restano in `App/scripts` (Windows, stack Lazarus approvato).
