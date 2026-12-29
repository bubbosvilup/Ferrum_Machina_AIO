# FM Update Manager 1.2 - Windows PowerShell 5.1 - Windows 10/11
# Porta Windows Update fino in fondo da solo: cerca, scarica, installa, riavvia e ricomincia finche' non resta nulla.
# Il lavoro lo fa un'attivita' pianificata temporanea (SYSTEM): questa finestra mostra solo l'avanzamento e si puo' chiudere.
param([switch]$Lavora, [switch]$Mostra)
$ErrorActionPreference = 'Stop'
$FMSelf = $PSCommandPath

# Costanti in una funzione: cosi' il motore si puo' ricostruire anche quando il comando viene incollato nella console.
function Set-FMConstants {
    $FMVersion = '1.2.0'
    $FMTaskWork = 'FerrumMachina Update Manager'
    $FMTaskShow = 'FerrumMachina Update Manager - Avanzamento'
    $FMMutex = 'Global\FerrumMachinaUpdateManager'
    $FMDate = 'yyyy-MM-dd HH:mm:ss'
    # Limiti contro i giri infiniti.
    $FMMaxRounds = 40
    $FMMaxReboots = 15
    $FMMaxStarts = 40
    $FMMaxIdleReboots = 2
    $FMMaxAttempts = 3
    $FMMaxHours = 24
    $FMNetMinutes = 60
    # Finito solo dopo piu' ricerche vuote di fila, distanziate: Windows propone gli aggiornamenti a ondate.
    $FMQuietRounds = 3
    $FMQuietMinutes = 5
    $FMMinFree = 5GB
    $FMActive = @('avvio', 'lavoro', 'riavvio')

    # Motivi per cui un aggiornamento viene segnalato e non installato.
    $FMSkip = @{
        windows11 = 'Passaggio da Windows 10 a Windows 11: da decidere e fare a mano'
        risposte = 'Chiede risposte a schermo: installarlo da Impostazioni'
    }
    $FMSession = $null
}
. Set-FMConstants

# --- Funzioni di base ---------------------------------------------------------------------------
# Scarta i tasti rimasti in coda, per esempio un Invio di troppo o la coda di un incolla.
function Clear-FMKeys { try { $Host.UI.RawUI.FlushInputBuffer() } catch { $null = $_ } }
function Read-FMKey { return [string]$Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character }

# Una sola domanda: basta premere S o N, gli altri tasti vengono ignorati senza ripeterla.
function Read-FMYesNo([string]$Prompt) {
    Clear-FMKeys
    Write-Host "$Prompt " -NoNewline
    while ($true) {
        # Dove il tasto singolo non e' disponibile (per esempio ISE) si risponde con Invio.
        try { $a = Read-FMKey } catch { $a = "$(Read-Host)".Trim() }
        if ($a -match '^[sS]$') { Write-Host 's'; return $true }
        if ($a -match '^[nN]$') { Write-Host 'n'; return $false }
    }
}

function Format-FMSize([double]$Bytes) {
    if ($Bytes -ge 1GB) { return ('{0:N1} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N0} MB' -f ($Bytes / 1MB)) }
    return ('{0:N0} KB' -f [math]::Ceiling([math]::Max(0, $Bytes) / 1KB))
}

function Format-FMTime([timespan]$Span) {
    if ($Span.TotalMinutes -lt 1) { return ('{0} s' -f [int][math]::Floor([math]::Max(0, $Span.TotalSeconds))) }
    if ($Span.TotalHours -lt 1) { return ('{0} min' -f [int][math]::Floor($Span.TotalMinutes)) }
    return ('{0} h {1} min' -f [int][math]::Floor($Span.TotalHours), $Span.Minutes)
}

function ConvertTo-FMStamp([datetime]$D) { return $D.ToString($FMDate, [Globalization.CultureInfo]::InvariantCulture) }

function ConvertFrom-FMStamp([string]$T) {
    $d = [datetime]::MinValue
    if ([datetime]::TryParseExact($T, $FMDate, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$d)) { return $d }
    return $null
}

function Get-FMRegValue([string]$Path, [string]$Name) {
    try { return (Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop).$Name } catch { return $null }
}

function Get-FMNow { return (Get-Date) }
function Wait-FMSeconds([int]$Seconds) { Start-Sleep -Seconds $Seconds }

function Format-FMCode([int64]$Code) { return ('0x{0:X8}' -f ($Code -band [int64]4294967295)) }

function Get-FMErrorCode([object]$ErrorRecord) {
    $x = $ErrorRecord.Exception
    while ($x.InnerException) { $x = $x.InnerException }
    return [int64]$x.HResult
}

function Get-FMCodeText([string]$Hex) {
    switch -Regex ($Hex) {
        '^$' { return 'risulta installato, ma Windows continua a proporlo' }
        '^0x(8024402C|80072EE7)$' { return 'indirizzo di Windows Update non trovato: controllare Internet e DNS' }
        '^0x(8024001F|80240438|80072EE2|80072EFD|80072EFE|80072EFF|8024401C|80244022)$' { return 'connessione assente o server non raggiungibile' }
        '^0x80072F8F$' { return 'connessione sicura rifiutata: controllare data e ora del PC' }
        '^0x80070422$' { return 'il servizio Windows Update è disattivato' }
        '^0x80070070$' { return 'spazio su disco insufficiente' }
        '^0x(80240025|8024002E)$' { return 'Windows Update è bloccato dai criteri del PC' }
        '^0x80240016$' { return 'un''altra installazione è in corso o serve un riavvio' }
        '^0x(80073712|800F081F|800F0831|80073701)$' { return 'archivio di Windows danneggiato: eseguire il Tagliando completo (DISM e SFC) e riprovare' }
        '^0x800F0922$' { return 'installazione annullata da Windows: spesso manca spazio nella partizione di avvio' }
        '^0x80240020$' { return 'richiede un utente davanti al PC' }
        '^0x8024200B$' { return 'il programma di installazione non è riuscito (spesso un driver)' }
        '^0x80310000$' { return 'BitLocker non si sospende: BIOS non toccato per sicurezza' }
        '^0x80070005$' { return 'accesso negato: possibile blocco dell''antivirus' }
        default { return 'errore di Windows Update' }
    }
}

function Get-FMItemReason([object]$Item) {
    if ($Item.code) { return "$(Get-FMCodeText $Item.code) ($($Item.code))" }
    return (Get-FMCodeText '')
}

function Test-FMNetCode([int64]$Code) {
    return (@('0x8024402C', '0x80072EE7', '0x8024001F', '0x80240438', '0x80072EE2', '0x80072EFD', '0x80072EFE', '0x80072EFF', '0x8024401C', '0x80244022') -contains (Format-FMCode $Code))
}

# --- Cartella di lavoro protetta -------------------------------------------------------------------
# SYSTEM esegue il motore da qui: solo amministratori e sistema possono scriverci, gli altri leggono.
function Get-FMRoot { return (Join-Path $env:ProgramData 'FerrumMachina') }
function Get-FMDir { return (Join-Path (Get-FMRoot) 'UpdateManager') }
function Get-FMFile([string]$Name) { return (Join-Path (Get-FMDir) $Name) }

