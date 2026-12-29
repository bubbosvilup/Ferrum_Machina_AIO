# FM Allestimento 1.5 - Windows PowerShell 5.1 - Windows 10/11
# Installa la dotazione standard sui PC nuovi tramite winget (Gestione pacchetti Windows): un tasto e lavora da solo.
# Solo pacchetti dal catalogo ufficiale con ID esatto: nessuno script remoto viene scaricato o eseguito.
# Chrome: se winget fallisce (tipico: hash dell'MSI di Google cambiato prima del catalogo), ripiego sull'MSI
# Enterprise ufficiale di Google, installato solo se la firma Authenticode e' valida e intestata a Google LLC.
$ErrorActionPreference = 'Stop'
$FMVersion = '1.5.0'

$FMGroups = [ordered]@{
    'base'     = 'DOTAZIONE STANDARD (preselezionata)'
    'optional' = 'OPZIONALI'
}

# Due liste: Base (Presets = 'B', preselezionata) e Opzionali. User = si installa solo per l'utente corrente.
# Acrobat Reader: installer offline ufficiale a 64 bit da winget. Si porta dietro Adobe Express Photos:
# lo si vieta prima con il criterio documentato da Adobe e lo si toglie se compare comunque.
$FMApps = @(
    @{ Key = 'acrobat';     Name = 'Adobe Acrobat Reader (64 bit)';    Id = 'Adobe.Acrobat.Reader.64-bit';       Source = 'winget';  Group = 'base';     Presets = 'B'; User = $false }
    @{ Key = '7zip';        Name = '7-Zip';                            Id = '7zip.7zip';                         Source = 'winget';  Group = 'base';     Presets = 'B'; User = $false }
    @{ Key = 'chrome';      Name = 'Google Chrome';                    Id = 'Google.Chrome';                     Source = 'winget';  Group = 'base';     Presets = 'B'; User = $false }
    @{ Key = 'vcredist64';  Name = 'Visual C++ 2015 e successivi (64 bit)'; Id = 'Microsoft.VCRedist.2015+.x64';      Source = 'winget';  Group = 'base';     Presets = 'B'; User = $false }
    @{ Key = 'vcredist86';  Name = 'Visual C++ 2015 e successivi (32 bit)'; Id = 'Microsoft.VCRedist.2015+.x86';      Source = 'winget';  Group = 'base';     Presets = 'B'; User = $false }
    @{ Key = 'vlc';         Name = 'VLC media player';                 Id = 'VideoLAN.VLC';                      Source = 'winget';  Group = 'base';     Presets = 'B'; User = $false }
    @{ Key = 'libreoffice'; Name = 'LibreOffice';                      Id = 'TheDocumentFoundation.LibreOffice'; Source = 'winget';  Group = 'base';     Presets = 'B'; User = $false }
    @{ Key = 'dotnet10';    Name = '.NET Desktop Runtime 10';          Id = 'Microsoft.DotNet.DesktopRuntime.10'; Source = 'winget'; Group = 'base';     Presets = 'B'; User = $false }
    @{ Key = 'firefox';     Name = 'Mozilla Firefox (italiano)';       Id = 'Mozilla.Firefox.it';                Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'brave';       Name = 'Brave';                            Id = 'Brave.Brave';                       Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'thunderbird'; Name = 'Mozilla Thunderbird (italiano)';   Id = 'Mozilla.Thunderbird.it';            Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'pdf24';       Name = 'PDF24 Creator';                    Id = 'geeksoftwareGmbH.PDF24Creator';     Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'notepadpp';   Name = 'Notepad++';                        Id = 'Notepad++.Notepad++';               Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'paintnet';    Name = 'Paint.NET';                        Id = 'dotPDN.PaintDotNet';                Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'irfanview';   Name = 'IrfanView';                        Id = 'IrfanSkiljan.IrfanView';            Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'teamviewer';  Name = 'TeamViewer';                       Id = 'TeamViewer.TeamViewer';             Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'zoom';        Name = 'Zoom Workplace';                   Id = 'Zoom.Zoom';                         Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'teams';       Name = 'Microsoft Teams';                  Id = 'Microsoft.Teams';                   Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'whatsapp';    Name = 'WhatsApp';                         Id = '9NKSQGP7F2NH';                      Source = 'msstore'; Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'telegram';    Name = 'Telegram Desktop';                 Id = 'Telegram.TelegramDesktop';          Source = 'winget';  Group = 'optional'; Presets = '';  User = $true }
    @{ Key = 'dotnet8';     Name = '.NET Desktop Runtime 8 (fuori supporto)';  Id = 'Microsoft.DotNet.DesktopRuntime.8'; Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'java';        Name = 'Java 8 (Oracle JRE)';              Id = 'Oracle.JavaRuntimeEnvironment';     Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'steam';       Name = 'Steam';                            Id = 'Valve.Steam';                       Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'epic';        Name = 'Epic Games Launcher';              Id = 'EpicGames.EpicGamesLauncher';       Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'gdrive';      Name = 'Google Drive';                     Id = 'Google.GoogleDrive';                Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'itunes';      Name = 'Apple iTunes';                     Id = 'Apple.iTunes';                      Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
    @{ Key = 'malwarebytes';Name = 'Malwarebytes';                     Id = 'Malwarebytes.Malwarebytes';         Source = 'winget';  Group = 'optional'; Presets = '';  User = $false }
)
# Ripiego diretto per i pacchetti che winget non riesce a installare: MSI ufficiale firmato dal produttore.
$FMDirect = @{
    'chrome' = @{
        Url64  = 'https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise64.msi'
        Url32  = 'https://dl.google.com/dl/chrome/install/googlechromestandaloneenterprise.msi'
        Signer = 'Google LLC'
    }
}
$FMAppInstallerFamily = 'Microsoft.DesktopAppInstaller_8wekyb3d8bbwe'
$FMAppInstallerStore = 'ms-windows-store://pdp/?productid=9NBLGGH4NNS1'

# Codici di uscita di winget (AppInstallerErrors.h).
$FMWingetCodes = @{
    0           = @('Installato', '')
    -1978335189 = @('Gia presente', 'nessun aggiornamento applicabile')            # 0x8A15002B
    -1978335135 = @('Gia presente', '')                                            # 0x8A150061
    -1978334963 = @('Gia presente', '')                                            # 0x8A15010D
    -1978334967 = @('Installato', 'riavvio necessario per completare')             # 0x8A150109
    -1978334966 = @('Errore', 'serve un riavvio prima di installare')              # 0x8A15010A
    -1978334965 = @('Installato', 'il programma di installazione ha avviato il riavvio') # 0x8A15010B
    -1978335212 = @('Errore', 'pacchetto non trovato nel catalogo')                # 0x8A150014
    -1978335216 = @('Errore', 'nessun installer adatto a questo PC')               # 0x8A150010
    -1978335215 = @('Errore', 'hash dell''installer diverso dal catalogo winget')    # 0x8A150011
    -1978335224 = @('Errore', 'download non riuscito')                             # 0x8A150008
    -1978334969 = @('Errore', 'manca la connessione di rete')                      # 0x8A150107
    -1978334971 = @('Errore', 'disco pieno')                                       # 0x8A150105
    -1978334975 = @('Errore', 'programma in uso: chiuderlo e riprovare')           # 0x8A150101
    -1978334974 = @('Errore', 'altra installazione in corso')                      # 0x8A150102
    -1978334973 = @('Errore', 'file in uso: chiudere il programma e riprovare')    # 0x8A150103
    -1978334972 = @('Errore', 'dipendenza mancante')                               # 0x8A150104
    -1978334964 = @('Errore', 'annullato dall''utente')                            # 0x8A15010C
    -1978334962 = @('Gia presente', 'versione piu recente')                 # 0x8A15010E
    -1978334961 = @('Errore', 'bloccato dai criteri del PC')                       # 0x8A15010F
    -1978334957 = @('Errore', 'sistema non supportato dal programma')              # 0x8A150113
    -1978335167 = @('Errore', 'condizioni del pacchetto non accettate')            # 0x8A150041
    -1978335162 = @('Errore', 'condizioni dell''origine non accettate')            # 0x8A150046
}
$FMNetCodes = @(-1978335224, -1978334969)
$FMMaxMinutes = 45
$FMTimeout = -2
$FMAppInstallerUrl = 'https://aka.ms/getwinget'
$FMAppInstallerDeps = 'https://github.com/microsoft/winget-cli/releases/latest/download/DesktopAppInstaller_Dependencies.zip'
$FMSourceUrl = 'https://cdn.winget.microsoft.com/cache/source.msix'
$FMRetryCodes = @(-1978334974, -1978334975)

function Get-FMOutcome([int]$Code) {
    if ($FMWingetCodes.ContainsKey($Code)) {
        $o = $FMWingetCodes[$Code]
        return [pscustomobject]@{ Outcome = $o[0]; Note = $o[1]; Reboot = ($Code -eq -1978334967 -or $Code -eq -1978334965 -or $Code -eq -1978334966) }
    }
    if ($Code -eq $FMTimeout) { return [pscustomobject]@{ Outcome = 'Errore'; Note = "interrotto dopo $FMMaxMinutes minuti"; Reboot = $false } }
    if ($Code -eq 1638) { return [pscustomobject]@{ Outcome = 'Gia presente'; Note = 'altra versione gia installata'; Reboot = $false } }
    if ($Code -eq 3010) { return [pscustomobject]@{ Outcome = 'Installato'; Note = 'riavvio necessario'; Reboot = $true } }
    if ($Code -eq 1603) { return [pscustomobject]@{ Outcome = 'Errore'; Note = 'errore del programma di installazione (1603)'; Reboot = $false } }
    $txt = if ($Code -lt 0) { 'codice 0x{0:X8}' -f $Code } else { 'codice {0}' -f $Code }
    return [pscustomobject]@{ Outcome = 'Errore'; Note = $txt; Reboot = $false }
}

function Get-FMWingetVersion([string]$Text) {
    if ($Text -match 'v?(\d+)\.(\d+)(?:\.(\d+))?') {
        $build = if ($Matches[3]) { [int]$Matches[3] } else { 0 }
        return New-Object Version ([int]$Matches[1]), ([int]$Matches[2]), $build
    }
    return $null
}

function Get-FMWingetVersionText([string]$Winget) {
    try { return ([string](& $Winget --version 2>$null | Out-String)).Trim() } catch { return '' }
}

function Find-FMWinget {
    $cmd = Get-Command 'winget.exe' -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmd) { return $cmd.Source }
    $alias = $env:LOCALAPPDATA + '\Microsoft\WindowsApps\winget.exe'
    if ($env:LOCALAPPDATA -and (Test-Path -LiteralPath $alias)) { return $alias }
    $root = $env:ProgramFiles + '\WindowsApps'
    $found = @(Get-ChildItem -LiteralPath $root -Directory -Filter ($FMAppInstallerFamily.Replace('_8wekyb3d8bbwe', '_*__8wekyb3d8bbwe')) -ErrorAction SilentlyContinue |
        Where-Object { Test-Path -LiteralPath ($_.FullName + '\winget.exe') } |
        Sort-Object { $v = Get-FMWingetVersion ($_.Name -split '_')[1]; if ($v) { $v } else { New-Object Version 0, 0 } } -Descending)
    if ($found.Count) { return $found[0].FullName + '\winget.exe' }
    return $null
}

