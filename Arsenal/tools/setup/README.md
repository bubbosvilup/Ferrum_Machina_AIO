# FM Allestimento

Installa i programmi di base sui PC nuovi tramite **winget** (Gestione pacchetti Windows), solo dal catalogo ufficiale e con ID esatto. Nessuno script remoto viene scaricato o eseguito.

## Pacchetti

| File | Contenuto |
| --- | --- |
| `Windows/Configurazione/FM_Allestimento.fmp` | Comando `fm-win-setup-apps` |
| `Windows/Configurazione/FM_Preparazione_PC_Nuovo.fmp` | Procedura `std-win-new-pc-setup`: Update Manager, Debloat Modern, Controllo avvio, Allestimento. Autosufficiente: include tutti i comandi |

Per la catena completa basta importare `FM_Preparazione_PC_Nuovo.fmp`. Ogni passo resta interattivo e va avviato dal tecnico.

## Uso

1. Lanciare da FM come amministratore, con il PC connesso a Internet.
2. Due liste:
   - **Preparazione base**, preselezionata: Adobe Acrobat Reader 64 bit, 7-Zip, Chrome, Visual C++ 2015-2022 (64 e 32 bit), VLC.
   - **Opzionali**: LibreOffice, Firefox, Brave, Thunderbird, PDF24, Notepad++, Paint.NET, IrfanView, TeamViewer, Zoom, Teams, WhatsApp, Telegram, .NET 8, Java 8, Steam, Epic Games, Google Drive, iTunes, Malwarebytes.

   I programmi già presenti vengono riconosciuti e non selezionati. Acrobat Reader usa solo l'installer offline ufficiale a 64 bit (`Adobe.Acrobat.Reader.64-bit`), senza le offerte aggiuntive (Photoshop Express, McAfee) degli installer web di Adobe.
3. Comandi del menu:
   - numeri o intervalli (`1,4,7-9`): selezionano o deselezionano;
   - `B`: torna alla preparazione base;
   - `N`: deseleziona tutto;
   - `A`: aggiorna anche i programmi già installati;
   - `I`: installa;
   - `Q`: esce.
4. Conferma con `S`, installazione in sequenza e riepilogo finale. Se un'installazione è occupata, viene ritentata una volta dopo 30 secondi.

**Chrome:** il pacchetto `Google.Chrome` di winget punta all'MSI Enterprise di Google, che cambia a ogni rilascio prima che il catalogo venga aggiornato: winget rifiuta l'installazione per hash non corrispondente (`0x8A150011`). Se l'installazione di Chrome con winget fallisce per qualsiasi motivo, lo script scarica l'MSI Enterprise ufficiale da `dl.google.com` (64 o 32 bit). Lo installa con `msiexec /qn` solo se la firma Authenticode è valida e intestata a Google LLC, poi cancella il file temporaneo.

Se winget manca, lo script prova a registrare App Installer. Se non basta, apre la pagina dello Store per aggiornarlo.

I programmi segnati "solo utente corrente" (Telegram) si installano nel profilo che esegue FM. Spotify è escluso: rifiuta l'installazione da amministratore.

## Sviluppo

```
python3 tools/setup/build_fmp.py
pwsh -NoProfile -File tools/setup/tests/Allestimento.Tests.ps1
```

Rigenerare i pacchetti dopo ogni build del Debloat, perché la procedura ne contiene una copia. Per aggiungere un programma, inserire una riga in `$FMApps` con l'ID verificato su [winget-pkgs](https://github.com/microsoft/winget-pkgs). Il collaudo reale su PC resta del proprietario.
