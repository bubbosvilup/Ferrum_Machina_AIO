# FM Report finale 1.0 — sorgenti

`Windows/Diagnostica/FM_Report_Finale.fmp` è **generato**: non modificarlo a mano. È l'ultimo passo di Preparazione PC nuovo e Tagliando PC.

## Uso

Avviarlo a lavori finiti. Nessuna domanda. Crea `FM_Report_<PC>_<data>.html` sul Desktop pubblico e lo apre.

| Verdetto | Quando |
|---|---|
| **PRONTO** | Nessuna cosa da fare |
| **DA COMPLETARE** | Restano cose da fare a mano, un passo senza report o un riavvio |
| **NON PRONTO** | Guasto, collaudo non superato, modulo interrotto o aggiornamenti ancora in corso |

Sotto il verdetto: cosa resta da fare, consigli, lavori eseguiti. I dettagli si aprono con un clic e non vengono stampati.

## Come funziona

- Legge i report degli altri moduli degli **ultimi 7 giorni** da Desktop pubblico, Desktop di chi usa il PC e archivio. Non esegue controlli propri, salvo riavvio in sospeso e Update Manager ancora al lavoro.
- Per ogni modulo vale l'ultima esecuzione; le precedenti restano nei dettagli. Dopo aver sistemato qualcosa, rilanciare il modulo e poi il Report finale. Le cose fatte a mano, senza rilanciare il modulo, restano elencate.
- Salvato il foglio, **sposta** i report singoli in `%ProgramData%\FerrumMachina\Report`. `FM_Chiudi.cmd` copia sulla chiavetta anche quelli.
- La Radiografia è di prima dei lavori: guasti, schermate blu e licenza sono da fare; antivirus e driver video da ricontrollare; la batteria è un consiglio; il resto è nei dettagli.
- Una Radiografia salvata in una cartella diversa dal Desktop non viene trovata.
- Dai report si copia solo testo, mai HTML.

I test usano i generatori di report veri degli altri moduli: se uno cambia formato, falliscono.

## Rigenerare

```
python3 tools/report/build_fmp.py
python3 tools/setup/build_fmp.py
python3 tools/tagliando/build_fmp.py
pwsh -NoProfile -File tools/report/tests/Report.Tests.ps1
```

Provato solo in simulazione: da collaudare su PC reali Windows 10 e 11.