# Scarica App Installer (winget) da Microsoft. Su Windows 10 appena installato mancano anche i componenti che richiede.
function Install-FMAppInstaller {
    $dir = Join-Path $env:TEMP ('fm-allestimento-' + [guid]::NewGuid().ToString('N'))
    try {
        [void](New-Item -ItemType Directory -Path $dir)
        $file = Join-Path $dir 'AppInstaller.msixbundle'
        Save-FMDownload $FMAppInstallerUrl $file
        if (-not (Test-FMSigner $file 'Microsoft Corporation')) { throw 'firma non valida' }
        try { Add-AppxPackage -Path $file -ForceApplicationShutdown -ErrorAction Stop; return $true }
        catch { Write-Host 'Mancano dei componenti: li scarico (circa 100 MB)...' -ForegroundColor Yellow }
        $zip = Join-Path $dir 'dipendenze.zip'
        Save-FMDownload $FMAppInstallerDeps $zip
        Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $dir 'dip') -ErrorAction Stop
        $arch = switch ($env:PROCESSOR_ARCHITECTURE) { 'ARM64' { 'arm64' } 'x86' { 'x86' } default { 'x64' } }
        $deps = @(Get-ChildItem -LiteralPath (Join-Path $dir "dip\$arch") -File | Where-Object { @('.appx', '.msix') -contains $_.Extension } | ForEach-Object { $_.FullName })
        if (-not $deps.Count) { throw 'componenti non trovati' }
        foreach ($d in $deps) { if (-not (Test-FMSigner $d 'Microsoft Corporation')) { throw 'firma dei componenti non valida' } }
        Add-AppxPackage -Path $file -DependencyPath $deps -ForceApplicationShutdown -ErrorAction Stop
        return $true
    } catch { Write-Host ('App Installer non installato: ' + $_.Exception.Message) -ForegroundColor Yellow; return $false }
    finally { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue }
}

