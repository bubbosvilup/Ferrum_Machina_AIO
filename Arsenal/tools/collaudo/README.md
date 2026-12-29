# FM Collaudo rapido 1.1 — sorgenti

`Windows/Diagnostica/FM_Collaudo_Rapido.fmp` è **generato**: non modificarlo a mano. È anche l'ultimo passo della Preparazione PC nuovo.

## Uso

Collegare l'alimentatore, chiudere i programmi e avviare. Nessuna domanda, circa 6 minuti, nessuna modifica al PC. Alla fine: **SUPERATO**, **DA CONTROLLARE** o **NON SUPERATO**, con report sul Desktop pubblico.

| Controllo | Come | Durata |
|---|---|---|
| Dischi | Stato di Windows, SMART, usura, temperatura, errori di lettura | secondi |
| Dispositivi e driver | Codici di errore di Gestione dispositivi, esclusi quelli disattivati apposta | secondi |
| Internet, attivazione, antivirus | Pagina di prova Microsoft, licenza, Centro sicurezza | secondi |
| Data e ora | Fuso italiano, orologio confrontato con Internet | secondi |
| Cifratura del disco | Se BitLocker è attivo, consiglia di verificare che il cliente abbia la chiave di ripristino | secondi |
| Errori recenti | Ultimi 7 giorni: WHEA, schermate blu, spegnimenti improvvisi, disco | secondi |
| Processore | Tutti i core, calcoli con risultato noto; confronta la velocità iniziale e finale | 3 min |
| Memoria | 60% di quella libera, massimo 16 GB: scrive quattro schemi e li rilegge | 2 min |
| Errori durante la prova | Rilegge il registro eventi dall'inizio del collaudo | secondi |

## Come leggere il risultato

- **Il PC si spegne o si riavvia durante la prova:** il report resta sul Desktop e dice a quale prova era fermo.
- **Velocità calata oltre il 50%:** possibile surriscaldamento o alimentatore non adatto. Cali minori sono normali, soprattutto nei portatili.
- **Temperatura:** Windows non la fornisce in modo affidabile. Compare solo se il valore cambia davvero ed è indicativa; altrimenti "non disponibile".
- **Da provare a mano:** tastiera, touchpad, schermo, audio, microfono, webcam, porte USB, Wi-Fi e Bluetooth.
- **Limite:** trova i difetti evidenti. Non certifica la stabilità e non sostituisce MemTest86 o un test di ore.

Il carico ha una scadenza interna: finisce da solo anche se la finestra viene messa in pausa. `Ctrl+C` lo ferma.

## Rigenerare

```
python3 tools/collaudo/build_fmp.py
python3 tools/setup/build_fmp.py
pwsh -NoProfile -File tools/collaudo/tests/Collaudo.Tests.ps1
```

I test eseguono per davvero un carico breve su processore e memoria e verificano che un errore inserito apposta venga trovato. I controlli di Windows sono simulati: il collaudo su PC reali resta del proprietario.
