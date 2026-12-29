# FM Allestimento

Installa i programmi di base sui PC nuovi tramite **winget** (Gestione pacchetti Windows), solo dal catalogo ufficiale e con ID esatto. Nessuno script remoto viene scaricato o eseguito.

## Pacchetti

| File | Contenuto |
| --- | --- |
| `Windows/Configurazione/FM_Allestimento.fmp` | Comando `fm-win-setup-apps` |
| `Windows/Configurazione/FM_Preparazione_PC_Nuovo.fmp` | Procedura `std-win-new-pc-setup`: Update Manager, Debloat Modern, Allestimento, Controllo avvio, Collaudo rapido, Report finale. Autosufficiente: include tutti i comandi |

Per la catena completa basta importare `FM_Preparazione_PC_Nuovo.fmp`. Ogni passo va avviato dal tecnico.

## Uso

Lanciare da FM come amministratore. La domanda arriva subito, a tasto singolo:

| Tasto | Cosa fa |
| --- | --- |
| `1` | Installa la dotazione standard e non chiede altro |
| `2` | Apre l'elenco completo |
| `Q` | Esce |

**Dotazione standard:** Adobe Acrobat Reader 64 bit, 7-Zip, Chrome, Visual C++ 2015 e successivi (64 e 32 bit), VLC, LibreOffice, .NET Desktop Runtime 10. I programmi già presenti vengono saltati. .NET 8 resta tra gli opzionali, ma è fuori supporto dal 10 novembre 2026.

**In automatico (1):**

- aspetta la connessione fino a 10 minuti;
- se winget manca, registra App Installer o lo scarica da Microsoft controllando la firma. Su Windows 10 appena installato aggiunge i componenti mancanti (circa 100 MB);
- se winget è più vecchio della 1.6, come spesso sui PC di fabbrica, lo aggiorna;
- se il catalogo di winget è guasto (`0x8A15000F`, tipico dei PC appena accesi), lo ripara;
- interrompe un'installazione ferma da 45 minuti e passa alla successiva;
- alla fine riprova una volta i programmi non riusciti;
- salva sul Desktop pubblico `FM_Allestimento_<PC>_<data>.html`, riscritto dopo ogni programma. `FM_Chiudi.cmd` lo copia sulla chiavetta;
- confronta i prodotti McAfee installati prima e dopo: se ne compare uno, lo segnala. Acrobat usa l'installer offline di Adobe, senza le offerte di quello web;
- Adobe Express Photos arriva con Acrobat: prima di installarlo imposta il criterio di Adobe `bDisableHarmonyInstallationFeature`, che resta attivo, e alla fine toglie Adobe Express se c'è. Se resiste, lo segnala;
- evita i punti di ripristino che Windows Installer crea a ogni programma, poi rimette l'impostazione com'era.

**Scelta manuale (2):** numeri o intervalli (`1,4,7-9`), `B` dotazione standard, `N` nessuno, `A` aggiorna anche i programmi presenti, `I` installa, `Q` esce. Opzionali: Firefox, Brave, Thunderbird, PDF24, Notepad++, Paint.NET, IrfanView, TeamViewer, Zoom, Teams, WhatsApp, Telegram, .NET 8, Java 8, Steam, Epic Games, Google Drive, iTunes, Malwarebytes.

**Chrome:** il pacchetto `Google.Chrome` di winget punta all'MSI Enterprise di Google, che cambia a ogni rilascio prima che il catalogo venga aggiornato: winget rifiuta l'installazione per hash non corrispondente (`0x8A150011`). Se l'installazione di Chrome con winget fallisce per qualsiasi motivo, lo script scarica l'MSI Enterprise ufficiale da `dl.google.com` (64 o 32 bit). Lo installa con `msiexec /qn` solo se la firma Authenticode è valida e intestata a Google LLC, poi cancella il file temporaneo.

I programmi segnati "solo utente corrente" (Telegram) si installano nel profilo che esegue FM. Spotify è escluso: rifiuta l'installazione da amministratore.

## Sviluppo

```
python3 tools/setup/build_fmp.py
pwsh -NoProfile -File tools/setup/tests/Allestimento.Tests.ps1
```

Rigenerare i pacchetti dopo ogni build del Debloat, perché la procedura ne contiene una copia. Per aggiungere un programma, inserire una riga in `$FMApps` con l'ID verificato su [winget-pkgs](https://github.com/microsoft/winget-pkgs). Il collaudo reale su PC resta del proprietario.
