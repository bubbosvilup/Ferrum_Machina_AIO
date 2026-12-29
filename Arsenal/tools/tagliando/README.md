# FM Tagliando PC 1.1 — sorgenti

`Windows/Ottimizzazione/FM_Tagliando_PC.fmp` è **generato**: non modificarlo a mano. Contiene il comando Tagliando (`fm-win-tagliando`) e la procedura **Tagliando PC**: Radiografia → Debloat → Controllo avvio → [Update Manager](../update/README.md) → Tagliando → [Report finale](../report/README.md).

## Uso

1. Leggere il semaforo iniziale.
2. Premere un tasto:

| Tasto | Cosa fa |
|---|---|
| `1` | Tagliando completo (consigliato), senza altre domande |
| `2` | Veloce: solo pulizia e ottimizzazione, senza altre domande |
| `3` | Scelgo io: elenco delle operazioni, poi conferma |
| `4` | Annulla le impostazioni cambiate da un Tagliando precedente (solo se ce ne sono) |
| `Q` | Esce senza modifiche |

3. Alla fine consegnare il report che si apre da solo e riavviare.

| Operazione | Veloce | Completo |
|---|---|---|
| Punto di ripristino (può durare ore) | no, solo con `3` | no, solo con `3` |
| File temporanei e rapporti di errore più vecchi di 7 giorni | sì | sì |
| Download di Windows Update e cache di Ottimizzazione recapito | sì | sì |
| Da Risparmio di energia a Bilanciato (solo se attivo) | sì | sì |
| TRIM degli SSD interni | sì | sì |
| Meno animazioni; app in background ferme (solo Windows 10) | PC modesti | PC modesti |
| Controllo disco in sola lettura, DISM RestoreHealth, SFC | no | sì |
| DISM StartComponentCleanup, senza ResetBase | no | sì |
| Deframmentazione degli HDD interni | no | sì |
| Cestino, Windows.old (irreversibili) | solo segnalati nel report | solo segnalati nel report |

PC modesto: fino a 4 GB di RAM, Windows su HDD oppure al massimo 2 processori logici.

## Protezioni

- **Disco con allarme:** consiglia di uscire e salvare i dati; se si prosegue, esclude tutte le operazioni lunghe.
- **Riavvio in sospeso:** consiglia di riavviare prima. La cache degli aggiornamenti e l'archivio componenti non vengono toccati; SFC viene saltato se c'è una riparazione in attesa.
- **Punto di ripristino:** solo se scelto con `3`; se non riesce, chiede se continuare.
- **Operazione bloccata:** limite di 2 ore per ogni DISM, 90 minuti per SFC, 3 ore per ogni disco da deframmentare. Il programma non viene chiuso, perché interromperlo può danneggiare Windows: le altre operazioni lunghe vengono saltate, il PC resta sveglio finché la finestra è aperta e il riepilogo lo segnala.
- **Batteria sotto il 40% senza alimentatore:** le operazioni lunghe vengono saltate.
- **Clic nella finestra:** durante il lavoro la selezione con il mouse è disattivata, così un clic non mette in pausa lo script. In Windows Terminal dipende dal terminale: meglio non cliccare.
- **Report** riscritto dopo ogni operazione: resta sul Desktop anche se il lavoro si interrompe.
- **Utente giusto:** gli effetti visivi si applicano a chi sta usando il PC, anche se FM è elevato con un altro amministratore.
- **Annullamento:** il tasto `4` ripristina effetti visivi, app in background ed energia. I valori originali sono in `%ProgramData%\FerrumMachina\tagliando.json`, che resta sul PC. I file eliminati non si recuperano.
- La pulizia non segue collegamenti o giunzioni e lascia i file in uso.
- Esclusi di proposito: pulizia del registro, servizi disattivati, modifiche a Defender, file di paging e cache dei browser (c'è FM Privacy Cleaner).

L'esito di SFC si legge dalle righe `[SR]` di `CBS.log`, uguali in ogni lingua. Il tempo di avvio "dopo" compare rilanciando il Tagliando dopo qualche riavvio.

## Rigenerare

```
python3 tools/tagliando/build_fmp.py
pwsh -NoProfile -File tools/tagliando/tests/Tagliando.Tests.ps1
```

I test simulano il sistema; la pulizia viene provata su cartelle finte. Il collaudo su PC reali resta del proprietario.