function Get-FMWinget {
    $path = Find-FMWinget
    if (-not $path) {
        Write-Host 'winget non trovato: provo a registrare App Installer (succede spesso al primo avvio di Windows)...' -ForegroundColor Yellow
        try { Add-AppxPackage -RegisterByFamilyName -MainPackage $FMAppInstallerFamily -ErrorAction Stop } catch { Write-Host ('Registrazione non riuscita: ' + $_.Exception.Message) -ForegroundColor Yellow }
        $path = Find-FMWinget
    }
    if (-not $path) {
        Write-Host 'Scarico App Installer da Microsoft...' -ForegroundColor Yellow
        [void](Install-FMAppInstaller)
        $path = Find-FMWinget
    }
    return $path
}

# In automatico aspetta la rete fino a 10 minuti: un PC nuovo puo' collegarsi in ritardo.
function Wait-FMInternet([bool]$Auto) {
    for ($i = 0; $i -le 20; $i++) {
        if (Test-FMInternet) { return $true }
        if (-not $Auto) { return $false }
        if ($i -eq 0) { Write-Host 'Nessuna connessione a Internet: aspetto fino a 10 minuti...' -ForegroundColor Yellow }
        if ($i -lt 20) { Start-Sleep -Seconds 30 }
    }
    return $false
}

# Sui PC appena accesi il catalogo di winget puo' mancare o essere guasto (0x8A15000F): lo ripara da solo.
function Initialize-FMSource([string]$Winget, [string[]]$Common) {
    $quiet = @($Common | Where-Object { $_ -ne '--disable-interactivity' })
    $probe = @('search', '--id', '7zip.7zip', '--exact', '--source', 'winget', '--accept-source-agreements') + $Common
    [void](Invoke-FMWinget $Winget (@('source', 'update') + $quiet))
    if ((Invoke-FMWinget $Winget $probe) -eq 0) { return $true }
    Write-Host 'Catalogo di winget guasto: lo riparo...' -ForegroundColor Yellow
    [void](Invoke-FMWinget $Winget (@('source', 'reset', '--force') + $quiet))
    if ((Invoke-FMWinget $Winget $probe) -eq 0) { return $true }
    try { Add-AppxPackage -Path $FMSourceUrl -ErrorAction Stop } catch { Write-Host ('Catalogo non installato: ' + $_.Exception.Message) -ForegroundColor Yellow }
    return ((Invoke-FMWinget $Winget $probe) -eq 0)
}

function Test-FMInternet {
    foreach ($h in @('cdn.winget.microsoft.com', 'www.microsoft.com')) {
        try { if (@([System.Net.Dns]::GetHostAddresses($h)).Count) { return $true } } catch { $null = $_ }
    }
    return $false
}

function Invoke-FMWinget([string]$Winget, [string[]]$Arguments) {
    $p = Start-Process -FilePath $Winget -ArgumentList $Arguments -NoNewWindow -PassThru
    $null = $p.Handle   # PowerShell 5.1: senza handle in cache ExitCode puo' risultare vuoto
    if (-not $p.WaitForExit($FMMaxMinutes * 60000)) { try { $p.Kill() } catch { $null = $_ }; return $FMTimeout }
    if ($null -eq $p.ExitCode) { return -1 }
    return [int]$p.ExitCode
}

function Get-FMInstalledIds([string]$Winget, [string[]]$Common) {
    $ids = @{}
    $file = Join-Path $env:TEMP ('fm-allestimento-' + [guid]::NewGuid().ToString('N') + '.json')
    try {
        $code = Invoke-FMWinget $Winget (@('export', '-o', ('"' + $file + '"'), '--accept-source-agreements') + $Common)
        if (Test-Path -LiteralPath $file) {
            $doc = Get-Content -LiteralPath $file -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($src in @($doc.Sources)) {
                foreach ($pkg in @($src.Packages)) { if ($pkg.PackageIdentifier) { $ids[[string]$pkg.PackageIdentifier] = $true } }
            }
        } elseif ($code -ne 0) { Write-Host ('Elenco dei programmi installati non disponibile ({0:X8}).' -f $code) -ForegroundColor Yellow }
    } catch {
        Write-Host ('Elenco dei programmi installati non disponibile: ' + $_.Exception.Message) -ForegroundColor Yellow
    } finally {
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
    }
    return $ids
}

function New-FMItems([hashtable]$Installed) {
    $items = New-Object 'System.Collections.Generic.List[object]'
    foreach ($g in $FMGroups.Keys) {
        foreach ($a in @($FMApps | Where-Object { $_.Group -eq $g })) {
            $items.Add([pscustomobject]@{
                Key = $a.Key; Name = $a.Name; Id = $a.Id; Source = $a.Source; Group = $a.Group; Presets = $a.Presets; User = [bool]$a.User
                Installed = $Installed.ContainsKey($a.Id); Selected = $false
            })
        }
    }
    return $items.ToArray()
}

function Set-FMPreset([object[]]$Items, [string]$Preset) {
    foreach ($i in $Items) { $i.Selected = (-not $i.Installed) -and $i.Presets.Contains($Preset) }
}

