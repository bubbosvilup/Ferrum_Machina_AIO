# FM Debloat Modern 3.3 - Windows PowerShell 5.1 - Windows 10/11
# Mostra solo il software riconosciuto da BloatDB. Un tasto avvia la rimozione automatica delle voci sicure; in alternativa sceglie il tecnico.
# Nessun dato viene inviato: il database pubblico viene solo scaricato (facoltativo).
$ErrorActionPreference = 'Stop'
$FMVersion = '3.4.0'
$FMDbUrl = 'https://raw.githubusercontent.com/bubbosvilup/Ferrum_Machina_AIO/main/BloatDB/database.json'
$FMDbMaxBytes = 4194304
$FMAutoMinutes = 10
$FMMcprUrl = 'https://download.mcafee.com/molbin/iss-loc/SupportTools/MCPR/MCPR.exe'
# Antivirus rimossi in automatico, per voce BloatDB: 1 = PC nuovo, 2 = PC del cliente. L'elenco e' qui e non nel
# database, cosi' un aggiornamento online non puo' ampliarlo. Sui PC dei clienti solo McAfee: gli altri possono essere pagati.
$FMAutoAv = @{ 'sec.mcafee-suite' = @(1, 2); 'sec.norton' = @(1); 'sec.avast-avg' = @(1); 'sec.avira' = @(1); 'promo.totalav' = @(1) }
$FMEmbeddedDb = '__FM_EMBEDDED_DB__'

$FMCategories = @{
    'promotion'           = 'Promozionale'
    'optional_app'        = 'App opzionale'
    'oem_utility'         = 'Utility produttore'
    'security_trial'      = 'Antivirus/sicurezza in prova'
    'windows_integration' = 'Integrazione Windows'
    'hardware_utility'    = 'Funzioni hardware'
}
$FMCategoryOrder = @('promotion','optional_app','oem_utility','security_trial','windows_integration','hardware_utility')

# --- Protezioni locali: prevalgono sempre sul database -------------------------------------
$FMProtectedAppx = '(?i)^(Microsoft\.(WindowsStore|StorePurchaseApp|DesktopAppInstaller|SecHealthUI|AAD\.BrokerPlugin|AccountsControl|VCLibs.*|NET\.Native.*|UI\.Xaml.*|WindowsAppRuntime.*|Services\.Store.*|Win32WebViewHost|LockApp|WindowsTerminal|MicrosoftEdge.*|Edge|Edge\.Stable|WebMediaExtensions|WebpImageExtension|HEIFImageExtension|HEVCVideoExtension|VP9VideoExtensions|AV1VideoExtension|RawImageExtension|MPEG2VideoExtension|AVCEncoderVideoExtension|DolbyAudioExtensions|XboxIdentityProvider|Xbox\.TCUI|XboxGameCallableUI|GamingServices|WidgetsPlatformRuntime|Advertising\.Xaml|BioEnrollment|CredDialogHost|ECApp|AsyncTextService|Paint|WindowsNotepad|WindowsCalculator|WindowsCamera|ScreenSketch|Windows\.Photos|LanguageExperiencePack.*|ApplicationCompatibilityEnhancements|Winget\.Source|CompanyPortal|OneDriveSync|SecureAssessmentBrowser|Windows\.(ShellExperienceHost|StartMenuExperienceHost|CloudExperienceHost|Search|SecureAssessmentBrowser|OOBE.*|Apprep\.ChxApp|AssignedAccessLockApp|CapturePicker|NarratorQuickStart|ParentalControls|PeopleExperienceHost|PinningConfirmationDialog|XGpuEjectDialog|CallingShellApp|PrintQueueActionCenter|ContentDeliveryManager|SecHealthUI|Cortana|AugLoop\.CBS|StartMenuExperienceHost))|MicrosoftWindows\.(Client\.(CBS|Core|LKG|FileExp|OOBE|AIX|Photon|CoreAI)|UndockedDevKit|LKG\..*)|windows\.immersivecontrolpanel|Windows\.PrintDialog|Windows\.CBSPreview|NcsiUwpApp|InputApp|MicrosoftCorporationII\.WindowsSubsystemForLinux|CanonicalGroupLimited\..*|1527c705-839a-4832-9118-54d4Bd6a0c89|c5e2524a-ea46-4f67-841f-6a9465d9d515|E2A4F912-2574-4A75-9BB0-0D023378592B|F46D4000-FD22-4DB4-AC8E-4E1DDDE828FE)$'
$FMProtectedDesktop = '(?i)(\bdrivers?\b(?!\s*(booster|support|updater|easy|genius|max|reviver|talent|whiz|tonic|fix|detective))|firmware|\bbios\b|uefi|chipset|redistributable|\bruntime\b|webview|\.net\b|\bdefender\b|security health|update health|windows update|\bKB[0-9]{6,}\b|management engine|rapid storage|serial io|thunderbolt|bluetooth|wireless|wi-?fi|ethernet|precision touchpad|synaptics|sure start|sure click|system control interface|system interface foundation|recovery)'
$FMOemPublisher = '(?i)^(HP|HP Inc\.?|Hewlett-Packard.*|Dell.*|Lenovo.*|ASUSTeK.*|ASUS|Acer.*|Micro-Star.*|MSI|Samsung.*|LG Electronics.*|TOSHIBA.*|Toshiba.*|Dynabook.*|FUJITSU.*|Fujitsu.*|Huawei.*|HUAWEI.*|McAfee.*|NortonLifeLock.*|Gen Digital.*|WildTangent.*|CyberLink.*|Razer.*|GIGA-BYTE.*|GIGABYTE.*|Gigabyte.*|MEDION.*|Medion.*|Xiaomi.*|Honor Device.*)$'
$FMOemAppx = '(?i)^(AD2F1837|B9ECED6F|E046963F|E0469640|DellInc|Dell|AcerIncorporated|9426MICRO|SAMSUNGELECTRONICS|LGElectronics|5A894077|RealtekSemiconductorCorp|DolbyLaboratories|WavesAudio|AppUp|LenovoCorporation|LenovoCompanyLimited)\.'

function Test-FMStr([object]$Value, [int]$Min, [int]$Max) {
    return ($Value -is [string]) -and $Value.Length -ge $Min -and $Value.Length -le $Max
}

function Test-FMStrArray([object]$Value, [int]$Min) {
    if ($null -eq $Value) { return $false }
    $items = @($Value)
    if ($Value -isnot [array] -and $Value -isnot [System.Collections.IList]) { return $false }
    if ($items.Count -gt 64) { return $false }
    $seen = @{}
    foreach ($s in $items) {
        if (-not (Test-FMStr $s $Min 256)) { return $false }
        if ($s -ne $s.Trim() -or $s -match '[\*\?\r\n\t]') { return $false }
        if ($seen.ContainsKey($s)) { return $false }
        $seen[$s] = $true
    }
    return $true
}

function Test-FMKeys([object]$Obj, [string[]]$Keys) {
    if ($null -eq $Obj -or $Obj -isnot [System.Management.Automation.PSCustomObject]) { return $false }
    $names = @($Obj.PSObject.Properties | ForEach-Object { $_.Name } | Sort-Object)
    return (($names -join '|') -ceq ((@($Keys) | Sort-Object) -join '|'))
}

# Restituisce $null se il database e' valido, altrimenti il motivo del rifiuto.
function Test-FMDatabase([object]$Db) {
    if (-not (Test-FMKeys $Db @('format','schema','version','entries'))) { return 'radice non valida' }
    if ($Db.format -cne 'ferrum-machina-bloatdb') { return 'format errato' }
    if ($Db.schema -isnot [int] -and $Db.schema -isnot [long]) { return 'schema non numerico' }
    if ($Db.schema -ne 2) { return "schema $($Db.schema) non supportato" }
    if (-not (Test-FMStr $Db.version 5 40) -or $Db.version -notmatch '^[0-9]+\.[0-9]+\.[0-9]+$') { return 'version non valida' }
    if ($null -eq $Db.entries -or ($Db.entries -isnot [array] -and $Db.entries.Count -ne 0)) { return 'entries non valido' }
    $entries = @($Db.entries)
    if ($entries.Count -gt 5000) { return 'troppe voci' }
    $ids = @{}
    $cats = @('promotion','optional_app','oem_utility','security_trial','windows_integration','hardware_utility')
    foreach ($e in $entries) {
        if (-not (Test-FMKeys $e @('id','name','category','match','scope','recommended','reason','warning','sources'))) { return 'voce con campi non validi' }
        if (-not (Test-FMStr $e.id 1 120) -or $e.id -cnotmatch '^[a-z0-9._-]{1,120}$') { return "id non valido: $($e.id)" }
        if ($ids.ContainsKey($e.id)) { return "id duplicato: $($e.id)" }
        $ids[$e.id] = $true
        if (-not (Test-FMStr $e.name 1 256)) { return "$($e.id): name" }
        if ($cats -cnotcontains $e.category) { return "$($e.id): category" }
        if ($e.recommended -isnot [bool]) { return "$($e.id): recommended" }
        if ($e.recommended -and @('promotion','optional_app') -notcontains $e.category) { return "$($e.id): preselezione non ammessa" }
        if (-not (Test-FMStr $e.reason 1 1024)) { return "$($e.id): reason" }
        if (-not (Test-FMStr $e.warning 0 1024)) { return "$($e.id): warning" }
        $m = $e.match
        if (-not (Test-FMKeys $m @('appx_names','desktop_names','desktop_name_prefixes','publishers'))) { return "$($e.id): match" }
        if (-not (Test-FMStrArray $m.appx_names 1)) { return "$($e.id): appx_names" }
        if (-not (Test-FMStrArray $m.desktop_names 1)) { return "$($e.id): desktop_names" }
        if (-not (Test-FMStrArray $m.desktop_name_prefixes 5)) { return "$($e.id): desktop_name_prefixes" }
        if (-not (Test-FMStrArray $m.publishers 1)) { return "$($e.id): publishers" }
        $desk = (@($m.desktop_names).Count + @($m.desktop_name_prefixes).Count) -gt 0
        if ($desk -and @($m.publishers).Count -eq 0) { return "$($e.id): publisher mancante" }
        if (-not $desk -and @($m.appx_names).Count -eq 0) { return "$($e.id): nessuna identita'" }
        $s = $e.scope
        if (-not (Test-FMKeys $s @('os_versions','manufacturers','families','models'))) { return "$($e.id): scope" }
        if (-not (Test-FMStrArray $s.os_versions 1) -or @($s.os_versions).Count -eq 0) { return "$($e.id): os_versions" }
        foreach ($v in @($s.os_versions)) { if (@('10','11') -notcontains $v) { return "$($e.id): os_versions" } }
        foreach ($k in @('manufacturers','families','models')) { if (-not (Test-FMStrArray $s.$k 1)) { return "$($e.id): $k" } }
        if ((@($s.families).Count + @($s.models).Count) -gt 0 -and @($s.manufacturers).Count -eq 0) { return "$($e.id): famiglia/modello senza produttore" }
        $src = @($e.sources)
        if ($src.Count -lt 1 -or $src.Count -gt 16) { return "$($e.id): sources" }
        foreach ($u in $src) { if (-not (Test-FMStr $u 9 2048) -or $u -notmatch '^https://\S+$') { return "$($e.id): sources" } }
    }
    return $null
}