function Protect-FMFolder([string]$Path) {
    $acl = New-Object Security.AccessControl.DirectorySecurity
    $admins = New-Object Security.Principal.SecurityIdentifier 'S-1-5-32-544'
    $acl.SetAccessRuleProtection($true, $false)
    $inherit = [Security.AccessControl.InheritanceFlags]'ContainerInherit, ObjectInherit'
    foreach ($r in @(@('S-1-5-18', 'FullControl'), @('S-1-5-32-544', 'FullControl'), @('S-1-5-32-545', 'ReadAndExecute'))) {
        $who = New-Object Security.Principal.SecurityIdentifier $r[0]
        $acl.AddAccessRule((New-Object Security.AccessControl.FileSystemAccessRule($who, [Security.AccessControl.FileSystemRights]$r[1], $inherit, [Security.AccessControl.PropagationFlags]::None, [Security.AccessControl.AccessControlType]::Allow)))
    }
    $dir = New-Object IO.DirectoryInfo $Path
    if (-not $dir.Exists) {
        $acl.SetOwner($admins)
        [void][IO.Directory]::CreateDirectory($Path, $acl)
        $dir.Refresh()
    }
    if ($dir.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "la cartella $Path è un collegamento: eliminarla e riprovare" }
    # Una cartella creata da un utente normale resterebbe sotto il suo controllo.
    $owner = $dir.GetAccessControl([Security.AccessControl.AccessControlSections]::Owner).GetOwner([Security.Principal.SecurityIdentifier]).Value
    $trusted = @('S-1-5-18', 'S-1-5-32-544', [Security.Principal.WindowsIdentity]::GetCurrent().User.Value)
    if ($trusted -notcontains $owner) { throw "la cartella $Path appartiene a un altro utente: eliminarla e riprovare" }
    $acl.SetOwner($admins)
    $dir.SetAccessControl($acl)
}

function Get-FMHash([string]$Path) { return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash }

# Testo completo del motore. Da file si legge il file; incollato nella console si ricompone dalle funzioni appena definite.
function Get-FMEngineText {
    if ($FMSelf) { return [IO.File]::ReadAllText($FMSelf) }
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append("param([switch]`$Lavora, [switch]`$Mostra)`r`n`$ErrorActionPreference = 'Stop'`r`n`$FMSelf = `$PSCommandPath`r`n")
    foreach ($f in @(Get-ChildItem -Path Function: | Where-Object { $_.Name -match '^[A-Za-z]+-FM[A-Za-z]+$' } | Sort-Object Name)) {
        [void]$sb.Append("function $($f.Name) {`r`n$($f.Definition)`r`n}`r`n")
    }
    [void]$sb.Append(". Set-FMConstants`r`nInvoke-FMUpdateManager`r`n")
    $errors = $null
    [void][Management.Automation.Language.Parser]::ParseInput($sb.ToString(), [ref]$null, [ref]$errors)
    if (@($errors).Count) { throw 'comando incollato in modo incompleto: chiudere la console, copiarlo di nuovo o usare Esegui in Ferrum Machina' }
    return $sb.ToString()
}

function Install-FMEngine {
    Protect-FMFolder (Get-FMRoot)
    Protect-FMFolder (Get-FMDir)
    foreach ($n in @('stato.json', 'stato.json.tmp', 'stato.json.bak', 'ferma', 'motore.ps1')) {
        if (Test-Path -LiteralPath (Get-FMFile $n)) { Remove-Item -LiteralPath (Get-FMFile $n) -Force }
    }
    $log = New-Object IO.FileInfo (Get-FMFile 'registro.txt')
    if ($log.Exists -and $log.Length -gt 1MB) { $log.Delete() }
    $to = Get-FMFile 'motore.ps1'
    # Con BOM: Windows PowerShell 5.1 altrimenti legge male le lettere accentate.
    [IO.File]::WriteAllText($to, (Get-FMEngineText), (New-Object Text.UTF8Encoding($true)))
    return (Get-FMHash $to)
}

# --- Stato della lavorazione -----------------------------------------------------------------------
function New-FMState([int]$Mode, [object]$Pc) {
    $now = ConvertTo-FMStamp (Get-FMNow)
    return [pscustomobject]@{
        format = 'fm-update-manager'; schema = 1; version = $FMVersion; run = [guid]::NewGuid().ToString('N'); engine = ''; status = 'avvio'; mode = $Mode
        computer = [string]$Pc.Computer; model = [string]$Pc.Model; windows = [string]$Pc.Caption; build_before = [string]$Pc.Build; build_after = ''
        lcid = [int]$Pc.Lcid; started = $now; updated = $now; finished = ''; boot = ''; phase = 'Preparazione'; detail = ''; current = 0; total = 0
        rounds = 0; quiet = 0; dirty = $false; reboots = 0; idle_reboots = 0; starts = 0; errors = 0; reason = ''; report = ''
        items = @(); left = @(); no_driver = @()
    }
}