function ConvertFrom-FMSelection([string]$Text, [int]$Max) {
    $out = New-Object 'System.Collections.Generic.List[int]'
    foreach ($part in ($Text -split ',')) {
        $t = $part.Trim()
        if ($t -match '^(\d+)\s*-\s*(\d+)$') {
            $a = [int]$Matches[1]; $b = [int]$Matches[2]
            if ($a -lt 1 -or $b -gt $Max -or $a -gt $b) { return $null }
            for ($i = $a; $i -le $b; $i++) { $out.Add($i - 1) }
        } elseif ($t -match '^\d+$') {
            $i = [int]$t
            if ($i -lt 1 -or $i -gt $Max) { return $null }
            $out.Add($i - 1)
        } else { return $null }
    }
    return @($out | Select-Object -Unique)
}

function Show-FMList([object[]]$Items, [bool]$Upgrade) {
    $last = ''
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $c = $Items[$i]
        if ($c.Group -ne $last) { $last = $c.Group; Write-Host ''; Write-Host ('== {0} ==' -f $FMGroups[$c.Group]) -ForegroundColor Cyan }
        $mark = if ($c.Selected) { 'X' } else { ' ' }
        $notes = @()
        if ($c.Installed) { $notes += 'gia presente' }
        if ($c.User) { $notes += 'solo utente corrente' }
        if ($c.Source -eq 'msstore') { $notes += 'Microsoft Store' }
        $tail = if ($notes.Count) { '  (' + ($notes -join ', ') + ')' } else { '' }
        $color = if ($c.Selected) { 'Green' } elseif ($c.Installed) { 'DarkGray' } else { 'Gray' }
        Write-Host ('{0,3}. [{1}] {2}{3}' -f ($i + 1), $mark, $c.Name, $tail) -ForegroundColor $color
    }
    Write-Host ''
    $sel = @($Items | Where-Object { $_.Selected }).Count
    $up = if ($Upgrade) { 'SI' } else { 'no' }
    Write-Host ('Selezionati: {0}   Aggiorna anche i programmi gia presenti: {1}' -f $sel, $up) -ForegroundColor Cyan
    Write-Host 'Comandi: numeri o intervalli (es. 1,4,7-9) per selezionare/deselezionare' -ForegroundColor DarkCyan
    Write-Host '         B = torna alla dotazione standard   N = nessuno' -ForegroundColor DarkCyan
    Write-Host '         A = attiva/disattiva aggiornamento dei programmi gia presenti' -ForegroundColor DarkCyan
    Write-Host '         I = installa   Q = esci senza installare' -ForegroundColor DarkCyan
}

function Get-FMMsiOutcome([int]$Code) {
    switch ($Code) {
        $FMTimeout { return [pscustomobject]@{ Outcome = 'Errore'; Note = "interrotto dopo $FMMaxMinutes minuti"; Reboot = $false } }
        0       { return [pscustomobject]@{ Outcome = 'Installato'; Note = ''; Reboot = $false } }
        1641    { return [pscustomobject]@{ Outcome = 'Installato'; Note = 'il programma di installazione ha avviato il riavvio'; Reboot = $true } }
        3010    { return [pscustomobject]@{ Outcome = 'Installato'; Note = 'riavvio necessario'; Reboot = $true } }
        1638    { return [pscustomobject]@{ Outcome = 'Gia presente'; Note = 'altra versione gia installata'; Reboot = $false } }
        1618    { return [pscustomobject]@{ Outcome = 'Errore'; Note = 'altra installazione in corso (1618)'; Reboot = $false } }
        1602    { return [pscustomobject]@{ Outcome = 'Errore'; Note = 'annullato (1602)'; Reboot = $false } }
        default { return [pscustomobject]@{ Outcome = 'Errore'; Note = ('errore msiexec {0}' -f $Code); Reboot = $false } }
    }
}

function Save-FMDownload([string]$Url, [string]$Path) {
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    $old = $ProgressPreference; $ProgressPreference = 'SilentlyContinue'   # PS 5.1: la barra rallenta molto il download
    try { Invoke-WebRequest -Uri $Url -OutFile $Path -UseBasicParsing } finally { $ProgressPreference = $old }
}

function Test-FMSigner([string]$Path, [string]$Signer) {
    $sig = Get-AuthenticodeSignature -LiteralPath $Path
    if ($sig.Status -ne 'Valid' -or -not $sig.SignerCertificate) { return $false }
    return ($sig.SignerCertificate.Subject -match ('(^|,\s*)O="?' + [regex]::Escape($Signer) + '"?(,|$)'))
}

function Invoke-FMMsi([string]$Path) {
    $p = Start-Process -FilePath 'msiexec.exe' -ArgumentList @('/i', ('"' + $Path + '"'), '/qn', '/norestart') -PassThru
    $null = $p.Handle
    if (-not $p.WaitForExit($FMMaxMinutes * 60000)) { try { $p.Kill() } catch { $null = $_ }; return $FMTimeout }
    if ($null -eq $p.ExitCode) { return -1 }
    return [int]$p.ExitCode
}

function Install-FMDirect([object]$Item) {
    $d = $FMDirect[$Item.Key]
    $url = if ([Environment]::Is64BitOperatingSystem) { $d.Url64 } else { $d.Url32 }
    $file = Join-Path $env:TEMP ('fm-allestimento-' + $Item.Key + '-' + [guid]::NewGuid().ToString('N') + '.msi')
    try {
        try { Save-FMDownload $url $file } catch { return [pscustomobject]@{ Outcome = 'Errore'; Note = 'download MSI non riuscito: ' + $_.Exception.Message; Reboot = $false; Code = $null } }
        if (-not (Test-FMSigner $file $d.Signer)) { return [pscustomobject]@{ Outcome = 'Errore'; Note = 'MSI scartato: firma non valida o non di ' + $d.Signer; Reboot = $false; Code = $null } }
        $code = Invoke-FMMsi $file
        $o = Get-FMMsiOutcome $code
        return [pscustomobject]@{ Outcome = $o.Outcome; Note = $o.Note; Reboot = $o.Reboot; Code = $code }
    } finally { Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue }
}

