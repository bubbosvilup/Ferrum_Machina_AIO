# FM Allestimento

Installa i programmi di base sui PC nuovi tramite **winget** (Gestione pacchetti Windows), solo dal catalogo ufficiale e con ID esatto. Nessuno script remoto viene scaricato o eseguito.

## Pacchetti

| File | Contenuto |
| --- | --- |
| `Windows/Configurazione/FM_Allestimento.fmp` | Comando `fm-win-setup-apps` |
| `Windows/Configurazione/FM_Preparazione_PC_Nuovo.fmp` | Procedura `std-win-new-pc-setup`: Debloat Modern, poi Allestimento. Autosufficiente: include entrambi i comandi |

Per la catena completa basta importare `FM_Preparazione_PC_Nuovo.fmp`. Ogni passo resta interattivo e va avviato dal tecnico.

## Uso

1. Lanciare da FM come amministratore, con il PC connesso a Internet.
2. Il preset **Base** è preselezionato: Chrome, 7-Zip, VLC, Acrobat Reader, AnyDesk e Visual C++. I programmi già presenti vengono riconosciuti e non selezionati.
3. Comandi del menu:
   - numeri o intervalli (`1,4,7-9`): selezionano o deselezionano;
   - `B`, `O`, `G`: applicano i preset Base, Ufficio o Gaming;
   - `N`: deseleziona tutto;
   - `A`: aggiorna anche i programmi già installati;
   - `I`: installa;
   - `Q`: esce.
4. Conferma con `S`, installazione in sequenza e riepilogo finale. Se un'installazione è occupata, viene ritentata una volta dopo 30 secondi.

Se winget manca, lo script prova a registrare App Installer. Se non basta, apre la pagina dello Store per aggiornarlo.

I programmi segnati "solo utente corrente" (Telegram, Discord) si installano nel profilo che esegue FM. Spotify è escluso: rifiuta l'installazione da amministratore.

## Sviluppo

```
python3 tools/setup/build_fmp.py
pwsh -NoProfile -File tools/setup/tests/Allestimento.Tests.ps1
```

Rigenerare i pacchetti dopo ogni build del Debloat, perché la procedura ne contiene una copia. Per aggiungere un programma, inserire una riga in `$FMApps` con l'ID verificato su [winget-pkgs](https://github.com/microsoft/winget-pkgs). Il collaudo reale su PC resta del proprietario.
