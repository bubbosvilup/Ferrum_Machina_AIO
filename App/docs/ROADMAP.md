# Roadmap — Ferrum Machina

| Milestone | Ambito | Stato |
|---|---|---|
| M00a | Fattibilità Windows | R3 approvata per proseguire Windows; regressioni R3 XP SP3 e USB FAT32/exFAT pendenti |
| M00b | Fattibilità macOS | Non iniziata; sola pianificazione |
| M01 | Menu principale da descrizione testuale autorizzata | Approvata e consolidata su origin/main: 7ba3a052c102d04782d7ee0e1975d0a865aadcf1 |
| M02 | Gestione lavorazioni | Approvata, consolidata in main al checkpoint 9ccf29d |
| M03 | Area di lavoro e card | R2 collaudata e approvata dal proprietario; consolidata su origin/main a 87f146c, incluso il checkpoint locale becd81b |
| M04 | Catalogo, ricerca e importazione | Approvata dal proprietario e consolidata su origin/main al checkpoint 4d1923f |
| M05 | Esecuzione nativa e risoluzione parametri | Consolidata su origin/main a 7e58697; collaudo manuale positivo salvo whoami R2, con test console positivo e verifica manuale pendente |
| M06 | Esportazione TXT della lavorazione | Approvata dopo esclusione del rumore degli spostamenti, consolidata su origin/main a f02ffea |
| M07 | Comandi e procedure personalizzate | M07, R2, R3 consolidate in main; R4 (kit chiavetta, lavorazioni 8 MiB, revisione) compilata in cross-build e testata su console Linux, build/test Windows e collaudo manuale pendenti al proprietario |
| M08 | Tagliando PC | Comando 1.1.0 e procedura 1.4.0 per Windows 10/11 in [Arsenal](../../Arsenal/tools/tagliando/README.md); collaudo su PC reali pendente al proprietario |
| M08b | Automazione delle lavorazioni | Obiettivo: ridurre il tempo del tecnico davanti al PC. Due flussi distinti con moduli condivisi: vedere [piano](AUTOMAZIONE_LAVORAZIONI.md). Moduli scritti: Update Manager, Debloat, Allestimento, Tagliando, Collaudo rapido, Report finale. Manca la regia dei due flussi; collaudo su PC reali in corso dal proprietario |
| M09 | Collaudo multipiattaforma e distribuzione portable | Non iniziata |

M00a e M00b hanno criteri indipendenti. Il proprietario approva R3 e autorizza espressamente M01 Windows nonostante i collaudi pendenti. Nessuna prova XP/USB pendente è dichiarata superata. M00b resta non iniziata; PowerPC escluso.

Prima di M01: consolidare M00a su main, verificare il commit su origin/main e partire da quel checkpoint sul branch feature/m01-main-menu. Consolidamento M01 con commit, integrazione e push su main ora autorizzato dal proprietario. M02 senza commit/push/merge. Approvazione progettuale e completamento di tutti i collaudi sono stati distinti.

Il prototipo M00a resta una verifica tecnica separata. M01 usa la descrizione testuale, espressamente autorizzata anche senza gli originali: vedere [wireframes](wireframes/README.md) e [report M01](M01_REPORT.md). Catalogo, banco multicard e motore definitivo di esecuzione restano fuori ambito. M02 realizzata dal checkpoint M01 verificato; vedere [report M02](M02_REPORT.md). M03 e M00b non iniziate.

## M00b — pianificazione, nessuna implementazione autorizzata

Target: Intel legacy, Intel moderno e Apple Silicon; FPC 3.2.2 primo candidato anche ARM64. Altre toolchain solo con incompatibilità documentata e approvazione. Determinare versioni OS minime, SDK, LCL Cocoa/Carbon legacy con prove effettive.

Distribuzione mediante bundle `.app`: cartella di distribuzione = directory contenente il bundle, non `Contents/MacOS`. Dati e cataloghi modificabili fuori dal bundle firmato. Il codice macOS iniziale è un esperimento non verificato, non soddisfa questo packaging e non è una distribuzione supportata.

Collaudare firma ad-hoc ARM64, avvio Apple Silicon, eventuali Developer ID/notarizzazione, quarantena, Gatekeeper, App Translocation, scrivibilità e supporti FAT32/exFAT. Posizione translocata o non scrivibile: errore chiaro, nessun fallback silenzioso. Non disattivare protezioni.

Terminale: valutare AppleScript, autorizzazioni di Automazione e rifiuto; alternativa `.command`, permessi su rimovibili, quarantena, spazi e Unicode. Nessun supporto macOS dichiarato finché persistenza portable ed esecuzione nativa non sono collaudate. Nessuna prova macOS svolta in M00a.