function Install-FMItem([string]$Winget, [object]$Item, [string[]]$Common) {
    $args1 = @('install', '--id', $Item.Id, '--exact', '--source', $Item.Source, '--silent',
        '--accept-package-agreements', '--accept-source-agreements') + $Common
    for ($try = 1; $try -le 2; $try++) {
        $code = Invoke-FMWinget $Winget $args1
        if ($try -eq 1 -and $FMRetryCodes -contains $code) {
            Write-Host '    Installazione occupata: nuovo tentativo tra 30 secondi...' -ForegroundColor Yellow
            Start-Sleep -Seconds 30
            continue
        }
        break
    }
    $o = Get-FMOutcome $code
    if ($o.Outcome -eq 'Errore' -and $FMDirect.ContainsKey($Item.Key)) {
        Write-Host ('    winget non riuscito ({0}): provo il pacchetto MSI ufficiale firmato...' -f $o.Note) -ForegroundColor Yellow
        $r = Install-FMDirect $Item
        $note = 'MSI ufficiale' + $(if ($r.Note) { ': ' + $r.Note } else { '' }) + ' (winget: ' + $o.Note + ')'
        return [pscustomobject]@{ Name = $Item.Name; Outcome = $r.Outcome; Note = $note; Reboot = $r.Reboot; Code = $r.Code }
    }
    return [pscustomobject]@{ Name = $Item.Name; Outcome = $o.Outcome; Note = $o.Note; Reboot = $o.Reboot; Code = $code }
}

function Test-FMHost {
    if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Warning 'Avviare come amministratore.'; return $false }
    if ($PSVersionTable.PSVersion.Major -lt 5 -or $PSVersionTable.PSEdition -eq 'Core') { Write-Warning 'Serve Windows PowerShell 5.1.'; return $false }
    return $true
}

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

# Una sola domanda, subito: 1 fa partire tutto e non chiede altro.
function Read-FMMode {
    Write-Host "`nDOTAZIONE STANDARD:" -ForegroundColor Cyan
    foreach ($a in @($FMApps | Where-Object { $_.Presets -eq 'B' })) { Write-Host (' - ' + $a.Name) }
    Write-Host "`n1 = INSTALLA TUTTO   dotazione standard, senza altre domande" -ForegroundColor Green
    Write-Host '2 = Scelgo io        elenco completo'
    Write-Host 'Q = Esci'
    Clear-FMKeys
    Write-Host 'Premi 1, 2 o Q (1 parte subito): ' -NoNewline
    while ($true) {
        try { $a = Read-FMKey } catch { $a = "$(Read-Host)".Trim() }
        if ($a -match '^[12qQ]$') { Write-Host $a; return $a.ToUpperInvariant() }
    }
}

# Un clic nella finestra seleziona il testo e blocca lo script (QuickEdit): tolto durante il lavoro e poi rimesso.
# Restituisce la modalita' precedente; -1 = non modificata.
$script:FMConsole = [int64]-1
function Set-FMConsole([int64]$Mode) {
    try {
        if (-not ('FMSetup.Con' -as [type])) { Add-Type -Namespace FMSetup -Name Con -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n); [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m); [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);' }
        $h = [FMSetup.Con]::GetStdHandle(-10)
        if ($Mode -ge 0) { [void][FMSetup.Con]::SetConsoleMode($h, [uint32]($Mode -bor 0x80)); return [int64]-1 }
        $old = [uint32]0
        if (-not [FMSetup.Con]::GetConsoleMode($h, [ref]$old)) { return [int64]-1 }
        if ([FMSetup.Con]::SetConsoleMode($h, [uint32](([int64]$old -band (-bnot [int64]0x40)) -bor 0x80))) { return [int64]$old }
    } catch { $null = $_ }
    return [int64]-1
}

function Set-FMAwake {
    try {
        if (-not ('FMSetup.Power' -as [type])) { Add-Type -Namespace FMSetup -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);' }
        [void][FMSetup.Power]::SetThreadExecutionState([uint32]2147483649)
    } catch { $null = $_ }
    $script:FMConsole = Set-FMConsole -1
}
function Clear-FMAwake {
    try { [void][FMSetup.Power]::SetThreadExecutionState([uint32]2147483648) } catch { $null = $_ }
    if ($script:FMConsole -ge 0) { [void](Set-FMConsole $script:FMConsole) }
}

# Windows Installer crea da solo un punto di ripristino a ogni programma e puo' impiegarci ore: lo si evita durante il lavoro
# e alla fine si rimette il criterio com'era.
function Set-FMNoCheckpoint {
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Installer'
    $old = $null
    try { $old = (Get-ItemProperty -LiteralPath $k -Name LimitSystemRestoreCheckpointing -ErrorAction Stop).LimitSystemRestoreCheckpointing } catch { $null = $_ }
    # Rimasto da un lavoro interrotto (finestra chiusa, corrente saltata): non e' un criterio del PC.
    try { if ((Get-ItemProperty -LiteralPath $k -Name FerrumMachina -ErrorAction Stop).FerrumMachina -eq 1) { $old = $null } } catch { $null = $_ }
    try {
        if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force | Out-Null }
        New-ItemProperty -LiteralPath $k -Name LimitSystemRestoreCheckpointing -PropertyType DWord -Value 1 -Force | Out-Null
        if ($null -eq $old) { New-ItemProperty -LiteralPath $k -Name FerrumMachina -PropertyType DWord -Value 1 -Force | Out-Null }
    } catch { $null = $_ }
    return $old
}
function Reset-FMCheckpoint([object]$Old) {
    $k = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Installer'
    try {
        if ($null -eq $Old) { Remove-ItemProperty -LiteralPath $k -Name LimitSystemRestoreCheckpointing -ErrorAction Stop; Remove-ItemProperty -LiteralPath $k -Name FerrumMachina -ErrorAction SilentlyContinue }
        else { Set-ItemProperty -LiteralPath $k -Name LimitSystemRestoreCheckpointing -Value $Old -ErrorAction Stop }
    } catch { $null = $_ }
}

# Criterio documentato da Adobe: niente Adobe Express Photos, ne' ora ne' con gli aggiornamenti di Acrobat.
function Set-FMAdobePolicy {
    $k = 'HKLM:\SOFTWARE\Policies\Adobe\Adobe Acrobat\DC\FeatureLockDown'
    try {
        if (-not (Test-Path -LiteralPath $k)) { New-Item -Path $k -Force | Out-Null }
        New-ItemProperty -LiteralPath $k -Name bDisableHarmonyInstallationFeature -PropertyType DWord -Value 1 -Force | Out-Null
    } catch { Write-Warning "Blocco di Adobe Express non impostato: $($_.Exception.Message)" }
}

