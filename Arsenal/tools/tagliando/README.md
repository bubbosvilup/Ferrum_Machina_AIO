# FM Tagliando PC 1.0 — sorgenti

`Windows/Ottimizzazione/FM_Tagliando_PC.fmp` è **generato**: non modificarlo a mano. Contiene il comando Tagliando (`fm-win-tagliando`) e la procedura **Tagliando PC**: Radiografia → Debloat → Controllo avvio → [Update Manager](../update/README.md) → Tagliando.

## Uso

1. Leggere il semaforo iniziale.
2. Scegliere `1` Veloce, `2` Completo (consigliato) o `3` Scelgo io.
3. Rispondere alle eventuali domande su Cestino e Windows.old, poi confermare con `s`.
4. Alla fine consegnare il report che si apre da solo e riavviare.

Dopo la conferma c'è una sola altra domanda possibile, subito all'inizio: se il punto di ripristino non riesce.

| Operazione | Veloce | Completo |
|---|---|---|
| Punto di ripristino | sì | sì |
| File temporanei e rapporti di errore più vecchi di 7 giorni | sì | sì |
| Download di Windows Update e cache di Ottimizzazione recapito | sì | sì |
| Da Risparmio di energia a Bilanciato (solo se attivo) | sì | sì |
| TRIM degli SSD interni | sì | sì |
| Meno animazioni; app in background ferme (solo Windows 10) | PC modesti | PC modesti |
| Controllo disco in sola lettura, DISM RestoreHealth, SFC | no | sì |
| DISM StartComponentCleanup, senza ResetBase | no | sì |
| Deframmentazione degli HDD interni | no | sì |
| Cestino, Windows.old | domanda | domanda |

PC modesto: fino a 4 GB di RAM, Windows su HDD oppure al massimo 2 processori logici.

## Protezioni

- **Disco con allarme:** si ferma e, se si continua, esclude tutte le operazioni lunghe.
- **Riavvio in sospeso:** consiglia di riavviare prima. La cache degli aggiornamenti e l'archivio componenti non vengono toccati.
- **Utente giusto:** gli effetti visivi si applicano a chi sta usando il PC, anche se FM è elevato con un altro amministratore.
- **Annullamento:** la voce `4` ripristina effetti visivi, app in background ed energia. I valori originali sono in `%ProgramData%\FerrumMachina\tagliando.json`, che resta sul PC. I file eliminati non si recuperano.
- La pulizia non segue collegamenti o giunzioni e lascia i file in uso.
- Esclusi di proposito: pulizia del registro, servizi disattivati, modifiche a Defender, file di paging e cache dei browser (c'è FM Privacy Cleaner).

L'esito di SFC si legge dalle righe `[SR]` di `CBS.log`, uguali in ogni lingua. Il tempo di avvio "dopo" compare rilanciando il Tagliando dopo qualche riavvio.

## Rigenerare

```
python3 tools/tagliando/build_fmp.py
pwsh -NoProfile -File tools/tagliando/tests/Tagliando.Tests.ps1
```

I test simulano il sistema; la pulizia viene provata su cartelle finte. Il collaudo su PC reali resta del proprietario.
