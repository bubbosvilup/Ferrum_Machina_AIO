@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Ferrum Machina - avvio
rem FM_Avvia.cmd - avvia Ferrum Machina dalla chiavetta.
rem Su NTFS FM parte direttamente dalla chiavetta. Su exFAT/FAT32 (es. Ventoy) gli script PowerShell
rem estesi non sono eseguibili: FM viene copiato in %SystemDrive%\FM-Lavoro e avviato da li'.
rem A fine lavoro usare FM_Chiudi.cmd dalla chiavetta per riportare lavorazioni e report e cancellare la copia.

set "SRC=%~dp0"
if "%SRC:~-1%"=="\" set "SRC=%SRC:~0,-1%"
set "DST=%SystemDrive%\FM-Lavoro"
set "MARK=FM-LAVORO.txt"

if not exist "%SRC%\FerrumMachina.exe" (
  echo FerrumMachina.exe non trovato in "%SRC%".
  echo FM_Avvia.cmd deve stare nella cartella di Ferrum Machina.
  goto :errore
)
if /i "%SRC%"=="%DST%" goto :avvia_locale

set "FS="
for /f "usebackq delims=" %%F in (`powershell -NoProfile -NoLogo -Command "(New-Object IO.DriveInfo '%~d0\').DriveFormat"`) do set "FS=%%F"
if /i "%FS%"=="NTFS" (
  echo Chiavetta NTFS: avvio Ferrum Machina direttamente da "%SRC%".
  start "" /D "%SRC%\." "%SRC%\FerrumMachina.exe"
  goto :fine
)

echo File system della chiavetta: %FS%. Gli script estesi di FM richiedono NTFS:
echo uso una copia di lavoro in "%DST%".
if exist "%DST%\" (
  if not exist "%DST%\%MARK%" (
    echo.
    echo ATTENZIONE: "%DST%" esiste ma non e' una copia creata da FM_Avvia.cmd.
    echo Non la tocco: rinominarla o rimuoverla manualmente e rilanciare.
    goto :errore
  )
  echo.
  echo Trovata una copia di lavoro precedente non chiusa con FM_Chiudi.cmd.
  echo La riprendo cosi' com'e': potrebbe contenere lavorazioni non ancora riportate sulla chiavetta.
  goto :avvia_locale
)

echo Copia in corso...
robocopy "%SRC%\." "%DST%" /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP /XD EsecuzioniPS Report /XF FM_Avvia.cmd FM_Chiudi.cmd %MARK% >nul
if errorlevel 8 (
  echo Copia non riuscita: controllare lo spazio su %SystemDrive% e i permessi.
  goto :errore
)
> "%DST%\%MARK%" echo Copia di lavoro di Ferrum Machina creata da FM_Avvia.cmd il %DATE% %TIME% da "%SRC%". Chiudere con FM_Chiudi.cmd dalla chiavetta.

:avvia_locale
start "" /D "%DST%" "%DST%\FerrumMachina.exe"
echo.
echo Ferrum Machina avviato da "%DST%".
echo A FINE LAVORO: chiudere FM e le finestre PowerShell, poi lanciare FM_Chiudi.cmd dalla chiavetta.
goto :fine

:errore
echo.
pause
exit /b 1

:fine
timeout /t 10 >nul
exit /b 0