function Get-FMAdobeApps {
    return @(Get-AppxPackage -AllUsers -ErrorAction SilentlyContinue | Where-Object { "$($_.Publisher) $($_.Name)" -match 'Adobe' -and $_.Name -match 'Express|Harmony' -and $_.Name -notmatch 'PhotoshopExpress' })
}
function Get-FMAdobePrograms {
    foreach ($k in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall', 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')) {
        Get-ItemProperty -Path "$k\*" -ErrorAction SilentlyContinue | Where-Object { "$($_.DisplayName)" -match '^Adobe Express' }
    }
}

# Toglie Adobe Express. Restituisce i nomi di cio' che resta.
function Remove-FMAdobeExpress {
    foreach ($a in @(Get-FMAdobeApps)) {
        Write-Host "    Tolgo $($a.Name), arrivato con Acrobat" -ForegroundColor Yellow
        try { Remove-AppxPackage -Package $a.PackageFullName -AllUsers -ErrorAction Stop } catch { $null = $_ }
    }
    try { Get-AppxProvisionedPackage -Online -ErrorAction Stop | Where-Object { $_.DisplayName -match 'Adobe' -and $_.DisplayName -match 'Express|Harmony' -and $_.DisplayName -notmatch 'PhotoshopExpress' } | ForEach-Object { Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction Stop | Out-Null } } catch { $null = $_ }
    foreach ($d in @(Get-FMAdobePrograms)) {
        if ([string]$d.PSChildName -notmatch '^\{[0-9A-Fa-f-]{36}\}$') { continue }
        Write-Host "    Tolgo $($d.DisplayName), arrivato con Acrobat" -ForegroundColor Yellow
        try { $p = Start-Process -FilePath (Join-Path $env:windir 'System32\msiexec.exe') -ArgumentList @('/x', $d.PSChildName, '/qn', '/norestart') -PassThru; [void]$p.WaitForExit(600000) } catch { $null = $_ }
    }
    return @(@(Get-FMAdobeApps | ForEach-Object { [string]$_.Name }) + @(Get-FMAdobePrograms | ForEach-Object { [string]$_.DisplayName }) | Select-Object -Unique)
}

# Prodotti McAfee installati: confrontati prima e dopo, per accorgersi se un programma se li porta dietro.
function Get-FMMcAfee {
    $names = New-Object 'System.Collections.Generic.List[string]'
    foreach ($k in @('HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')) {
        foreach ($x in @(Get-ItemProperty -Path "$k\*" -ErrorAction SilentlyContinue)) { if ("$($x.DisplayName)" -match 'McAfee' -and -not $names.Contains([string]$x.DisplayName)) { $names.Add([string]$x.DisplayName) } }
    }
    return $names.ToArray()
}

function Get-FMReportHtml([object]$Run) {
    $e = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) }
    $ko = @($Run.Results | Where-Object { $_.Outcome -eq 'Errore' })
    $ok = @($Run.Results | Where-Object { $_.Outcome -ne 'Errore' })
    $sb = New-Object Text.StringBuilder
    $add = { param($t) [void]$sb.Append($t) }
    & $add ('<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Allestimento ' + (& $e $Run.Computer) + '</title><style>')
    & $add 'body{font:16px/1.5 "Segoe UI",Arial,sans-serif;color:#1d2329;background:#eef1f3;margin:0}main{max-width:820px;margin:24px auto;background:#fff;padding:32px 40px}h1{margin:0;font-size:28px}h2{font-size:19px;margin:30px 0 8px}.sub{color:#56616b;margin:4px 0 0}table{border-collapse:collapse;width:100%}td,th{text-align:left;padding:9px 8px;border-bottom:1px solid #dde2e6;vertical-align:top;overflow-wrap:anywhere}th{color:#56616b;font-weight:600}.b{font-weight:600}.ok{color:#17703a}.warn{color:#935800}.fail{color:#b3261e}li{margin:6px 0}footer{margin-top:30px;color:#56616b;font-size:13px}@media(max-width:600px){main{margin:0;padding:20px 16px}}@media print{body{background:#fff}main{margin:0;padding:0;max-width:none}tr,li{break-inside:avoid}}'
    & $add ('</style></head><body><main><h1>Installazione dei programmi</h1><p class="sub">' + (& $e $Run.Computer) + '<br>' + (& $e $Run.Started.ToString('dd/MM/yyyy HH:mm')) + '</p>')
    if ($Run.Status -eq 'incorso') { & $add '<p class="b fail">Installazione non terminata: rilanciare l''Allestimento.</p>' }
    elseif ($Run.Status -ne 'finito') { & $add ('<p class="b fail">Non eseguito: ' + (& $e $Run.Status) + '.</p>') }
    elseif ($ko.Count) { & $add '<p class="b warn">Completato, ma alcuni programmi sono da installare a mano.</p>' }
    else { & $add '<p class="b ok">Completato.</p>' }
    & $add ('<table><tr><td>Programmi a posto</td><td class="b">' + $ok.Count + ' su ' + $Run.Planned + '</td></tr><tr><td>Riavvio</td><td>' + $(if (@($Run.Results | Where-Object { $_.Reboot }).Count) { 'Necessario' } else { 'Non richiesto' }) + '</td></tr></table>')
    if (@($Run.McAfee).Count) { & $add ('<p class="b fail">Durante le installazioni è comparso: ' + (& $e ($Run.McAfee -join ', ')) + '. Rilanciare il Debloat.</p>') }
    if (@($Run.Adobe).Count) { & $add ('<p class="b warn">Arrivato con Acrobat e da togliere a mano, da Impostazioni &gt; App: ' + (& $e ($Run.Adobe -join ', ')) + '.</p>') }
    if ($ko.Count) {
        & $add '<h2>Da installare a mano</h2><table><tr><th>Programma</th><th>Motivo</th></tr>'
        foreach ($x in $ko) { & $add ('<tr><td>' + (& $e $x.Name) + '</td><td>' + (& $e $x.Note) + '</td></tr>') }
        & $add '</table>'
    }
    if ($ok.Count) {
        & $add '<h2>A posto</h2><table><tr><th>Programma</th><th>Esito</th></tr>'
        foreach ($x in $ok) { & $add ('<tr><td>' + (& $e $x.Name) + '</td><td>' + $(if ($x.Outcome -eq 'Gia presente') { 'Già presente' } else { & $e $x.Outcome }) + '</td></tr>') }
        & $add '</table>'
    }
    & $add ('<footer>Ferrum Machina, Allestimento ' + $FMVersion + '</footer></main></body></html>')
    return $sb.ToString()
}