function Read-FMStateFile([string]$File) {
    if (-not (Test-Path -LiteralPath $File)) { return $null }
    try {
        $fs = New-Object IO.FileStream($File, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        $sr = New-Object IO.StreamReader($fs, [Text.Encoding]::UTF8)
        try { $j = $sr.ReadToEnd() | ConvertFrom-Json } finally { $sr.Close() }
        if ($j.format -cne 'fm-update-manager' -or [int]$j.schema -ne 1 -or [string]$j.run -cnotmatch '^[0-9a-f]{32}$') { return $null }
        if (@('avvio', 'lavoro', 'riavvio', 'finito', 'fermato') -cnotcontains [string]$j.status -or @(1, 2) -notcontains [int]$j.mode) { return $null }
        if ($null -eq (ConvertFrom-FMStamp ([string]$j.started))) { return $null }
        # Struttura completa: un file parziale non deve far saltare i limiti.
        foreach ($n in @('rounds', 'quiet', 'reboots', 'idle_reboots', 'starts', 'errors')) { if ($null -eq $j.$n -or [int]$j.$n -lt 0) { return $null } }
        foreach ($n in @('items', 'left', 'no_driver')) { $j.$n = @($j.$n | Where-Object { $_ }) }
        return $j
    } catch { return $null }
}

function Read-FMState {
    $s = Read-FMStateFile (Get-FMFile 'stato.json')
    if ($s) { return $s }
    return (Read-FMStateFile (Get-FMFile 'stato.json.bak'))
}

# Scrittura a prova di spegnimento: file nuovo completo, poi scambio con copia del precedente.
function Save-FMState([object]$State) {
    $State.updated = ConvertTo-FMStamp (Get-FMNow)
    $file = Get-FMFile 'stato.json'; $tmp = "$file.tmp"
    $bytes = (New-Object Text.UTF8Encoding($false)).GetBytes(($State | ConvertTo-Json -Depth 5))
    $fs = New-Object IO.FileStream($tmp, [IO.FileMode]::Create, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try { $fs.Write($bytes, 0, $bytes.Length); $fs.Flush($true) } finally { $fs.Close() }
    for ($i = 1; ; $i++) {
        try {
            if ([IO.File]::Exists($file)) { [IO.File]::Replace($tmp, $file, "$file.bak") } else { [IO.File]::Move($tmp, $file) }
            return
        } catch { if ($i -ge 10) { throw }; Start-Sleep -Milliseconds 300 }
    }
}

function Write-FMLog([string]$Text) {
    try { [IO.File]::AppendAllText((Get-FMFile 'registro.txt'), "$(ConvertTo-FMStamp (Get-FMNow))  $Text`r`n", (New-Object Text.UTF8Encoding($false))) } catch { $null = $_ }
}

function Set-FMPhase([object]$State, [string]$Phase, [string]$Detail = '', [int]$Current = 0, [int]$Total = 0) {
    $State.phase = $Phase; $State.detail = $Detail; $State.current = $Current; $State.total = $Total
    Save-FMState $State
    Write-FMLog ("$Phase$(if ($Total) { " $Current/$Total" })$(if ($Detail) { ": $Detail" })")
}

# --- Attivita' pianificate temporanee ---------------------------------------------------------------
function Register-FMTasks {
    $ps = Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $base = '-NoLogo -NoProfile -ExecutionPolicy Bypass -File "{0}"' -f (Get-FMFile 'motore.ps1')
    # Scadenza automatica: se qualcosa va storto Windows elimina da solo le attivita' dopo tre giorni.
    $end = (Get-Date).AddDays(3).ToString('s')
    $boot = New-ScheduledTaskTrigger -AtStartup; $boot.Delay = 'PT30S'; $boot.EndBoundary = $end
    $logon = New-ScheduledTaskTrigger -AtLogOn; $logon.Delay = 'PT1M'; $logon.EndBoundary = $end
    $show = New-ScheduledTaskTrigger -AtLogOn; $show.EndBoundary = $end
    $opt = @{ AllowStartIfOnBatteries = $true; DontStopIfGoingOnBatteries = $true; MultipleInstances = 'IgnoreNew'; ExecutionTimeLimit = [timespan]::Zero; DeleteExpiredTaskAfter = (New-TimeSpan -Hours 1); Priority = 4 }
    $system = New-ScheduledTaskPrincipal -UserId 'S-1-5-18' -LogonType ServiceAccount -RunLevel Highest
    $users = New-ScheduledTaskPrincipal -GroupId 'S-1-5-32-545' -RunLevel Limited
    Register-ScheduledTask -TaskName $FMTaskWork -Action (New-ScheduledTaskAction -Execute $ps -Argument "$base -Lavora".Replace('-NoProfile', '-NoProfile -NonInteractive')) -Trigger @($boot, $logon) -Principal $system -Settings (New-ScheduledTaskSettingsSet @opt) -Description 'Temporanea: Ferrum Machina completa gli aggiornamenti di Windows e poi la elimina.' -Force | Out-Null
    Register-ScheduledTask -TaskName $FMTaskShow -Action (New-ScheduledTaskAction -Execute $ps -Argument "$base -Mostra") -Trigger $show -Principal $users -Settings (New-ScheduledTaskSettingsSet @opt) -Description 'Temporanea: mostra l''avanzamento degli aggiornamenti dopo l''accesso.' -Force | Out-Null
}

function Start-FMTask { Start-ScheduledTask -TaskName $FMTaskWork }

function Test-FMTaskRunning {
    try { return ([string](Get-ScheduledTask -TaskName $FMTaskWork -ErrorAction Stop).State -eq 'Running') } catch { return $false }
}

# L'attivita' che lavora va tolta per ultima: e' quella che sta eseguendo questo codice.
function Remove-FMTasks {
    foreach ($n in @($FMTaskShow, $FMTaskWork)) {
        if (-not (Get-ScheduledTask -TaskName $n -ErrorAction SilentlyContinue)) { continue }
        try { Unregister-ScheduledTask -TaskName $n -Confirm:$false -ErrorAction Stop }
        catch { Write-FMLog "Attività '$n' non eliminata: $($_.Exception.Message)"; try { Disable-ScheduledTask -TaskName $n -ErrorAction Stop | Out-Null } catch { $null = $_ } }
    }
}

# --- Windows Update Agent ---------------------------------------------------------------------------
function Get-FMSession([int]$Lcid) {
    if (-not $script:FMSession) {
        $script:FMSession = New-Object -ComObject Microsoft.Update.Session
        $script:FMSession.ClientApplicationID = 'Ferrum Machina Update Manager'
        if ($Lcid) { try { $script:FMSession.UserLocale = $Lcid } catch { $null = $_ } }
    }
    return $script:FMSession
}

function ConvertTo-FMUpdate([object]$U) {
    $cats = @($U.Categories | ForEach-Object { ([string]$_.CategoryID).ToLowerInvariant() })
    $kind = 'windows'
    if ([int]$U.Type -eq 2) { $kind = if ([string]$U.DriverClass -match 'firmware') { 'firmware' } else { 'driver' } }
    elseif ($cats -contains '3689bdc8-b205-4af4-8d4a-a63924c5e9d5') { $kind = 'versione' }
    elseif ($cats -contains 'e0789628-ce08-4437-be74-2495b842f43b') { $kind = 'definizioni' }
    if ($kind -eq 'driver' -and [string]$U.Title -match '\b(firmware|bios|uefi)\b') { $kind = 'firmware' }
    $ask = $false; $pending = $false
    try { $pending = [bool]$U.RebootRequired } catch { $null = $_ }
    try { $ask = [bool]$U.InstallationBehavior.CanRequestUserInput } catch { $null = $_ }
    return [pscustomobject]@{
        Key = "$($U.Identity.UpdateID):$($U.Identity.RevisionNumber)"; Title = [string]$U.Title; Kb = (@($U.KBArticleIDs | ForEach-Object { "KB$_" }) -join ', ')
        Size = [double]$U.MaxDownloadSize; Kind = $kind; Pending = $pending; Input = $ask; Raw = $U
    }
}

function Search-FMUpdates([object]$State, [string]$Criteria) {
    $r = (Get-FMSession $State.lcid).CreateUpdateSearcher().Search($Criteria)
    if ([int]$r.ResultCode -gt 3) { throw 'ricerca non riuscita' }
    return @($r.Updates | ForEach-Object { ConvertTo-FMUpdate $_ })
}

# Senza DeploymentAction Windows restituisce solo gli aggiornamenti con azione "Installation":
# i facoltativi vanno chiesti a parte. Se il PC non accetta il secondo criterio resta valida la prima ricerca.
function Find-FMUpdates([object]$State) {
    $all = @(Search-FMUpdates $State 'IsInstalled=0 and IsHidden=0'); $script:FMOptionalKo = $false
    try { $more = @(Search-FMUpdates $State "IsInstalled=0 and IsHidden=0 and DeploymentAction='OptionalInstallation'") }
    catch { $c = Get-FMErrorCode $_; if (Test-FMNetCode $c) { throw }; $more = @(); $script:FMOptionalKo = $true; Write-FMLog "Ricerca dei facoltativi non riuscita: $(Format-FMCode $c)" }
    foreach ($u in $more) { if (@($all | ForEach-Object { $_.Key }) -cnotcontains $u.Key) { $all += $u } }
    return $all
}

# Come l'opzione "Ricevi aggiornamenti per altri prodotti Microsoft". Non si tocca se comanda un server aziendale.
function Enable-FMMicrosoftUpdate {
    if (Get-FMRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'WUServer') { return }
    try {
        $m = New-Object -ComObject Microsoft.Update.ServiceManager
        $m.ClientApplicationID = 'Ferrum Machina Update Manager'
        [void]$m.AddService2('7971f918-a847-4430-9279-4a52d1efe18d', 7, '')
    } catch { Write-FMLog "Altri prodotti Microsoft non attivati: $($_.Exception.Message)" }
}

# Con l'orologio sbagliato, frequente sui PC nuovi, le connessioni sicure vengono rifiutate.
function Sync-FMClock {
    try {
        Start-Service -Name W32Time -ErrorAction Stop
        & (Join-Path $env:windir 'System32\w32tm.exe') /resync /force | Out-Null
    } catch { Write-FMLog "Ora non sincronizzata: $($_.Exception.Message)" }
}

# Chiede allo Store di aggiornare le app: ci pensa Windows in sottofondo mentre si lavora agli aggiornamenti.
function Start-FMStoreUpdate {
    try {
        Get-CimInstance -Namespace 'root/cimv2/mdm/dmmap' -ClassName 'MDM_EnterpriseModernAppManagement_AppManagement01' -ErrorAction Stop | Invoke-CimMethod -MethodName UpdateScanMethod -ErrorAction Stop | Out-Null
        Write-FMLog 'Aggiornamento delle app dello Store avviato'
    } catch { Write-FMLog "App dello Store non aggiornate: $($_.Exception.Message)" }
}

# Cambiando il BIOS, BitLocker puo' chiedere la chiave di ripristino: lo si sospende fino al prossimo riavvio, poi torna da solo.
function Test-FMEncrypted {
    try { return [bool]@(Get-CimInstance -Namespace 'root/cimv2/Security/MicrosoftVolumeEncryption' -ClassName 'Win32_EncryptableVolume' -Filter "DriveLetter='$env:SystemDrive'" -ErrorAction Stop | Where-Object { [int]$_.ProtectionStatus -eq 1 }).Count } catch { return $false }
}
function Suspend-FMBitLocker {
    if (-not (Test-FMEncrypted)) { return $true }
    try { Suspend-BitLocker -MountPoint $env:SystemDrive -RebootCount 1 -ErrorAction Stop | Out-Null; Write-FMLog 'BitLocker sospeso fino al prossimo riavvio'; return $true }
    catch { Write-FMLog "BitLocker non sospeso: $($_.Exception.Message)"; return $false }
}

function New-FMUpdateList([object]$Update) {
    $c = New-Object -ComObject Microsoft.Update.UpdateColl
    [void]$c.Add($Update.Raw)
    return , $c
}

# Esito uniforme: Ok, Code (HRESULT), Reboot.
function Save-FMUpdate([object]$State, [object]$Update) {
    if (-not $Update.Raw.EulaAccepted) { $Update.Raw.AcceptEula() }
    if ($Update.Raw.IsDownloaded) { return [pscustomobject]@{ Ok = $true; Code = [int64]0; Reboot = $false } }
    $d = (Get-FMSession $State.lcid).CreateUpdateDownloader()
    $d.Updates = New-FMUpdateList $Update
    $r = $d.Download().GetUpdateResult(0)
    return [pscustomobject]@{ Ok = (@(2, 3) -contains [int]$r.ResultCode); Code = [int64]$r.HResult; Reboot = $false }
}

function Install-FMUpdate([object]$State, [object]$Update) {
    $i = (Get-FMSession $State.lcid).CreateUpdateInstaller()
    for ($n = 0; $i.IsBusy -and $n -lt 120; $n++) {
        if ($n -eq 0) { Set-FMPhase $State 'Attendo' 'Windows sta già installando qualcosa per conto suo' $State.current $State.total }
        Wait-FMSeconds 30
    }
    if ($n) { Set-FMPhase $State 'Installo' $Update.Title $State.current $State.total }
    $i.AllowSourcePrompts = $false
    $i.Updates = New-FMUpdateList $Update
    $all = $i.Install()
    $r = $all.GetUpdateResult(0)
    return [pscustomobject]@{ Ok = (@(2, 3) -contains [int]$r.ResultCode); Code = [int64]$r.HResult; Reboot = [bool]($all.RebootRequired -or $r.RebootRequired) }
}

function Test-FMRebootNeeded {
    try { if ((New-Object -ComObject Microsoft.Update.SystemInfo).RebootRequired) { return $true } } catch { $null = $_ }
    foreach ($k in @('Component Based Servicing\RebootPending', 'WindowsUpdate\Auto Update\RebootRequired')) { if (Test-Path -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\$k") { return $true } }
    return $false
}

# --- Lettura del PC ---------------------------------------------------------------------------------
function Get-FMBuild {
    $k = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    return ("$(Get-FMRegValue $k 'DisplayVersion') ($(Get-FMRegValue $k 'CurrentBuild').$(Get-FMRegValue $k 'UBR'))").Trim()
}

function Get-FMBoot { return (ConvertTo-FMStamp (Get-CimInstance -ClassName Win32_OperatingSystem).LastBootUpTime) }
function Get-FMFree { return [double](Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'").FreeSpace }

# Carica residua se il PC va a batteria, altrimenti -1.
function Get-FMBattery {
    $b = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue | Where-Object { [int]$_.BatteryStatus -eq 1 })
    if ($b.Count) { return [int]$b[0].EstimatedChargeRemaining }
    return -1
}

# Dispositivi senza driver (codice 28), con i loro identificativi hardware.
function Get-FMNoDriver {
    return @(Get-CimInstance -ClassName Win32_PnPEntity -Filter 'ConfigManagerErrorCode=28' -ErrorAction SilentlyContinue | ForEach-Object {
            [pscustomobject]@{ Name = $(if ($_.Name) { [string]$_.Name } else { [string]$_.DeviceID }); Ids = @(@($_.HardwareID) + @($_.CompatibleID) | Where-Object { $_ }) } })
}

function Test-FMDiskAlarm {
    try { if (@(Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.HealthStatus -eq 'Unhealthy' }).Count) { return $true } } catch { $null = $_ }
    try { if (@(Get-CimInstance -Namespace root/wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop | Where-Object { $_.PredictFailure }).Count) { return $true } } catch { $null = $_ }
    return $false
}

# Con PIN, password o chiavetta all'accensione il PC si ferma a ogni riavvio.
function Test-FMBootLock {
    try {
        $v = Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop
        if ([string]$v.ProtectionStatus -ne 'On') { return $false }
        return [bool]@($v.KeyProtector | Where-Object { @('TpmPin', 'TpmStartupKey', 'TpmPinStartupKey', 'Password') -contains [string]$_.KeyProtectorType }).Count
    } catch { return $false }
}

function Get-FMPc {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $label = ''
    if ([string]$os.Version -like '10.*' -and [int]$os.ProductType -eq 1) { $label = if ([int]$os.BuildNumber -ge 22000) { '11' } else { '10' } }
    $svc = Get-Service -Name wuauserv -ErrorAction SilentlyContinue
    return [pscustomobject]@{
        Computer = [string]$env:COMPUTERNAME; Model = ("$($cs.Manufacturer) $($cs.Model)").Trim(); Os = $label; Caption = ([string]$os.Caption -replace '^Microsoft ', '')
        Build = (Get-FMBuild); Lcid = [int](Get-UICulture).LCID; Free = (Get-FMFree); Battery = (Get-FMBattery); DiskAlarm = (Test-FMDiskAlarm); BootLock = (Test-FMBootLock); Encrypted = (Test-FMEncrypted)
        Pending = (Test-FMRebootNeeded); ServiceOff = [bool](-not $svc -or [string]$svc.StartType -eq 'Disabled')
        Wsus = [string](Get-FMRegValue 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' 'WUServer')
    }
}

# --- Scelta degli aggiornamenti ----------------------------------------------------------------------
# Si installa tutto quello che Windows propone. '' = da installare; altrimenti la chiave del motivo in $FMSkip.
function Get-FMSkipReason([object]$Update, [string]$Windows) {
    if ($Update.Kind -eq 'versione' -and $Windows -match 'Windows 10' -and $Update.Title -match 'Windows 11') { return 'windows11' }
    if ($Update.Input) { return 'risposte' }
    return ''
}

function Get-FMAttempts([object]$State, [string]$Key) {
    $i = @($State.items | Where-Object { $_.key -ceq $Key })
    if ($i.Count) { return [int]$i[0].attempts }
    return 0
}

function Select-FMUpdates([object]$State, [object[]]$Found) {
    $todo = New-Object 'System.Collections.Generic.List[object]'
    $left = New-Object 'System.Collections.Generic.List[object]'
    foreach ($u in $Found) {
        $why = Get-FMSkipReason $u $State.windows
        if ($why) { $left.Add([pscustomobject]@{ title = $u.Title; kb = $u.Kb; kind = $u.Kind; why = $why }); continue }
        if ((Get-FMAttempts $State $u.Key) -ge $FMMaxAttempts) {
            # Installato piu' volte ma ancora proposto: non e' un successo.
            foreach ($i in @($State.items | Where-Object { $_.key -ceq $u.Key })) { $i.ok = $false }
            continue
        }
        $todo.Add($u)
    }
    # Le definizioni antivirus escono piu' volte al giorno: da sole non giustificano un altro giro.
    $gotDefs = [bool]@($State.items | Where-Object { $_.kind -eq 'definizioni' -and $_.ok }).Count
    if ($gotDefs -and -not @($todo | Where-Object { $_.Kind -ne 'definizioni' }).Count) { $todo.Clear() }
    $State.left = $left.ToArray()
    return @($todo | Sort-Object -Property @{ Expression = { switch ($_.Kind) { 'driver' { 1 } 'versione' { 2 } 'firmware' { 3 } default { 0 } } } })
}

function Set-FMItem([object]$State, [object]$Update, [object]$Result) {
    $n = (Get-FMAttempts $State $Update.Key) + 1
    $hex = if ($Result.Ok) { '' } else { Format-FMCode $Result.Code }
    $new = [pscustomobject]@{ key = $Update.Key; title = $Update.Title; kb = $Update.Kb; kind = $Update.Kind; ok = [bool]$Result.Ok; code = $hex; attempts = $n; when = (ConvertTo-FMStamp (Get-FMNow)) }
    $State.items = @(@($State.items | Where-Object { $_.key -cne $Update.Key }) + $new)
    Write-FMLog ("  esito: $(if ($Result.Ok) { 'installato' } else { "non riuscito $hex" })")
}

# --- Motore (eseguito da SYSTEM) ----------------------------------------------------------------------
function Set-FMAwake {
    try {
        if (-not ('FMUpdate.Power' -as [type])) { Add-Type -Namespace FMUpdate -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);' }
        [void][FMUpdate.Power]::SetThreadExecutionState([uint32]2147483649)
    } catch { $null = $_ }
}

function Test-FMStop { return (Test-Path -LiteralPath (Get-FMFile 'ferma')) }

# Eccezione con il motivo da mostrare al tecnico: chiude la lavorazione in modo ordinato.
function Stop-FMRun([string]$Reason) { throw (New-Object OperationCanceledException $Reason) }

function Test-FMLimits([object]$State) {
    if (Test-FMStop) { Stop-FMRun 'Fermato dal tecnico' }
    if (((Get-FMNow) - (ConvertFrom-FMStamp $State.started)).TotalHours -ge $FMMaxHours) { Stop-FMRun "Superate $FMMaxHours ore di lavoro" }
    if ((Get-FMFree) -lt $FMMinFree) { Stop-FMRun "Spazio su disco quasi finito: servono almeno $(Format-FMSize $FMMinFree) liberi" }
}

# Ripete un'operazione quando manca Internet, con attese crescenti e un limite complessivo.
# $Single: riguarda un solo aggiornamento. Se Internet c'e' ma quel file non arriva, si rinuncia a quello e si va avanti.
function Test-FMInternet {
    try {
        $q = [Net.WebRequest]::Create('http://www.msftconnecttest.com/connecttest.txt'); $q.Timeout = 8000
        $r = $q.GetResponse()
        try { return ((New-Object IO.StreamReader($r.GetResponseStream())).ReadToEnd() -eq 'Microsoft Connect Test') } finally { $r.Close() }
    } catch { return $false }
}
function Invoke-FMOnline([object]$State, [scriptblock]$Action, [bool]$Single = $false) {
    $phase = $State.phase; $detail = $State.detail; $cur = $State.current; $tot = $State.total
    $waited = 0; $step = 60
    while ($true) {
        $code = [int64]0; $r = $null
        try { $r = & $Action; if ($r -and $r.PSObject.Properties['Ok'] -and -not $r.Ok) { $code = $r.Code } }
        catch { $code = Get-FMErrorCode $_; if (-not (Test-FMNetCode $code)) { throw } }
        if (-not (Test-FMNetCode $code)) { return $r }
        if ($Single -and $waited -ge 180 -and (Test-FMInternet)) { return [pscustomobject]@{ Ok = $false; Code = $code; Reboot = $false } }
        if ($waited -ge $FMNetMinutes * 60) { Stop-FMRun "Internet assente da più di $FMNetMinutes minuti" }
        Set-FMPhase $State 'Attendo Internet' "nuovo tentativo tra $([int]($step / 60)) min ($(Format-FMCode $code))"
        for ($i = 0; $i -lt $step; $i += 10) { Wait-FMSeconds 10; if (Test-FMStop) { Stop-FMRun 'Fermato dal tecnico' } }
        $waited += $step; $step = [math]::Min(600, $step * 2)
        Set-FMPhase $State $phase $detail $cur $tot
    }
}

# Il BIOS si aggiorna solo con l'alimentatore collegato; per il resto basta il 30% di batteria.
function Wait-FMPower([object]$State, [bool]$Mains) {
    for ($i = 0; ; $i++) {
        $b = Get-FMBattery
        if ($b -lt 0 -or ($b -ge 30 -and -not $Mains)) { return }
        if ($i -ge 60) { Stop-FMRun 'Il portatile va a batteria: collegare l''alimentatore e rilanciare' }
        if ($i -eq 0) { Set-FMPhase $State 'Attendo l''alimentatore' "batteria al $b%" $State.current $State.total }
        if (Test-FMStop) { Stop-FMRun 'Fermato dal tecnico' }
        Wait-FMSeconds 60
    }
}

function Invoke-FMShutdown {
    $exe = Join-Path $env:windir 'System32\shutdown.exe'
    $ErrorActionPreference = 'Continue'
    & $exe /r /t 60 /d p:2:17 /c 'Ferrum Machina: aggiornamenti installati, il PC si riavvia tra un minuto e poi continua da solo.' 2>$null
    # 1190 = riavvio gia' programmato da altri.
    if (@(0, 1190) -notcontains $LASTEXITCODE) { Restart-Computer -Force }
}

function Invoke-FMReboot([object]$State, [bool]$Worked) {
    if ($State.reboots -ge $FMMaxReboots) { Stop-FMRun "Raggiunto il limite di $FMMaxReboots riavvii" }
    $State.reboots++
    $State.idle_reboots = if ($Worked) { 0 } else { $State.idle_reboots + 1 }
    $State.status = 'riavvio'; $State.boot = Get-FMBoot; $State.quiet = 0; $State.dirty = $false
    Set-FMPhase $State 'Riavvio' "numero $($State.reboots), poi continuo da solo"
    Invoke-FMShutdown
}

# Nulla da installare: riavvio di verifica se si e' installato qualcosa, poi altre ricerche distanziate prima di dire finito.
function Test-FMFinished([object]$State) {
    if ($State.dirty -and $State.reboots -lt $FMMaxReboots) { Invoke-FMReboot $State $true; return 'riavvio' }
    $State.quiet++
    if ($State.quiet -ge $FMQuietRounds) { return 'finito' }
    Set-FMPhase $State 'Verifico' "nessun altro aggiornamento, ricontrollo tra $FMQuietMinutes minuti ($($State.quiet) di $($FMQuietRounds - 1))"
    for ($i = 0; $i -lt $FMQuietMinutes * 60; $i += 10) { Wait-FMSeconds 10; if (Test-FMStop) { Stop-FMRun 'Fermato dal tecnico' } }
    return 'ancora'
}

# Un giro completo. Restituisce 'finito', 'riavvio' o 'ancora'.
function Invoke-FMRound([object]$State) {
    Test-FMLimits $State
    if ($State.idle_reboots -lt $FMMaxIdleReboots -and (Test-FMRebootNeeded)) { Invoke-FMReboot $State $false; return 'riavvio' }
    if ($State.rounds -ge $FMMaxRounds) { Stop-FMRun "Raggiunto il limite di $FMMaxRounds ricerche: qualcosa continua a ripresentarsi" }
    $State.rounds++
    Set-FMPhase $State 'Cerco aggiornamenti' "ricerca numero $($State.rounds)"
    $found = @(Invoke-FMOnline $State { [pscustomobject]@{ List = @(Find-FMUpdates $State) } })[0].List
    # Non riusciti che Windows non propone piu': li ha installati o sostituiti con altri, non sono piu' un problema.
    $keys = @($found | ForEach-Object { $_.Key })
    if (-not $script:FMOptionalKo) { $State.items = @($State.items | Where-Object { $_.ok -or $keys -ccontains $_.key }) }
    $todo = @(Select-FMUpdates $State $found)
    # Gia' installati, da Windows o da noi, ma in attesa di un riavvio: prima si riavvia, poi si ricomincia.
    if ($State.idle_reboots -lt $FMMaxIdleReboots -and @($found | Where-Object { $_.Pending -and -not (Get-FMSkipReason $_ $State.windows) }).Count) { Invoke-FMReboot $State $false; return 'riavvio' }
    if (-not $todo.Count) { return (Test-FMFinished $State) }
    $State.quiet = 0
    $n = 0; $reboot = $false; $worked = $false; $again = $false; $kind = ''
    foreach ($u in $todo) {
        # Nuova versione di Windows e BIOS partono solo da un PC pulito, senza altro in attesa di riavvio.
        if ($u.Kind -ne $kind -and @('versione', 'firmware') -contains $u.Kind -and ($reboot -or ($worked -and (Test-FMRebootNeeded)))) { $reboot = $true; break }
        $kind = $u.Kind
        $n++
        Test-FMLimits $State
        Wait-FMPower $State ($u.Kind -eq 'firmware')
        try {
            Set-FMPhase $State 'Scarico' $u.Title $n $todo.Count
            $r = Invoke-FMOnline $State { Save-FMUpdate $State $u } $true
            if ($r.Ok) {
                Set-FMPhase $State 'Installo' $u.Title $n $todo.Count
                if ($u.Kind -eq 'firmware' -and -not (Suspend-FMBitLocker)) { throw (New-Object Runtime.InteropServices.COMException('BitLocker non sospeso', -2144272384)) }
                $r = Install-FMUpdate $State $u
            }
        } catch [OperationCanceledException] { throw }
        catch { $r = [pscustomobject]@{ Ok = $false; Code = (Get-FMErrorCode $_); Reboot = $false } }
        $hex = Format-FMCode $r.Code
        # Serve prima un riavvio (o il servizio si sta fermando): non e' colpa dell'aggiornamento, il tentativo non conta.
        if (-not $r.Ok -and @('0x80240016', '0x8024001E') -contains $hex) {
            if ($State.idle_reboots -ge $FMMaxIdleReboots -and -not $worked) { Stop-FMRun 'Windows chiede sempre un riavvio e non accetta aggiornamenti: eseguire il Tagliando completo' }
            $reboot = $true; break
        }
        Set-FMItem $State $u $r
        if ($r.Ok) { $worked = $true; $State.idle_reboots = 0; if ($u.Kind -ne 'definizioni') { $State.dirty = $true }; if ($r.Reboot) { $reboot = $true } }
        elseif ((Get-FMAttempts $State $u.Key) -lt $FMMaxAttempts) { $again = $true }
        Save-FMState $State
    }
    if ($reboot -or ($worked -and (Test-FMRebootNeeded))) { Invoke-FMReboot $State $worked; return 'riavvio' }
    # Un aggiornamento non riuscito spesso passa dopo un riavvio.
    if ($again -and $State.idle_reboots -lt $FMMaxIdleReboots) { Invoke-FMReboot $State $worked; return 'riavvio' }
    return 'ancora'
}

function Complete-FMRun([object]$State, [string]$Status, [string]$Reason) {
    $State.status = $Status; $State.reason = $Reason; $State.finished = ConvertTo-FMStamp (Get-FMNow)
    try { $State.build_after = Get-FMBuild } catch { $null = $_ }
    try { $State.no_driver = @(Get-FMNoDriver | ForEach-Object { $_.Name }) } catch { $null = $_ }
    try { $State.report = Save-FMReport $State } catch { Write-FMLog "Report non salvato: $($_.Exception.Message)" }
    Set-FMPhase $State $(if ($Status -eq 'finito') { 'Finito' } else { 'Fermato' }) $Reason
    # Il tempo di mostrare l'esito alle finestre di avanzamento aperte.
    Wait-FMSeconds 5
    foreach ($n in @('ferma', 'motore.ps1')) { try { Remove-Item -LiteralPath (Get-FMFile $n) -Force -ErrorAction Stop } catch { $null = $_ } }
    Remove-FMTasks
}

function Invoke-FMWork {
    $mutex = New-Object Threading.Mutex($false, $FMMutex)
    $mine = $false
    try { $mine = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $mine = $true }
    if (-not $mine) { return }
    try {
        $state = Read-FMState
        if (-not $state -or $FMActive -cnotcontains $state.status) {
            Write-FMLog 'Nessuna lavorazione valida da riprendere: elimino le attività temporanee.'
            Remove-FMTasks; return
        }
        if ($state.engine -cne (Get-FMHash $FMSelf)) { Complete-FMRun $state 'fermato' 'Il motore sul disco è stato modificato'; return }
        Set-FMAwake
        $state.starts++
        if ($state.starts -gt $FMMaxStarts) { Complete-FMRun $state 'fermato' 'Troppe ripartenze'; return }
        # Riavvio annullato a mano e poi nuovo accesso: si richiede lo stesso riavvio, senza contarlo due volte.
        if ($state.status -ceq 'riavvio' -and $state.boot -ceq (Get-FMBoot)) { Set-FMPhase $state 'Riavvio' 'il precedente è stato annullato'; Invoke-FMShutdown; return }
        $state.status = 'lavoro'
        Set-FMPhase $state $(if ($state.starts -gt 1) { 'Riprendo' } else { 'Inizio' }) ''
        if ($state.starts -eq 1) { Sync-FMClock; Enable-FMMicrosoftUpdate; Start-FMStoreUpdate }
        while ($true) {
            try {
                $r = Invoke-FMRound $state
                $state.errors = 0
                if ($r -eq 'riavvio') { return }
                if ($r -eq 'finito') { Complete-FMRun $state 'finito' ''; return }
            } catch [OperationCanceledException] {
                $m = $_.Exception; while ($m.InnerException) { $m = $m.InnerException }
                Complete-FMRun $state 'fermato' $m.Message; return
            } catch {
                $hex = Format-FMCode (Get-FMErrorCode $_)
                $state.errors++
                Write-FMLog "Errore $hex : $($_.Exception.Message)"
                $script:FMSession = $null
                # Prima di arrendersi si riavvia: spesso Windows Update si sblocca. Non serve se e' spento o vietato.
                if ($state.errors -ge 3 -and $state.idle_reboots -lt $FMMaxIdleReboots -and $state.reboots -lt $FMMaxReboots -and @('0x80070422', '0x80240025', '0x8024002E', '0x80070070') -notcontains $hex) { $state.errors = 0; Invoke-FMReboot $state $false; return }
                if ($state.errors -ge 3) { Complete-FMRun $state 'fermato' "$(Get-FMCodeText $hex) ($hex)"; return }
                Set-FMPhase $state 'Attendo' "errore $hex, riprovo tra due minuti"
                Wait-FMSeconds 120
            }
        }
    } finally { $mutex.ReleaseMutex(); $mutex.Dispose() }
}

# --- Report -----------------------------------------------------------------------------------------
function ConvertTo-FMHtmlText([string]$T) { return [System.Net.WebUtility]::HtmlEncode($T) }

function Get-FMSummary([object]$State) {
    $items = @($State.items)
    $ko = @($items | Where-Object { -not $_.ok })
    return [pscustomobject]@{ Ok = @($items | Where-Object { $_.ok }); Ko = $ko
        Manual = @($State.left) }
}

function Get-FMReportHtml([object]$State) {
    $e = { param($t) ConvertTo-FMHtmlText ([string]$t) }
    $s = Get-FMSummary $State
    $start = ConvertFrom-FMStamp $State.started; $end = ConvertFrom-FMStamp $State.finished
    $sb = New-Object Text.StringBuilder
    $add = { param($t) [void]$sb.Append($t) }
    & $add ('<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Aggiornamenti ' + (& $e $State.computer) + '</title><style>')
    & $add 'body{font:16px/1.5 "Segoe UI",Arial,sans-serif;color:#1d2329;background:#eef1f3;margin:0}main{max-width:820px;margin:24px auto;background:#fff;padding:32px 40px}h1{margin:0;font-size:28px}h2{font-size:19px;margin:30px 0 8px}.sub{color:#56616b;margin:4px 0 0}table{border-collapse:collapse;width:100%}td,th{text-align:left;padding:9px 8px;border-bottom:1px solid #dde2e6;vertical-align:top;overflow-wrap:anywhere}th{color:#56616b;font-weight:600}.b{font-weight:600}.ok{color:#17703a}.warn{color:#935800}.fail{color:#b3261e}li{margin:6px 0}footer{margin-top:30px;color:#56616b;font-size:13px}@media(max-width:600px){main{margin:0;padding:20px 16px}}@media print{body{background:#fff}main{margin:0;padding:0;max-width:none}tr,li{break-inside:avoid}}'
    & $add ('</style></head><body><main><h1>Aggiornamenti di Windows</h1><p class="sub">' + (& $e "$($State.computer) - $($State.model) - $($State.windows)") + '<br>' + (& $e $start.ToString('dd/MM/yyyy HH:mm')) + '</p>')
    if ($State.status -ceq 'finito' -and -not $s.Ko.Count) { & $add '<p class="b ok">Completato: nessun altro aggiornamento da installare.</p>' }
    elseif ($State.status -ceq 'finito') { & $add '<p class="b warn">Completato, ma alcuni aggiornamenti non sono riusciti.</p>' }
    else { & $add ('<p class="b fail">Interrotto: ' + (& $e $State.reason) + '.</p>') }
    & $add ('<table><tr><td>Versione di Windows</td><td>' + (& $e $State.build_before) + ' &rarr; <span class="b">' + (& $e $State.build_after) + '</span></td></tr>')
    & $add ('<tr><td>Installati</td><td class="b">' + $s.Ok.Count + '</td></tr><tr><td>Riavvii automatici</td><td>' + $State.reboots + '</td></tr><tr><td>Durata</td><td>' + (& $e (Format-FMTime ($end - $start))) + '</td></tr></table>')
    if ($s.Ko.Count) {
        & $add '<h2>Non riusciti</h2><table><tr><th>Aggiornamento</th><th>Motivo</th></tr>'
        foreach ($i in $s.Ko) { & $add ('<tr><td>' + (& $e $i.title) + '</td><td>' + (& $e (Get-FMItemReason $i)) + '</td></tr>') }
        & $add '</table>'
    }
    if ($s.Manual.Count) {
        & $add '<h2>Da valutare a mano</h2><table><tr><th>Aggiornamento</th><th>Motivo</th></tr>'
        foreach ($i in $s.Manual) { & $add ('<tr><td>' + (& $e $i.title) + '</td><td>' + (& $e $FMSkip[[string]$i.why]) + '</td></tr>') }
        & $add '</table>'
    }
    if (@($State.no_driver).Count) {
        & $add '<h2>Dispositivi ancora senza driver</h2><ul>'
        foreach ($d in $State.no_driver) { & $add ('<li>' + (& $e $d) + '</li>') }
        & $add '</ul>'
    }
    if ($s.Ok.Count) {
        & $add '<h2>Installati</h2><table><tr><th>Aggiornamento</th><th>Tipo</th></tr>'
        foreach ($i in $s.Ok) { & $add ('<tr><td>' + (& $e $i.title) + '</td><td>' + $(switch ($i.kind) { 'driver' { 'Driver' } 'firmware' { 'BIOS o firmware' } 'versione' { 'Nuova versione di Windows' } 'definizioni' { 'Antivirus' } default { 'Windows' } }) + '</td></tr>') }
        & $add '</table>'
    }
    & $add ('<footer>Ferrum Machina, Update Manager ' + $FMVersion + '</footer></main></body></html>')
    return $sb.ToString()
}

# Desktop pubblico: visibile a tutti gli utenti del PC, ma scrivibile solo da amministratori.
function Save-FMReport([object]$State) {
    $name = 'FM_Aggiornamenti_{0}_{1}.html' -f ($State.computer -replace '[^A-Za-z0-9_-]', '_'), ((ConvertFrom-FMStamp $State.started).ToString('yyyyMMdd_HHmmss'))
    $file = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) $name
    [IO.File]::WriteAllText($file, (Get-FMReportHtml $State), (New-Object Text.UTF8Encoding($true)))
    return $file
}

# --- Finestra di avanzamento --------------------------------------------------------------------------
function Show-FMResult([object]$State) {
    $s = Get-FMSummary $State
    $color = if ($State.status -cne 'finito') { 'Red' } elseif ($s.Ko.Count) { 'Yellow' } else { 'Green' }
    Write-Host "`n========== $(if ($State.status -ceq 'finito') { 'AGGIORNAMENTI FINITI' } else { 'AGGIORNAMENTI INTERROTTI' }) ==========" -ForegroundColor $color
    if ($State.reason) { Write-Host $State.reason -ForegroundColor $color }
    Write-Host "Installati $($s.Ok.Count), non riusciti $($s.Ko.Count), riavvii $($State.reboots). Windows: $($State.build_before) -> $($State.build_after)"
    foreach ($i in $s.Ko) { Write-Host "  - $($i.title): $(Get-FMItemReason $i)" -ForegroundColor Yellow }
    if ($s.Manual.Count) { Write-Host 'Da valutare a mano:'; foreach ($i in $s.Manual) { Write-Host "  - $($i.title)`n    $($FMSkip[[string]$i.why])" } }
    if (@($State.no_driver).Count) { Write-Host "Ancora senza driver: $(@($State.no_driver) -join '; ')" -ForegroundColor Yellow }
    if ($State.report) { Write-Host "Report: $($State.report)" -ForegroundColor Green }
}

function Show-FMProgress {
    Write-Host "FM UPDATE MANAGER $FMVersion - avanzamento" -ForegroundColor Cyan
    Write-Host 'Il lavoro continua anche chiudendo questa finestra o togliendo la chiavetta. Il PC si riavvia da solo.'
    $last = ''; $missing = 0
    while ($true) {
        $s = Read-FMState
        if (-not $s) {
            $missing++
            if ($missing -ge 15) { Write-Warning 'Stato della lavorazione non leggibile.'; return }
            Wait-FMSeconds 2; continue
        }
        $missing = 0
        $line = "$($s.phase)$(if ($s.total) { " $($s.current)/$($s.total)" })$(if ($s.detail) { ": $($s.detail)" })"
        if ($line -ne $last) { $last = $line; Write-Host "$(([string]$s.updated).Substring(11, 5))  $line" }
        if ($FMActive -cnotcontains $s.status) {
            Write-Progress -Activity 'Aggiornamenti di Windows' -Completed
            Show-FMResult $s
            if ($s.report -and (Test-Path -LiteralPath $s.report)) { try { Start-Process -FilePath $s.report } catch { $null = $_ } }
            return
        }
        $pct = if ($s.total) { [int][math]::Min(100, 100 * ($s.current - 1) / $s.total) } else { 0 }
        $since = Format-FMTime ((Get-FMNow) - (ConvertFrom-FMStamp $s.updated))
        Write-Progress -Activity "Aggiornamenti di Windows - ricerca $($s.rounds), riavvii $($s.reboots), installati $(@($s.items | Where-Object { $_.ok }).Count)" -Status "$($s.phase) (da $since)" -CurrentOperation $s.detail -PercentComplete $pct
        Wait-FMSeconds 2
    }
}

# --- Sessione del tecnico ------------------------------------------------------------------------------
function Wait-FMStarted {
    for ($i = 0; $i -lt 45; $i++) {
        $s = Read-FMState
        if ($s -and ($s.starts -gt 0 -or $FMActive -cnotcontains $s.status)) { return $true }
        Wait-FMSeconds 2
    }
    return $false
}

function Start-FMRun([int]$Mode, [object]$Pc) {
    $state = New-FMState $Mode $Pc
    try { $state.engine = Install-FMEngine; Save-FMState $state } catch { Write-Warning "Non partito: $($_.Exception.Message)"; return }
    Write-FMLog "--- Nuova lavorazione, modo $Mode, motore $FMVersion"
    try { Register-FMTasks; Start-FMTask } catch { $m = $_.Exception.Message; Complete-FMRun $state 'fermato' "Attività pianificata non creata: $m"; Write-Warning "Non partito: $m"; return }
    if (-not (Wait-FMStarted)) {
        Complete-FMRun $state 'fermato' 'Il motore non è partito: possibile blocco dell''antivirus o dei criteri del PC'
        Write-Warning 'Il motore non è partito: possibile blocco dell''antivirus o dei criteri del PC. Attività temporanee eliminate.'
        return
    }
    Show-FMProgress
}

function Resume-FMSession([object]$State) {
    Write-Host "`nC'è già una lavorazione in corso, iniziata il $((ConvertFrom-FMStamp $State.started).ToString('dd/MM HH:mm'))." -ForegroundColor Yellow
    Write-Host "  Adesso: $($State.phase) $($State.detail)"
    while ($true) {
        Write-Host "`n  1  GUARDA   mostra l'avanzamento e riprende il lavoro se era fermo"
        Write-Host '  2  FERMA    finisce l''aggiornamento in corso, poi si ferma e toglie le attività temporanee'
        Write-Host '  Q  ESCI     il lavoro continua'
        Clear-FMKeys
        $a = "$(Read-Host 'Scelta')".Trim().ToUpperInvariant()
        if ($a -eq 'Q') { return }
        if ($a -eq '1') {
            if (-not (Test-FMTaskRunning)) { try { Start-FMTask } catch { Write-Warning "Attività non riavviata: $($_.Exception.Message). Usare FERMA e ricominciare."; continue } }
            Show-FMProgress; return
        }
        if ($a -eq '2') {
            [IO.File]::WriteAllText((Get-FMFile 'ferma'), '')
            if (Test-FMTaskRunning) { Write-Host 'Richiesta inviata: si ferma appena finito l''aggiornamento in corso.'; Show-FMProgress }
            else { Complete-FMRun $State 'fermato' 'Fermato dal tecnico'; Show-FMResult $State }
            return
        }
        Write-Host 'Scrivere 1, 2 o Q.' -ForegroundColor Yellow
    }
}

function Show-FMSearch([object]$Pc) {
    Write-Host "`nCerco gli aggiornamenti, può richiedere qualche minuto..."
    $probe = [pscustomobject]@{ lcid = $Pc.Lcid; windows = $Pc.Caption; items = @(); left = @() }
    try { $todo = @(Select-FMUpdates $probe @(Find-FMUpdates $probe)) }
    catch { $hex = Format-FMCode (Get-FMErrorCode $_); Write-Warning "Ricerca non riuscita: $(Get-FMCodeText $hex) ($hex)"; return }
    if ($todo.Count) {
        Write-Host "`nDA INSTALLARE ($($todo.Count))" -ForegroundColor Yellow
        foreach ($u in $todo) { Write-Host "  - $($u.Title)$(if ($u.Kind -eq 'driver' -or $u.Kind -eq 'firmware') { " [$($u.Kind)]" })" }
    } else { Write-Host "`nNessun aggiornamento da installare." -ForegroundColor Green }
    if (@($probe.left).Count) { Write-Host "`nALTRI" -ForegroundColor Yellow; foreach ($l in $probe.left) { Write-Host "  - $($l.title)`n    $($FMSkip[[string]$l.why])" -ForegroundColor DarkGray } }
    $nd = @(Get-FMNoDriver)
    if ($nd.Count) { Write-Host "`nSENZA DRIVER: $(($nd | ForEach-Object { $_.Name }) -join '; ')" -ForegroundColor Yellow }
}

function Start-FMSession {
    Write-Host "FM UPDATE MANAGER $FMVersion" -ForegroundColor Cyan
    $old = Read-FMState
    if ($old -and $FMActive -ccontains $old.status) { Resume-FMSession $old; return }
    Write-Host 'Controllo il PC, un momento...'
    $pc = Get-FMPc
    if (-not $pc.Os) { Write-Warning 'Update Manager funziona solo su Windows 10 e Windows 11.'; return }
    Write-Host "`n$($pc.Computer) - $($pc.Model) - $($pc.Caption) $($pc.Build)" -ForegroundColor White
    if ($old -and $old.finished) { Write-Host "  Ultima lavorazione: $($old.finished), $($old.status)$(if ($old.reason) { " ($($old.reason))" })" }
    if ($pc.ServiceOff) { Write-Warning 'Il servizio Windows Update è disattivato, di solito da un programma "blocca aggiornamenti". Riattivarlo e rilanciare.'; return }
    if ($pc.Free -lt $FMMinFree) { Write-Warning "Solo $(Format-FMSize $pc.Free) liberi: fare prima spazio con il Tagliando."; return }
    if ($pc.Free -lt 20GB) { Write-Host "  Spazio libero scarso: $(Format-FMSize $pc.Free)" -ForegroundColor Yellow }
    if ($pc.Wsus) { Write-Host "  Aggiornamenti gestiti da un server aziendale: $($pc.Wsus)" -ForegroundColor Yellow }
    if ($pc.Os -eq '10') { Write-Host '  Windows 10: senza programma ESU arrivano solo antivirus, driver e poco altro.' -ForegroundColor Yellow }
    if ($pc.Pending) { Write-Host '  Windows aspetta già un riavvio: il lavoro comincerà da lì.' -ForegroundColor Yellow }
    if ($pc.BootLock) { Write-Host '  BitLocker chiede un PIN o una chiavetta all''accensione: a ogni riavvio il PC si ferma ad aspettarti.' -ForegroundColor Red }
    elseif ($pc.Encrypted) { Write-Host '  Disco cifrato (BitLocker): prima di aggiornare anche il BIOS assicurati che il cliente abbia la chiave di ripristino.' -ForegroundColor Yellow }
    if ($pc.Battery -ge 0) { Write-Host "  Il portatile va a batteria ($($pc.Battery)%): collegare l'alimentatore." -ForegroundColor Red }
    if ($pc.DiskAlarm) {
        Write-Host "`nFERMATI: un disco segnala un guasto. Prima fai FM Salvataggio dati." -ForegroundColor Red
        if (-not (Read-FMYesNo 'Dati già al sicuro: continuare lo stesso? Premi S o N:')) { Write-Host 'Nessuna modifica.'; return }
    }
    while ($true) {
        Write-Host "`nCOSA FACCIAMO?" -ForegroundColor Yellow
        Write-Host '  1  AGGIORNA TUTTO    Windows, facoltativi, driver, BIOS e nuove versioni, riavvii compresi'
        Write-Host '  2  SOLO CONTROLLO    elenca cosa manca, senza installare'
        Write-Host '  Q  ESCI'
        Clear-FMKeys
        $a = "$(Read-Host 'Scelta')".Trim().ToUpperInvariant()
        if ($a -eq 'Q') { Write-Host 'Nessuna modifica.'; return }
        if ($a -eq '2') { Show-FMSearch $pc; continue }
        if ($a -eq '1') { break }
        Write-Host 'Scrivere 1, 2 o Q.' -ForegroundColor Yellow
    }
    Write-Host "`nIl PC si riavvierà da solo, anche più volte, e riprenderà senza bisogno di accedere. Tenere collegato l'alimentatore." -ForegroundColor Yellow
    Write-Host 'Le licenze Microsoft degli aggiornamenti vengono accettate in automatico. Chiudere i programmi aperti: i lavori non salvati si perdono.'
    if (-not (Read-FMYesNo 'Parto? Premi S o N:')) { Write-Host 'Nessuna modifica.'; return }
    Start-FMRun 1 $pc
}

function Test-FMHost {
    if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Warning 'Avviare come amministratore.'; return $false }
    if ($PSVersionTable.PSVersion.Major -lt 5 -or $PSVersionTable.PSEdition -eq 'Core') { Write-Warning 'Serve Windows PowerShell 5.1.'; return $false }
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
        $native = Join-Path $env:windir 'Sysnative\WindowsPowerShell\v1.0\powershell.exe'
        if (-not $FMSelf -or -not (Test-Path -LiteralPath $native)) { Write-Warning 'Avviare con Windows PowerShell nativo a 64 bit.'; return $false }
        & $native -NoProfile -ExecutionPolicy Bypass -File $FMSelf
        return $false
    }
    return $true
}

function Invoke-FMUpdateManager {
    if ($Lavora) { Invoke-FMWork; return }
    if ($Mostra) { Show-FMProgress; [void](Read-Host 'Premere Invio per chiudere'); return }
    if (-not (Test-FMHost)) { return }
    Start-FMSession
}

Invoke-FMUpdateManager
