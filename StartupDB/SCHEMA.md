# StartupDB schema 1

UTF-8 JSON senza BOM, massimo 4 MiB, massimo 5000 voci. Radice: `format` = `ferrum-machina-startupdb`, `schema` = 1, `version` (`X.Y.Z`), `entries`. Nessun campo extra, nessuna chiave duplicata. Le regole complete sono in [tools/build.py](tools/build.py) e coincidono con quelle del client.

## Voce

| Campo | Contenuto |
|---|---|
| `id` | Stabile e univoco, `^[a-z0-9._-]{1,120}$`. Le voci prese da BloatDB hanno id `oem.<id BloatDB>`. |
| `name`, `vendor` | Nome leggibile e produttore. |
| `category` | `browser`, `communication`, `cloud`, `media`, `gaming`, `peripheral`, `hardware`, `oem`, `security`, `updater`, `utility`, `pup`, `windows`. Serve solo a raggruppare. |
| `safe` | `true` = si può spegnere dall'avvio; `false` = lasciare. `security` è sempre `false`. |
| `reason` | Che cos'è e perché parte con Windows. |
| `warning` | Cosa si perde spegnendolo; obbligatorio se `safe` è `false`. |
| `match` | Identità, vedi sotto. |
| `sources` | 1–16 URL HTTPS. |

## Identità (`match`)

Tutti i campi sono array, anche vuoti; confronti senza distinzione tra maiuscole e minuscole. Una voce riconosce un elemento di avvio se vale **almeno una** delle condizioni:

- `exe_names`: nome del file eseguibile avviato (`Spotify.exe`), senza percorso. Se `path_hints` non è vuoto, il percorso completo deve contenere anche una di quelle cartelle (`\Discord\`). Eseguibili generici (`Update.exe`, `Launcher.exe`…) richiedono sempre `path_hints`; interpreti e launcher di sistema (`rundll32.exe`, `cmd.exe`, `powershell.exe`…) non sono ammessi.
- `entry_names`: nome esatto della voce (valore del registro `Run`, nome del collegamento nella cartella Esecuzione automatica senza `.lnk`, nome dell'attività pianificata).
- `entry_prefixes`: inizio del nome della voce, almeno 5 caratteri, per nomi con un suffisso variabile (`MicrosoftEdgeAutoLaunch_…`, `GoogleUpdateTaskMachineCore{…}`).
- `appx_names`: nome del pacchetto AppX (`Name`, senza versione né editore) per le attività di avvio delle app dello Store e per i programmi avviati dalla cartella `WindowsApps`.

Ogni identità appartiene a una sola voce. Se un elemento corrisponde a più voci il client usa la più prudente (`safe: false` vince).

## Cosa controlla il client

Voci `Run` di HKLM (64 e 32 bit) e di ogni profilo utente caricato, cartelle Esecuzione automatica (utente e tutti gli utenti), attività pianificate con avvio all'accesso o all'avvio esterne a `\Microsoft\`, attività di avvio delle app AppX. Lo spegnimento usa gli stessi interruttori di Gestione attività (`StartupApproved`) o disattiva l'attività pianificata: non cancella nulla ed è reversibile. Il database non contiene comandi: nessun campo viene eseguito.

## Distribuzione

Il client scarica solo `database.json` dal percorso HTTPS fisso, senza inviare dati, con timeout e limite di dimensione, lo valida per intero e usa la copia incorporata se il download fallisce, se il file non è valido o se è più vecchio.