# Desktop pubblico, riscritto dopo ogni programma: resta anche se il lavoro si interrompe.
function Save-FMReport([object]$Run) {
    try {
        $name = 'FM_Allestimento_{0}_{1}.html' -f ($Run.Computer -replace '[^A-Za-z0-9_-]', '_'), $Run.Started.ToString('yyyyMMdd_HHmmss')
        $file = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) $name
        [IO.File]::WriteAllText($file, (Get-FMReportHtml $Run), (New-Object Text.UTF8Encoding($true)))
        return $file
    } catch { Write-Warning "Report non salvato: $($_.Exception.Message)"; return '' }
}

# Errori per cui ha senso riprovare alla fine: rete, altra installazione in corso, errori generici.
function Test-FMRetry([object]$Result) {
    return ($Result.Outcome -eq 'Errore' -and @(-1978335216, -1978335212, -1978334971, -1978334966, -1978334961, -1978334957, $FMTimeout) -notcontains $Result.Code)
}

function Invoke-FMOne([string]$Winget, [object]$Item, [string[]]$Common) {
    try { $r = Install-FMItem $Winget $Item $Common } catch { $r = [pscustomobject]@{ Name = $Item.Name; Outcome = 'Errore'; Note = $_.Exception.Message; Reboot = $false; Code = $null } }
    $color = if ($r.Outcome -eq 'Installato') { 'Green' } elseif ($r.Outcome -eq 'Errore') { 'Red' } else { 'Yellow' }
    Write-Host ('    {0} {1}' -f $r.Outcome, $r.Note) -ForegroundColor $color
    return $r
}

# Update Manager riavvia il PC da solo: finche' lavora non si comincia altro.
function Test-FMUpdating {
    if (-not (Test-Path -LiteralPath (Join-Path $env:ProgramData 'FerrumMachina\UpdateManager\motore.ps1'))) { return $false }
    try { return [bool](Get-ScheduledTask -TaskName 'FerrumMachina Update Manager' -ErrorAction Stop) } catch { return $false }
}