function ConvertFrom-FMEmbedded([string]$Data) {
    $bytes = [Convert]::FromBase64String($Data)
    $in = New-Object System.IO.MemoryStream(,$bytes)
    $gz = New-Object System.IO.Compression.GZipStream($in, [System.IO.Compression.CompressionMode]::Decompress)
    $reader = New-Object System.IO.StreamReader($gz, [System.Text.Encoding]::UTF8)
    try { return $reader.ReadToEnd() } finally { $reader.Dispose(); $gz.Dispose(); $in.Dispose() }
}

function Get-FMRemoteText([string]$Url, [int]$MaxBytes, [int]$TimeoutMs) {
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
    $req = [System.Net.WebRequest]::Create($Url)
    $req.Timeout = $TimeoutMs
    $req.ReadWriteTimeout = $TimeoutMs
    $req.UserAgent = 'FerrumMachina-Debloat'
    $req.AllowAutoRedirect = $false
    $resp = $null; $stream = $null; $buffer = $null
    try {
        $resp = $req.GetResponse()
        if ([int]$resp.StatusCode -ne 200) { throw "HTTP $([int]$resp.StatusCode)" }
        if ($resp.ContentLength -gt $MaxBytes) { throw 'database troppo grande' }
        $stream = $resp.GetResponseStream()
        $buffer = New-Object System.IO.MemoryStream
        $chunk = New-Object byte[] 65536
        while (($n = $stream.Read($chunk, 0, $chunk.Length)) -gt 0) {
            $buffer.Write($chunk, 0, $n)
            if ($buffer.Length -gt $MaxBytes) { throw 'database troppo grande' }
        }
        return (New-Object System.Text.UTF8Encoding($false, $true)).GetString($buffer.ToArray()).TrimStart([char]0xFEFF)
    } finally {
        if ($buffer) { $buffer.Dispose() }
        if ($stream) { $stream.Dispose() }
        if ($resp) { $resp.Close() }
    }
}

# Sceglie il database: remoto se valido e non piu' vecchio dell'incorporato, altrimenti incorporato.
function Get-FMDatabase {
    $embedded = $null; $notes = New-Object 'System.Collections.Generic.List[string]'
    try {
        $embedded = ConvertFrom-FMEmbedded $FMEmbeddedDb | ConvertFrom-Json
        $err = Test-FMDatabase $embedded
        if ($err) { $notes.Add("Database incorporato non valido: $err"); $embedded = $null }
    } catch { $notes.Add("Database incorporato illeggibile: $($_.Exception.Message)"); $embedded = $null }
    $remote = $null
    try {
        $remote = Get-FMRemoteText $FMDbUrl $FMDbMaxBytes 8000 | ConvertFrom-Json
        $err = Test-FMDatabase $remote
        if ($err) { $notes.Add("Database online scartato: $err"); $remote = $null }
    } catch { $notes.Add("Database online non disponibile ($($_.Exception.Message)): uso la copia incorporata."); $remote = $null }
    if ($remote -and $embedded -and ([version]$remote.version -lt [version]$embedded.version)) {
        $notes.Add("Database online ($($remote.version)) piu' vecchio dell'incorporato: ignorato.")
        $remote = $null
    }
    if ($remote) { return [pscustomobject]@{ Db = $remote; Source = "online $($remote.version)"; Notes = $notes } }
    if ($embedded) { return [pscustomobject]@{ Db = $embedded; Source = "incorporato $($embedded.version)"; Notes = $notes } }
    return [pscustomobject]@{ Db = $null; Source = 'nessuno'; Notes = $notes }
}

function ConvertTo-FMManufacturer([string]$Raw) {
    $r = "$Raw".Trim()
    switch -Regex ($r) {
        '^(HP|Hewlett[- ]?Packard)' { return 'HP' }
        '^ASUS' { return 'ASUS' }
        '^LENOVO' { return 'Lenovo' }
        '^(Dell|Alienware)' { return 'Dell' }
        '^Acer' { return 'Acer' }
        '^(Micro-Star|MSI\b)' { return 'MSI' }
        '^SAMSUNG' { return 'Samsung' }
        '^LG Electronics' { return 'LG' }
        '^Microsoft' { return 'Microsoft' }
        '^(HUAWEI|HONOR)' { return 'Huawei' }
        '^(TOSHIBA|Dynabook)' { return 'Toshiba' }
        '^FUJITSU' { return 'Fujitsu' }
        '^$|^(System manufacturer|To be filled by O\.?E\.?M\.?|Default string|O\.E\.M\.)$' { return '' }
        default { return 'Other' }
    }
}

function Get-FMSystem {
    $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    $csp = $null; try { $csp = Get-CimInstance -ClassName Win32_ComputerSystemProduct } catch { }
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $build = [int]$os.BuildNumber
    $osLabel = ''
    if ($os.Version -like '10.*') { if ($build -ge 22000) { $osLabel = '11' } else { $osLabel = '10' } }
    $mfr = ConvertTo-FMManufacturer ([string]$cs.Manufacturer)
    $models = New-Object 'System.Collections.Generic.List[string]'
    foreach ($v in @([string]$cs.Model, $(if ($csp) { [string]$csp.Version } else { '' }))) {
        $t = "$v".Trim()
        if ($t -and $t -notmatch '^(System Product Name|To be filled by O\.?E\.?M\.?|Default string|None)$' -and -not $models.Contains($t)) { $models.Add($t) }
    }
    return [pscustomobject]@{
        Os = $osLabel; Build = $build; Caption = [string]$os.Caption
        RawManufacturer = [string]$cs.Manufacturer; Manufacturer = $mfr
        Family = "$([string]$cs.SystemFamily)".Trim(); Models = $models.ToArray()
    }
}

function Test-FMScope([object]$Entry, [object]$Sys) {
    $s = $Entry.scope
    if (@($s.os_versions) -notcontains $Sys.Os) { return $false }
    if (@($s.manufacturers).Count -gt 0) {
        if (-not $Sys.Manufacturer) { return $false }
        if (-not (@($s.manufacturers) | Where-Object { $_.Trim() -ieq $Sys.Manufacturer })) { return $false }
    }
    if (@($s.families).Count -gt 0) {
        if (-not $Sys.Family) { return $false }
        if (-not (@($s.families) | Where-Object { $_.Trim() -ieq $Sys.Family })) { return $false }
    }
    if (@($s.models).Count -gt 0) {
        $hit = $false
        foreach ($m in @($s.models)) { foreach ($x in @($Sys.Models)) { if ($m.Trim() -ieq $x) { $hit = $true } } }
        if (-not $hit) { return $false }
    }
    return $true
}

# Chiavi di confronto. Nome: senza simboli (R) TM (C), spazi compattati, minuscolo.
# Publisher: inoltre senza punteggiatura e senza forma societaria finale (Inc, LLC, Ltd, Corp, GmbH...):
# "McAfee", "McAfee, LLC" e "McAfee, Inc." sono lo stesso publisher.
function ConvertTo-FMNameKey([string]$Text) {
    return (($Text -replace '[\u00AE\u2122\u00A9]', '') -replace '[\s\u00A0]+', ' ').Trim().ToLowerInvariant()
}
function ConvertTo-FMPublisherKey([string]$Text) {
    $k = ((ConvertTo-FMNameKey $Text) -replace '[.,"]', ' ' -replace '\s+', ' ').Trim()
    do {
        $prev = $k
        $k = ($k -replace '\s+(inc|incorporated|llc|ltd|limited|corp|corporation|co|company|gmbh|ag|plc|s ?a|s ?r ?l|s ?p ?a|s ?r ?o|b ?v|pte)$', '').Trim()
    } while ($k -ne $prev -and $k)
    if (-not $k) { return ((ConvertTo-FMNameKey $Text) -replace '[.,"]', '').Trim() }
    return $k
}

# Indici per il confronto (chiavi normalizzate: vedi sopra).
function New-FMIndex([object[]]$Entries) {
    $appx = @{}; $desk = @{}; $prefixes = New-Object 'System.Collections.Generic.List[object]'
    $order = 0
    foreach ($e in $Entries) {
        $order++
        foreach ($a in @($e.match.appx_names)) {
            $k = $a.Trim().ToLowerInvariant()
            if (-not $appx.ContainsKey($k)) { $appx[$k] = New-Object 'System.Collections.Generic.List[object]' }
            $appx[$k].Add([pscustomobject]@{ Entry = $e; Rank = $order * 100 })
        }
        $pubs = @($e.match.publishers | ForEach-Object { ConvertTo-FMPublisherKey $_ } | Select-Object -Unique)
        $i = 0
        foreach ($n in @($e.match.desktop_names)) {
            $i++
            foreach ($p in $pubs) {
                $k = (ConvertTo-FMNameKey $n) + '|' + $p
                if (-not $desk.ContainsKey($k)) { $desk[$k] = New-Object 'System.Collections.Generic.List[object]' }
                if (-not ($desk[$k] | Where-Object { $_.Entry.id -eq $e.id })) { $desk[$k].Add([pscustomobject]@{ Entry = $e; Rank = $order * 100 + $i }) }
            }
        }
        foreach ($x in @($e.match.desktop_name_prefixes)) {
            $prefixes.Add([pscustomobject]@{ Prefix = (ConvertTo-FMNameKey $x); Publishers = $pubs; Entry = $e; Rank = $order * 100 + 99 })
        }
    }
    return [pscustomobject]@{ Appx = $appx; Desktop = $desk; Prefixes = $prefixes }
}

