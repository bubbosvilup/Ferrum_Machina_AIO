@echo off
setlocal EnableExtensions DisableDelayedExpansion
title Ferrum Machina - chiusura
rem FM_Chiudi.cmd - da lanciare dalla chiavetta a fine lavoro, dopo FM_Avvia.cmd.
rem 1) verifica che FM e i suoi PowerShell siano chiusi; 2) riporta sulla chiavetta lavorazioni,
rem catalogo e report; 3) cancella la copia di lavoro %SystemDrive%\FM-Lavoro solo se il rientro e' riuscito.

set "USB=%~dp0"
if "%USB:~-1%"=="\" set "USB=%USB:~0,-1%"
set "DST=%SystemDrive%\FM-Lavoro"
set "MARK=FM-LAVORO.txt"
set "ERR=0"

if /i "%USB%"=="%DST%" (
  echo Lanciare FM_Chiudi.cmd dalla chiavetta, non dalla copia di lavoro.
  goto :errore
)
if not exist "%USB%\FerrumMachina.exe" (
  echo FM_Chiudi.cmd deve stare nella cartella di Ferrum Machina sulla chiavetta.
  goto :errore
)

:controllo
tasklist /FI "IMAGENAME eq FerrumMachina.exe" /NH 2>nul | find /I "FerrumMachina.exe" >nul
if not errorlevel 1 (
  echo Ferrum Machina e' ancora aperto: chiuderlo, poi premere un tasto per riprovare.
  pause >nul
  goto :controllo
)
set "PS=0"
for /f "usebackq delims=" %%N in (`powershell -NoProfile -NoLogo -Command "@(Get-WmiObject Win32_Process -Filter 'Name=''powershell.exe''' | Where-Object { $_.ProcessId -ne $PID -and $_.CommandLine -like '*\FM-Lavoro\EsecuzioniPS\*' }).Count"`) do set "PS=%%N"
if not "%PS%"=="0" (
  echo Ci sono ancora %PS% finestre PowerShell avviate da FM: chiuderle, poi premere un tasto.
  pause >nul
  goto :controllo
)

if not exist "%DST%\%MARK%" (
  echo Nessuna copia di lavoro di FM su questo PC: nulla da riportare.
  goto :report
)

echo Riporto sulla chiavetta lavorazioni, catalogo ed eventuali report salvati nella cartella di FM...
robocopy "%DST%" "%USB%\." /E /R:1 /W:1 /NFL /NDL /NJH /NJS /NP /XD EsecuzioniPS /XF FerrumMachina.exe FM_Avvia.cmd FM_Chiudi.cmd %MARK% >nul
if errorlevel 8 (
  echo.
  echo ERRORE: copia sulla chiavetta non riuscita. La copia di lavoro "%DST%" NON viene cancellata.
  echo Controllare spazio e protezione da scrittura della chiavetta e rilanciare FM_Chiudi.cmd.
  set "ERR=1"
  goto :report
)
echo Rientro completato.

:report
set "DESK="
for /f "usebackq delims=" %%D in (`powershell -NoProfile -NoLogo -Command "[Environment]::GetFolderPath('Desktop')"`) do set "DESK=%%D"
rem I report di Update Manager, Debloat, Allestimento e Collaudo stanno sul Desktop pubblico, leggibile da tutti.
set "PUB=%PUBLIC%\Desktop"
rem Il Report finale sposta i report singoli nell'archivio in ProgramData: si copia anche quello.
set "ARC=%ProgramData%\FerrumMachina\Report"
set "PREP="
if exist "%PUB%\FM_Report_*.html" set "PREP=1"
if exist "%PUB%\FM_Aggiornamenti_*.html" set "PREP=1"
if exist "%PUB%\FM_Debloat_*.html" set "PREP=1"
if exist "%PUB%\FM_Allestimento_*.html" set "PREP=1"
if exist "%PUB%\FM_Collaudo_*.html" set "PREP=1"
if defined PREP (
  echo.
  echo Copio i report di preparazione e collaudo in "%USB%\Report\%COMPUTERNAME%". Gli originali restano sul Desktop.
  robocopy "%PUB%" "%USB%\Report\%COMPUTERNAME%" "FM_Aggiornamenti_*.html" "FM_Debloat_*.html" "FM_Allestimento_*.html" "FM_Collaudo_*.html" "FM_Report_*.html" /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >nul
  if errorlevel 8 (
    echo Copia dei report di preparazione e collaudo non riuscita.
    set "ERR=1"
  )
)
if exist "%ARC%\FM_*" (
  robocopy "%ARC%" "%USB%\Report\%COMPUTERNAME%" "FM_*.html" "FM_*.json" "FM_*.txt" /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >nul
  if errorlevel 8 (
    echo Copia dell'archivio dei report non riuscita: resta in "%ARC%".
    set "ERR=1"
  )
)
if exist "%ProgramData%\FerrumMachina\UpdateManager\motore.ps1" (
  echo.
  echo Update Manager sta ancora lavorando: continua da solo anche senza chiavetta.
  echo Alla fine il report sara' sul Desktop del PC.
)
if not defined DESK goto :pulizia
set "REP="
if exist "%DESK%\FM_Radiografia_*.html" set "REP=1"
if exist "%DESK%\FM_Avvio_*.txt" set "REP=1"
if exist "%DESK%\FM_Tagliando_*.html" set "REP=1"
if not defined REP goto :pulizia
echo.
echo Trovati report di Radiografia, Controllo avvio o Tagliando sul Desktop: li copio in "%USB%\Report\%COMPUTERNAME%".
robocopy "%DESK%" "%USB%\Report\%COMPUTERNAME%" "FM_Radiografia_*.html" "FM_Radiografia_*.json" "FM_Avvio_*.txt" "FM_Tagliando_*.html" /R:1 /W:1 /NFL /NDL /NJH /NJS /NP >nul
if errorlevel 8 (
  echo Copia dei report non riuscita: restano sul Desktop.
  set "ERR=1"
  goto :pulizia
)
choice /C SN /N /M "Lasciare una copia dei report sul Desktop del cliente? [S/N] "
if errorlevel 2 (
  del /q "%DESK%\FM_Radiografia_*.html" "%DESK%\FM_Radiografia_*.json" "%DESK%\FM_Avvio_*.txt" "%DESK%\FM_Tagliando_*.html" 2>nul
  echo Report rimossi dal Desktop.
)

:pulizia
if "%ERR%"=="1" goto :errore
if not exist "%DST%\%MARK%" goto :fine
echo.
echo Cancello la copia di lavoro "%DST%"...
rd /s /q "%DST%" 2>nul
if exist "%DST%\" (
  echo ATTENZIONE: alcuni file in "%DST%" non sono stati eliminati, spesso residui protetti di EsecuzioniPS.
  echo Riavviare il PC o eliminarli manualmente come amministratore.
  goto :errore
)
echo Copia di lavoro eliminata: sul PC del cliente non resta Ferrum Machina.
goto :fine

:errore
echo.
pause
exit /b 1

:fine
echo.
echo Fine. Si puo' rimuovere la chiavetta.
timeout /t 10 >nul
exit /b 0
