# FM Radiografia

Check-up completo del PC in **sola lettura** (Windows 10/11, Windows PowerShell 5.1). Produce un esito a semaforo e un report HTML interattivo da mostrare o consegnare al cliente. Non modifica nulla.

Pacchetto: `Windows/Diagnostica/FM_Radiografia.fmp` (comando `fm-win-health-xray`).

## Cosa controlla

| Sezione | Controlli |
| --- | --- |
| Sistema | Modello, numero di serie, versione di Windows con **data di fine supporto**, uptime e avvio rapido, BIOS |
| Hardware | CPU, RAM con slot liberi (spunto per l'upgrade), scheda video e driver video mancante |
| Dischi e spazio | Allarme SMART, stato, **usura SSD**, temperatura, ore di accensione, errori di lettura, HDD di sistema (spunto per l'SSD), spazio libero |
| Batteria | Salute in % rispetto alla capacità di progetto, cicli, chimica (solo sui portatili) |
| Stabilità | Indice di affidabilità, **schermate blu con nome e causa probabile**, spegnimenti improvvisi classificati (schermata blu / pulsante / blocco o corrente), errori hardware WHEA, programmi che si bloccano |
| Driver e dispositivi | Dispositivi con errore e significato del codice (es. 28 = driver non installato); i dispositivi scollegati sono ignorati |
| Sicurezza e licenza | Antivirus (anche più di uno attivo), Defender, firewall, UAC, Secure Boot, TPM, BitLocker (promemoria chiave di ripristino), attivazione di Windows, punti di ripristino, compatibilità con Windows 11 (solo su Windows 10) |
| Aggiornamenti | Ultimo aggiornamento installato, installazioni fallite, riavvio in sospeso |
| Avvio e prestazioni | Tempo di avvio reale, programmi in avvio automatico, combinazione energetica |
| Rete | Schede attive, segnale Wi-Fi, accesso a Internet |
| Registro eventi | Eventi degli ultimi 30 giorni raggruppati e **spiegati in italiano**: significato, cosa fare, quante volte e quando. Gli avvisi innocui (DCOM 10016 e simili) sono raccolti e marcati come ignorabili; gli errori sconosciuti sono elencati per il tecnico |

La base di conoscenza (circa 60 eventi, 30 codici di schermata blu, codici di Gestione dispositivi, date di fine supporto) è incorporata nello script: funziona offline e non serve un database esterno.

## Report

Il report si salva come `FM_Radiografia_<PC>_<data>.html` e `.json`. La cartella si sceglie all'avvio; premendo Invio usa il Desktop. Il report si apre poi nel browser.

- **Vista Cliente:** linguaggio semplice e consigli. **Vista Tecnico:** dettagli, ID degli eventi e tabelle.
- Filtro "Solo problemi", ricerca, sezioni comprimibili, navigazione rapida.
- **Note del tecnico:** salvate nel browser e incluse nella stampa.
- **Stampa / PDF** con impaginazione dedicata. Tema chiaro e scuro automatici.

Il JSON è pensato per confronti futuri, come il "prima e dopo" del Tagliando.

## Sviluppo

```
python3 tools/radiografia/build_fmp.py
pwsh -NoProfile -File tools/radiografia/tests/Radiografia.Tests.ps1
```

- `FM_Radiografia.ps1`: motore; il modello HTML viene incorporato al posto di `'__FM_REPORT_TEMPLATE__'`.
- `report_template.html`: report con segnaposto `__FM_TITLE__` e `__FM_JSON__`. Non usare apici tipografici, perché in PowerShell valgono come apice: la build li rifiuta.
- I test simulano un portatile malandato e un desktop sano, e verificano che un controllo fallito resti isolato. Il collaudo reale su PC resta del proprietario.