function Invoke-FMAllestimento {
    Write-Host ('FM ALLESTIMENTO {0} - programmi di base per PC nuovi (winget)' -f $FMVersion) -ForegroundColor Cyan
    Write-Host ('Utente corrente: ' + [Environment]::UserDomainName + '\' + [Environment]::UserName)
    if (-not (Test-FMHost)) { return }
    if (Test-FMUpdating) { Write-Warning 'Update Manager sta ancora lavorando e puo'' riavviare il PC: aspettare che finisca, poi rilanciare. Per vedere a che punto e'', aprire Update Manager.'; return }
    $mode = Read-FMMode
    if ($mode -eq 'Q') { Write-Host 'Nessuna installazione eseguita.'; return }
    if ($mode -eq '1') {
        Write-Host "`nLavoro da solo: si puo' lasciare il PC." -ForegroundColor Green
        Set-FMAwake
        try { Start-FMSetup $true } finally { Clear-FMAwake }
    } else { Start-FMSetup $false }
}

function Start-FMSetup([bool]$Auto) {
    $results = New-Object 'System.Collections.Generic.List[object]'
    $run = [pscustomobject]@{ Computer = [string]$env:COMPUTERNAME; Started = (Get-Date); Status = 'incorso'; Planned = @($FMApps | Where-Object { $_.Presets -eq 'B' }).Count; Results = $results; McAfee = @(); Adobe = @() }
    if (-not (Wait-FMInternet $Auto)) {
        if ($Auto) { $run.Status = 'nessuna connessione a Internet'; [void](Save-FMReport $run) }
        Write-Warning 'Nessuna connessione a Internet: collegare il PC e rilanciare.'; return }

    $winget = Get-FMWinget
    if (-not $winget) {
        Write-Warning 'winget (App Installer) non disponibile.'
        Write-Host 'Aprire il Microsoft Store, aggiornare "Programma di installazione app" e rilanciare l''Allestimento.'
        if ($Auto) { $run.Status = 'winget (App Installer) non disponibile'; [void](Save-FMReport $run) }
        Write-Host 'Su un PC appena acceso puo bastare attendere qualche minuto che lo Store completi gli aggiornamenti.'
        if ($Auto -or (Read-FMYesNo 'Aprire ora la pagina dello Store? Premi S o N:')) { Start-Process $FMAppInstallerStore }
        return
    }
    $verText = Get-FMWingetVersionText $winget
    $ver = Get-FMWingetVersion $verText
    # I PC nuovi escono di fabbrica con un winget vecchio, che spesso non riesce piu' a leggere il catalogo.
    if ($Auto -and (-not $ver -or $ver -lt (New-Object Version 1, 6, 0))) {
        Write-Host "winget datato ($verText): lo aggiorno..." -ForegroundColor Yellow
        if (Install-FMAppInstaller) { $new = Find-FMWinget; if ($new) { $winget = $new; $verText = Get-FMWingetVersionText $winget; $ver = Get-FMWingetVersion $verText } }
    }
    Write-Host ('winget: {0} ({1})' -f $verText, $winget)
    $common = @()
    if ($ver -and $ver -ge (New-Object Version 1, 4, 0)) { $common += '--disable-interactivity' }
    if (-not $ver -or $ver -lt (New-Object Version 1, 6, 0)) {
        Write-Host 'Versione di winget datata: se le installazioni falliscono, aggiornare "Programma di installazione app" dal Microsoft Store.' -ForegroundColor Yellow
    }

    Write-Host 'Aggiorno il catalogo e controllo i programmi gia installati...'
    if (-not (Initialize-FMSource $winget $common)) { Write-Host 'Il catalogo di winget non risponde: ci provo lo stesso.' -ForegroundColor Yellow }
    $items = New-FMItems (Get-FMInstalledIds $winget $common)
    Set-FMPreset $items 'B'
    $upgrade = $false
    $selected = @($items | Where-Object { $_.Selected })

    while (-not $Auto) {
        Show-FMList $items $upgrade
        Clear-FMKeys
        $in = ([string](Read-Host 'Scelta')).Trim()
        $u = $in.ToUpperInvariant()
        if ($u -eq 'B') { Set-FMPreset $items 'B'; Write-Host 'Dotazione standard selezionata.' -ForegroundColor Green; continue }
        if ($u -eq 'N') { foreach ($i in $items) { $i.Selected = $false }; continue }
        if ($u -eq 'A') { $upgrade = -not $upgrade; continue }
        if ($u -eq 'Q') { Write-Host 'Nessuna installazione eseguita.'; return }
        if ($u -ne 'I') {
            $idx = if ($in) { ConvertFrom-FMSelection $in $items.Count } else { $null }
            if ($null -eq $idx) { Write-Host 'Scelta non valida.' -ForegroundColor Red; continue }
            foreach ($k in $idx) { $items[$k].Selected = -not $items[$k].Selected }
            continue
        }
        $selected = @($items | Where-Object { $_.Selected })
        if (-not $selected.Count -and -not $upgrade) { Write-Host 'Nessun programma selezionato.' -ForegroundColor Yellow; continue }
        Write-Host ''
        foreach ($s in $selected) { Write-Host ('  - ' + $s.Name) }
        if ($upgrade) { Write-Host '  - aggiornamento dei programmi gia presenti (winget upgrade --all)' }
        if (@($selected | Where-Object { $_.User }).Count) { Write-Host ('I programmi "solo utente corrente" verranno installati per ' + $env:USERNAME + '.') -ForegroundColor Yellow }
        if (Read-FMYesNo 'Installo? Premi S o N:') { break }
    }

    if ($Auto) {
        foreach ($i in @($items | Where-Object { $_.Presets.Contains('B') -and $_.Installed })) { $results.Add([pscustomobject]@{ Name = $i.Name; Outcome = 'Gia presente'; Note = ''; Reboot = $false; Code = 0 }) }
    }
    $run.Planned = $results.Count + $selected.Count + [int]$upgrade
    $mcafee = @(Get-FMMcAfee)
    $acrobat = [bool](@($selected | Where-Object { $_.Key -eq 'acrobat' }).Count -or @($items | Where-Object { $_.Key -eq 'acrobat' -and $_.Installed }).Count)
    if ($acrobat) { Set-FMAdobePolicy }
    $cp = Set-FMNoCheckpoint
    try {
        $retry = New-Object 'System.Collections.Generic.List[object]'
        $n = 0
        foreach ($s in $selected) {
            $n++
            Write-Host ("`n[{0}/{1}] {2}" -f $n, $selected.Count, $s.Name) -ForegroundColor Cyan
            $r = Invoke-FMOne $winget $s $common
            $results.Add($r)
            if (Test-FMRetry $r) { $retry.Add($s) }
            [void](Save-FMReport $run)
        }
        if ($Auto -and $retry.Count) {
            Write-Host "`nRiprovo i programmi non riusciti..." -ForegroundColor Cyan
            if (@($results | Where-Object { $FMNetCodes -contains $_.Code }).Count) { Start-Sleep -Seconds 60; [void](Wait-FMInternet $true) }
            foreach ($s in $retry) {
                Write-Host ('  ' + $s.Name) -ForegroundColor Cyan
                $r = Invoke-FMOne $winget $s $common
                for ($k = 0; $k -lt $results.Count; $k++) { if ($results[$k].Name -eq $s.Name) { $results[$k] = $r } }
                [void](Save-FMReport $run)
            }
        }
        if ($upgrade) {
            Write-Host "`nAggiornamento dei programmi gia presenti..." -ForegroundColor Cyan
            $code = Invoke-FMWinget $winget (@('upgrade', '--all', '--silent', '--accept-package-agreements', '--accept-source-agreements') + $common)
            $o = Get-FMOutcome $code
            if ($o.Outcome -eq 'Gia presente') { $o = [pscustomobject]@{ Outcome = 'Installato'; Note = 'tutto gia aggiornato'; Reboot = $false } }
            $outcome = if ($o.Outcome -eq 'Installato') { 'Aggiornato' } else { $o.Outcome }
            $results.Add([pscustomobject]@{ Name = 'Aggiornamento programmi presenti'; Outcome = $outcome; Note = $o.Note; Reboot = $o.Reboot; Code = $code })
        }

        if ($acrobat) { $run.Adobe = @(Remove-FMAdobeExpress) }
    } finally { Reset-FMCheckpoint $cp }

    $run.McAfee = @(Get-FMMcAfee | Where-Object { $mcafee -notcontains $_ })
    $run.Status = 'finito'
    $file = Save-FMReport $run
    $script:FMResults = $results.ToArray()
    Write-Host "`n========== RIEPILOGO ==========" -ForegroundColor Cyan
    foreach ($r in $results) {
        $color = if ($r.Outcome -eq 'Installato' -or $r.Outcome -eq 'Aggiornato') { 'Green' } elseif ($r.Outcome -eq 'Errore') { 'Red' } else { 'Yellow' }
        Write-Host ('{0,-13} {1} {2}' -f $r.Outcome, $r.Name, $r.Note) -ForegroundColor $color
    }
    $ok = @($results | Where-Object { $_.Outcome -ne 'Errore' }).Count
    Write-Host ('Completati {0} su {1}.' -f $ok, $results.Count)
    $failed = @($results | Where-Object { $_.Outcome -eq 'Errore' })
    if ($failed.Count) { Write-Host 'Per gli errori: verificare la connessione e rilanciare l''Allestimento; i programmi gia installati vengono saltati.' -ForegroundColor Yellow }
    if (@($results | Where-Object { $_.Reboot }).Count) { Write-Warning 'Alcune installazioni richiedono il riavvio del PC.' }
    if ($run.McAfee.Count) { Write-Warning ('Durante le installazioni e'' comparso: ' + ($run.McAfee -join ', ') + '. Rilanciare il Debloat.') }
    if ($run.Adobe.Count) { Write-Warning ('Arrivato con Acrobat, da togliere a mano da Impostazioni > App: ' + ($run.Adobe -join ', ')) }
    if ($file) { Write-Host "Report: $file" }
}

Invoke-FMAllestimento