function Find-FMDesktopMatches([object]$Index, [string]$Name, [string]$Publisher) {
    $n = ConvertTo-FMNameKey $Name; $p = ConvertTo-FMPublisherKey $Publisher
    $found = New-Object 'System.Collections.Generic.List[object]'
    if (-not $n -or -not $p) { return @() }
    $k = $n + '|' + $p
    if ($Index.Desktop.ContainsKey($k)) { foreach ($h in $Index.Desktop[$k]) { $found.Add($h) } }
    foreach ($x in $Index.Prefixes) {
        if ($x.Publishers -contains $p -and $n.StartsWith($x.Prefix, [StringComparison]::Ordinal)) {
            if (-not ($found | Where-Object { $_.Entry.id -eq $x.Entry.id })) { $found.Add($x) }
        }
    }
    return $found.ToArray()
}

# Account locali e Microsoft (5-21) oppure aziendali Entra ID (12-1).
$FMSidRe = '^S-1-(5-21|12-1)-[0-9-]+$'
function Get-FMUninstallRoots {
    $roots = New-Object 'System.Collections.Generic.List[object]'
    $roots.Add([pscustomobject]@{ Path = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall'; Scope = 'Macchina'; Sid = '' })
    $roots.Add([pscustomobject]@{ Path = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'; Scope = 'Macchina'; Sid = '' })
    foreach ($h in @(Get-ChildItem -Path 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) {
        $sid = $h.PSChildName
        if ($sid -notmatch $FMSidRe) { continue }
        foreach ($sub in @('SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall','SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')) {
            $roots.Add([pscustomobject]@{ Path = "Registry::HKEY_USERS\$sid\$sub"; Scope = 'Utente'; Sid = $sid })
        }
    }
    return $roots.ToArray()
}

function Get-FMDesktopInventory([System.Collections.Generic.List[string]]$Warnings) {
    $list = New-Object 'System.Collections.Generic.List[object]'
    foreach ($root in Get-FMUninstallRoots) {
        if (-not (Test-Path -LiteralPath $root.Path)) { continue }
        $keys = @()
        try { $keys = @(Get-ChildItem -LiteralPath $root.Path -ErrorAction Stop) } catch { $Warnings.Add("Registro $($root.Path): $($_.Exception.Message)"); continue }
        foreach ($k in $keys) {
            try { $a = Get-ItemProperty -LiteralPath $k.PSPath -ErrorAction Stop } catch { continue }
            $name = "$([string]$a.DisplayName)".Trim()
            if (-not $name) { continue }
            if ($a.SystemComponent -eq 1 -or $a.ParentKeyName -or $a.ReleaseType) { continue }
            $list.Add([pscustomobject]@{
                Name = $name; Publisher = "$([string]$a.Publisher)".Trim(); Version = [string]$a.DisplayVersion
                KeyPath = [string]$k.PSPath; KeyName = [string]$k.PSChildName; Scope = $root.Scope; Sid = $root.Sid
                WindowsInstaller = ($a.WindowsInstaller -eq 1); NoRemove = ($a.NoRemove -eq 1)
                UninstallString = "$([string]$a.UninstallString)".Trim(); QuietUninstallString = "$([string]$a.QuietUninstallString)".Trim()
            })
        }
    }
    return $list.ToArray()
}

function Get-FMAppxInventory([System.Collections.Generic.List[string]]$Warnings) {
    $groups = @{}
    try {
        foreach ($p in @(Get-AppxPackage -AllUsers -PackageTypeFilter Main, Bundle -ErrorAction Stop)) {
            $n = [string]$p.Name
            if (-not $groups.ContainsKey($n)) { $groups[$n] = [pscustomobject]@{ Name = $n; Installed = New-Object 'System.Collections.Generic.List[object]'; Provisioned = New-Object 'System.Collections.Generic.List[object]'; System = $false } }
            if ($p.IsFramework -or $p.IsResourcePackage -or $p.NonRemovable -eq $true -or [string]$p.SignatureKind -eq 'System') { $groups[$n].System = $true }
            $groups[$n].Installed.Add($p)
        }
    } catch { $Warnings.Add("Scansione AppX: $($_.Exception.Message)") }
    try {
        foreach ($p in @(Get-AppxProvisionedPackage -Online -ErrorAction Stop)) {
            $n = [string]$p.DisplayName
            if (-not $groups.ContainsKey($n)) { $groups[$n] = [pscustomobject]@{ Name = $n; Installed = New-Object 'System.Collections.Generic.List[object]'; Provisioned = New-Object 'System.Collections.Generic.List[object]'; System = $false } }
            $groups[$n].Provisioned.Add($p)
        }
    } catch { $Warnings.Add("Scansione provisioning: $($_.Exception.Message)") }
    foreach ($g in $groups.Values) {
        # Se esiste il bundle, si rimuove il bundle e non i singoli pacchetti principali.
        $bundles = @($g.Installed | Where-Object { $_.IsBundle })
        $chosen = if ($bundles.Count) { $bundles } else { $g.Installed.ToArray() }
        $uniq = @{}; $final = New-Object 'System.Collections.Generic.List[object]'
        foreach ($p in $chosen) { if (-not $uniq.ContainsKey($p.PackageFullName)) { $uniq[$p.PackageFullName] = $true; $final.Add($p) } }
        $g.Installed = $final
    }
    return @($groups.Values | ForEach-Object { $_ })
}

function New-FMCandidate([string]$Kind, [string]$Identity, [object[]]$Hits, [object]$Data, [string]$Detail) {
    $entries = @($Hits | Sort-Object Rank | ForEach-Object { $_.Entry })
    $first = $entries[0]
    $rec = $true; $warn = New-Object 'System.Collections.Generic.List[string]'; $cat = $first.category
    foreach ($e in $entries) {
        if (-not $e.recommended) { $rec = $false }
        if ($e.warning -and -not $warn.Contains($e.warning)) { $warn.Add($e.warning) }
        if ($FMCategoryOrder.IndexOf($e.category) -gt $FMCategoryOrder.IndexOf($cat)) { $cat = $e.category }
    }
    return [pscustomobject]@{
        Kind = $Kind; Identity = $Identity; Label = $first.name; Detail = $Detail
        EntryIds = @($entries | ForEach-Object { $_.id }); Category = $cat
        Recommended = $rec; Selected = $rec; Reason = $first.reason; Warning = ($warn -join ' ')
        Sources = @($entries | ForEach-Object { $_.sources } | Select-Object -Unique)
        Rank = (@($Hits | Sort-Object Rank)[0]).Rank; Data = $Data
    }
}

# Abbina l'inventario locale al database. Restituisce candidati, protetti e non riconosciuti.
function Get-FMCandidates([object[]]$Entries, [object]$Sys, [object[]]$Desktop, [object[]]$Appx) {
    $applicable = @($Entries | Where-Object { Test-FMScope $_ $Sys })
    $index = New-FMIndex $applicable
    $cands = New-Object 'System.Collections.Generic.List[object]'
    $protected = New-Object 'System.Collections.Generic.List[string]'
    $unknown = New-Object 'System.Collections.Generic.List[string]'
    $seenKeys = @{}
    foreach ($d in $Desktop) {
        if ($seenKeys.ContainsKey($d.KeyPath)) { continue }
        $seenKeys[$d.KeyPath] = $true
        $hits = @(Find-FMDesktopMatches $index $d.Name $d.Publisher)
        if ($hits.Count -eq 0) {
            if ($d.Publisher -match $FMOemPublisher -and $d.Name -notmatch $FMProtectedDesktop) { $unknown.Add("Desktop: $($d.Name) | $($d.Publisher)") }
            continue
        }
        if ($d.Name -match $FMProtectedDesktop) { $protected.Add("Desktop protetto: $($d.Name)"); continue }
        if ($d.NoRemove) { $protected.Add("Desktop non rimovibile (NoRemove): $($d.Name)"); continue }
        $detail = "$($d.Publisher) $($d.Version)".Trim()
        if ($d.Scope -eq 'Utente') { $detail += ' [profilo utente]' }
        $cands.Add((New-FMCandidate 'Desktop' $d.KeyPath $hits $d $detail))
    }
    foreach ($g in $Appx) {
        $k = $g.Name.ToLowerInvariant()
        $hits = @(); if ($index.Appx.ContainsKey($k)) { $hits = $index.Appx[$k].ToArray() }
        if ($hits.Count -eq 0) {
            if ($g.Name -match $FMOemAppx -and -not $g.System -and $g.Name -notmatch $FMProtectedAppx) { $unknown.Add("AppX: $($g.Name)") }
            continue
        }
        if ($g.System -or $g.Name -match $FMProtectedAppx) { $protected.Add("AppX protetta: $($g.Name)"); continue }
        if ($g.Installed.Count -eq 0 -and $g.Provisioned.Count -eq 0) { continue }
        $detail = "$($g.Name)"
        if ($g.Installed.Count -eq 0) { $detail += ' [solo provisioning: verra'' installata ai nuovi utenti]' }
        $cands.Add((New-FMCandidate 'AppX' $g.Name $hits $g $detail))
    }
    $sorted = @($cands | Sort-Object @{ Expression = { $FMCategoryOrder.IndexOf($_.Category) } }, Label, Rank)
    return [pscustomobject]@{ Candidates = $sorted; Protected = @($protected | Sort-Object -Unique); Unknown = @($unknown | Sort-Object -Unique); Applicable = $applicable.Count }
}

# Interpreta selezioni del tipo "1,3,5-8".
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

function Show-FMList([object[]]$Items) {
    $lastCat = ''
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $c = $Items[$i]
        if ($c.Category -ne $lastCat) {
            $lastCat = $c.Category
            Write-Host ''
            Write-Host ("== {0} ==" -f $FMCategories[$c.Category]) -ForegroundColor Cyan
        }
        $mark = if ($c.Selected) { 'X' } else { ' ' }
        $color = if ($c.Selected) { 'Green' } elseif ($c.Warning) { 'Yellow' } else { 'Gray' }
        $flag = if ($c.Warning) { ' (!)' } else { '' }
        Write-Host ('{0,3}. [{1}] {2}{3}  - {4}' -f ($i + 1), $mark, $c.Label, $flag, $c.Detail) -ForegroundColor $color
    }
}

function Show-FMDetail([object]$C) {
    Write-Host ''
    Write-Host $C.Label -ForegroundColor Cyan
    Write-Host "Tipo: $($C.Kind) - $($C.Detail)"
    Write-Host "Categoria: $($FMCategories[$C.Category])$(if ($C.Recommended) { ' (consigliata)' } else { ' (scelta manuale)' })"
    Write-Host "Motivo: $($C.Reason)"
    if ($C.Warning) { Write-Host "Avvertenza: $($C.Warning)" -ForegroundColor Yellow }
    Write-Host "Voci BloatDB: $($C.EntryIds -join ', ')"
    Write-Host "Fonti: $($C.Sources -join ' ; ')"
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

function New-FMRestorePoint {
    $key = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $old = $null; $had = $false
    try { $v = Get-ItemProperty -LiteralPath $key -Name SystemRestorePointCreationFrequency -ErrorAction Stop; $old = $v.SystemRestorePointCreationFrequency; $had = $true } catch { }
    try {
        # Consente un punto di ripristino anche se ne esiste uno nelle ultime 24 ore; il valore viene ripristinato.
        New-ItemProperty -LiteralPath $key -Name SystemRestorePointCreationFrequency -PropertyType DWord -Value 0 -Force | Out-Null
        Checkpoint-Computer -Description 'Ferrum Machina - prima del debloat' -RestorePointType APPLICATION_UNINSTALL -ErrorAction Stop
        return $true
    } catch {
        Write-Warning "Punto di ripristino non creato: $($_.Exception.Message) (Protezione sistema disattivata su C:?)"
        return $false
    } finally {
        try {
            if ($had) { Set-ItemProperty -LiteralPath $key -Name SystemRestorePointCreationFrequency -Value $old }
            else { Remove-ItemProperty -LiteralPath $key -Name SystemRestorePointCreationFrequency -ErrorAction SilentlyContinue }
        } catch { }
    }
}

function Get-FMMsiCode([object]$D) {
    $guid = '\{[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}\}'
    if ($D.WindowsInstaller -and $D.KeyName -match "^$guid$") { return $D.KeyName }
    if ($D.UninstallString -match "^`"?(?:[A-Za-z]:\\[^`"]*\\)?msiexec(?:\.exe)?`"?\s+/[IiXx]\s*($guid)\s*$") { return $Matches[1] }
    return $null
}

# Divide una riga di disinstallazione in eseguibile e argomenti, senza interpretarla tramite shell.
function Split-FMCommandLine([string]$Line) {
    $l = [Environment]::ExpandEnvironmentVariables($Line).Trim()
    if ($l -match '^"([^"\r\n]+?\.exe)"\s*(.*)$') { return @($Matches[1], $Matches[2]) }
    if ($l -match '^([^"\r\n]+?\.exe)(\s+.*)?$') { return @($Matches[1], "$($Matches[2])".Trim()) }
    return $null
}

function Test-FMExePath([string]$Exe, [object]$D) {
    if ($Exe -notmatch '^[A-Za-z]:\\' -or -not (Test-Path -LiteralPath $Exe -PathType Leaf)) { return 'percorso non locale o inesistente' }
    $full = [IO.Path]::GetFullPath($Exe)
    if ([IO.Path]::GetFileName($full) -match '^(cmd|powershell|pwsh|rundll32|regsvr32|mshta|wscript|cscript|msiexec|explorer|installutil|conhost|bitsadmin|certutil)\.exe$') { return 'launcher generico non ammesso' }
    $roots = New-Object 'System.Collections.Generic.List[string]'
    foreach ($r in @($env:ProgramFiles, ${env:ProgramFiles(x86)}, $env:ProgramW6432, $env:ProgramData, (Join-Path $env:windir 'Installer'))) { if ($r) { $roots.Add($r.TrimEnd('\') + '\') } }
    if ($D.Scope -eq 'Utente' -and $D.Sid) {
        try {
            $prof = (Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$($D.Sid)" -ErrorAction Stop).ProfileImagePath
            if ($prof) { $roots.Add((Join-Path $prof 'AppData').TrimEnd('\') + '\') }
        } catch { }
    }
    foreach ($r in $roots) { if ($full.StartsWith($r, [StringComparison]::OrdinalIgnoreCase)) { return $null } }
    return 'disinstallatore in una cartella non prevista'
}

function Test-FMDesktopPresent([object]$D) { return (Test-Path -LiteralPath $D.KeyPath) }

# Attende la fine di un processo. In automatico non oltre il limite: il processo non viene interrotto.
function Wait-FMProcess([object]$Process, [bool]$Auto) {
    if (-not $Auto) { $Process.WaitForExit(); return $true }
    return [bool]$Process.WaitForExit($FMAutoMinutes * 60000)
}

function Invoke-FMMsi([object]$C, [string]$Code, [bool]$Auto) {
    $msiexec = "$($env:windir.TrimEnd('\'))\System32\msiexec.exe"
    $ui = if ($Auto) { '/qn' } else { '/passive' }
    $max = if ($Auto) { 15 } else { 3 }
    for ($try = 1; $try -le $max; $try++) {
        $p = Start-Process -FilePath $msiexec -ArgumentList @('/x', $Code, $ui, '/norestart') -PassThru
        $null = $p.Handle   # PowerShell 5.1: senza handle in cache ExitCode puo' risultare vuoto
        if (-not (Wait-FMProcess $p $Auto)) { throw "disinstallazione ancora in corso dopo $FMAutoMinutes minuti: controllare a mano" }
        if ($p.ExitCode -ne 1618) { return $p.ExitCode }
        Write-Host 'Altra installazione in corso, attendo 20 secondi...'
        Start-Sleep -Seconds 20
    }
    return 1618
}

# Tipo di disinstallatore riconoscibile con certezza: solo per questi si conosce l'opzione silenziosa.
function Get-FMInstallerKind([string]$Exe) {
    if ([IO.Path]::GetFileName($Exe) -match '^unins\d{3}\.exe$' -and (Test-Path -LiteralPath ([IO.Path]::ChangeExtension($Exe, '.dat')) -PathType Leaf)) { return 'Inno' }
    $stream = $null
    try {
        $stream = New-Object IO.FileStream($Exe, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
        $buf = New-Object byte[] ([int][math]::Min(4MB, $stream.Length)); $n = 0
        while ($n -lt $buf.Length) { $k = $stream.Read($buf, $n, $buf.Length - $n); if ($k -le 0) { break }; $n += $k }
        if ([Text.Encoding]::ASCII.GetString($buf, 0, $n).Contains('NullsoftInst')) { return 'NSIS' }
    } catch { $null = $_ } finally { if ($stream) { $stream.Dispose() } }
    return ''
}

# Una sola volta per sessione, anche con piu' voci McAfee. Falso se lo strumento non e' disponibile.
$script:FMMcprEnd = ''
function Invoke-FMMcprOnce {
    if (-not $script:FMMcprEnd) {
        try { $script:FMMcprEnd = [string](Invoke-FMMcpr) }
        catch { Write-Warning "Strumento McAfee non disponibile: $($_.Exception.Message). Uso il disinstallatore di McAfee."; $script:FMMcprEnd = 'assente' }
    }
    return ($script:FMMcprEnd -ne 'assente')
}

function Test-FMMcAfee([object]$C) { return (@($C.EntryIds) -contains 'sec.mcafee-suite') }
function Test-FMWebAdvisor([object]$C) { return (@($C.EntryIds) -contains 'promo.mcafee-webadvisor' -and (Get-FMItemName $C) -match '(?i)(web|site)\s?advisor') }

# --- McAfee -------------------------------------------------------------------------------------------
# La suite ha driver di rete e protezioni proprie: strapparla a mano puo' lasciare il PC senza rete o senza avvio.
# Si usa quindi lo strumento ufficiale (MCPR), che chiede un codice a video e rifiuta l'uso silenzioso.
function Get-FMMcpr {
    $dir = Join-Path $env:windir ('Temp\FM_' + [guid]::NewGuid().ToString('N'))
    [void](New-Item -ItemType Directory -Path $dir)
    $exe = Join-Path $dir 'MCPR.exe'
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { $null = $_ }
    try {
        $web = New-Object Net.WebClient
        try { $web.DownloadFile($FMMcprUrl, $exe) } finally { $web.Dispose() }
        $sig = Get-AuthenticodeSignature -LiteralPath $exe
        if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch '(^|, )O="?McAfee, LLC"?(,|$)') { throw 'firma dello strumento McAfee non valida' }
        return $exe
    } catch { Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue; throw }
}

function Get-FMMcprProcess([string]$Name) { return @(Get-Process -Name $Name -ErrorAction SilentlyContinue) }

# Fine quando il motore di pulizia e' partito e poi si e' fermato per 20 secondi: la finestra puo' restare aperta.
# Restituisce 'finito', 'chiuso' (finestra chiusa prima di partire), 'nonpartito' (15 minuti) o 'tempo' (60 minuti).
function Wait-FMMcpr {
    $seen = $false; $idle = 0; $closed = 0
    for ($i = 1; $i -le 720; $i++) {
        Start-Sleep -Seconds 5
        $work = (Get-FMMcprProcess 'mccleanup').Count -gt 0
        $window = ((Get-FMMcprProcess 'McClnUI').Count + (Get-FMMcprProcess 'MCPR').Count) -gt 0
        if ($work) {
            if (-not $seen) { Write-Host '    Pulizia McAfee in corso: puo'' durare anche mezz''ora. Non premere Restart nella finestra McAfee.' -ForegroundColor Green }
            $seen = $true; $idle = 0; $closed = 0; continue
        }
        if ($seen) { $idle++; if ($idle -ge 4) { return 'finito' }; continue }
        if ($window) { $closed = 0 } else { $closed++; if ($closed -ge 6) { return 'chiuso' } }
        if ($i -ge 180) { return 'nonpartito' }
    }
    return 'tempo'
}

function Invoke-FMMcpr {
    Write-Host '    Scarico lo strumento ufficiale McAfee...'
    $exe = Get-FMMcpr
    try {
        Write-Host '    RESTA QUI UN MINUTO: nella finestra McAfee premi Next, accetta le condizioni e copia il codice.' -ForegroundColor Yellow
        Write-Host '    Appena parte la pulizia puoi andartene: al resto penso io.' -ForegroundColor Yellow
        [void](Start-Process -FilePath $exe -PassThru)
        $end = Wait-FMMcpr
        if ($end -eq 'finito') { Get-FMMcprProcess 'McClnUI' | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2 }
        return $end
    } finally { Remove-Item -LiteralPath (Split-Path $exe) -Recurse -Force -ErrorAction SilentlyContinue }
}

# Toglie la voce rimasta in Programmi e funzionalita' solo se il suo disinstallatore non esiste piu'.
function Remove-FMDeadKey([object]$D) {
    if (-not (Test-FMDesktopPresent $D)) { return }
    $parts = Split-FMCommandLine $D.UninstallString
    if ($parts -and -not (Test-Path -LiteralPath $parts[0] -PathType Leaf)) { Remove-Item -LiteralPath $D.KeyPath -Recurse -Force -ErrorAction SilentlyContinue }
}

function Remove-FMOnReboot([string]$Path) {
    if (-not ('FMDebloat.Files' -as [type])) { Add-Type -Namespace FMDebloat -Name Files -MemberDefinition '[DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] public static extern bool MoveFileEx(string a, IntPtr b, int c);' }
    return [FMDebloat.Files]::MoveFileEx($Path, [IntPtr]::Zero, 4)
}

function Get-FMWebAdvisorDirs {
    $list = New-Object 'System.Collections.Generic.List[string]'
    foreach ($root in @($env:ProgramW6432, $env:ProgramFiles, ${env:ProgramFiles(x86)})) {
        foreach ($n in @('WebAdvisor', 'SiteAdvisor')) { if ($root) { $p = Join-Path $root "McAfee\$n"; if (-not $list.Contains($p)) { $list.Add($p) } } }
    }
    return @($list | Where-Object { Test-Path -LiteralPath $_ -PathType Container })
}

# WebAdvisor non ha driver: quello che il suo disinstallatore lascia si puo' eliminare. Vero se serve un riavvio.
function Clear-FMWebAdvisor([object]$D) {
    $reboot = $false
    foreach ($dir in @(Get-FMWebAdvisorDirs)) {
        $prefix = $dir.TrimEnd('\', '/') + [IO.Path]::DirectorySeparatorChar
        foreach ($s in @(Get-CimInstance -ClassName Win32_Service | Where-Object { "$($_.PathName)".Trim('"').StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) })) {
            Stop-Service -Name $s.Name -Force -ErrorAction SilentlyContinue
            & (Join-Path $env:windir 'System32\sc.exe') delete $s.Name | Out-Null
        }
        Get-Process | Where-Object { $_.Path -and $_.Path.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) } | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 1
        Remove-Item -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue
        if (Test-Path -LiteralPath $dir) {
            # File in uso, per esempio dal browser: Windows li elimina al prossimo avvio, prima i file e poi le cartelle.
            $left = @(Get-ChildItem -LiteralPath $dir -Recurse -Force -ErrorAction SilentlyContinue)
            foreach ($f in @($left | Where-Object { -not $_.PSIsContainer }) + @($left | Where-Object { $_.PSIsContainer } | Sort-Object { $_.FullName.Length } -Descending)) { [void](Remove-FMOnReboot $f.FullName) }
            [void](Remove-FMOnReboot $dir); $reboot = $true
        }
    }
    # Estensioni che WebAdvisor impone a Chrome ed Edge.
    foreach ($base in @('HKLM:\SOFTWARE', 'HKLM:\SOFTWARE\WOW6432Node')) {
        foreach ($k in @('Google\Chrome\Extensions\fheoggkfdfchfphceeifdbepaooicaho', 'Microsoft\Edge\Extensions\fdhgeoginicibhagdmblfikbgbkahibd')) {
            if (Test-Path -LiteralPath "$base\$k") { Remove-Item -LiteralPath "$base\$k" -Recurse -Force -ErrorAction SilentlyContinue }
        }
    }
    if ($reboot) { if (Test-FMDesktopPresent $D) { Remove-Item -LiteralPath $D.KeyPath -Recurse -Force -ErrorAction SilentlyContinue } } else { Remove-FMDeadKey $D }
    return $reboot
}

# Comando senza finestre: la riga silenziosa del produttore, oppure l'opzione standard di Inno Setup, NSIS e WebAdvisor.
# Con $Window vero, se non c'e' altro modo, usa la finestra del produttore.
function Get-FMSilentCommand([object]$D, [bool]$Window = $false) {
    $quiet = [bool]$D.QuietUninstallString
    $parts = Split-FMCommandLine $(if ($quiet) { $D.QuietUninstallString } else { $D.UninstallString })
    if (-not $parts -and $quiet) { $quiet = $false; $parts = Split-FMCommandLine $D.UninstallString }
    if (-not $parts) { throw 'disinstallatore non utilizzabile in automatico' }
    $exe = $parts[0]; $a = "$($parts[1])"
    $bad = Test-FMExePath $exe $D
    if ($bad) { throw $bad }
    $sig = Get-AuthenticodeSignature -LiteralPath $exe
    if ($sig.Status -ne 'Valid') { throw "firma del disinstallatore non valida ($($sig.Status))" }
    $kind = Get-FMInstallerKind $exe
    if ($kind -eq 'Inno') { $a = '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' }
    elseif (-not $quiet -and $kind -eq 'NSIS') { $a = "$a /S".Trim() }
    elseif (-not $quiet -and $exe -match '(?i)\\McAfee\\(WebAdvisor|SiteAdvisor)\\uninstall(er)?\.exe$') { $a = '/s' }
    elseif (-not $quiet -and -not $Window) { throw 'il disinstallatore richiede la sua finestra' }
    return [pscustomobject]@{ Exe = $exe; Arguments = $a }
}

# Alcuni disinstallatori finiscono in un processo separato: attende fino a un minuto che la voce sparisca.
function Wait-FMDesktopGone([object]$D) {
    for ($i = 0; $i -lt 30; $i++) { if (-not (Test-FMDesktopPresent $D)) { return $true }; Start-Sleep -Seconds 2 }
    return (-not (Test-FMDesktopPresent $D))
}

function Invoke-FMRemoval([object]$C, [System.Collections.Generic.List[object]]$Results, [bool]$Auto = $false) {
    $state = [pscustomobject]@{ Name = $C.Label; Kind = $C.Kind; Outcome = ''; Note = ''; Reboot = $false; Stop = $false; Candidate = $C }
    try {
        if ($C.Kind -eq 'AppX') {
            $g = $C.Data; $errs = New-Object 'System.Collections.Generic.List[string]'
            foreach ($p in $g.Installed) {
                try { Remove-AppxPackage -Package $p.PackageFullName -AllUsers -ErrorAction Stop }
                catch {
                    try { Remove-AppxPackage -Package $p.PackageFullName -ErrorAction Stop } catch { $errs.Add($_.Exception.Message) }
                }
            }
            foreach ($p in $g.Provisioned) {
                try { Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null } catch { $errs.Add($_.Exception.Message) }
            }
            $left = @(Get-AppxPackage -AllUsers -Name $g.Name -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq $g.Name })
            $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $g.Name })
            if ($left.Count -eq 0 -and $prov.Count -eq 0) { $state.Outcome = 'Rimosso' }
            else { $state.Outcome = 'Ancora presente'; $state.Note = "pacchetti=$($left.Count) provisioning=$($prov.Count) $($errs -join ' | ')".Trim() }
        } else {
            $d = $C.Data
            $now = $null; try { $now = Get-ItemProperty -LiteralPath $d.KeyPath -ErrorAction Stop } catch { }
            if (-not $now) { $state.Outcome = 'Rimosso'; $state.Note = 'gia'' rimosso (es. insieme a un altro componente)'; $Results.Add($state); return $state }
            if ("$([string]$now.DisplayName)".Trim() -ne $d.Name -or "$([string]$now.UninstallString)".Trim() -ne $d.UninstallString) { throw 'voce modificata dopo la scansione' }
            $code = Get-FMMsiCode $d
            if ($code) {
                $exit = Invoke-FMMsi $C $code $Auto
                $state.Note = "msiexec codice $exit"
                if ($exit -in @(3010, 1641)) { $state.Reboot = $true }
                if ($exit -eq 1641) { $state.Stop = $true }
            } elseif ($Auto -and (Test-FMWebAdvisor $C)) {
                try {
                    $cmd = Get-FMSilentCommand $d
                    $p = Start-Process -FilePath $cmd.Exe -ArgumentList $cmd.Arguments -PassThru
                    $null = $p.Handle
                    if (Wait-FMProcess $p $true) { [void](Wait-FMDesktopGone $d) } else { $p.Kill() }
                } catch { $null = $_ }
                if (Clear-FMWebAdvisor $d) { $state.Reboot = $true; $state.Note = 'ultimi file eliminati al riavvio' }
            } elseif ($Auto -and (Test-FMMcAfee $C) -and (Invoke-FMMcprOnce)) {
                $state.Reboot = $true
                Remove-FMDeadKey $d
                if (Test-FMDesktopPresent $d) { $state.Note = "strumento McAfee: $script:FMMcprEnd; riavviare e rilanciare il Debloat" }
            } elseif ($Auto) {
                $av = Test-FMAutoAv $C 1
                $cmd = Get-FMSilentCommand $d $av
                if ($av) { $state.Reboot = $true; Write-Host '    Se si apre una finestra, conferma la rimozione: poi puoi andartene.' -ForegroundColor Yellow }
                $opts = @{ FilePath = $cmd.Exe; PassThru = $true }
                if ($cmd.Arguments) { $opts.ArgumentList = $cmd.Arguments }
                $p = Start-Process @opts
                $null = $p.Handle
                if (-not (Wait-FMProcess $p $true)) { throw "disinstallatore ancora aperto dopo $FMAutoMinutes minuti: completarlo a mano" }
                $state.Note = "codice $($p.ExitCode)"
                if ($p.ExitCode -in @(3010, 1641)) { $state.Reboot = $true }
                if ($p.ExitCode -eq 1641) { $state.Stop = $true }
            } else {
                $line = if ($d.QuietUninstallString) { $d.QuietUninstallString } else { $d.UninstallString }
                if (-not $line) { throw 'nessun disinstallatore registrato: rimuovere da Impostazioni > App' }
                $parts = Split-FMCommandLine $line
                if (-not $parts -and $d.QuietUninstallString -and $d.UninstallString) { $line = $d.UninstallString; $parts = Split-FMCommandLine $line }
                if (-not $parts) { throw "riga di disinstallazione non gestita ($line): rimuovere da Impostazioni > App" }
                $exe = $parts[0]; $exeArgs = $parts[1]
                $bad = Test-FMExePath $exe $d
                if ($bad) { throw "$bad ($exe): rimuovere da Impostazioni > App" }
                $sig = Get-AuthenticodeSignature -LiteralPath $exe
                if ($sig.Status -ne 'Valid') {
                    Write-Warning "Firma del disinstallatore non valida ($($sig.Status)): $exe"
                    if (-not (Read-FMYesNo 'Avviarlo comunque? Premi S o N:')) { $state.Outcome = 'Saltato'; $state.Note = 'firma non valida'; $Results.Add($state); return $state }
                }
                if ($line -eq $d.UninstallString -and -not $d.QuietUninstallString) { Write-Host 'Si apre il disinstallatore del produttore: completare la procedura nella sua finestra.' -ForegroundColor Yellow }
                # Attende solo il disinstallatore, non eventuali processi figli (es. browser con sondaggio).
                $opts = @{ FilePath = $exe; PassThru = $true }
                if ($exeArgs) { $opts.ArgumentList = $exeArgs }
                $p = Start-Process @opts
                $null = $p.Handle
                $p.WaitForExit()
                $state.Note = "codice $($p.ExitCode)"
                if ($p.ExitCode -in @(3010, 1641)) { $state.Reboot = $true }
                if ($p.ExitCode -eq 1641) { $state.Stop = $true }
            }
            if ($Auto) { [void](Wait-FMDesktopGone $d) } else { Start-Sleep -Seconds 2 }
            if (Test-FMDesktopPresent $d) { $state.Outcome = 'Ancora presente'; $state.Note += ' (puo'' completarsi dopo il riavvio o richiedere la finestra del disinstallatore)' }
            else { $state.Outcome = 'Rimosso' }
        }
    } catch {
        $state.Outcome = 'Errore'; $state.Note = $_.Exception.Message
    }
    $Results.Add($state)
    return $state
}

# Verifica amministratore, Windows PowerShell 5.1 e processo a 64 bit (rilancia se necessario).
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

# --- Modo automatico ---------------------------------------------------------------------------------
$FMModes = @{ 1 = 'PC nuovo'; 2 = 'PC del cliente'; 3 = 'Scelto dal tecnico' }

function Test-FMAutoAv([object]$C, [int]$Mode) {
    if ($C.Category -ne 'security_trial' -or -not @($C.EntryIds).Count) { return $false }
    foreach ($id in @($C.EntryIds)) { if (@($FMAutoAv[[string]$id]) -notcontains $Mode) { return $false } }
    return $true
}

# PC nuovo: tutte le voci consigliate. PC del cliente: solo quelle consigliate e senza avvertenze. Piu' gli antivirus di $FMAutoAv.
function Select-FMAuto([object[]]$Items, [int]$Mode) {
    return @($Items | Where-Object { (Test-FMAutoAv $_ $Mode) -or ($_.Recommended -and @('promotion', 'optional_app') -contains $_.Category -and ($Mode -eq 1 -or -not $_.Warning)) })
}

function Get-FMItemName([object]$C) {
    if ($C.Kind -eq 'Desktop' -and $C.Data.Name) { return [string]$C.Data.Name }
    return [string]$C.Label
}

# Un clic nella finestra seleziona il testo e blocca lo script (QuickEdit): tolto durante il lavoro e poi rimesso.
# Restituisce la modalita' precedente; -1 = non modificata.
$script:FMConsole = [int64]-1
function Set-FMConsole([int64]$Mode) {
    try {
        if (-not ('FMDebloat.Con' -as [type])) { Add-Type -Namespace FMDebloat -Name Con -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n); [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m); [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);' }
        $h = [FMDebloat.Con]::GetStdHandle(-10)
        if ($Mode -ge 0) { [void][FMDebloat.Con]::SetConsoleMode($h, [uint32]($Mode -bor 0x80)); return [int64]-1 }
        $old = [uint32]0
        if (-not [FMDebloat.Con]::GetConsoleMode($h, [ref]$old)) { return [int64]-1 }
        if ([FMDebloat.Con]::SetConsoleMode($h, [uint32](([int64]$old -band (-bnot [int64]0x40)) -bor 0x80))) { return [int64]$old }
    } catch { $null = $_ }
    return [int64]-1
}

function Set-FMAwake {
    try {
        if (-not ('FMDebloat.Power' -as [type])) { Add-Type -Namespace FMDebloat -Name Power -MemberDefinition '[DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint esFlags);' }
        [void][FMDebloat.Power]::SetThreadExecutionState([uint32]2147483649)
    } catch { $null = $_ }
    $script:FMConsole = Set-FMConsole -1
}
# Tolto l'antivirus, Microsoft Defender si riattiva da solo: a volte solo dopo il riavvio.
function Get-FMDefender {
    try { $m = Get-MpComputerStatus -ErrorAction Stop; if ($m.AntivirusEnabled -and $m.RealTimeProtectionEnabled) { return 'Microsoft Defender attivo' } } catch { $null = $_ }
    return 'Da controllare dopo il riavvio'
}
function Clear-FMAwake {
    try { [void][FMDebloat.Power]::SetThreadExecutionState([uint32]2147483648) } catch { $null = $_ }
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

function Get-FMReportHtml([object]$Run) {
    $e = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) }
    $ok = @($Run.Results | Where-Object { $_.Outcome -eq 'Rimosso' })
    $ko = @($Run.Results | Where-Object { $_.Outcome -ne 'Rimosso' })
    $sb = New-Object Text.StringBuilder
    $add = { param($t) [void]$sb.Append($t) }
    $table = { param($title, $h1, $h2, $rows)
        if (@($rows).Count) {
            & $add "<h2>$title</h2><table><tr><th>$h1</th><th>$h2</th></tr>"
            foreach ($x in @($rows)) { & $add ('<tr><td>' + (& $e $x[0]) + '</td><td>' + (& $e $x[1]) + '</td></tr>') }
            & $add '</table>'
        }
    }
    & $add ('<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Debloat ' + (& $e $Run.Computer) + '</title><style>')
    & $add 'body{font:16px/1.5 "Segoe UI",Arial,sans-serif;color:#1d2329;background:#eef1f3;margin:0}main{max-width:820px;margin:24px auto;background:#fff;padding:32px 40px}h1{margin:0;font-size:28px}h2{font-size:19px;margin:30px 0 8px}.sub{color:#56616b;margin:4px 0 0}table{border-collapse:collapse;width:100%}td,th{text-align:left;padding:9px 8px;border-bottom:1px solid #dde2e6;vertical-align:top;overflow-wrap:anywhere}th{color:#56616b;font-weight:600}.b{font-weight:600}.ok{color:#17703a}.warn{color:#935800}.fail{color:#b3261e}li{margin:6px 0}footer{margin-top:30px;color:#56616b;font-size:13px}@media(max-width:600px){main{margin:0;padding:20px 16px}}@media print{body{background:#fff}main{margin:0;padding:0;max-width:none}tr,li{break-inside:avoid}}'
    & $add ('</style></head><body><main><h1>Rimozione dei programmi superflui</h1><p class="sub">' + (& $e "$($Run.Computer) - $($Run.Model) - Windows $($Run.Os)") + '<br>' + (& $e $Run.Started.ToString('dd/MM/yyyy HH:mm')) + '</p>')
    if ($Run.Status -eq 'incorso') { & $add '<p class="b fail">Rimozione non terminata: rilanciare il Debloat.</p>' }
    elseif ($Run.Status -eq 'riavvio') { & $add '<p class="b fail">Interrotto da un riavvio richiesto da un disinstallatore: rilanciare il Debloat.</p>' }
    elseif ($ko.Count) { & $add '<p class="b warn">Completato, ma alcuni programmi sono da togliere a mano.</p>' }
    else { & $add '<p class="b ok">Completato.</p>' }
    & $add ('<table><tr><td>Rimossi</td><td class="b">' + $ok.Count + ' su ' + $Run.Planned + '</td></tr><tr><td>Modo</td><td>' + (& $e $FMModes[$Run.Mode]) + '</td></tr><tr><td>Riavvio</td><td>' + $(if ($Run.Reboot) { 'Necessario' } else { 'Non richiesto' }) + '</td></tr>' + $(if ($Run.Ads) { '<tr><td>Pubblicità e app automatiche di Windows</td><td>Spente</td></tr>' }) + $(if ($Run.Defender) { '<tr><td>Protezione antivirus</td><td>' + (& $e $Run.Defender) + '</td></tr>' }) + '</table>')
    & $table 'Da togliere a mano' 'Programma' 'Motivo' @($ko | ForEach-Object { , @($_.Name, $(if ($_.Note) { $_.Note } else { $_.Outcome })) })
    & $table 'Lasciati: da valutare' 'Programma' 'Motivo' @($Run.Left | ForEach-Object { , @((Get-FMItemName $_), $(if ($_.Warning) { $_.Warning } else { "$($FMCategories[$_.Category]): decide il tecnico." })) })
    & $table 'Rimossi' 'Programma' 'Tipo' @($ok | ForEach-Object { , @($_.Name, $(if ($_.Kind -eq 'AppX') { 'App' } else { 'Programma' })) })
    if (@($Run.Unknown).Count) {
        & $add '<h2>Software del produttore non classificato</h2><ul>'
        foreach ($x in $Run.Unknown) { & $add ('<li>' + (& $e $x) + '</li>') }
        & $add '</ul>'
    }
    & $add ('<footer>Ferrum Machina, Debloat Modern ' + $FMVersion + ', BloatDB ' + (& $e $Run.Database) + '</footer></main></body></html>')
    return $sb.ToString()
}

# Desktop pubblico: visibile a tutti gli utenti del PC. Riscritto dopo ogni rimozione, cosi' resta anche se il lavoro si interrompe.
function Save-FMReport([object]$Run) {
    try {
        $name = 'FM_Debloat_{0}_{1}.html' -f ($Run.Computer -replace '[^A-Za-z0-9_-]', '_'), $Run.Started.ToString('yyyyMMdd_HHmmss')
        $file = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) $name
        [IO.File]::WriteAllText($file, (Get-FMReportHtml $Run), (New-Object Text.UTF8Encoding($true)))
        return $file
    } catch { Write-Warning "Report non salvato: $($_.Exception.Message)"; return '' }
}

function Show-FMPlan([object[]]$Items) {
    $new = @(Select-FMAuto $Items 1); $safe = @(Select-FMAuto $Items 2)
    if ($new.Count) {
        Write-Host "`nDA TOGLIERE:" -ForegroundColor Cyan
        foreach ($c in $new) {
            if (Test-FMAutoAv $c 2) { Write-Host (' ! {0}' -f (Get-FMItemName $c)) -ForegroundColor Red }
            elseif ($safe -notcontains $c) { Write-Host (' ? {0}' -f (Get-FMItemName $c)) -ForegroundColor Yellow } else { Write-Host (' - {0}' -f (Get-FMItemName $c)) -ForegroundColor Green }
        }
        if ($new.Count -gt $safe.Count) { Write-Host ' ? = potrebbe servire al cliente: si toglie solo sui PC nuovi' -ForegroundColor Yellow }
        if (@($new | Where-Object { Test-FMAutoAv $_ 2 }).Count) { Write-Host ' ! = McAfee: si toglie sempre, anche se il cliente lo paga' -ForegroundColor Red }
    }
    $rest = $Items.Count - $new.Count
    if ($rest) { Write-Host "`nAltri $rest programmi riconosciuti restano: finiscono nel report." }
}

# Una sola domanda, a tasto singolo: 1 o 2 fanno partire subito la rimozione.
function Read-FMMode([object[]]$Items) {
    Write-Host ''
    Write-Host ('1 = PC NUOVO        toglie {0}' -f @(Select-FMAuto $Items 1).Count) -ForegroundColor Green
    Write-Host ('2 = PC DEL CLIENTE  toglie {0}' -f @(Select-FMAuto $Items 2).Count) -ForegroundColor Green
    Write-Host '3 = Scelgo io       elenco completo'
    Write-Host 'Q = Esci senza modifiche'
    Clear-FMKeys
    Write-Host 'Premi 1, 2, 3 o Q (1 e 2 partono subito): ' -NoNewline
    while ($true) {
        try { $a = Read-FMKey } catch { $a = "$(Read-Host)".Trim() }
        if ($a -match '^[123qQ]$') { Write-Host $a; return $a.ToUpperInvariant() }
    }
}

# Windows installa da solo app promozionali e mostra pubblicita' in Start e Impostazioni: si spegne per chi usa il PC,
# altrimenti il bloatware torna. Sono gli stessi interruttori di Impostazioni, l'utente puo' riaccenderli.
$FMAds = @(
    @('ContentDeliveryManager', 'SilentInstalledAppsEnabled', 0), @('ContentDeliveryManager', 'SystemPaneSuggestionsEnabled', 0), @('ContentDeliveryManager', 'SoftLandingEnabled', 0)
    @('ContentDeliveryManager', 'SubscribedContent-310093Enabled', 0), @('ContentDeliveryManager', 'SubscribedContent-338388Enabled', 0), @('ContentDeliveryManager', 'SubscribedContent-338389Enabled', 0)
    @('ContentDeliveryManager', 'SubscribedContent-338393Enabled', 0), @('ContentDeliveryManager', 'SubscribedContent-353694Enabled', 0), @('ContentDeliveryManager', 'SubscribedContent-353696Enabled', 0)
    @('Explorer\Advanced', 'Start_IrisRecommendations', 0), @('Explorer\Advanced', 'ShowSyncProviderNotifications', 0), @('UserProfileEngagement', 'ScoobeSystemSettingEnabled', 0)
)
function Disable-FMAds {
    $ok = $false
    foreach ($h in @(Get-ChildItem -Path 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match $FMSidRe })) {
        $base = "Registry::HKEY_USERS\$($h.PSChildName)\Software\Microsoft\Windows\CurrentVersion"
        foreach ($x in $FMAds) {
            try {
                if (-not (Test-Path -LiteralPath "$base\$($x[0])")) { New-Item -Path "$base\$($x[0])" -Force -ErrorAction Stop | Out-Null }
                New-ItemProperty -LiteralPath "$base\$($x[0])" -Name $x[1] -PropertyType DWord -Value $x[2] -Force -ErrorAction Stop | Out-Null
                $ok = $true
            } catch { $null = $_ }
        }
    }
    return $ok
}

function New-FMRun([object]$Sys, [object]$Found, [string]$Database, [int]$Mode, [int]$Planned, [object]$Results, [object[]]$Left) {
    return [pscustomobject]@{
        Computer = [string]$env:COMPUTERNAME; Model = "$($Sys.RawManufacturer) $(@($Sys.Models)[0])".Trim(); Os = "$($Sys.Os) build $($Sys.Build)"
        Started = (Get-Date); Mode = $Mode; Status = 'incorso'; Reboot = $false; Planned = $Planned
        Results = $Results; Left = @($Left); Unknown = @($Found.Unknown); Database = $Database; Defender = ''; Ads = $false
    }
}

function Start-FMAuto([object[]]$Items, [int]$Mode, [object]$Sys, [object]$Found, [string]$Database, [bool]$Ads = $true) {
    $plan = @(Select-FMAuto $Items $Mode)
    # Prima gli antivirus: possono chiedere una conferma e il tecnico e' ancora davanti al PC.
    $av = @($plan | Where-Object { $_.Kind -ne 'AppX' -and (Test-FMAutoAv $_ $Mode) })
    $rest = @($plan | Where-Object { $av -notcontains $_ })
    $plan = $av + @($rest | Where-Object { $_.Kind -eq 'AppX' }) + @($rest | Where-Object { $_.Kind -ne 'AppX' } | Sort-Object Rank)
    $script:FMMcprEnd = ''
    $results = New-Object 'System.Collections.Generic.List[object]'
    $run = New-FMRun $Sys $Found $Database $Mode $plan.Count $results @($Items | Where-Object { $plan -notcontains $_ })
    if ($Ads) { $run.Ads = Disable-FMAds }
    if ($plan.Count) {
        if ($av.Count) { Write-Host "`nPrima l'antivirus: segui le istruzioni qui sotto." -ForegroundColor Yellow }
        else { Write-Host "`nLavoro da solo: si puo' lasciare il PC." -ForegroundColor Green }
        Set-FMAwake
        try {
            # Nessun punto di ripristino in automatico: puo' durare ore. Resta facoltativo in "Scelgo io".
            $cp = Set-FMNoCheckpoint
            $n = 0
            foreach ($c in $plan) {
                if ($av.Count -and $n -eq $av.Count) { Write-Host "`nAntivirus finito, da qui lavoro da solo: si puo' lasciare il PC." -ForegroundColor Green }
                $n++
                Write-Host ('[{0}/{1}] {2}' -f $n, $plan.Count, (Get-FMItemName $c)) -ForegroundColor Cyan
                $s = Invoke-FMRemoval $c $results $true
                $s.Name = Get-FMItemName $c
                if ($s.Outcome -ne 'Rimosso') { Write-Host "    $($s.Outcome): $($s.Note)" -ForegroundColor Yellow }
                if ($s.Reboot) { $run.Reboot = $true }
                [void](Save-FMReport $run)
                if ($s.Stop) { $run.Status = 'riavvio'; break }
            }
            # Ultimo controllo: qualche disinstallatore finisce in ritardo.
            foreach ($s in @($results | Where-Object { $_.Outcome -ne 'Rimosso' -and $_.Kind -eq 'Desktop' })) {
                if (-not (Test-FMDesktopPresent $s.Candidate.Data)) { $s.Outcome = 'Rimosso'; $s.Note = '' }
            }
            if ($av.Count) { $run.Defender = Get-FMDefender }
        } finally { Reset-FMCheckpoint $cp; Clear-FMAwake }
    }
    if ($run.Status -eq 'incorso') { $run.Status = 'finito' }
    $file = Save-FMReport $run
    $ko = @($results | Where-Object { $_.Outcome -ne 'Rimosso' })
    Write-Host "`n========== FINITO ==========" -ForegroundColor Cyan
    Write-Host ('Rimossi: {0} su {1}' -f ($results.Count - $ko.Count), $plan.Count) -ForegroundColor Green
    if ($run.Ads) { Write-Host 'Pubblicita'' e app automatiche di Windows: spente' }
    if ($ko.Count) { Write-Host 'Da togliere a mano:' -ForegroundColor Yellow; foreach ($s in $ko) { Write-Host " - $($s.Name): $($s.Note)" -ForegroundColor Yellow } }
    if ($run.Left.Count) { Write-Host "Lasciati, da valutare: $($run.Left.Count) (vedi report)" }
    if ($run.Status -eq 'riavvio') { Write-Warning 'Un disinstallatore riavvia il PC: poi rilanciare il Debloat.' }
    elseif ($run.Reboot) { Write-Warning 'Serve un riavvio per completare.' }
    if ($run.Defender) { Write-Host "Protezione antivirus: $($run.Defender)" }
    if ($file) { Write-Host "Report: $file" }
}

# Update Manager riavvia il PC da solo: finche' lavora non si comincia altro.
function Test-FMUpdating {
    if (-not (Test-Path -LiteralPath (Join-Path $env:ProgramData 'FerrumMachina\UpdateManager\motore.ps1'))) { return $false }
    try { return [bool](Get-ScheduledTask -TaskName 'FerrumMachina Update Manager' -ErrorAction Stop) } catch { return $false }
}

function Invoke-FMDebloat {
    if (-not (Test-FMHost)) { return }
    if (Test-FMUpdating) { Write-Warning 'Update Manager sta ancora lavorando e puo'' riavviare il PC: aspettare che finisca, poi rilanciare. Per vedere a che punto e'', aprire Update Manager.'; return }
    Start-FMSession
}

function Start-FMSession {
    Write-Host "`nFERRUM MACHINA - DEBLOAT MODERN $FMVersion" -ForegroundColor Cyan
    Write-Host 'Mostra solo software riconosciuto da BloatDB. Nessun dato del PC viene inviato.'
    $sys = Get-FMSystem
    if (-not $sys.Os) { Write-Warning "Sistema non supportato: $($sys.Caption). Usare il Debloat per Windows 7."; return }
    $mfrLabel = if ($sys.Manufacturer) { $sys.Manufacturer } else { 'non identificato' }
    Write-Host ("PC: {0} ({1}) - famiglia '{2}' - modello '{3}' - Windows {4} build {5}" -f $mfrLabel, $sys.RawManufacturer.Trim(), $sys.Family, ($sys.Models -join ' / '), $sys.Os, $sys.Build)
    Write-Host 'Caricamento database...'
    $dbInfo = Get-FMDatabase
    foreach ($n in $dbInfo.Notes) { Write-Host $n -ForegroundColor DarkYellow }
    if (-not $dbInfo.Db) { Write-Warning 'Nessun database valido: nessuna rimozione possibile.'; return }
    Write-Host "Database: $($dbInfo.Source), $(@($dbInfo.Db.entries).Count) voci."
    $warnings = New-Object 'System.Collections.Generic.List[string]'
    Write-Host 'Scansione programmi e app...'
    $desktop = Get-FMDesktopInventory $warnings
    $appx = Get-FMAppxInventory $warnings
    foreach ($w in $warnings) { Write-Warning $w }
    $r = Get-FMCandidates @($dbInfo.Db.entries) $sys $desktop $appx
    $items = @($r.Candidates)
    Write-Host ("Programmi: {0}, app: {1}. Voci applicabili a questo PC: {2}. Riconosciuti: {3}. Protetti: {4}." -f $desktop.Count, $appx.Count, $r.Applicable, $items.Count, $r.Protected.Count)
    if ($items.Count -eq 0) {
        Write-Host 'Nessun bloatware riconosciuto su questo PC.' -ForegroundColor Green
        Start-FMAuto @() 1 $sys $r ([string]$dbInfo.Db.version) (Read-FMYesNo 'Spengo pubblicita'' e app automatiche di Windows? Premi S o N:')
        if ($r.Unknown.Count) { Write-Host "`nSoftware del produttore non classificato (solo informativo):"; $r.Unknown | ForEach-Object { Write-Host " - $_" } }
        return
    }
    Show-FMPlan $items
    $mode = Read-FMMode $items
    if ($mode -eq 'Q') { Write-Host 'Annullato: nessuna modifica.'; return }
    if ($mode -ne '3') { Start-FMAuto $items ([int]$mode) $sys $r ([string]$dbInfo.Db.version); return }
    while ($true) {
        Show-FMList $items
        $sel = @($items | Where-Object Selected).Count
        Write-Host "`nSelezionati: $sel su $($items.Count).  (!) = leggere l'avvertenza con D" -ForegroundColor Cyan
        Write-Host 'Numeri o intervalli (es. 1,4,7-9) = cambia selezione | P = solo consigliati | T = tutti | N = nessuno'
        Write-Host 'D numero = dettagli | U = non classificati | V = protetti | A = avanti | Q = esci senza modifiche'
        Clear-FMKeys
        $ans = "$(Read-Host 'Scelta')".Trim()
        if ($ans -match '^[Qq]$') { Write-Host 'Annullato: nessuna modifica.'; return }
        if ($ans -match '^[Aa]$') { break }
        if ($ans -match '^[Pp]$') { foreach ($c in $items) { $c.Selected = $c.Recommended }; continue }
        if ($ans -match '^[Tt]$') { foreach ($c in $items) { $c.Selected = $true }; continue }
        if ($ans -match '^[Nn]$') { foreach ($c in $items) { $c.Selected = $false }; continue }
        if ($ans -match '^[Vv]$') { if ($r.Protected.Count) { $r.Protected | ForEach-Object { Write-Host " - $_" } } else { Write-Host 'Nessun elemento protetto riconosciuto.' }; [void](Read-Host 'Invio per continuare'); continue }
        if ($ans -match '^[Uu]$') { if ($r.Unknown.Count) { Write-Host 'Software del produttore non presente in BloatDB (non rimovibile da qui):'; $r.Unknown | ForEach-Object { Write-Host " - $_" } } else { Write-Host 'Nessuno.' }; [void](Read-Host 'Invio per continuare'); continue }
        if ($ans -match '^[Dd]\s*(\d+)$') { $i = [int]$Matches[1]; if ($i -ge 1 -and $i -le $items.Count) { Show-FMDetail $items[$i - 1]; [void](Read-Host 'Invio per continuare') } else { Write-Warning 'Numero fuori elenco.' }; continue }
        $idx = ConvertFrom-FMSelection $ans $items.Count
        if ($null -eq $idx) { Write-Warning 'Scelta non valida.'; continue }
        foreach ($i in $idx) { $items[$i].Selected = -not $items[$i].Selected }
    }
    $selected = @($items | Where-Object Selected)
    if ($selected.Count -eq 0) { Write-Host 'Nessuna rimozione selezionata.'; return }
    Write-Host "`nVERRANNO RIMOSSI:" -ForegroundColor Yellow
    foreach ($c in $selected) {
        Write-Host (" - {0} [{1}]" -f $c.Label, $FMCategories[$c.Category])
        if ($c.Warning) { Write-Host ("     ! {0}" -f $c.Warning) -ForegroundColor Yellow }
    }
    Write-Host 'Le app AppX vengono rimosse per tutti gli utenti. Alcuni programmi aprono il proprio disinstallatore.'
    if (-not (Read-FMYesNo 'Sei sicuro? Premi S o N:')) { Write-Host 'Annullato: nessuna modifica.'; return }
    if (Read-FMYesNo 'Crea punto di ripristino? Premi S o N:') {
        Write-Host 'Creazione punto di ripristino...'
        if (New-FMRestorePoint) { Write-Host 'Punto di ripristino creato.' -ForegroundColor Green }
        elseif (-not (Read-FMYesNo 'Continuare senza punto di ripristino? Premi S o N:')) { Write-Host 'Annullato: nessuna modifica.'; return }
    }
    $results = New-Object 'System.Collections.Generic.List[object]'
    $ordered = @($selected | Where-Object { $_.Kind -eq 'AppX' }) + @($selected | Where-Object { $_.Kind -ne 'AppX' } | Sort-Object Rank)
    $n = 0; $stop = $false
    foreach ($c in $ordered) {
        $n++
        Write-Host ("`n[{0}/{1}] {2}" -f $n, $ordered.Count, $c.Label) -ForegroundColor Cyan
        $s = Invoke-FMRemoval $c $results
        $color = if ($s.Outcome -eq 'Rimosso') { 'Green' } elseif ($s.Outcome -eq 'Errore') { 'Red' } else { 'Yellow' }
        Write-Host ("    {0} {1}" -f $s.Outcome, $s.Note) -ForegroundColor $color
        if ($s.Stop) { Write-Warning 'Il disinstallatore ha avviato il riavvio: interrompo. Rilanciare dopo il riavvio.'; $stop = $true; break }
    }
    $pending = @($results | Where-Object { $_.Outcome -eq 'Ancora presente' -and $_.Kind -eq 'Desktop' })
    if ($pending.Count -and -not $stop) {
        Write-Host "`n$($pending.Count) programmi risultano ancora presenti: alcuni disinstallatori continuano in una finestra separata." -ForegroundColor Yellow
        [void](Read-Host 'Completare eventuali finestre di disinstallazione aperte, poi premere Invio per ricontrollare')
        foreach ($s in $pending) {
            if (-not (Test-FMDesktopPresent $s.Candidate.Data)) { $s.Outcome = 'Rimosso'; $s.Note = 'completato dopo il ricontrollo' }
        }
    }
    Write-Host "`n========== RIEPILOGO ==========" -ForegroundColor Cyan
    foreach ($s in $results) {
        $color = if ($s.Outcome -eq 'Rimosso') { 'Green' } elseif ($s.Outcome -eq 'Errore') { 'Red' } else { 'Yellow' }
        Write-Host ("{0,-16} {1} {2}" -f $s.Outcome, $s.Name, $s.Note) -ForegroundColor $color
    }
    $ok = @($results | Where-Object { $_.Outcome -eq 'Rimosso' }).Count
    Write-Host ("Rimossi {0} su {1}." -f $ok, $results.Count)
    $run = New-FMRun $sys $r ([string]$dbInfo.Db.version) 3 $ordered.Count $results @($items | Where-Object { $selected -notcontains $_ })
    $run.Status = if ($stop) { 'riavvio' } else { 'finito' }
    $run.Reboot = [bool]@($results | Where-Object { $_.Reboot }).Count
    $file = Save-FMReport $run
    if ($file) { Write-Host "Report: $file" }
    if ($stop -or @($results | Where-Object { $_.Reboot -or $_.Outcome -eq 'Ancora presente' }).Count) { Write-Warning 'Riavviare il PC e, se restano voci, rilanciare il Debloat.' }
    Write-Host 'Per i programmi rimasti che partono con Windows usare FM Controllo avvio (Ottimizzazione).'
}

Invoke-FMDebloat
