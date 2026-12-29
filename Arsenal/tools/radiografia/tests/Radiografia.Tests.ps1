# Collaudo simulato della Radiografia (nessun accesso reale al sistema: WMI, eventi, dischi e registro sono simulati).
# Uso: pwsh -NoProfile -File tools/radiografia/tests/Radiografia.Tests.ps1 [Windows/Diagnostica/FM_Radiografia.fmp] [cartella_output]
param(
    [string]$Package = (Join-Path $PSScriptRoot '..\..\..\Windows\Diagnostica\FM_Radiografia.fmp'),
    [string]$OutDir = ''
)
$ErrorActionPreference = 'Stop'
$pkg = Get-Content -Raw -LiteralPath $Package | ConvertFrom-Json
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($pkg.commands[0].command, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "Errori di sintassi: $($errors[0])" }
foreach ($s in $ast.EndBlock.Statements) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; [Console]::WriteLine("FALLITO: $Msg") } }
if (-not $OutDir) { $OutDir = Join-Path ([IO.Path]::GetTempPath()) ('fm-xray-test-' + [guid]::NewGuid().ToString('N')) }
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$script:OutRoot = $OutDir
$env:SystemDrive = 'C:'; $env:windir = 'C:\Windows'; $env:COMPUTERNAME = 'PC-PROVA'
if (-not $env:TEMP) { $env:TEMP = [IO.Path]::GetTempPath().TrimEnd('/', '\') }

# --- Base di conoscenza
$keys = @($FMEventKb | ForEach-Object { $_.K })
Assert ($keys.Count -eq @($keys | Select-Object -Unique).Count) 'chiavi KB eventi univoche'
foreach ($k in $FMEventKb) {
    Assert ($k.K -match '^[a-z0-9 -]+:\d+$') "chiave KB valida: $($k.K)"
    Assert (@('crit', 'warn', 'info', 'noise') -contains $k.S) "gravita' valida: $($k.K)"
    Assert ($k.T -and $k.M -and $k.C -and $k.A) "testi completi: $($k.K)"
}
Assert ((Get-FMBugcheckText 0x124)[1] -eq 'WHEA_UNCORRECTABLE_ERROR') 'bugcheck 0x124'
Assert ((Get-FMBugcheckText 0x9F)[0] -eq '0x0000009F') 'formato codice'
Assert ((Get-FMBugcheckText 0xC000021A)[1] -eq 'Codice non in archivio') 'codice grande senza overflow'
Assert ((Get-FMSupportInfo 26100 'Microsoft Windows 11 Home').End -eq [datetime]'2026-10-13') 'fine supporto 24H2 Home'
Assert ((Get-FMSupportInfo 26100 'Microsoft Windows 11 Enterprise').End -eq [datetime]'2027-10-12') 'fine supporto 24H2 Enterprise'
Assert ((Get-FMSupportInfo 19041 'Microsoft Windows 10 Pro').Version -eq 'obsoleta') 'Windows 10 vecchio'
Assert (-not (Get-FMSupportInfo 27000 'x').Known) 'build sconosciuta'
Assert ((Format-FMSpan (New-TimeSpan -Days 3 -Hours 4)) -eq '3 giorni e 4 ore') 'durata'
Assert ((Get-FMWorst @('ok', 'warn', 'info')) -eq 'warn') 'stato peggiore'

# --- Simulazioni
function New-FakeEvent([string]$Log, [string]$Provider, [int]$Id, [int]$Level, [datetime]$When, [string]$Message, [hashtable]$Data = @{}, [object[]]$Props = @()) {
    $xmlData = ($Data.GetEnumerator() | ForEach-Object { "<Data Name='$($_.Key)'>$([System.Security.SecurityElement]::Escape([string]$_.Value))</Data>" }) -join ''
    $o = [pscustomobject]@{ LogName = $Log; ProviderName = $Provider; Id = $Id; Level = $Level; TimeCreated = $When; Message = $Message
        Properties = @($Props | ForEach-Object { [pscustomobject]@{ Value = $_ } }); Xml = "<Event><EventData>$xmlData</EventData></Event>" }
    $o | Add-Member -MemberType ScriptMethod -Name ToXml -Value { $this.Xml }
    return $o
}

function Set-World([string]$Kind) {
    $now = Get-Date
    $script:W = @{ Kind = $Kind; Started = (New-Object 'System.Collections.Generic.List[string]'); Pending = $false }
    $sick = $Kind -eq 'sick'
    $script:W.Os = [pscustomobject]@{ Caption = $(if ($sick) { 'Microsoft Windows 11 Home' } else { 'Microsoft Windows 11 Pro' }); BuildNumber = $(if ($sick) { '26100' } else { '26200' }); OSArchitecture = '64 bit'
        InstallDate = $now.AddDays(-400); LastBootUpTime = $(if ($sick) { $now.AddDays(-20) } else { $now.AddHours(-5) }); TotalVisibleMemorySize = 8388608; FreePhysicalMemory = 2097152 }
    $script:W.Cs = [pscustomobject]@{ Manufacturer = $(if ($sick) { 'HP' } else { 'LENOVO' }); Model = $(if ($sick) { 'HP Laptop 15s-fq5xxx' } else { 'ThinkCentre M70q' }); TotalPhysicalMemory = $(if ($sick) { 4GB } else { 16GB }) }
    $script:W.Events = New-Object 'System.Collections.Generic.List[object]'
    if ($sick) {
        $E = $script:W.Events
        $E.Add((New-FakeEvent 'System' 'Microsoft-Windows-WER-SystemErrorReporting' 1001 2 $now.AddDays(-2) 'Il computer e'' stato riavviato dopo un controllo bug. Il controllo bug era: 0x00000124 (0x0, 0x1, 0x2, 0x3).' @{ param1 = '0x00000124 (0x0000000000000000, 0xffff, 0x0, 0x0)'; param2 = 'C:\Windows\Minidump\x.dmp' }))
        $E.Add((New-FakeEvent 'System' 'Microsoft-Windows-WER-SystemErrorReporting' 1001 2 $now.AddDays(-6) 'bugcheck' @{ param1 = '0x0000009f (0x3, 0x0, 0x0, 0x0)' }))
        for ($i = 0; $i -lt 3; $i++) { $E.Add((New-FakeEvent 'System' 'Microsoft-Windows-Kernel-Power' 41 1 $now.AddDays(-1 - $i) 'Riavvio senza arresto' @{ BugcheckCode = $(if ($i -eq 0) { '292' } else { '0' }); PowerButtonTimestamp = $(if ($i -eq 1) { '133000000000' } else { '0' }) })) }
        $E.Add((New-FakeEvent 'System' 'Microsoft-Windows-WHEA-Logger' 19 3 $now.AddDays(-3) 'Errore corretto del processore'))
        $E.Add((New-FakeEvent 'System' 'disk' 7 2 $now.AddDays(-4) 'Il dispositivo \Device\Harddisk0\DR0 contiene un blocco danneggiato.'))
        for ($i = 0; $i -lt 25; $i++) { $E.Add((New-FakeEvent 'System' 'disk' 153 3 $now.AddDays(-$i % 20) 'Operazione di I/O ripetuta')) }
        for ($i = 0; $i -lt 40; $i++) { $E.Add((New-FakeEvent 'System' 'Microsoft-Windows-DistributedCOM' 10016 3 $now.AddDays(-$i % 25) 'Permessi DCOM')) }
        $E.Add((New-FakeEvent 'System' 'Service Control Manager' 7000 2 $now.AddDays(-1) 'Impossibile avviare il servizio HP Diagnostics' @{ param1 = 'HP Diagnostics'; param2 = '%%2' }))
        $E.Add((New-FakeEvent 'System' 'Service Control Manager' 7000 2 $now.AddDays(-2) 'Impossibile avviare il servizio HP Diagnostics' @{ param1 = 'HP Diagnostics' }))
        $E.Add((New-FakeEvent 'System' 'Service Control Manager' 7000 2 $now.AddDays(-2) 'Impossibile avviare il servizio Foo' @{ param1 = 'Foo Service' }))
        $E.Add((New-FakeEvent 'System' 'Microsoft-Windows-Kernel-Processor-Power' 37 3 $now.AddDays(-5) 'La velocita del processore 0 e limitata dal firmware'))
        $E.Add((New-FakeEvent 'System' 'StrangeDriver' 9999 2 $now.AddDays(-1) 'Errore misterioso </script><b>x</b>'))
        $E.Add((New-FakeEvent 'System' 'Display' 4101 3 $now.AddDays(-1) 'Driver video ripristinato'))
        for ($i = 0; $i -lt 6; $i++) { $E.Add((New-FakeEvent 'Application' 'Application Error' 1000 2 $now.AddDays(-$i) 'crash' @{} @('chrome.exe'))) }
        $E.Add((New-FakeEvent 'Application' 'Application Hang' 1002 2 $now.AddDays(-2) 'hang' @{} @('EXCEL.EXE')))
        $E.Add((New-FakeEvent 'Application' 'Microsoft-Windows-User Profiles Service' 1511 2 $now.AddDays(-9) 'Profilo temporaneo'))
        $E.Add((New-FakeEvent 'Application' 'SomeApp' 1 2 $now.AddDays(-1) 'rumore applicativo ignorato'))
    }
}

function Get-CimInstance {
    [CmdletBinding()] param([string]$ClassName, [string]$Namespace = 'root/cimv2', [string]$Filter = '')
    $sick = $script:W.Kind -eq 'sick'
    switch ($ClassName) {
        'Win32_OperatingSystem' { $script:W.Os }
        'Win32_ComputerSystem' { $script:W.Cs }
        'Win32_BIOS' { [pscustomobject]@{ SerialNumber = 'CND1234XYZ'; SMBIOSBIOSVersion = 'F.12'; ReleaseDate = (Get-Date).AddYears(-5); Manufacturer = 'Insyde' } }
        'Win32_Processor' { [pscustomobject]@{ Name = 'Intel(R) Core(TM) i5-1235U   '; NumberOfCores = 10; NumberOfLogicalProcessors = 12; MaxClockSpeed = 1300 } }
        'Win32_PhysicalMemory' { [pscustomobject]@{ DeviceLocator = 'DIMM 0'; Capacity = $(if ($sick) { 4GB } else { 16GB }); Speed = 3200; Manufacturer = 'Samsung'; PartNumber = 'M471A5244CB0  ' } }
        'Win32_PhysicalMemoryArray' { [pscustomobject]@{ MemoryDevices = 2 } }
        'Win32_VideoController' { [pscustomobject]@{ Name = $(if ($sick) { 'Microsoft Basic Display Adapter' } else { 'Intel(R) UHD Graphics' }); DriverVersion = '10.0'; DriverDate = (Get-Date).AddYears(-1); CurrentHorizontalResolution = 1920; CurrentVerticalResolution = 1080 } }
        'MSStorageDriver_FailurePredictStatus' { if ($sick) { [pscustomobject]@{ PredictFailure = $true; InstanceName = 'x' } } }
        'Win32_LogicalDisk' { [pscustomobject]@{ DeviceID = 'C:'; VolumeName = 'Windows'; Size = 256GB; FreeSpace = $(if ($sick) { 6GB } else { 120GB }); FileSystem = 'NTFS' } }
        'Win32_Battery' { if ($sick) { [pscustomobject]@{ EstimatedChargeRemaining = 77 } } }
        'Win32_ReliabilityStabilityMetrics' { [pscustomobject]@{ TimeGenerated = (Get-Date).AddHours(-1); SystemStabilityIndex = $(if ($sick) { 2.37 } else { 9.8 }) }; [pscustomobject]@{ TimeGenerated = (Get-Date).AddDays(-3); SystemStabilityIndex = 10 } }
        'Win32_PnPEntity' {
            if ($sick) {
                [pscustomobject]@{ Name = 'Controller di rete'; PNPClass = 'Net'; ConfigManagerErrorCode = 28; DeviceID = 'PCI\VEN_10EC' }
                [pscustomobject]@{ Name = 'Vecchio mouse'; PNPClass = 'Mouse'; ConfigManagerErrorCode = 45; DeviceID = 'HID\x' }
                [pscustomobject]@{ Name = 'Lettore impronte'; PNPClass = 'Biometric'; ConfigManagerErrorCode = 22; DeviceID = 'USB\y' }
            }
        }
        'AntiVirusProduct' {
            [pscustomobject]@{ displayName = 'Windows Defender'; productState = 397568 }
            if ($sick) { [pscustomobject]@{ displayName = 'McAfee LiveSafe'; productState = 266240 } }
        }
        'Win32_Tpm' { [pscustomobject]@{ SpecVersion = '2.0, 0, 1.38'; IsEnabled_InitialValue = $true; IsActivated_InitialValue = $true } }
        'Win32_EncryptableVolume' { [pscustomobject]@{ DriveLetter = 'C:'; ProtectionStatus = $(if ($sick) { 1 } else { 0 }) } }
        'SoftwareLicensingProduct' { [pscustomobject]@{ LicenseStatus = $(if ($sick) { 5 } else { 1 }); Description = 'Windows(R) Operating System, OEM_DM channel'; PartialProductKey = '3V66T' } }
        'Win32_StartupCommand' { $n = $(if ($sick) { 25 } else { 4 }); for ($i = 1; $i -le $n; $i++) { [pscustomobject]@{ Name = "App$i"; Location = 'HKU\...\Run'; User = 'PC-PROVA\Mario'; Command = "C:\Program Files\App$i\app.exe /background" } } }
        default { throw "classe non simulata: $ClassName" }
    }
}
function Get-ItemProperty {
    [CmdletBinding()] param([string]$LiteralPath)
    switch -Wildcard ($LiteralPath) {
        '*Windows NT\CurrentVersion' { [pscustomobject]@{ DisplayVersion = $(if ($script:W.Kind -eq 'sick') { '24H2' } else { '25H2' }); UBR = 4652 } }
        '*Session Manager\Power' { [pscustomobject]@{ HiberbootEnabled = 1 } }
        '*Policies\System' { [pscustomobject]@{ EnableLUA = 1 } }
        '*Control\Session Manager' { [pscustomobject]@{ PendingFileRenameOperations = $(if ($script:W.Kind -eq 'sick') { @('a') } else { $null }) } }
        default { throw "chiave non simulata: $LiteralPath" }
    }
}
function Test-Path { [CmdletBinding()] param([string]$LiteralPath, [string]$PathType) if ($LiteralPath -like 'HKLM:*') { return ($script:W.Kind -eq 'sick' -and $LiteralPath -like '*RebootRequired') } return [System.IO.Directory]::Exists($LiteralPath) -or [System.IO.File]::Exists($LiteralPath) }
function Get-Partition { [CmdletBinding()] param($DriveLetter) [pscustomobject]@{ DiskNumber = 0 } }
function Get-Disk { [CmdletBinding()] param([Parameter(ValueFromPipeline = $true)]$InputObject) process { [pscustomobject]@{ Number = 0 } } }
function Get-PhysicalDisk {
    [CmdletBinding()] param()
    if ($script:W.Kind -eq 'sick') {
        [pscustomobject]@{ DeviceId = '0'; FriendlyName = 'KIOXIA BG4 NVMe'; MediaType = 'SSD'; BusType = 'NVMe'; Size = 256GB; HealthStatus = 'Healthy' }
        [pscustomobject]@{ DeviceId = '1'; FriendlyName = 'WDC WD10SPZX'; MediaType = 'HDD'; BusType = 'SATA'; Size = 1TB; HealthStatus = 'Warning' }
    } else { [pscustomobject]@{ DeviceId = '0'; FriendlyName = 'Samsung 980'; MediaType = 'SSD'; BusType = 'NVMe'; Size = 512GB; HealthStatus = 'Healthy' } }
}
function Get-StorageReliabilityCounter {
    [CmdletBinding()] param($PhysicalDisk)
    if ($script:W.Kind -ne 'sick') { return [pscustomobject]@{ Wear = 3; Temperature = 38; TemperatureMax = 55; PowerOnHours = 900; ReadErrorsUncorrected = 0 } }
    if ($PhysicalDisk.DeviceId -eq '0') { return [pscustomobject]@{ Wear = 92; Temperature = 64; TemperatureMax = 81; PowerOnHours = 15234; ReadErrorsUncorrected = 0 } }
    return [pscustomobject]@{ Wear = $null; Temperature = 41; TemperatureMax = 50; PowerOnHours = 30111; ReadErrorsUncorrected = 14 }
}
function Get-FMBatteryReport {
    [xml]"<BatteryReport xmlns='http://schemas.microsoft.com/battery/2012'><Batteries><Battery><Id>HP Primary</Id><Manufacturer>Hewlett-Packard</Manufacturer><Chemistry>LION</Chemistry><DesignCapacity>41040</DesignCapacity><FullChargeCapacity>18468</FullChargeCapacity><CycleCount>612</CycleCount></Battery></Batteries></BatteryReport>"
}
function Get-WinEvent {
    [CmdletBinding()] param([hashtable]$FilterHashtable, [int]$MaxEvents)
    $f = $FilterHashtable
    if ($f.LogName -eq 'Microsoft-Windows-Diagnostics-Performance/Operational') {
        $ms = if ($script:W.Kind -eq 'sick') { 75000 } else { 18000 }
        return @(1..3 | ForEach-Object { New-FakeEvent $f.LogName 'Microsoft-Windows-Diagnostics-Performance' 100 4 (Get-Date).AddDays(-$_) 'boot' @{ MainPathBootTime = "$ms"; BootTime = '90000' } })
    }
    $res = @($script:W.Events | Where-Object { $_.LogName -eq $f.LogName -and (@($f.Level) -contains $_.Level) -and $_.TimeCreated -ge $f.StartTime })
    if (-not $res.Count) { throw [System.Exception]::new('No events were found that match the specified selection criteria.') }
    return $res
}
function Get-ChildItem { [CmdletBinding()] param([string]$LiteralPath, [string]$Filter) if ($script:W.Kind -eq 'sick') { 1..2 | ForEach-Object { [pscustomobject]@{ Name = "12$_.dmp" } } } }
function Get-MpComputerStatus { [CmdletBinding()] param() [pscustomobject]@{ AntivirusEnabled = $true; RealTimeProtectionEnabled = $true; AntivirusSignatureAge = $(if ($script:W.Kind -eq 'sick') { 12 } else { 0 }); QuickScanAge = 2 } }
function Get-NetFirewallProfile { [CmdletBinding()] param() 'Domain', 'Private', 'Public' | ForEach-Object { [pscustomobject]@{ Name = $_; Enabled = -not ($script:W.Kind -eq 'sick' -and $_ -eq 'Public') } } }
function Confirm-SecureBootUEFI { [CmdletBinding()] param() return ($script:W.Kind -ne 'sick') }
function Get-FMRestorePoints { if ($script:W.Kind -eq 'sick') { @() } else { @([pscustomobject]@{ SequenceNumber = 7; CreationTime = '20261201103000.000000-000'; Description = 'Windows Update' }) } }
function Get-FMUpdateHistory {
    $now = Get-Date
    if ($script:W.Kind -eq 'sick') {
        @([pscustomobject]@{ Date = $now.AddDays(-80); Title = '2026-09 Aggiornamento cumulativo per Windows 11 (KB5099999)'; Result = 2; Operation = 1 }
          [pscustomobject]@{ Date = $now.AddDays(-3); Title = '2026-12 Aggiornamento cumulativo (KB5100001)'; Result = 4; Operation = 1 }
          [pscustomobject]@{ Date = $now.AddDays(-2); Title = '2026-12 Aggiornamento cumulativo (KB5100001)'; Result = 4; Operation = 1 })
    } else { @([pscustomobject]@{ Date = $now.AddDays(-6); Title = '2026-12 Aggiornamento cumulativo (KB5100001)'; Result = 2; Operation = 1 }) }
}
function Get-HotFix { [CmdletBinding()] param() @() }
function Get-FMActivePowerScheme { 'GUID combinazione risparmio energia: 381b4222-f694-41f0-9685-ff5bb260df2e  (Bilanciato)' }
function Get-NetAdapter { [CmdletBinding()] param([switch]$Physical) [pscustomobject]@{ Name = 'Wi-Fi'; Status = 'Up'; LinkSpeed = '866.7 Mbps'; InterfaceDescription = 'Realtek RTL8822CE' } }
function netsh.exe { "Nome                   : Wi-Fi`r`n    SSID                   : CasaRossi`r`n    Segnale                : $(if ($script:W.Kind -eq 'sick') { 31 } else { 88 })%`r`n" }
function Test-FMHost { return $true }
function Read-Host { param([Parameter(Position = 0)]$Prompt) throw "domanda inattesa: $Prompt" }
function Get-FMReportFolder { return $script:OutDir }
function Start-Process { [CmdletBinding()] param([string]$FilePath) $script:W.Started.Add($FilePath) }
function Write-Host { param([Parameter(Position = 0)]$Object, $ForegroundColor, [switch]$NoNewline) if ($env:FM_TEST_VERBOSE) { [Console]::WriteLine([string]$Object) } }
function Write-Warning { param([Parameter(Position = 0)]$Message) [Console]::WriteLine('WARN ' + [string]$Message) }
$script:OutDir = $OutDir

function Find-Item([object]$Data, [string]$Section, [string]$TitleLike) {
    $s = @($Data.Sections | Where-Object { $_.Id -eq $Section })
    if (-not $s.Count) { return $null }
    return @($s[0].Items | Where-Object { $_.Title -like $TitleLike }) | Select-Object -First 1
}
function Find-Table([object]$Data, [string]$Section, [string]$Title) {
    $s = @($Data.Sections | Where-Object { $_.Id -eq $Section })
    if (-not $s.Count) { return $null }
    return @($s[0].Tables | Where-Object { $_.Title -eq $Title }) | Select-Object -First 1
}

# ====================== PC malandato ======================
Set-World 'sick'
$script:OutDir = Join-Path $script:OutRoot 'malato'; New-Item -ItemType Directory -Force -Path $script:OutDir | Out-Null
Invoke-FMRadiografia
$d = $script:FMReportData
Assert ($null -ne $d) 'dati del report presenti'
Assert ($d.Overall -eq 'crit') "esito complessivo critico: $($d.Overall)"
Assert ($d.Score -lt 50) "punteggio basso: $($d.Score)"
Assert (@($d.Sections | ForEach-Object { $_.Id }) -join ',' -eq 'sistema,hardware,dischi,batteria,stabilita,driver,sicurezza,aggiornamenti,avvio,rete,eventi') 'sezioni in ordine'
$noCheck = @($d.Sections | ForEach-Object { $_.Items } | Where-Object { $_.Title -eq 'Controllo non completato' })
Assert ($noCheck.Count -eq 0) ("nessun controllo fallito: " + (($noCheck | ForEach-Object { $_.Value }) -join ' | '))
$win = Find-Item $d 'sistema' 'Windows'
Assert ($win.Value -like '*24H2 (build 26100.4652)*') "versione Windows: $($win.Value)"
if ((Get-Date) -gt [datetime]'2026-10-13') { Assert ($win.Status -eq 'crit' -and $win.Detail -like 'Supporto terminato*') '24H2 Home fuori supporto' }
Assert ((Find-Item $d 'sistema' 'Acceso da').Status -eq 'warn') 'uptime lungo'
Assert ((Find-Item $d 'sistema' 'Computer').Detail -like '*CND1234XYZ*') 'numero di serie'
$ram = Find-Item $d 'hardware' 'Memoria RAM'
Assert ($ram.Status -eq 'warn' -and $ram.Value -eq '4 GB' -and $ram.Advice -like "*slot libero*") "RAM 4 GB con slot libero: $($ram.Status) $($ram.Advice)"
Assert ((Find-Item $d 'hardware' 'Processore').Value -eq 'Intel(R) Core(TM) i5-1235U') 'nome CPU ripulito'
Assert ((Find-Item $d 'hardware' 'Scheda video').Status -eq 'crit') 'driver video di base'
$mt = Find-Table $d 'hardware' 'Moduli di memoria'
Assert ($mt -and @($mt.Rows).Count -eq 1 -and @($mt.Rows[0]).Count -eq 5) 'tabella con una sola riga preservata'
Assert ((Find-Item $d 'dischi' 'Allarme SMART').Status -eq 'crit') 'allarme SMART'
$d0 = Find-Item $d 'dischi' 'Disco 0*'
Assert ($d0.Title -eq 'Disco 0 (sistema)' -and $d0.Status -eq 'crit' -and $d0.Advice -like '*fine vita*') "SSD consumato: $($d0.Status)"
Assert ($d0.Detail -like '*Temperatura: 64 C*') 'temperatura SSD'
$d1 = Find-Item $d 'dischi' 'Disco 1*'
Assert ($d1.Status -eq 'crit' -and $d1.Value -like '*HDD meccanico*') "HDD con errori: $($d1.Status)"
Assert ((Find-Item $d 'dischi' 'Volume C:*').Status -eq 'crit') 'C: quasi pieno'
$b = Find-Item $d 'batteria' 'Batteria'
Assert ($b.Status -eq 'crit' -and $b.Value -eq 'Salute 45%' -and $b.Detail -like '*612*') "batteria al 45%: $($b.Value)"
Assert ((Find-Item $d 'stabilita' 'Indice*').Status -eq 'crit') 'indice di affidabilita'' basso'
$bs = Find-Item $d 'stabilita' 'Schermate blu'
Assert ($bs.Status -eq 'crit' -and $bs.Value -like '2 *') "schermate blu: $($bs.Value)"
$bt = Find-Table $d 'stabilita' 'Schermate blu'
Assert ($bt -and (@($bt.Rows | ForEach-Object { $_[2] }) -contains 'WHEA_UNCORRECTABLE_ERROR') -and (@($bt.Rows | ForEach-Object { $_[2] }) -contains 'DRIVER_POWER_STATE_FAILURE')) 'codici BSOD tradotti'
$kp = Find-Item $d 'stabilita' 'Spegnimenti improvvisi'
Assert ($kp.Status -eq 'crit' -and $kp.Detail -like '*schermata blu: 1*Pulsante di accensione tenuto premuto: 1*corrente: 1*') "Kernel-Power 41 classificati: $($kp.Detail)"
Assert ((Find-Item $d 'stabilita' 'Errori hardware (WHEA)').Status -eq 'warn') 'WHEA corretti'
$ap = Find-Item $d 'stabilita' 'Programmi che si bloccano'
Assert ($ap.Status -eq 'warn' -and $ap.Detail -like '*chrome.exe (6)*') "programmi instabili: $($ap.Detail)"
$dv = Find-Item $d 'driver' 'Dispositivi con problemi'
Assert ($dv.Status -eq 'warn' -and $dv.Value -eq '1') 'dispositivo senza driver (codice 45 escluso)'
$dt = Find-Table $d 'driver' 'Dispositivi da controllare'
Assert ($dt -and @($dt.Rows).Count -eq 2 -and $dt.Rows[0][3] -eq 'Driver non installato') 'tabella dispositivi'
$av = Find-Item $d 'sicurezza' 'Antivirus'
Assert ($av.Status -eq 'warn' -and $av.Value -like '*McAfee*') "due antivirus attivi: $($av.Value)"
Assert ((Find-Item $d 'sicurezza' 'Antivirus di terze parti').Client -eq $false) 'nota terze parti solo tecnico'
Assert ((Find-Item $d 'sicurezza' 'Firewall').Status -eq 'warn') 'firewall pubblico spento'
Assert ((Find-Item $d 'sicurezza' 'Avvio protetto*').Status -eq 'warn') 'Secure Boot spento'
Assert ((Find-Item $d 'sicurezza' 'Chip di sicurezza TPM').Status -eq 'ok') 'TPM 2.0'
Assert ((Find-Item $d 'sicurezza' 'Crittografia BitLocker').Advice -like '*chiave di ripristino*') 'promemoria chiave BitLocker'
Assert ((Find-Item $d 'sicurezza' 'Licenza di Windows').Status -eq 'crit') 'licenza non attiva'
Assert ((Find-Item $d 'sicurezza' 'Punti di ripristino').Value -eq 'Nessuno') 'nessun punto di ripristino'
Assert ($null -eq (Find-Item $d 'sicurezza' 'Compatibilit*')) 'compatibilita'' Windows 11 solo su Windows 10'
Assert ((Find-Item $d 'aggiornamenti' 'Riavvio in sospeso').Status -eq 'warn') 'riavvio in sospeso'
Assert ((Find-Item $d 'aggiornamenti' 'Ultimo aggiornamento*').Status -eq 'crit') 'aggiornamenti fermi da 80 giorni'
Assert ((Find-Item $d 'aggiornamenti' 'Aggiornamenti non riusciti').Value -like '2 *') 'aggiornamenti falliti'
Assert ((Find-Item $d 'avvio' 'Tempo di avvio').Status -eq 'warn') 'avvio lento'
Assert ((Find-Item $d 'avvio' 'Programmi in avvio automatico').Status -eq 'warn') 'troppi programmi in avvio'
Assert ((Find-Item $d 'avvio' 'Combinazione*').Value -eq 'Bilanciato') 'piano energetico'
Assert ((Find-Item $d 'rete' 'Segnale Wi-Fi').Status -eq 'warn') 'Wi-Fi debole'
Assert ((Find-Item $d 'eventi' 'Settori danneggiati sul disco').Status -eq 'crit') 'evento disk 7'
Assert ((Find-Item $d 'eventi' 'Operazioni su disco ripetute').Status -eq 'crit') 'disk 153 oltre soglia'
Assert ((Find-Item $d 'eventi' 'Servizio non avviato: HP Diagnostics').Value -eq '2 volte') 'servizi separati per nome'
Assert ($null -ne (Find-Item $d 'eventi' 'Servizio non avviato: Foo Service')) 'secondo servizio'
Assert ((Find-Item $d 'eventi' 'Accesso con profilo temporaneo').Status -eq 'crit') 'profilo temporaneo dal registro Applicazioni'
$nz = Find-Item $d 'eventi' 'Avvisi comuni*'
Assert ($nz.Status -eq 'ok' -and $nz.Detail -like '*Permessi DCOM (40)*' -and -not $nz.Client) 'rumore DCOM raggruppato'
$ut = Find-Table $d 'eventi' 'Altri errori di sistema (non in archivio)'
Assert ($ut -and $ut.Rows[0][1] -eq 'StrangeDriver') 'errori sconosciuti in tabella'
Assert (-not (@($ut.Rows | ForEach-Object { $_[1] }) -contains 'SomeApp')) 'errori applicativi sconosciuti esclusi'
Assert ((Find-Item $d 'eventi' 'Processore rallentato dal firmware').Client) 'throttling visibile al cliente'
$dupe = Find-Item $d 'eventi' 'Schermata blu (BSOD)'
Assert ($dupe.Status -eq 'info' -and -not $dupe.Client -and -not $dupe.Advice) 'BSOD non contate due volte'
Assert ((Find-Item $d 'eventi' 'Settori danneggiati sul disco').Value -eq '1 volta') 'singolare per un evento'
Assert ($d.Computer -eq 'HP Laptop 15s-fq5xxx') "produttore non ripetuto: $($d.Computer)"
Assert (@($d.Sections | Where-Object { $_.Id -eq 'stabilita' })[0].Title -eq 'Stabilità') 'titoli con accenti'

$html = $script:FMReportPath
Assert ($html -and [IO.File]::Exists($html)) "report HTML scritto: $html"
Assert ($script:W.Started -contains $html) ("report aperto nel browser: " + ($script:W.Started -join ";"))
$text = [IO.File]::ReadAllText($html)
Assert ($text.StartsWith('<!DOCTYPE html>') -or $text.TrimStart([char]0xFEFF).StartsWith('<!DOCTYPE html>')) 'HTML valido in testa'
Assert ($text -notmatch '__FM_(JSON|TITLE)__') 'segnaposto sostituiti'
Assert ($text -notmatch '</script><b>') 'testo degli eventi non chiude lo script'
if ($text -match '(?s)<script id="fm-data" type="application/json">(.*?)</script>') {
    $parsed = $Matches[1] | ConvertFrom-Json
    Assert ($parsed.Overall -eq 'crit' -and @($parsed.Sections).Count -eq 11) 'JSON incorporato leggibile'
} else { Assert $false 'JSON incorporato trovato' }
$jf = [IO.Path]::ChangeExtension($html, '.json')
Assert ([IO.File]::Exists($jf) -and ((Get-Content -Raw -LiteralPath $jf | ConvertFrom-Json).ComputerName -eq 'PC-PROVA')) 'JSON salvato accanto al report'
$script:SickHtml = $html

# ====================== PC sano ======================
Set-World 'healthy'
$script:OutDir = Join-Path $script:OutRoot 'sano'; New-Item -ItemType Directory -Force -Path $script:OutDir | Out-Null
Invoke-FMRadiografia
$h = $script:FMReportData
Assert (-not (@($h.Sections | ForEach-Object { $_.Id }) -contains 'batteria')) 'sezione batteria omessa sui desktop'
$bad = @($h.Sections | ForEach-Object { $_.Items } | Where-Object { $_.Status -eq 'crit' -or $_.Status -eq 'warn' })
Assert ($bad.Count -eq 0) ("PC sano senza problemi: " + (($bad | ForEach-Object { "$($_.Title)=$($_.Value)" }) -join '; '))
Assert ($h.Overall -eq 'ok' -and $h.Score -eq 100) "esito verde: $($h.Overall) $($h.Score)"
Assert ((Find-Item $h 'stabilita' 'Schermate blu').Status -eq 'ok') 'nessuna BSOD'
Assert ((Find-Item $h 'eventi' 'Eventi rilevanti').Status -eq 'ok') 'registro pulito'
# Su Windows la data WMI viene convertita (01/12/2026); altrove resta il valore grezzo.
$rpd = (Find-Item $h 'sicurezza' 'Punti di ripristino').Detail
Assert ($rpd -like 'Ultimo: 01/12/2026*' -or $rpd -like 'Ultimo: 20261201103000*') "data punto di ripristino: $rpd"
$script:HealthyHtml = $script:FMReportPath

# ====================== Errori isolati ======================
Set-World 'healthy'
function Get-PhysicalDisk { [CmdletBinding()] param() throw 'Accesso negato' }
Invoke-FMRadiografia
$x = $script:FMReportData
$nc = Find-Item $x 'dischi' 'Controllo non completato'
Assert ($nc -and $nc.Value -like '*Accesso negato*' -and -not $nc.Client) 'controllo fallito isolato e mostrato solo al tecnico'
Assert (@($x.Sections).Count -eq 10) 'gli altri controlli proseguono'

[Console]::WriteLine("Report di prova: $script:SickHtml | $script:HealthyHtml")
[Console]::WriteLine("Test Radiografia superati: $script:pass, falliti: $script:fail")
if ($script:fail) { exit 1 }
