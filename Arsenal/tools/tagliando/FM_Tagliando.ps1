# FM Tagliando 1.1 - Windows PowerShell 5.1 - Windows 10/11
# Manutenzione guidata: controlla il PC, pulisce, ripara i file di Windows, ottimizza e crea il report per il cliente.
# Una sola domanda all'inizio, a tasto singolo; con 1 e 2 poi lavora da solo. Non tocca documenti, Download o password e non disattiva servizi.
$ErrorActionPreference = 'Stop'
$FMVersion = '1.1.2'
$FMBusy = $false
$FMTempDays = 7
$FMBalanced = '381b4222-f694-41f0-9685-ff5bb260df2e'
$FMPowerSaver = 'a1841308-3541-4fab-bc81-f71556f20b4a'
$FMGuidRe = '[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}'
$FMSidRe = '^S-1-(5-21|12-1)(-\d+)+$'
$FMSageRun = 4177
$FMOldKey = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\Previous Installations'
$FMCbsPending = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
$FMRestoreKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'

# Uniche impostazioni utente modificate: l'annullamento accetta soltanto questi Id.
$FMTweaks = @(
    @{ Id = 'transparency'; Step = 'effetti'; Sub = 'Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'; Name = 'EnableTransparency'; Kind = 'DWord'; Value = 0 }
    @{ Id = 'taskbar-anim'; Step = 'effetti'; Sub = 'Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarAnimations'; Kind = 'DWord'; Value = 0 }
    @{ Id = 'min-animate'; Step = 'effetti'; Sub = 'Control Panel\Desktop\WindowMetrics'; Name = 'MinAnimate'; Kind = 'String'; Value = '0' }
    @{ Id = 'visual-fx'; Step = 'effetti'; Sub = 'Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects'; Name = 'VisualFXSetting'; Kind = 'DWord'; Value = 3 }
    @{ Id = 'bg-apps'; Step = 'background'; Sub = 'Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name = 'GlobalUserDisabled'; Kind = 'DWord'; Value = 1 }
    @{ Id = 'bg-search'; Step = 'background'; Sub = 'Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'BackgroundAppGlobalToggle'; Kind = 'DWord'; Value = 0 }
)

# Ordine di esecuzione. Mode: 1 = veloce e completo, 2 = solo completo, 0 = solo su richiesta.
$FMSteps = @(
    @{ Id = 'ripristino'; Group = 'SICUREZZA'; Mode = 0; Long = $false; Run = 'Invoke-FMRestorePoint'; Title = 'Crea un punto di ripristino'
        Detail = 'Permette di tornare indietro se qualcosa non va. Se la protezione del disco di sistema è spenta, la accende. Può durare anche ore: non parte mai in automatico.' }
    @{ Id = 'temporanei'; Group = 'PULIZIA'; Mode = 1; Long = $false; Run = 'Invoke-FMTempClean'; Title = 'File temporanei e vecchi rapporti di errore'
        Detail = "Cartelle Temp di Windows e degli utenti, rapporti di errore e vecchi registri di manutenzione. Solo file più vecchi di $FMTempDays giorni; quelli in uso restano." }
    @{ Id = 'cacheupdate'; Group = 'PULIZIA'; Mode = 1; Long = $false; Run = 'Invoke-FMUpdateClean'; Title = 'File già scaricati da Windows Update'
        Detail = 'Svuota la cartella dei download di Windows Update e la cache di Ottimizzazione recapito. Gli aggiornamenti installati restano; quelli in attesa verranno riscaricati.' }
    @{ Id = 'cestino'; Group = 'PULIZIA'; Mode = 0; Long = $false; Run = 'Invoke-FMRecycleClean'; Title = 'Svuota il Cestino, NON reversibile'
        Detail = 'Elimina per sempre i file nel Cestino dell''utente che sta usando il PC. NON è reversibile: chiedere al cliente.' }
    @{ Id = 'windowsold'; Group = 'PULIZIA'; Mode = 0; Long = $true; Run = 'Invoke-FMOldWindows'; Title = 'Elimina Windows.old, NON reversibile'
        Detail = 'Usa Pulizia disco di Windows. NON è reversibile: non si potrà più tornare alla versione precedente e si perdono eventuali file rimasti in Windows.old.' }
    @{ Id = 'chkdsk'; Group = 'RIPARAZIONE'; Mode = 2; Long = $true; Run = 'Invoke-FMVolumeScan'; Title = 'Controlla gli errori del disco'
        Detail = 'Analisi del file system a PC acceso, in sola lettura (come chkdsk /scan, senza correzioni).' }
    @{ Id = 'dism'; Group = 'RIPARAZIONE'; Mode = 2; Long = $true; Run = 'Invoke-FMDismRepair'; Title = 'Ripara l''archivio di Windows (DISM)'
        Detail = 'DISM /RestoreHealth. Se trova danni scarica i file sani da Windows Update: meglio avere Internet.' }
    @{ Id = 'sfc'; Group = 'RIPARAZIONE'; Mode = 2; Long = $true; Run = 'Invoke-FMSfc'; Title = 'Ripara i file di sistema (SFC)'
        Detail = 'sfc /scannow: controlla i file protetti di Windows e sostituisce quelli rovinati.' }
    @{ Id = 'componenti'; Group = 'PULIZIA PROFONDA'; Mode = 2; Long = $true; Run = 'Invoke-FMComponentClean'; Title = 'Rimuove le versioni superate degli aggiornamenti'
        Detail = 'DISM /StartComponentCleanup, senza /ResetBase: gli aggiornamenti attuali restano disinstallabili.' }
    @{ Id = 'effetti'; Group = 'OTTIMIZZAZIONE'; Mode = 0; Long = $false; Run = 'Invoke-FMEffects'; Title = 'Riduce animazioni e trasparenze'
        Detail = 'Per PC modesti. Vale per l''utente che sta usando il PC, dal prossimo accesso. Si annulla dal menu.' }
    @{ Id = 'background'; Group = 'OTTIMIZZAZIONE'; Mode = 0; Long = $false; Run = 'Invoke-FMBackground'; Title = 'Ferma le app dello Store in background'
        Detail = 'Solo Windows 10, per PC modesti. Le app si aprono normalmente ma da chiuse non avvisano: Posta, Calendario e Sveglie possono non notificare. Si annulla dal menu.' }
    @{ Id = 'energia'; Group = 'OTTIMIZZAZIONE'; Mode = 1; Long = $false; Run = 'Invoke-FMPower'; Title = 'Toglie il risparmio energia che rallenta il PC'
        Detail = 'Passa da "Risparmio di energia" a "Bilanciato". Si annulla dal menu.' }
    @{ Id = 'trim'; Group = 'OTTIMIZZAZIONE'; Mode = 1; Long = $false; Run = 'Invoke-FMTrim'; Title = 'Ottimizza gli SSD (TRIM)'
        Detail = 'Solo TRIM: nessuna deframmentazione sugli SSD.' }
    @{ Id = 'defrag'; Group = 'OTTIMIZZAZIONE'; Mode = 2; Long = $true; Run = 'Invoke-FMDefrag'; Title = 'Deframmenta i dischi meccanici'
        Detail = 'Solo sui dischi riconosciuti come meccanici (HDD) interni. Può durare ore se il disco è grande e frammentato.' }
)

# --- Funzioni di base ---------------------------------------------------------------------------
# Scarta i tasti rimasti in coda, per esempio un Invio di troppo o la coda di un incolla.
function Clear-FMKeys { try { $Host.UI.RawUI.FlushInputBuffer() } catch { $null = $_ } }
function Read-FMKey { return [string]$Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character }

# Una sola domanda: gli altri tasti vengono ignorati senza ripeterla.
function Read-FMChoice([string]$Prompt, [string]$Keys) {
    Clear-FMKeys
    Write-Host "$Prompt " -NoNewline
    while ($true) {
        # Dove il tasto singolo non e' disponibile (per esempio ISE) si risponde con Invio.
        try { $a = Read-FMKey } catch { $a = "$(Read-Host)".Trim() }
        $a = $a.ToUpperInvariant()
        if ($a.Length -eq 1 -and $Keys.Contains($a)) { Write-Host $a; return $a }
    }
}
function Read-FMYesNo([string]$Prompt) { return ((Read-FMChoice $Prompt 'SN') -eq 'S') }

function Format-FMSize([double]$Bytes) {
    if ($Bytes -ge 1TB) { return ('{0:N1} TB' -f ($Bytes / 1TB)) }
    if ($Bytes -ge 1GB) { return ('{0:N1} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N0} MB' -f ($Bytes / 1MB)) }
    return ('{0:N0} KB' -f [math]::Ceiling([math]::Max(0, $Bytes) / 1KB))
}

function Format-FMTime([timespan]$Span) {
    if ($Span.TotalMinutes -lt 1) { return ('{0} s' -f [int][math]::Floor($Span.TotalSeconds)) }
    if ($Span.TotalHours -lt 1) { return ('{0} min' -f [int][math]::Round($Span.TotalMinutes)) }
    return ('{0} h {1} min' -f [int][math]::Floor($Span.TotalHours), $Span.Minutes)
}

function New-FMResult([string]$Status, [string]$Note) { return [pscustomobject]@{ FMStatus = $Status; Note = $Note } }

function ConvertFrom-FMSelection([string]$Text, [int]$Max) {
    $out = New-Object 'System.Collections.Generic.List[int]'
    foreach ($part in ($Text -split '[,\s]+' | Where-Object { $_ })) {
        if ($part -match '^(\d{1,3})-(\d{1,3})$') {
            $a = [int]$Matches[1]; $b = [int]$Matches[2]
            if ($a -lt 1 -or $b -gt $Max -or $a -gt $b) { return $null }
            for ($i = $a; $i -le $b; $i++) { $out.Add($i - 1) }
        } elseif ($part -match '^\d{1,3}$') {
            $i = [int]$part
            if ($i -lt 1 -or $i -gt $Max) { return $null }
            $out.Add($i - 1)
        } else { return $null }
    }
    if (-not $out.Count) { return $null }
    return @($out | Select-Object -Unique)
}

# Il comando scrive direttamente nella finestra, quindi il tecnico vede l'avanzamento vero.
# Niente -Wait: aspetterebbe anche i processi figli. Oltre il limite NON viene chiuso (interrompere DISM o SFC
# puo' lasciare Windows a meta'): il Tagliando va avanti e salta le altre operazioni lunghe.
function Invoke-FMTool([string]$Name, [string[]]$Arguments, [int]$Minutes = 5) {
    $p = Start-Process -FilePath (Join-Path $env:windir "System32\$Name") -ArgumentList $Arguments -NoNewWindow -PassThru
    # Senza leggere Handle adesso, PowerShell 5.1 puo' restituire un ExitCode vuoto.
    [void]$p.Handle
    if (-not $p.WaitForExit($Minutes * 60000)) {
        $script:FMBusy = $true
        throw "$Name non ha finito in $Minutes minuti ed è ancora al lavoro: non spegnere il PC finché non termina"
    }
    Write-Host ''
    return [int]$p.ExitCode
}

function Get-FMRegValue([string]$Path, [string]$Name) {
    try { return (Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop).$Name } catch { return $null }
}

# --- Cartelle: misura e pulizia ------------------------------------------------------------------
# Somma (e con -Delete elimina) i file creati E modificati prima di $Before. Non segue mai collegamenti o giunzioni.
function Invoke-FMFolder([string]$Path, [datetime]$Before, [switch]$Delete, [string[]]$Exclude = @(), [string]$Filter = '*', [switch]$TopOnly) {
    $r = [pscustomobject]@{ Bytes = [double]0; Files = 0; Failed = 0 }
    if (-not $Path -or -not [IO.Directory]::Exists($Path)) { return $r }
    $root = New-Object IO.DirectoryInfo $Path
    if ($root.Attributes -band [IO.FileAttributes]::ReparsePoint) { return $r }
    $stack = New-Object 'System.Collections.Generic.Stack[IO.DirectoryInfo]'
    $visited = New-Object 'System.Collections.Generic.List[IO.DirectoryInfo]'
    $stack.Push($root)
    while ($stack.Count) {
        $dir = $stack.Pop()
        $skip = $false
        foreach ($x in $Exclude) { if ($x -and ($dir.FullName.TrimEnd('\', '/') -eq $x.TrimEnd('\', '/'))) { $skip = $true } }
        if ($skip) { continue }
        try { $files = $dir.GetFiles($Filter); $subs = $dir.GetDirectories() } catch { $r.Failed++; continue }
        if (-not $TopOnly) {
            foreach ($s in $subs) { if (-not ($s.Attributes -band [IO.FileAttributes]::ReparsePoint)) { $stack.Push($s); $visited.Add($s) } }
        }
        foreach ($f in $files) {
            if ($f.LastWriteTime -ge $Before -or $f.CreationTime -ge $Before) { continue }
            if ($f.Name -eq 'desktop.ini') { continue }
            $len = [double]$f.Length
            if ($Delete) {
                try {
                    if ($f.Attributes -band [IO.FileAttributes]::ReadOnly) { $f.Attributes = [IO.FileAttributes]::Normal }
                    $f.Delete()
                } catch { $r.Failed++; continue }
            }
            $r.Bytes += $len; $r.Files++
        }
    }
    if ($Delete) {
        # Le cartelle vuote e vecchie, dalla piu' profonda; Delete() senza ricorsione fallisce se non sono vuote.
        for ($i = $visited.Count - 1; $i -ge 0; $i--) {
            $d = $visited[$i]
            if ($d.CreationTime -lt $Before) { try { $d.Delete() } catch { $null = $_ } }
        }
    }
    return $r
}

function Get-FMProfiles {
    $out = New-Object 'System.Collections.Generic.List[string]'
    foreach ($k in @(Get-ChildItem -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList' -ErrorAction SilentlyContinue)) {
        if ($k.PSChildName -notmatch $FMSidRe) { continue }
        $p = [string](Get-FMRegValue $k.PSPath 'ProfileImagePath')
        if ($p -and [IO.Directory]::Exists($p)) { $out.Add($p) }
    }
    return $out.ToArray()
}

function Get-FMTempTargets {
    $own = if ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { '' }
    $list = New-Object 'System.Collections.Generic.List[object]'
    $add = { param($p, $f, $top) $list.Add([pscustomobject]@{ Path = $p; Filter = $f; TopOnly = [bool]$top; Exclude = @($own) }) }
    & $add (Join-Path $env:windir 'Temp') '*' $false
    & $add (Join-Path $env:windir 'Logs\CBS') 'CbsPersist_*' $true
    & $add (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportArchive') '*' $false
    & $add (Join-Path $env:ProgramData 'Microsoft\Windows\WER\ReportQueue') '*' $false
    foreach ($p in @(Get-FMProfiles)) {
        & $add (Join-Path $p 'AppData\Local\Temp') '*' $false
        & $add (Join-Path $p 'AppData\Local\CrashDumps') '*' $false
        & $add (Join-Path $p 'AppData\Local\Microsoft\Windows\WER\ReportArchive') '*' $false
        & $add (Join-Path $p 'AppData\Local\Microsoft\Windows\WER\ReportQueue') '*' $false
    }
    return $list.ToArray()
}

function Invoke-FMTempFolders([bool]$Delete) {
    $t = [pscustomobject]@{ Bytes = [double]0; Files = 0; Failed = 0 }
    $before = (Get-Date).AddDays(-$FMTempDays)
    foreach ($x in @(Get-FMTempTargets)) {
        $r = Invoke-FMFolder -Path $x.Path -Before $before -Delete:$Delete -Exclude $x.Exclude -Filter $x.Filter -TopOnly:$x.TopOnly
        $t.Bytes += $r.Bytes; $t.Files += $r.Files; $t.Failed += $r.Failed
    }
    return $t
}

function Get-FMRecyclePaths([object]$User) {
    if (-not $User -or $User.Sid -notmatch $FMSidRe) { return @() }
    return @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' -ErrorAction SilentlyContinue | ForEach-Object { "$($_.DeviceID)\`$Recycle.Bin\$($User.Sid)" })
}

# --- Lettura del PC -------------------------------------------------------------------------------
# Utente seduto davanti al PC: puo' essere diverso dall'amministratore che ha elevato FM.
function Get-FMDesktopUser {
    $session = (Get-Process -Id $PID).SessionId
    $shells = @(Get-CimInstance -ClassName Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | Where-Object { $_.SessionId -eq $session })
    foreach ($s in $shells) {
        $sid = [string](Invoke-CimMethod -InputObject $s -MethodName GetOwnerSid -ErrorAction SilentlyContinue).Sid
        if ($sid -notmatch $FMSidRe) { continue }
        $prof = [string](Get-FMRegValue "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid" 'ProfileImagePath')
        $desk = ''
        $k = [Microsoft.Win32.Registry]::Users.OpenSubKey("$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders")
        if ($k) {
            try { $desk = [string]$k.GetValue('Desktop', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) } finally { $k.Close() }
            $desk = $desk -replace '(?i)%USERPROFILE%', $prof.Replace('$', '$$')
        }
        return [pscustomobject]@{ Sid = $sid; Profile = $prof; Desktop = $desk }
    }
    return $null
}

function Test-FMPendingReboot {
    if (Test-Path -LiteralPath $FMCbsPending) { return $true }
    return (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
}

function Get-FMActiveScheme {
    $t = (& (Join-Path $env:windir 'System32\powercfg.exe') /getactivescheme 2>$null) | Out-String
    if ($t -match $FMGuidRe) { return $Matches[0].ToLowerInvariant() }
    return ''
}

# Media degli ultimi avvii completi (evento 100), facoltativamente solo dopo una data. 0 = dato assente.
function Get-FMBootSeconds([object]$After) {
    $f = @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 }
    if ($After) { $f['StartTime'] = [datetime]$After }
    $v = New-Object 'System.Collections.Generic.List[double]'
    try {
        foreach ($e in @(Get-WinEvent -FilterHashtable $f -MaxEvents 5 -ErrorAction Stop)) {
            $n = ([xml]$e.ToXml()).Event.EventData.Data | Where-Object { $_.Name -eq 'MainPathBootTime' }
            $ms = 0.0
            if ($n -and [double]::TryParse([string]$n.'#text', [ref]$ms) -and $ms -gt 0) { $v.Add($ms / 1000) }
        }
    } catch { $null = $_ }
    if (-not $v.Count) { return 0 }
    return [int][math]::Round(($v | Measure-Object -Average).Average)
}

function Get-FMFree { return [double](Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'").FreeSpace }

# Volumi interni con lettera; Kind vale SSD, HDD o '' quando Windows non lo sa (in quel caso nessuna ottimizzazione).
function Get-FMVolumes {
    $phys = @{}
    foreach ($d in @(Get-PhysicalDisk -ErrorAction SilentlyContinue)) { $phys[[string]$d.DeviceId] = $d }
    $out = New-Object 'System.Collections.Generic.List[object]'
    foreach ($p in @(Get-Partition -ErrorAction SilentlyContinue | Where-Object { $_.DriveLetter -and [int][char]$_.DriveLetter -ne 0 })) {
        $d = $phys[[string]$p.DiskNumber]
        $bus = if ($d) { [string]$d.BusType } else { '' }
        if ((@('USB', 'SD', 'MMC') -contains $bus) -and "$($p.DriveLetter):" -ne $env:SystemDrive) { continue }
        $kind = ''
        if ($d) { if ([string]$d.MediaType -eq 'SSD' -or $bus -eq 'NVMe') { $kind = 'SSD' } elseif ([string]$d.MediaType -eq 'HDD') { $kind = 'HDD' } }
        $v = Get-Volume -DriveLetter $p.DriveLetter -ErrorAction SilentlyContinue
        if (-not $v -or [string]$v.FileSystem -ne 'NTFS') { continue }
        $out.Add([pscustomobject]@{ Letter = [string]$p.DriveLetter; Kind = $kind; Health = $(if ($d) { [string]$d.HealthStatus } else { '' }); System = ("$($p.DriveLetter):" -eq $env:SystemDrive) })
    }
    return $out.ToArray()
}

function Test-FMDiskAlarm {
    try { if (@(Get-PhysicalDisk -ErrorAction Stop | Where-Object { [string]$_.HealthStatus -eq 'Unhealthy' }).Count) { return $true } } catch { $null = $_ }
    try { if (@(Get-CimInstance -Namespace root/wmi -ClassName MSStorageDriver_FailurePredictStatus -ErrorAction Stop | Where-Object { $_.PredictFailure }).Count) { return $true } } catch { $null = $_ }
    return $false
}

function Get-FMPc {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $ld = Get-CimInstance -ClassName Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'"
    $build = [int]$os.BuildNumber
    $label = ''
    if ([string]$os.Version -like '10.*' -and [int]$os.ProductType -eq 1) { if ($build -ge 22000) { $label = '11' } else { $label = '10' } }
    $vols = @(Get-FMVolumes)
    $sysVol = $vols | Where-Object { $_.System } | Select-Object -First 1
    $user = $null
    try { $user = Get-FMDesktopUser } catch { $null = $_ }
    $bat = @(Get-CimInstance -ClassName Win32_Battery -ErrorAction SilentlyContinue)
    $ram = [math]::Round([double]$cs.TotalPhysicalMemory / 1GB)
    $kind = if ($sysVol) { $sysVol.Kind } else { '' }
    return [pscustomobject]@{
        Computer = [string]$env:COMPUTERNAME; Model = ("$($cs.Manufacturer) $($cs.Model)").Trim(); Os = $label; Build = $build
        Caption = ([string]$os.Caption -replace '^Microsoft ', ''); Ram = [int]$ram; Cores = [int]$cs.NumberOfLogicalProcessors
        Size = [double]$ld.Size; Free = [double]$ld.FreeSpace; DiskKind = $kind; Volumes = $vols; DiskAlarm = (Test-FMDiskAlarm)
        Uptime = ((Get-Date) - $os.LastBootUpTime); Pending = (Test-FMPendingReboot); Boot = (Get-FMBootSeconds $null)
        OnBattery = [bool](@($bat | Where-Object { [int]$_.BatteryStatus -eq 1 }).Count); Scheme = (Get-FMActiveScheme); User = $user
        # Modesto: poca memoria, disco meccanico o processore minimo. Solo qui si propongono gli alleggerimenti.
        Weak = [bool]($ram -le 4 -or $kind -eq 'HDD' -or [int]$cs.NumberOfLogicalProcessors -le 2)
    }
}

# --- Memoria del Tagliando (annullamento e confronto) ---------------------------------------------
function Get-FMStatePath { return (Join-Path $env:ProgramData 'FerrumMachina\tagliando.json') }

# Il file sta in una cartella che altri utenti potrebbero scrivere: si accettano solo valori previsti.
function Read-FMState {
    $empty = [pscustomobject]@{ Date = $null; Boot = 0; Freed = 0; Tweaks = @(); Scheme = '' }
    $file = Get-FMStatePath
    if (-not (Test-Path -LiteralPath $file)) { return $empty }
    try {
        $j = [IO.File]::ReadAllText($file) | ConvertFrom-Json
        if ($j.format -cne 'fm-tagliando' -or $j.schema -ne 1) { return $empty }
        $tw = New-Object 'System.Collections.Generic.List[object]'
        foreach ($t in @($j.tweaks)) {
            $def = $FMTweaks | Where-Object { $_.Id -ceq [string]$t.id }
            if (-not $def -or [string]$t.sid -notmatch $FMSidRe) { continue }
            if ($t.existed -and [string]$t.value -notmatch '^-?\d{1,10}$') { continue }
            $tw.Add([pscustomobject]@{ id = [string]$def.Id; sid = [string]$t.sid; existed = [bool]$t.existed; value = [string]$t.value })
        }
        $date = [datetime]::MinValue
        $okDate = [datetime]::TryParse([string]$j.date, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$date)
        $scheme = if ([string]$j.scheme -match "^$FMGuidRe$") { [string]$j.scheme } else { '' }
        return [pscustomobject]@{ Date = $(if ($okDate) { $date } else { $null }); Boot = [int]$j.boot; Freed = [double]$j.freed; Tweaks = $tw.ToArray(); Scheme = $scheme }
    } catch { return $empty }
}

function Save-FMState([object]$State) {
    $file = Get-FMStatePath
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $file))
    $o = [ordered]@{ format = 'fm-tagliando'; schema = 1; date = $(if ($State.Date) { $State.Date.ToString('yyyy-MM-ddTHH:mm:ss') } else { '' }); boot = $State.Boot; freed = $State.Freed; scheme = $State.Scheme; tweaks = @($State.Tweaks) }
    [IO.File]::WriteAllText($file, ($o | ConvertTo-Json -Depth 5), (New-Object Text.UTF8Encoding($false)))
}

function Get-FMUserValue([string]$Sid, [hashtable]$Tweak) {
    $k = [Microsoft.Win32.Registry]::Users.OpenSubKey("$Sid\$($Tweak.Sub)")
    if (-not $k) { return $null }
    try { return $k.GetValue($Tweak.Name, $null) } finally { $k.Close() }
}

function Set-FMUserValue([string]$Sid, [hashtable]$Tweak, [object]$Value) {
    $h = [Microsoft.Win32.Registry]::Users.OpenSubKey($Sid)
    if (-not $h) { throw 'profilo utente non caricato: l''utente deve avere effettuato l''accesso' }
    $h.Close()
    $k = [Microsoft.Win32.Registry]::Users.CreateSubKey("$Sid\$($Tweak.Sub)")
    try {
        if ($null -eq $Value) { $k.DeleteValue($Tweak.Name, $false) }
        elseif ($Tweak.Kind -eq 'DWord') { $k.SetValue($Tweak.Name, [int]$Value, [Microsoft.Win32.RegistryValueKind]::DWord) }
        else { $k.SetValue($Tweak.Name, [string]$Value, [Microsoft.Win32.RegistryValueKind]::String) }
    } finally { $k.Close() }
}

# Salva il valore originale PRIMA di modificare; se esiste gia' un originale (tagliando precedente) lo conserva.
function Set-FMTweaks([string]$Step, [object]$Ctx) {
    $sid = $Ctx.Pc.User.Sid
    $n = 0
    foreach ($t in @($FMTweaks | Where-Object { $_.Step -eq $Step })) {
        $old = Get-FMUserValue $sid $t
        if ($null -ne $old -and [string]$old -eq [string]$t.Value) { continue }
        if (-not @($Ctx.State.Tweaks | Where-Object { $_.id -eq $t.Id -and $_.sid -eq $sid }).Count) {
            $Ctx.State.Tweaks = @($Ctx.State.Tweaks) + [pscustomobject]@{ id = $t.Id; sid = $sid; existed = ($null -ne $old); value = "$old" }
            Save-FMState $Ctx.State
        }
        Set-FMUserValue $sid $t $t.Value
        if ([string](Get-FMUserValue $sid $t) -ne [string]$t.Value) { throw "modifica non riuscita: $($t.Name)" }
        $n++
    }
    return $n
}

function Set-FMScheme([string]$Guid) {
    [void](Invoke-FMTool 'powercfg.exe' @('/setactive', $Guid))
    return ((Get-FMActiveScheme) -eq $Guid.ToLowerInvariant())
}

function Invoke-FMUndo([object]$State) {
    $left = New-Object 'System.Collections.Generic.List[object]'
    foreach ($r in @($State.Tweaks)) {
        $t = $FMTweaks | Where-Object { $_.Id -eq $r.id }
        try {
            Set-FMUserValue $r.sid $t $(if ($r.existed) { $r.value } else { $null })
            Write-Host "Ripristinato: $($t.Name)" -ForegroundColor Green
        } catch { $left.Add($r); Write-Warning "$($t.Name) non ripristinato: $($_.Exception.Message)" }
    }
    $State.Tweaks = $left.ToArray()
    if ($State.Scheme) {
        if (Set-FMScheme $State.Scheme) { $State.Scheme = ''; Write-Host 'Ripristinata la combinazione energetica precedente.' -ForegroundColor Green }
        else { Write-Warning 'Combinazione energetica non ripristinata.' }
    }
    Save-FMState $State
    Write-Host 'Le impostazioni grafiche valgono dal prossimo accesso. I file eliminati dalla pulizia non si recuperano.'
}

# --- Operazioni -----------------------------------------------------------------------------------
function Get-FMLastRestore {
    $m = @(Get-ComputerRestorePoint -ErrorAction SilentlyContinue) | Measure-Object -Property SequenceNumber -Maximum
    if ($m.Count) { return [int64]$m.Maximum }
    return [int64]0
}

function Invoke-FMRestorePoint([object]$Ctx) {
    $old = Get-FMRegValue $FMRestoreKey 'SystemRestorePointCreationFrequency'
    try {
        Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction Stop
        $before = Get-FMLastRestore
        # Senza questo valore Windows ne crea al massimo uno ogni 24 ore. Viene rimesso com'era subito dopo.
        New-ItemProperty -LiteralPath $FMRestoreKey -Name 'SystemRestorePointCreationFrequency' -Value 0 -PropertyType DWord -Force | Out-Null
        Checkpoint-Computer -Description 'Prima del Tagliando FM' -RestorePointType MODIFY_SETTINGS -WarningAction SilentlyContinue -ErrorAction Stop
        if ((Get-FMLastRestore) -gt $before) { return (New-FMResult 'ok' 'Punto di ripristino creato') }
        return (New-FMResult 'fail' 'Windows non ha creato il punto di ripristino')
    } finally {
        if ($null -eq $old) { Remove-ItemProperty -LiteralPath $FMRestoreKey -Name 'SystemRestorePointCreationFrequency' -ErrorAction SilentlyContinue }
        else { New-ItemProperty -LiteralPath $FMRestoreKey -Name 'SystemRestorePointCreationFrequency' -Value $old -PropertyType DWord -Force | Out-Null }
    }
}

function Get-FMCleanNote([object]$R) {
    $n = "Eliminati $($R.Files) file, $(Format-FMSize $R.Bytes)"
    if ($R.Failed) { $n += " ($($R.Failed) in uso o protetti, lasciati)" }
    return $n
}

function Invoke-FMTempClean([object]$Ctx) { return (New-FMResult 'ok' (Get-FMCleanNote (Invoke-FMTempFolders $true))) }

function Invoke-FMUpdateClean([object]$Ctx) {
    if (Test-FMPendingReboot) { return (New-FMResult 'skip' 'Aggiornamenti in attesa di riavvio: cache lasciata intatta') }
    $restart = New-Object 'System.Collections.Generic.List[string]'
    try {
        foreach ($n in @('wuauserv', 'bits')) {
            $s = Get-Service -Name $n -ErrorAction SilentlyContinue
            if (-not $s -or [string]$s.Status -eq 'Stopped') { continue }
            $restart.Add($n)
            try { $s.Stop(); $s.WaitForStatus('Stopped', [timespan]::FromSeconds(45)) }
            catch { return (New-FMResult 'skip' 'Windows Update è al lavoro: cache lasciata intatta') }
        }
        $r = Invoke-FMFolder -Path (Join-Path $env:windir 'SoftwareDistribution\Download') -Before (Get-Date).AddMinutes(1) -Delete
    } finally {
        foreach ($n in $restart) { try { Start-Service -Name $n -ErrorAction Stop } catch { Write-Warning "Servizio $n non riavviato: riparte da solo quando serve o al riavvio." } }
    }
    if (Get-Command Delete-DeliveryOptimizationCache -ErrorAction SilentlyContinue) {
        try { Delete-DeliveryOptimizationCache -Force -ErrorAction Stop | Out-Null } catch { $null = $_ }
    }
    return (New-FMResult 'ok' (Get-FMCleanNote $r))
}

function Invoke-FMRecycleClean([object]$Ctx) {
    $t = [pscustomobject]@{ Bytes = [double]0; Files = 0; Failed = 0 }
    foreach ($p in @(Get-FMRecyclePaths $Ctx.Pc.User)) {
        $r = Invoke-FMFolder -Path $p -Before (Get-Date).AddMinutes(1) -Delete
        $t.Bytes += $r.Bytes; $t.Files += $r.Files; $t.Failed += $r.Failed
    }
    return (New-FMResult 'ok' (Get-FMCleanNote $t))
}

function Invoke-FMOldWindows([object]$Ctx) {
    $old = "$env:SystemDrive\Windows.old"
    $name = 'StateFlags{0:D4}' -f $FMSageRun
    if (-not (Test-Path -LiteralPath $FMOldKey)) { return (New-FMResult 'skip' 'Pulizia disco non disponibile: usare Impostazioni > Sistema > Archiviazione > File temporanei') }
    try {
        New-ItemProperty -LiteralPath $FMOldKey -Name $name -Value 2 -PropertyType DWord -Force | Out-Null
        Write-Host 'Si apre Pulizia disco: non chiuderla.'
        $p = Start-Process -FilePath (Join-Path $env:windir 'System32\cleanmgr.exe') -ArgumentList "/sagerun:$FMSageRun" -PassThru
        if (-not $p.WaitForExit(2700000)) { $script:FMBusy = $true; return (New-FMResult 'warn' 'Pulizia disco non ha finito in 45 minuti: controllare la sua finestra') }
    } finally { Remove-ItemProperty -LiteralPath $FMOldKey -Name $name -ErrorAction SilentlyContinue }
    if (Test-Path -LiteralPath $old) { return (New-FMResult 'warn' 'Windows.old è ancora presente: riavviare e riprovare da Impostazioni > Archiviazione') }
    return (New-FMResult 'ok' 'Vecchia installazione eliminata')
}

function Invoke-FMVolumeScan([object]$Ctx) {
    $r = [string](Repair-Volume -DriveLetter $env:SystemDrive.TrimEnd(':') -Scan -ErrorAction Stop)
    if ($r -eq 'NoErrorsFound' -or $r -eq '0') { return (New-FMResult 'ok' 'Nessun errore sul disco di sistema') }
    $Ctx.Advice.Add("Il disco di sistema ha errori nel file system: fare il backup, poi eseguire chkdsk $env:SystemDrive /f e riavviare.")
    return (New-FMResult 'warn' "Trovati errori sul disco di sistema ($r)")
}

function Get-FMDismResult([int]$Code, [string]$OkNote) {
    $hex = '0x{0:X8}' -f $Code
    if ($Code -eq 0) { return (New-FMResult 'ok' $OkNote) }
    if ($Code -eq 3010) { return (New-FMResult 'ok' "$OkNote; serve un riavvio") }
    $why = switch ($hex) {
        '0x800F0806' { 'ci sono operazioni in sospeso: riavviare e ripetere' }
        '0x800F081F' { 'file sani non trovati: serve Internet o una ISO della stessa versione di Windows' }
        '0x800F0906' { 'download dei file sani non riuscito: controllare Internet' }
        '0x800F0907' { 'download bloccato dai criteri di Windows Update del PC' }
        '0x800F0954' { 'il server aggiornamenti aziendale non fornisce i file' }
        default { 'dettagli in C:\Windows\Logs\DISM\dism.log' }
    }
    return (New-FMResult 'fail' "DISM non riuscito ($hex): $why")
}

function Invoke-FMDismRepair([object]$Ctx) {
    return (Get-FMDismResult (Invoke-FMTool 'dism.exe' @('/Online', '/Cleanup-Image', '/RestoreHealth', '/NoRestart') 120) 'Archivio di Windows integro o riparato')
}

function Invoke-FMComponentClean([object]$Ctx) {
    if (Test-FMPendingReboot) { return (New-FMResult 'warn' 'Saltato, serve prima un riavvio: ripetere dopo') }
    return (Get-FMDismResult (Invoke-FMTool 'dism.exe' @('/Online', '/Cleanup-Image', '/StartComponentCleanup', '/NoRestart') 120) 'Versioni superate rimosse')
}

# Le frasi di sfc cambiano con la lingua di Windows; le righe [SR] di CBS.log sono sempre in inglese.
function Get-FMSfcLines([datetime]$Since) {
    $dir = Join-Path $env:windir 'Logs\CBS'
    $files = @(Get-ChildItem -LiteralPath $dir -Filter 'CbsPersist_*.log' -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -ge $Since } | Sort-Object LastWriteTime | ForEach-Object { $_.FullName })
    $files += (Join-Path $dir 'CBS.log')
    $out = New-Object 'System.Collections.Generic.List[string]'
    $from = $Since.ToString('yyyy-MM-dd HH:mm:ss', [Globalization.CultureInfo]::InvariantCulture)
    foreach ($f in $files) {
        if (-not [IO.File]::Exists($f)) { continue }
        $fs = New-Object IO.FileStream($f, [IO.FileMode]::Open, [IO.FileAccess]::Read, ([IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
        $sr = New-Object IO.StreamReader($fs)
        try {
            while ($null -ne ($line = $sr.ReadLine())) {
                if ($line.Contains('[SR]') -and $line.Length -gt 19 -and [string]::CompareOrdinal($line.Substring(0, 19), $from) -ge 0) { $out.Add($line) }
            }
        } finally { $sr.Close() }
    }
    return $out.ToArray()
}

function Get-FMSfcResult([string[]]$Lines) {
    $bad = @{}; $fixed = 0; $done = $false
    foreach ($l in $Lines) {
        if ($l -match 'Cannot repair member file \[[^\]]*\]\s*["'']?([^"'',]+)') { $bad[$Matches[1]] = $true }
        elseif ($l -match 'Cannot repair member file') { $bad[$l] = $true }
        elseif ($l -match '\[SR\] Repairing (\d+) components') { $fixed += [int]$Matches[1] }
        if ($l -match '\[SR\] (Verify|Repair) complete') { $done = $true }
    }
    if ($bad.Count) { return (New-FMResult 'warn' "$($bad.Count) file di sistema danneggiati non riparati") }
    if (-not $done) { return (New-FMResult 'warn' 'Esito non leggibile: vale la frase mostrata da SFC qui sopra') }
    if ($fixed) { return (New-FMResult 'ok' 'Trovati file danneggiati e riparati') }
    return (New-FMResult 'ok' 'Nessun file di sistema danneggiato')
}

function Invoke-FMSfc([object]$Ctx) {
    # Con una riparazione in attesa di riavvio SFC si rifiuta di partire.
    if (Test-Path -LiteralPath $FMCbsPending) { return (New-FMResult 'warn' 'Saltato, serve prima un riavvio: ripetere dopo') }
    $since = (Get-Date).AddSeconds(-1)
    [void](Invoke-FMTool 'sfc.exe' @('/scannow') 90)
    $r = Get-FMSfcResult @(Get-FMSfcLines $since)
    if ($r.Note -match 'non riparati') { $Ctx.Advice.Add('Alcuni file di Windows restano danneggiati: riavviare e ripetere il Tagliando completo. Se succede ancora, reinstallare Windows sopra se stesso dalla ISO, conservando file e programmi.') }
    return $r
}

function Invoke-FMEffects([object]$Ctx) {
    $n = Set-FMTweaks 'effetti' $Ctx
    if ($n) { return (New-FMResult 'ok' 'Animazioni e trasparenze ridotte, dal prossimo accesso') }
    return (New-FMResult 'ok' 'Già ridotte')
}

function Invoke-FMBackground([object]$Ctx) {
    $n = Set-FMTweaks 'background' $Ctx
    if ($n) { return (New-FMResult 'ok' 'App dello Store ferme quando sono chiuse') }
    return (New-FMResult 'ok' 'Già ferme')
}

function Invoke-FMPower([object]$Ctx) {
    $cur = Get-FMActiveScheme
    if ($cur -ne $FMPowerSaver) { return (New-FMResult 'skip' 'Il risparmio energia non era attivo') }
    if (-not $Ctx.State.Scheme) { $Ctx.State.Scheme = $cur; Save-FMState $Ctx.State }
    if (Set-FMScheme $FMBalanced) { return (New-FMResult 'ok' 'Da Risparmio di energia a Bilanciato') }
    return (New-FMResult 'fail' 'Combinazione Bilanciato non attivata')
}

function Invoke-FMOptimize([object]$Ctx, [string]$Kind, [string]$Option, [string]$Done) {
    $ok = @(); $ko = @()
    foreach ($v in @($Ctx.Pc.Volumes | Where-Object { $_.Kind -eq $Kind })) {
        Write-Host "Unità $($v.Letter):"
        $code = Invoke-FMTool 'defrag.exe' @("$($v.Letter):", $Option, '/U') 180
        if ($code -eq 0) { $ok += "$($v.Letter):" } else { $ko += "$($v.Letter): (codice $code)" }
    }
    if ($ko.Count) { return (New-FMResult 'warn' "Non riuscito su $($ko -join ', ')$(if ($ok.Count) { "; riuscito su $($ok -join ', ')" })") }
    return (New-FMResult 'ok' "$Done $($ok -join ', ')")
}
function Invoke-FMTrim([object]$Ctx) { return (Invoke-FMOptimize $Ctx 'SSD' '/L' 'TRIM eseguito su') }
function Invoke-FMDefrag([object]$Ctx) { return (Invoke-FMOptimize $Ctx 'HDD' '/O' 'Deframmentazione eseguita su') }

# --- Piano di lavoro ------------------------------------------------------------------------------
function Get-FMSizes([object]$Pc) {
    $rec = [double]0
    foreach ($p in @(Get-FMRecyclePaths $Pc.User)) { $rec += (Invoke-FMFolder -Path $p -Before (Get-Date).AddMinutes(1)).Bytes }
    return @{
        temporanei = (Invoke-FMTempFolders $false).Bytes
        cacheupdate = (Invoke-FMFolder -Path (Join-Path $env:windir 'SoftwareDistribution\Download') -Before (Get-Date).AddMinutes(1)).Bytes
        cestino = $rec
        windowsold = $(if (Test-Path -LiteralPath "$env:SystemDrive\Windows.old") { [double]1 } else { [double]0 })
    }
}

# Una voce per ogni operazione utile su QUESTO PC, con selezione secondo la modalita' (1 veloce, 2 completo).
function New-FMPlan([object]$Pc, [hashtable]$Sizes, [int]$Mode) {
    $out = New-Object 'System.Collections.Generic.List[object]'
    foreach ($s in $FMSteps) {
        $show = switch ($s.Id) {
            'cestino' { $Sizes.cestino -gt 0 }
            'windowsold' { $Sizes.windowsold -gt 0 }
            'effetti' { $null -ne $Pc.User }
            'background' { $Pc.Os -eq '10' -and $null -ne $Pc.User }
            'energia' { $Pc.Scheme -eq $FMPowerSaver }
            'trim' { [bool]@($Pc.Volumes | Where-Object { $_.Kind -eq 'SSD' }).Count }
            'defrag' { [bool]@($Pc.Volumes | Where-Object { $_.Kind -eq 'HDD' }).Count }
            default { $true }
        }
        if (-not $show) { continue }
        # Su un disco che si sta guastando niente operazioni lunghe: ogni lettura in piu' e' un rischio per i dati.
        if ($Pc.DiskAlarm -and $s.Long) { continue }
        $sel = ($s.Mode -gt 0 -and $s.Mode -le $Mode)
        if ($Pc.Weak -and ($s.Id -eq 'effetti' -or $s.Id -eq 'background')) { $sel = $true }
        $size = if ($s.Id -ne 'windowsold' -and $Sizes.ContainsKey($s.Id)) { Format-FMSize $Sizes[$s.Id] } else { '' }
        $out.Add([pscustomobject]@{ Id = $s.Id; Group = $s.Group; Title = $s.Title; Detail = $s.Detail; Long = $s.Long; Run = $s.Run; Size = $size; Selected = [bool]$sel })
    }
    return $out.ToArray()
}

function Show-FMPlan([object[]]$Plan, [bool]$All) {
    $g = ''
    for ($i = 0; $i -lt $Plan.Count; $i++) {
        $p = $Plan[$i]
        if (-not $All -and -not $p.Selected) { continue }
        if ($p.Group -ne $g) { $g = $p.Group; Write-Host "  $g" -ForegroundColor Cyan }
        $extra = @(@($p.Size, $(if ($p.Long) { 'lungo' })) | Where-Object { $_ }) -join ', '
        if ($extra) { $extra = " ($extra)" }
        $mark = if (-not $All) { ' -' } elseif ($p.Selected) { '{0,3}. [X]' -f ($i + 1) } else { '{0,3}. [ ]' -f ($i + 1) }
        Write-Host "  $mark $($p.Title)$extra" -ForegroundColor $(if ($p.Selected) { 'White' } else { 'DarkGray' })
    }
}

function Edit-FMPlan([object[]]$Plan) {
    while ($true) {
        Write-Host "`nSCEGLI LE OPERAZIONI ([X] = verrà eseguita)" -ForegroundColor Yellow
        Show-FMPlan $Plan $true
        $a = "$(Read-Host "`nNumero = accendi/spegni   D numero = spiegazione   A = avanti   Q = esci")".Trim()
        if ($a -match '^[qQ]$') { return $false }
        if ($a -match '^[aA]$') {
            if (@($Plan | Where-Object { $_.Selected }).Count) { return $true }
            Write-Host 'Nessuna operazione scelta.' -ForegroundColor Yellow; continue
        }
        $detail = $a -match '^[dD]\s*(\d.*)$'
        if ($detail) { $a = $Matches[1] }
        $idx = ConvertFrom-FMSelection $a $Plan.Count
        if ($null -eq $idx) { Write-Host 'Scelta non valida. Esempi: 3 oppure 3,5 oppure D 3' -ForegroundColor Yellow; continue }
        foreach ($i in $idx) {
            if ($detail) { Write-Host "`n$($Plan[$i].Title)" -ForegroundColor Yellow; Write-Host $Plan[$i].Detail }
            else { $Plan[$i].Selected = -not $Plan[$i].Selected }
        }
    }
}

# --- Semaforo iniziale e consigli -------------------------------------------------------------------
function Get-FMChecks([object]$Pc) {
    $c = New-Object 'System.Collections.Generic.List[object]'
    $add = { param($st, $title, $value) $c.Add([pscustomobject]@{ Status = $st; Title = $title; Value = $value }) }
    if ($Pc.DiskAlarm) { & $add 'crit' 'Salute dischi' 'UN DISCO SEGNALA UN GUASTO' } else { & $add 'ok' 'Salute dischi' 'nessun allarme' }
    $pct = if ($Pc.Size) { [math]::Round(100 * $Pc.Free / $Pc.Size) } else { 0 }
    $st = if ($pct -lt 5 -or $Pc.Free -lt 5GB) { 'crit' } elseif ($pct -lt 15 -or $Pc.Free -lt 15GB) { 'warn' } else { 'ok' }
    & $add $st "Spazio libero $env:SystemDrive" "$(Format-FMSize $Pc.Free) su $(Format-FMSize $Pc.Size) ($pct%)"
    $kind = switch ($Pc.DiskKind) { 'SSD' { 'SSD' } 'HDD' { 'disco meccanico (lento)' } default { 'tipo non riconosciuto' } }
    & $add $(if ($Pc.DiskKind -eq 'HDD') { 'warn' } else { 'ok' }) 'Disco di Windows' $kind
    & $add $(if ($Pc.Ram -le 4) { 'warn' } else { 'ok' }) 'Memoria' "$($Pc.Ram) GB"
    if ($Pc.Boot) { & $add $(if ($Pc.Boot -gt 60) { 'warn' } else { 'ok' }) 'Tempo di avvio' "circa $($Pc.Boot) secondi" }
    if ($Pc.Pending) { & $add 'warn' 'Riavvio' 'Windows aspetta un riavvio' }
    return $c.ToArray()
}

function Add-FMAdvice([object]$Ctx) {
    $pc = $Ctx.Pc; $a = $Ctx.Advice
    if ($pc.DiskAlarm) { $a.Add('Un disco segnala un guasto: salvare subito i dati e sostituirlo.') }
    if ($pc.DiskKind -eq 'HDD') { $a.Add('Windows è su un disco meccanico: passare a un SSD è l''intervento che velocizza di più questo PC.') }
    if ($pc.Ram -le 4) { $a.Add("La memoria è di $($pc.Ram) GB: se il PC lo permette, portarla almeno a 8 GB.") }
    if ($pc.Size -and ($Ctx.FreeAfter / $pc.Size -lt 0.15 -or $Ctx.FreeAfter -lt 15GB)) { $a.Add('Lo spazio libero resta poco: spostare foto e video su un disco esterno o montare un disco più grande.') }
    if ($pc.Boot -gt 60) { $a.Add('L''avvio è lento: ridurre i programmi che partono con Windows (FM Controllo avvio).') }
    if ($pc.Os -eq '10' -and $pc.Caption -notmatch 'LTS[BC]') {
        if ($pc.Build -lt 19045) { $a.Add('Questa versione di Windows 10 è vecchia: aggiornarla alla 22H2, necessaria anche per il programma ESU.') }
        $a.Add('Il supporto normale di Windows 10 è finito: passare a Windows 11 se il PC è compatibile, altrimenti iscriverlo al programma ESU di Microsoft (solo aggiornamenti di sicurezza, fino al 12 ottobre 2027).')
    }
}

# --- Report ---------------------------------------------------------------------------------------
function ConvertTo-FMHtmlText([string]$T) { return [System.Net.WebUtility]::HtmlEncode($T) }

function Get-FMReportHtml([object]$Ctx) {
    $pc = $Ctx.Pc
    $e = { param($t) ConvertTo-FMHtmlText ([string]$t) }
    $label = @{ ok = 'Fatto'; warn = 'Attenzione'; fail = 'Non riuscito'; skip = 'Saltato' }
    $gain = [math]::Max([double]0, $Ctx.FreeAfter - $Ctx.FreeBefore)
    $sb = New-Object Text.StringBuilder
    [void]$sb.Append('<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Tagliando ' + (& $e $pc.Computer) + '</title><style>')
    [void]$sb.Append('body{font:16px/1.5 "Segoe UI",Arial,sans-serif;color:#1d2329;background:#eef1f3;margin:0}main{max-width:820px;margin:24px auto;background:#fff;padding:32px 40px}h1{margin:0;font-size:28px}h2{font-size:19px;margin:30px 0 8px}.sub{color:#56616b;margin:4px 0 0}table{border-collapse:collapse;width:100%}td,th{text-align:left;padding:9px 8px;border-bottom:1px solid #dde2e6;vertical-align:top}th{color:#56616b;font-weight:600}.b{font-weight:600;white-space:nowrap}.ok{color:#17703a}.warn{color:#935800}.fail{color:#b3261e}.skip{color:#56616b}li{margin:6px 0}footer{margin-top:30px;color:#56616b;font-size:13px}@media(max-width:600px){main{margin:0;padding:20px 16px}}@media print{body{background:#fff}main{margin:0;padding:0;max-width:none}tr,li{break-inside:avoid}}')
    [void]$sb.Append('</style></head><body><main><h1>Tagliando del PC</h1><p class="sub">' + (& $e "$($pc.Computer) - $($pc.Model) - $($pc.Caption)") + '<br>' + (& $e $Ctx.Start.ToString('dd/MM/yyyy HH:mm')) + '</p>')
    if (-not $Ctx.Done) { [void]$sb.Append('<p class="b warn">Tagliando non ancora finito: se il lavoro si è interrotto, rilanciarlo.</p>') }
    [void]$sb.Append('<h2>Prima e dopo</h2><table><tr><th></th><th>Prima</th><th>Dopo</th></tr>')
    [void]$sb.Append('<tr><td>Spazio libero su ' + (& $e $env:SystemDrive) + '</td><td>' + (& $e (Format-FMSize $Ctx.FreeBefore)) + '</td><td class="b">' + $(if ($Ctx.Done) { & $e (Format-FMSize $Ctx.FreeAfter) } else { 'in corso' }) + $(if ($Ctx.Done -and $gain -ge 1MB) { ' <span class="ok">(+' + (& $e (Format-FMSize $gain)) + ')</span>' }) + '</td></tr>')
    if ($pc.Boot) { [void]$sb.Append('<tr><td>Tempo di avvio</td><td>circa ' + $pc.Boot + ' secondi</td><td>da misurare dopo alcuni riavvii</td></tr>') }
    [void]$sb.Append('</table><h2>Lavori eseguiti</h2><table><tr><th>Operazione</th><th>Esito</th><th>Dettagli</th></tr>')
    foreach ($r in $Ctx.Results) { [void]$sb.Append('<tr><td>' + (& $e $r.Title) + '</td><td class="b ' + $r.Status + '">' + $label[$r.Status] + '</td><td>' + (& $e $r.Note) + '</td></tr>') }
    [void]$sb.Append('</table>')
    if ($Ctx.Advice.Count) {
        [void]$sb.Append('<h2>Consigli</h2><ul>')
        foreach ($a in $Ctx.Advice) { [void]$sb.Append('<li>' + (& $e $a) + '</li>') }
        [void]$sb.Append('</ul>')
    }
    [void]$sb.Append('<footer>Documenti, foto, password e programmi non sono stati toccati. Ferrum Machina, Tagliando ' + $FMVersion + '</footer></main></body></html>')
    return $sb.ToString()
}

# Riscritto dopo ogni operazione: resta sul Desktop anche se il lavoro si interrompe.
function Save-FMReport([object]$Ctx) {
    try {
        $desk = ''
        if ($Ctx.Pc.User) { $desk = [string]$Ctx.Pc.User.Desktop }
        if (-not $desk -or -not (Test-Path -LiteralPath $desk -PathType Container)) { $desk = [Environment]::GetFolderPath('Desktop') }
        $file = Join-Path $desk ('FM_Tagliando_{0}_{1}.html' -f ($Ctx.Pc.Computer -replace '[^A-Za-z0-9_-]', '_'), $Ctx.Start.ToString('yyyyMMdd_HHmmss'))
        [IO.File]::WriteAllText($file, (Get-FMReportHtml $Ctx), (New-Object Text.UTF8Encoding($true)))
        return $file
    } catch { Write-Warning "Report non salvato: $($_.Exception.Message)"; return '' }
}

# --- Sessione -------------------------------------------------------------------------------------
# Impedisce la sospensione durante il lavoro. Se non e' possibile si prosegue comunque.
function Set-FMAwake([bool]$On) {
    try {
        if (-not ('FMTagliando.Power' -as [type])) { Add-Type -Namespace FMTagliando -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);' }
        $flags = if ($On) { [uint32]2147483649 } else { [uint32]2147483648 }
        [void][FMTagliando.Power]::SetThreadExecutionState($flags)
    } catch { $null = $_ }
}

# Un clic nella finestra seleziona il testo e mette in pausa lo script (QuickEdit). Lo toglie per la durata del lavoro
# e restituisce la modalita' precedente; -1 = non modificata.
function Set-FMConsole([int64]$Mode) {
    try {
        if (-not ('FMTagliando.Con' -as [type])) { Add-Type -Namespace FMTagliando -Name Con -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n); [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m); [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);' }
        $h = [FMTagliando.Con]::GetStdHandle(-10)
        if ($Mode -ge 0) { [void][FMTagliando.Con]::SetConsoleMode($h, [uint32]($Mode -bor 0x80)); return [int64]-1 }
        $old = [uint32]0
        if (-not [FMTagliando.Con]::GetConsoleMode($h, [ref]$old)) { return [int64]-1 }
        if ([FMTagliando.Con]::SetConsoleMode($h, [uint32](([int64]$old -band (-bnot [int64]0x40)) -bor 0x80))) { return [int64]$old }
    } catch { $null = $_ }
    return [int64]-1
}

# Portatile staccato e quasi scarico: meglio non cominciare operazioni lunghe su Windows.
function Test-FMLowBattery {
    try { return [bool]@(Get-CimInstance -ClassName Win32_Battery -ErrorAction Stop | Where-Object { [int]$_.BatteryStatus -eq 1 -and [int]$_.EstimatedChargeRemaining -lt 40 }).Count } catch { return $false }
}

function Invoke-FMPlan([object]$Ctx, [object[]]$Todo, [bool]$Auto) {
    $n = 0
    foreach ($p in $Todo) {
        $n++
        Write-Host ("`n[{0}/{1}] {2}{3}" -f $n, $Todo.Count, $p.Title, $(if ($p.Long) { ' (può richiedere tempo)' })) -ForegroundColor Cyan
        $t0 = Get-Date
        try {
            if ($p.Long -and $script:FMBusy) { $r = New-FMResult 'warn' 'Saltato, un''operazione precedente è ancora in corso: ripetere il Tagliando dopo il riavvio' }
            elseif ($p.Long -and (Test-FMLowBattery)) { $r = New-FMResult 'warn' 'Saltato, batteria quasi scarica: collegare l''alimentatore e ripetere' }
            else { $r = @(& $p.Run $Ctx | Where-Object { $_ -and $_.PSObject.Properties['FMStatus'] }) | Select-Object -Last 1 }
            if (-not $r) { $r = New-FMResult 'warn' 'Nessun esito restituito' }
        } catch { $r = New-FMResult 'fail' ([string]$_.Exception.Message).Trim() }
        $Ctx.Results.Add([pscustomobject]@{ Id = $p.Id; Title = ($p.Title -replace ', NON reversibile$', ''); Status = $r.FMStatus; Note = $r.Note })
        $look = switch ($r.FMStatus) { 'ok' { @('OK', 'Green') } 'skip' { @('SALTATO', 'Gray') } 'warn' { @('ATTENZIONE', 'Yellow') } default { @('NON RIUSCITO', 'Red') } }
        Write-Host ("  {0}: {1}  [{2}]" -f $look[0], $r.Note, (Format-FMTime ((Get-Date) - $t0))) -ForegroundColor $look[1]
        if ($p.Id -eq 'ripristino' -and $r.FMStatus -ne 'ok' -and -not $Auto) {
            if (-not (Read-FMYesNo 'Senza punto di ripristino non si può tornare indietro. Continuare lo stesso? Premi S o N:')) { return $false }
        }
        [void](Save-FMReport $Ctx)
    }
    return $true
}

function Start-FMSession {
    Write-Host "FM TAGLIANDO $FMVersion" -ForegroundColor Cyan
    Write-Host 'Controllo il PC, un momento...'
    $pc = Get-FMPc
    if (-not $pc.Os) { Write-Warning 'Il Tagliando funziona solo su Windows 10 e Windows 11.'; return }
    $state = Read-FMState
    $ctx = [pscustomobject]@{ Pc = $pc; State = $state; Start = (Get-Date); FreeBefore = $pc.Free; FreeAfter = $pc.Free; Done = $false
        Results = (New-Object 'System.Collections.Generic.List[object]'); Advice = (New-Object 'System.Collections.Generic.List[string]') }

    Write-Host "`n$($pc.Computer) - $($pc.Model) - $($pc.Caption)" -ForegroundColor White
    foreach ($c in @(Get-FMChecks $pc)) {
        $look = switch ($c.Status) { 'ok' { @('[ OK ]', 'Green') } 'warn' { @('[ !  ]', 'Yellow') } default { @('[ !! ]', 'Red') } }
        Write-Host ('  {0} {1,-18} {2}' -f $look[0], $c.Title, $c.Value) -ForegroundColor $look[1]
    }
    if ($state.Date) {
        Write-Host "  Ultimo Tagliando: $($state.Date.ToString('dd/MM/yyyy'))"
        $now = Get-FMBootSeconds $state.Date
        if ($now -and $state.Boot) { Write-Host "  Tempo di avvio: prima $($state.Boot) s, dopo quel Tagliando $now s" }
    }
    if ($pc.Weak) { Write-Host '  PC modesto: aggiungo gli alleggerimenti (animazioni e app in background).' -ForegroundColor Yellow }

    if ($pc.DiskAlarm) { Write-Host "`nFERMATI: un disco segnala un guasto. Premi Q e fai prima FM Salvataggio dati.`nSe i dati sono già al sicuro, 1 e 2 fanno solo le operazioni leggere." -ForegroundColor Red }
    if ($pc.Pending) { Write-Host "`nWindows aspetta un riavvio: conviene premere Q, riavviare e rilanciare. Altrimenti alcune operazioni verranno saltate." -ForegroundColor Yellow }
    if ($pc.OnBattery) { Write-Host "`nIl portatile va a batteria: collega l'alimentatore prima di partire." -ForegroundColor Yellow }

    $canUndo = [bool](@($state.Tweaks).Count -or $state.Scheme)
    Write-Host "`n1 = TAGLIANDO COMPLETO  pulizia, riparazione e ottimizzazione, senza altre domande" -ForegroundColor Green
    Write-Host '2 = VELOCE              solo pulizia e ottimizzazione, senza altre domande' -ForegroundColor Green
    Write-Host '3 = Scelgo io           elenco delle operazioni'
    if ($canUndo) { Write-Host '4 = Annulla             rimette le impostazioni cambiate da un Tagliando precedente' }
    Write-Host 'Q = Esci senza modifiche'
    $a = Read-FMChoice "Premi 1, 2, 3$(if ($canUndo) { ', 4' }) o Q (1 e 2 partono subito):" $(if ($canUndo) { '1234Q' } else { '123Q' })
    if ($a -eq 'Q') { Write-Host 'Nessuna modifica.'; return }
    if ($a -eq '4') { Invoke-FMUndo $state; return }
    $auto = ($a -ne '3')

    Write-Host "`nCalcolo cosa si può pulire..."
    $sizes = Get-FMSizes $pc
    $plan = @(New-FMPlan $pc $sizes $(if ($a -eq '2') { 1 } else { 2 }))
    if (-not $auto -and -not (Edit-FMPlan $plan)) { Write-Host 'Nessuna modifica.'; return }
    $todo = @($plan | Where-Object { $_.Selected })
    Write-Host "`nECCO COSA FACCIO:" -ForegroundColor Yellow
    Show-FMPlan $plan $false
    if (-not $auto -and -not (Read-FMYesNo "`nParto? Premi S o N:")) { Write-Host 'Nessuna modifica.'; return }
    if ($auto) { Write-Host "`nLavoro da solo: puoi andartene. Alla fine trovi il report sul Desktop." -ForegroundColor Green }
    # Le due pulizie irreversibili non partono mai da sole: si segnalano nel report.
    foreach ($p in @($plan | Where-Object { -not $_.Selected })) {
        if ($p.Id -eq 'cestino' -and $sizes.cestino -ge 500MB) { $ctx.Advice.Add("Il Cestino occupa $($p.Size): se non serve più nulla, svuotarlo.") }
        if ($p.Id -eq 'windowsold') { $ctx.Advice.Add('C''è una vecchia installazione di Windows (Windows.old). Se non serve più: Impostazioni > Sistema > Archiviazione > File temporanei.') }
    }

    $ctx.Start = Get-Date
    $ctx.FreeBefore = Get-FMFree
    $script:FMBusy = $false
    Set-FMAwake $true
    $con = Set-FMConsole -1
    try { $completed = Invoke-FMPlan $ctx $todo $auto }
    finally {
        # Se un'operazione e' ancora in corso il PC non deve sospendersi: resta sveglio finche' la finestra e' aperta.
        if (-not $script:FMBusy) { Set-FMAwake $false }
        if ($con -ge 0) { [void](Set-FMConsole $con) }
    }
    if (-not $completed) { Write-Host "`nTagliando fermato: nessuna operazione dopo il punto di ripristino."; return }

    $ctx.FreeAfter = Get-FMFree
    $ctx.Done = $true
    Add-FMAdvice $ctx
    $state.Date = $ctx.Start; $state.Boot = $pc.Boot; $state.Freed = [math]::Max([double]0, $ctx.FreeAfter - $ctx.FreeBefore)
    try { Save-FMState $state } catch { Write-Warning "Memoria del Tagliando non salvata: $($_.Exception.Message)" }

    Write-Host "`n========== TAGLIANDO FINITO in $(Format-FMTime ((Get-Date) - $ctx.Start)) ==========" -ForegroundColor Cyan
    Write-Host "Spazio libero: prima $(Format-FMSize $ctx.FreeBefore), dopo $(Format-FMSize $ctx.FreeAfter)"
    $bad = @($ctx.Results | Where-Object { $_.Status -eq 'fail' -or $_.Status -eq 'warn' })
    if ($bad.Count) {
        Write-Host 'Da controllare:' -ForegroundColor Yellow
        foreach ($b in $bad) { Write-Host "  - $($b.Title): $($b.Note)" -ForegroundColor Yellow }
    } else { Write-Host 'Tutte le operazioni sono riuscite.' -ForegroundColor Green }
    if ($ctx.Advice.Count) { Write-Host 'Consigli:'; foreach ($t in $ctx.Advice) { Write-Host "  - $t" } }
    $file = Save-FMReport $ctx
    if ($file) {
        Write-Host "`nReport per il cliente: $file" -ForegroundColor Green
        try { Start-Process -FilePath $file } catch { Write-Warning "Report non aperto: $($_.Exception.Message)" }
    }
    if ($script:FMBusy) { Write-Host "`nATTENZIONE: un'operazione di Windows è ancora in corso. Lascia acceso il PC e questa finestra aperta finché non finisce, poi riavvia e rilancia il Tagliando." -ForegroundColor Yellow }
    else { Write-Host "`nULTIMO PASSO: riavviare il PC." -ForegroundColor Yellow }
}

function Test-FMHost {
    if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Warning 'Avviare come amministratore.'; return $false }
    if ($PSVersionTable.PSVersion.Major -lt 5 -or $PSVersionTable.PSEdition -eq 'Core') { Write-Warning 'Serve Windows PowerShell 5.1.'; return $false }
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
        $native = Join-Path $env:windir 'Sysnative\WindowsPowerShell\v1.0\powershell.exe'
        if (-not $PSCommandPath -or -not (Test-Path -LiteralPath $native)) { Write-Warning 'Avviare con Windows PowerShell nativo a 64 bit.'; return $false }
        & $native -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
        return $false
    }
    return $true
}

# Update Manager riavvia il PC da solo: finche' lavora non si comincia altro.
function Test-FMUpdating {
    if (-not (Test-Path -LiteralPath (Join-Path $env:ProgramData 'FerrumMachina\UpdateManager\motore.ps1'))) { return $false }
    try { return [bool](Get-ScheduledTask -TaskName 'FerrumMachina Update Manager' -ErrorAction Stop) } catch { return $false }
}

function Invoke-FMTagliando {
    if (-not (Test-FMHost)) { return }
    if (Test-FMUpdating) { Write-Warning 'Update Manager sta ancora lavorando e puo'' riavviare il PC: aspettare che finisca, poi rilanciare. Per vedere a che punto e'', aprire Update Manager.'; return }
    Start-FMSession
}

Invoke-FMTagliando
