# FM Controllo avvio 1.1 - Windows PowerShell 5.1 - Windows 10/11
# Elenca i programmi che partono con Windows e li confronta con StartupDB: da spegnere o da lasciare.
# Spegne solo cio' che il tecnico conferma, con gli stessi interruttori di Gestione attivita' (reversibile).
# Nessun dato viene inviato: il database pubblico viene solo scaricato (facoltativo).
$ErrorActionPreference = 'Stop'
$FMVersion = '1.1.0'
$FMDbUrl = 'https://raw.githubusercontent.com/bubbosvilup/Ferrum_Machina_AIO/main/StartupDB/database.json'
$FMDbMaxBytes = 4194304
$FMEmbeddedDb = '__FM_EMBEDDED_DB__'

$FMCategories = @{
    'browser' = 'Browser'; 'communication' = 'Comunicazione'; 'cloud' = 'Cloud e sincronizzazione'
    'media' = 'Multimedia'; 'gaming' = 'Giochi'; 'peripheral' = 'Periferiche'; 'hardware' = 'Driver e hardware'
    'oem' = 'Utility del produttore'; 'security' = 'Sicurezza'; 'updater' = 'Aggiornamenti'
    'utility' = 'Utilita'''; 'pup' = 'Software indesiderato'; 'windows' = 'Componenti di Windows'
}
$FMGroups = @('safe', 'keep', 'unknown')
$FMGroupLabels = @{ 'safe' = 'DA SPEGNERE (sicuro)'; 'keep' = 'DA LASCIARE'; 'unknown' = 'NON CLASSIFICATI (decide il tecnico)' }
# Interpreti e launcher: il programma vero e' negli argomenti, quindi non sono protetti come componenti di Windows.
$FMLaunchers = @('cmd.exe', 'powershell.exe', 'pwsh.exe', 'rundll32.exe', 'wscript.exe', 'cscript.exe', 'mshta.exe', 'explorer.exe', 'regsvr32.exe', 'conhost.exe', 'msiexec.exe', 'javaw.exe', 'java.exe', 'schtasks.exe', 'reg.exe')
$FMGenericExe = @('update.exe', 'updater.exe', 'launcher.exe', 'setup.exe', 'helper.exe', 'service.exe', 'agent.exe', 'tray.exe', 'client.exe', 'app.exe', 'main.exe', 'monitor.exe', 'start.exe', 'run.exe', 'host.exe', 'installer.exe', 'uninstall.exe', 'pcmanager.exe', 'ui.exe')
$FMCategoryKeys = @('browser', 'communication', 'cloud', 'media', 'gaming', 'peripheral', 'hardware', 'oem', 'security', 'updater', 'utility', 'pup', 'windows')
$FMApprovedRoot = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved'
$FMAppModelRoot = 'Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\SystemAppData'

function Test-FMStr([object]$Value, [int]$Min, [int]$Max) {
    return ($Value -is [string]) -and $Value.Length -ge $Min -and $Value.Length -le $Max
}

function Test-FMStrArray([object]$Value, [int]$Min) {
    if ($null -eq $Value) { return $false }
    if ($Value -isnot [array] -and $Value -isnot [System.Collections.IList]) { return $false }
    $items = @($Value)
    if ($items.Count -gt 64) { return $false }
    $seen = @{}
    foreach ($s in $items) {
        if (-not (Test-FMStr $s $Min 256)) { return $false }
        if ($s -ne $s.Trim() -or $s -match '[\*\?\r\n\t]') { return $false }
        $k = $s.ToLowerInvariant()
        if ($seen.ContainsKey($k)) { return $false }
        $seen[$k] = $true
    }
    return $true
}

function Test-FMKeys([object]$Obj, [string[]]$Keys) {
    if ($null -eq $Obj -or $Obj -isnot [System.Management.Automation.PSCustomObject]) { return $false }
    $names = @($Obj.PSObject.Properties | ForEach-Object { $_.Name } | Sort-Object)
    return (($names -join '|') -ceq ((@($Keys) | Sort-Object) -join '|'))
}

# Restituisce $null se il database e' valido, altrimenti il motivo del rifiuto (stesse regole di StartupDB/tools/build.py).
function Test-FMDatabase([object]$Db) {
    if (-not (Test-FMKeys $Db @('format', 'schema', 'version', 'entries'))) { return 'radice non valida' }
    if ($Db.format -cne 'ferrum-machina-startupdb') { return 'format errato' }
    if ($Db.schema -isnot [int] -and $Db.schema -isnot [long]) { return 'schema non numerico' }
    if ($Db.schema -ne 1) { return "schema $($Db.schema) non supportato" }
    if (-not (Test-FMStr $Db.version 5 40) -or $Db.version -notmatch '^[0-9]+\.[0-9]+\.[0-9]+$') { return 'version non valida' }
    if ($null -eq $Db.entries -or ($Db.entries -isnot [array] -and $Db.entries.Count -ne 0)) { return 'entries non valido' }
    $entries = @($Db.entries)
    if ($entries.Count -gt 5000) { return 'troppe voci' }
    $ids = @{}
    foreach ($e in $entries) {
        if (-not (Test-FMKeys $e @('id', 'name', 'vendor', 'category', 'safe', 'reason', 'warning', 'match', 'sources'))) { return 'voce con campi non validi' }
        if (-not (Test-FMStr $e.id 1 120) -or $e.id -cnotmatch '^[a-z0-9._-]{1,120}$') { return "id non valido: $($e.id)" }
        if ($ids.ContainsKey($e.id)) { return "id duplicato: $($e.id)" }
        $ids[$e.id] = $true
        if (-not (Test-FMStr $e.name 1 256) -or -not (Test-FMStr $e.vendor 1 256)) { return "$($e.id): name/vendor" }
        if ($FMCategoryKeys -cnotcontains $e.category) { return "$($e.id): category" }
        if ($e.safe -isnot [bool]) { return "$($e.id): safe" }
        if ($e.safe -and $e.category -eq 'security') { return "$($e.id): sicurezza marcata sicura" }
        if (-not (Test-FMStr $e.reason 1 1024)) { return "$($e.id): reason" }
        if (-not (Test-FMStr $e.warning 0 1024)) { return "$($e.id): warning" }
        if (-not $e.safe -and -not $e.warning) { return "$($e.id): warning mancante" }
        $m = $e.match
        if (-not (Test-FMKeys $m @('exe_names', 'path_hints', 'entry_names', 'entry_prefixes', 'appx_names'))) { return "$($e.id): match" }
        if (-not (Test-FMStrArray $m.exe_names 1)) { return "$($e.id): exe_names" }
        if (-not (Test-FMStrArray $m.path_hints 3)) { return "$($e.id): path_hints" }
        if (-not (Test-FMStrArray $m.entry_names 1)) { return "$($e.id): entry_names" }
        if (-not (Test-FMStrArray $m.entry_prefixes 5)) { return "$($e.id): entry_prefixes" }
        if (-not (Test-FMStrArray $m.appx_names 1)) { return "$($e.id): appx_names" }
        $hints = @($m.path_hints)
        foreach ($x in @($m.exe_names)) {
            if ($x -notmatch '^[^\\/:*?"<>|]+\.exe$') { return "$($e.id): exe_names" }
            if ($FMLaunchers -contains $x.ToLowerInvariant()) { return "$($e.id): launcher come identita'" }
            if ($FMGenericExe -contains $x.ToLowerInvariant() -and $hints.Count -eq 0) { return "$($e.id): eseguibile generico senza path_hints" }
        }
        foreach ($h in $hints) { if (-not ($h.StartsWith('\') -and $h.EndsWith('\'))) { return "$($e.id): path_hints" } }
        if ($hints.Count -gt 0 -and @($m.exe_names).Count -eq 0) { return "$($e.id): path_hints senza exe_names" }
        foreach ($a in @($m.appx_names)) { if ($a -notmatch '^[A-Za-z0-9.-]+$') { return "$($e.id): appx_names" } }
        if ((@($m.exe_names).Count + @($m.entry_names).Count + @($m.entry_prefixes).Count + @($m.appx_names).Count) -eq 0) { return "$($e.id): nessuna identita'" }
        $src = @($e.sources)
        if ($src.Count -lt 1 -or $src.Count -gt 16) { return "$($e.id): sources" }
        foreach ($u in $src) { if (-not (Test-FMStr $u 9 2048) -or $u -notmatch '^https://\S+$') { return "$($e.id): sources" } }
    }
    return $null
}

function ConvertFrom-FMEmbedded([string]$Data) {
    $bytes = [Convert]::FromBase64String($Data)
    $in = New-Object System.IO.MemoryStream(, $bytes)
    $gz = New-Object System.IO.Compression.GZipStream($in, [System.IO.Compression.CompressionMode]::Decompress)
    $reader = New-Object System.IO.StreamReader($gz, [System.Text.Encoding]::UTF8)
    try { return $reader.ReadToEnd() } finally { $reader.Dispose(); $gz.Dispose(); $in.Dispose() }
}

function Get-FMRemoteText([string]$Url, [int]$MaxBytes, [int]$TimeoutMs) {
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { $null = $_ }
    $req = [System.Net.WebRequest]::Create($Url)
    $req.Timeout = $TimeoutMs
    $req.ReadWriteTimeout = $TimeoutMs
    $req.UserAgent = 'FerrumMachina-Avvio'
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

# Sceglie il database: online se valido e non piu' vecchio dell'incorporato, altrimenti incorporato.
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

# --- Lettura dei comandi ---------------------------------------------------------------------

# Restituisce il percorso dell'eseguibile di una riga di comando, senza interpretarla tramite shell.
function Get-FMExeFromCommand([string]$Command) {
    $c = [Environment]::ExpandEnvironmentVariables("$Command").Trim()
    if (-not $c) { return '' }
    if ($c.StartsWith('"')) {
        $end = $c.IndexOf('"', 1)
        if ($end -gt 1) { return $c.Substring(1, $end - 1) }
        return $c.Trim('"')
    }
    if ($c -match '^(.+?\.(exe|com|bat|cmd|lnk|vbs|js|ps1))(\s|$)') { return $Matches[1] }
    return ($c -split '\s+', 2)[0]
}

function Get-FMFileName([string]$Path) {
    if (-not $Path) { return '' }
    $p = $Path.TrimEnd('\')
    $i = $p.LastIndexOfAny([char[]]@('\', '/'))
    if ($i -ge 0) { return $p.Substring($i + 1) }
    return $p
}

# Byte di StartupApproved: il primo byte dispari indica un elemento spento (Gestione attivita' scrive 03, acceso 02/06).
function Test-FMApprovedEnabled([object]$Bytes) {
    if ($null -eq $Bytes) { return $true }
    $b = [byte[]]@($Bytes)
    if ($b.Length -lt 1) { return $true }
    return (($b[0] -band 1) -eq 0)
}

function New-FMApprovedBytes([bool]$Enabled, [datetime]$When) {
    $out = New-Object byte[] 12
    if ($Enabled) { $out[0] = 2; return $out }
    $out[0] = 3
    $ft = [BitConverter]::GetBytes($When.ToFileTimeUtc())
    [Array]::Copy($ft, 0, $out, 4, 8)
    return $out
}

# --- Inventario --------------------------------------------------------------------------------

function Get-FMUsers {
    $list = New-Object 'System.Collections.Generic.List[object]'
    foreach ($h in @(Get-ChildItem -Path 'Registry::HKEY_USERS' -ErrorAction SilentlyContinue)) {
        $sid = $h.PSChildName
        if ($sid -notmatch '^S-1-(5-21|12-1)-[0-9-]+$') { continue }
        $prof = ''
        try { $prof = [string](Get-ItemProperty -LiteralPath "Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid" -ErrorAction Stop).ProfileImagePath } catch { $null = $_ }
        $label = if ($prof) { Get-FMFileName $prof } else { $sid }
        $list.Add([pscustomobject]@{ Sid = $sid; Profile = $prof; Label = $label })
    }
    return $list.ToArray()
}

function Get-FMApprovedValue([string]$Key, [string]$Name) {
    try { return (Get-ItemProperty -LiteralPath $Key -Name $Name -ErrorAction Stop).$Name } catch { return $null }
}

function New-FMItem([hashtable]$H) {
    $exe = [string]$H.ExePath
    $base = [ordered]@{
        Kind = ''; Scope = ''; Name = ''; Command = ''; ExePath = $exe; ExeName = (Get-FMFileName $exe); AppxName = ''
        Enabled = $true; ApprovedKey = ''; ApprovedName = ''; TaskPath = ''; TaskName = ''; StateKey = ''
    }
    foreach ($k in $H.Keys) { $base[$k] = $H[$k] }
    $base.ExeName = Get-FMFileName ([string]$base.ExePath)
    return [pscustomobject]$base
}

function Get-FMRunItems([System.Collections.Generic.List[string]]$Warnings, [object[]]$Users) {
    $list = New-Object 'System.Collections.Generic.List[object]'
    $roots = New-Object 'System.Collections.Generic.List[object]'
    $roots.Add(@('Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Run', "Registry::HKEY_LOCAL_MACHINE\$FMApprovedRoot\Run", 'Tutti gli utenti'))
    $roots.Add(@('Registry::HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Run', "Registry::HKEY_LOCAL_MACHINE\$FMApprovedRoot\Run32", 'Tutti gli utenti (32 bit)'))
    foreach ($u in $Users) {
        $roots.Add(@("Registry::HKEY_USERS\$($u.Sid)\SOFTWARE\Microsoft\Windows\CurrentVersion\Run", "Registry::HKEY_USERS\$($u.Sid)\$FMApprovedRoot\Run", "Utente $($u.Label)"))
    }
    foreach ($r in $roots) {
        if (-not (Test-Path -LiteralPath $r[0])) { continue }
        try { $key = Get-Item -LiteralPath $r[0] -ErrorAction Stop } catch { $Warnings.Add("Registro $($r[0]): $($_.Exception.Message)"); continue }
        foreach ($name in @($key.GetValueNames())) {
            if (-not $name) { continue }
            $cmd = [string]$key.GetValue($name)
            if (-not $cmd.Trim()) { continue }
            $list.Add((New-FMItem @{ Kind = 'Registro'; Scope = $r[2]; Name = $name; Command = $cmd; ExePath = (Get-FMExeFromCommand $cmd)
                        Enabled = (Test-FMApprovedEnabled (Get-FMApprovedValue $r[1] $name)); ApprovedKey = $r[1]; ApprovedName = $name }))
        }
    }
    return $list.ToArray()
}

function Get-FMShortcutTarget([string]$Path) {
    try {
        $sh = New-Object -ComObject WScript.Shell
        $lnk = $sh.CreateShortcut($Path)
        return @([string]$lnk.TargetPath, [string]$lnk.Arguments)
    } catch { return @('', '') }
}

function Get-FMFolderItems([System.Collections.Generic.List[string]]$Warnings, [object[]]$Users) {
    $list = New-Object 'System.Collections.Generic.List[object]'
    $folders = New-Object 'System.Collections.Generic.List[object]'
    $common = [Environment]::GetFolderPath('CommonStartup')
    if ($common) { $folders.Add(@($common, "Registry::HKEY_LOCAL_MACHINE\$FMApprovedRoot\StartupFolder", 'Tutti gli utenti')) }
    foreach ($u in $Users) {
        if (-not $u.Profile) { continue }
        $folders.Add(@((Join-Path $u.Profile 'AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Startup'), "Registry::HKEY_USERS\$($u.Sid)\$FMApprovedRoot\StartupFolder", "Utente $($u.Label)"))
    }
    foreach ($f in $folders) {
        if (-not (Test-Path -LiteralPath $f[0] -PathType Container)) { continue }
        foreach ($file in @(Get-ChildItem -LiteralPath $f[0] -File -Force -ErrorAction SilentlyContinue)) {
            if ($file.Name -ieq 'desktop.ini') { continue }
            $exe = $file.FullName; $cmd = $file.FullName
            if ($file.Extension -ieq '.lnk') {
                $t = Get-FMShortcutTarget $file.FullName
                if ($t[0]) { $exe = [Environment]::ExpandEnvironmentVariables($t[0]); $cmd = ("`"$exe`" $($t[1])").Trim() }
            }
            $list.Add((New-FMItem @{ Kind = 'Esecuzione automatica'; Scope = $f[2]; Name = [IO.Path]::GetFileNameWithoutExtension($file.Name); Command = $cmd; ExePath = $exe
                        Enabled = (Test-FMApprovedEnabled (Get-FMApprovedValue $f[1] $file.Name)); ApprovedKey = $f[1]; ApprovedName = $file.Name }))
        }
    }
    return $list.ToArray()
}

# Attivita' pianificate con avvio all'accesso o all'avvio, esclusa la cartella \Microsoft\ di Windows.
function Get-FMTaskItems([System.Collections.Generic.List[string]]$Warnings) {
    $list = New-Object 'System.Collections.Generic.List[object]'
    $tasks = @()
    try { $tasks = @(Get-ScheduledTask -ErrorAction Stop) } catch { $Warnings.Add("Attivita' pianificate: $($_.Exception.Message)"); return $list.ToArray() }
    foreach ($t in $tasks) {
        if ([string]$t.TaskPath -like '\Microsoft\*') { continue }
        $atStart = $false
        foreach ($tr in @($t.Triggers)) {
            if ($null -eq $tr) { continue }
            $cls = [string]$tr.CimClass.CimClassName
            if ($cls -eq 'MSFT_TaskLogonTrigger' -or $cls -eq 'MSFT_TaskBootTrigger') { $atStart = $true }
        }
        if (-not $atStart) { continue }
        $exe = ''; $cmd = ''
        foreach ($a in @($t.Actions)) {
            if ($null -ne $a -and $a.PSObject.Properties['Execute'] -and $a.Execute) {
                $exe = [Environment]::ExpandEnvironmentVariables(([string]$a.Execute).Trim('"'))
                $cmd = ("`"$exe`" $([string]$a.Arguments)").Trim()
                break
            }
        }
        if (-not $exe) { $cmd = '(azione COM)' }
        $list.Add((New-FMItem @{ Kind = 'Attivita'' pianificata'; Scope = [string]$t.TaskPath; Name = [string]$t.TaskName; Command = $cmd; ExePath = $exe
                    Enabled = ([string]$t.State -ne 'Disabled'); TaskPath = [string]$t.TaskPath; TaskName = [string]$t.TaskName }))
    }
    return $list.ToArray()
}

# Attivita' di avvio delle app dello Store (StartupTask). State: 0/1/3 spenta, 2/4 accesa.
function Get-FMAppxItems([System.Collections.Generic.List[string]]$Warnings, [object[]]$Users) {
    $list = New-Object 'System.Collections.Generic.List[object]'
    foreach ($u in $Users) {
        $root = $null
        foreach ($cand in @("Registry::HKEY_USERS\$($u.Sid)_Classes\$FMAppModelRoot", "Registry::HKEY_USERS\$($u.Sid)\Software\Classes\$FMAppModelRoot")) {
            if (Test-Path -LiteralPath $cand) { $root = $cand; break }
        }
        if (-not $root) { continue }
        foreach ($pkg in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
            foreach ($task in @(Get-ChildItem -LiteralPath $pkg.PSPath -ErrorAction SilentlyContinue)) {
                $state = $null
                try { $state = (Get-ItemProperty -LiteralPath $task.PSPath -Name State -ErrorAction Stop).State } catch { continue }
                if ($state -isnot [int]) { continue }
                $family = [string]$pkg.PSChildName
                $name = ($family -split '_')[0]
                $list.Add((New-FMItem @{ Kind = 'App dello Store'; Scope = "Utente $($u.Label)"; Name = "$name ($($task.PSChildName))"; Command = $family; ExePath = ''
                            AppxName = $name; Enabled = ($state -eq 2 -or $state -eq 4); StateKey = [string]$task.PSPath }))
            }
        }
    }
    return $list.ToArray()
}

function Get-FMStartupItems([System.Collections.Generic.List[string]]$Warnings) {
    $users = @(Get-FMUsers)
    $all = New-Object 'System.Collections.Generic.List[object]'
    foreach ($i in @(Get-FMRunItems $Warnings $users)) { $all.Add($i) }
    foreach ($i in @(Get-FMFolderItems $Warnings $users)) { $all.Add($i) }
    foreach ($i in @(Get-FMTaskItems $Warnings)) { $all.Add($i) }
    foreach ($i in @(Get-FMAppxItems $Warnings $users)) { $all.Add($i) }
    return $all.ToArray()
}

# --- Abbinamento -----------------------------------------------------------------------------

function New-FMIndex([object[]]$Entries) {
    $exe = @{}; $names = @{}; $appx = @{}; $prefixes = New-Object 'System.Collections.Generic.List[object]'
    foreach ($e in $Entries) {
        $hints = @($e.match.path_hints | ForEach-Object { $_.ToLowerInvariant() })
        foreach ($x in @($e.match.exe_names)) {
            $k = $x.ToLowerInvariant()
            if (-not $exe.ContainsKey($k)) { $exe[$k] = New-Object 'System.Collections.Generic.List[object]' }
            $exe[$k].Add([pscustomobject]@{ Entry = $e; Hints = $hints })
        }
        foreach ($n in @($e.match.entry_names)) { $names[$n.ToLowerInvariant()] = $e }
        foreach ($p in @($e.match.entry_prefixes)) { $prefixes.Add([pscustomobject]@{ Prefix = $p.ToLowerInvariant(); Entry = $e }) }
        foreach ($a in @($e.match.appx_names)) { $appx[$a.ToLowerInvariant()] = $e }
    }
    return [pscustomobject]@{ Exe = $exe; Names = $names; Prefixes = $prefixes; Appx = $appx }
}

function Find-FMEntries([object]$Index, [object]$Item) {
    $found = New-Object 'System.Collections.Generic.List[object]'
    $exeKey = "$($Item.ExeName)".ToLowerInvariant()
    $path = "$($Item.ExePath)".ToLowerInvariant()
    if ($exeKey -and $Index.Exe.ContainsKey($exeKey)) {
        foreach ($h in $Index.Exe[$exeKey]) {
            $ok = (@($h.Hints).Count -eq 0)
            foreach ($hint in @($h.Hints)) { if ($path.Contains($hint)) { $ok = $true } }
            if ($ok -and -not $found.Contains($h.Entry)) { $found.Add($h.Entry) }
        }
    }
    $nameKey = "$($Item.Name)".ToLowerInvariant()
    if ($Item.Kind -eq 'Attivita'' pianificata' -or $Item.Kind -eq 'Registro' -or $Item.Kind -eq 'Esecuzione automatica') {
        if ($Index.Names.ContainsKey($nameKey) -and -not $found.Contains($Index.Names[$nameKey])) { $found.Add($Index.Names[$nameKey]) }
        foreach ($p in $Index.Prefixes) {
            if ($nameKey.StartsWith($p.Prefix, [StringComparison]::Ordinal) -and -not $found.Contains($p.Entry)) { $found.Add($p.Entry) }
        }
    }
    $appxKey = "$($Item.AppxName)".ToLowerInvariant()
    if (-not $appxKey -and $path -match '\\windowsapps\\([^\\_]+)_') { $appxKey = $Matches[1] }
    if ($appxKey -and $Index.Appx.ContainsKey($appxKey) -and -not $found.Contains($Index.Appx[$appxKey])) { $found.Add($Index.Appx[$appxKey]) }
    return $found.ToArray()
}

# Componenti di Windows: eseguibili nella cartella di Windows che non sono launcher di altri programmi.
function Test-FMWindowsComponent([object]$Item) {
    if (-not $Item.ExePath -or -not $env:windir) { return $false }
    $win = $env:windir.TrimEnd('\') + '\'
    if (-not $Item.ExePath.StartsWith($win, [StringComparison]::OrdinalIgnoreCase)) { return $false }
    return ($FMLaunchers -notcontains "$($Item.ExeName)".ToLowerInvariant())
}

function Get-FMCandidates([object[]]$Entries, [object[]]$Items) {
    $index = New-FMIndex $Entries
    $out = New-Object 'System.Collections.Generic.List[object]'
    foreach ($it in $Items) {
        $hits = @(Find-FMEntries $index $it)
        $primary = $null
        if ($hits.Count) {
            $unsafe = @($hits | Where-Object { -not $_.safe })
            $primary = if ($unsafe.Count) { $unsafe[0] } else { $hits[0] }
        }
        $group = 'unknown'; $locked = ''
        if ($primary) { $group = if ($primary.safe) { 'safe' } else { 'keep' } }
        if (Test-FMWindowsComponent $it) {
            if (-not $primary -or $primary.safe) { $group = 'keep' }
            $locked = 'componente di Windows'
        }
        if ($primary -and $primary.category -eq 'security') { $locked = 'programma di sicurezza: se indesiderato, disinstallarlo con il Debloat' }
        $label = if ($primary) { $primary.name } else { $it.Name }
        $out.Add([pscustomobject]@{
            Item = $it; Entry = $primary; EntryIds = @($hits | ForEach-Object { $_.id }); Group = $group; Locked = $locked
            Label = $label; Selected = ($it.Enabled -and $group -eq 'safe' -and -not $locked)
        })
    }
    $sorted = @($out | Sort-Object @{ Expression = { $FMGroups.IndexOf($_.Group) } }, Label, @{ Expression = { $_.Item.Scope } })
    return $sorted
}

# --- Modifica dello stato --------------------------------------------------------------------

function Set-FMItemState([object]$Item, [bool]$Enable) {
    switch ($Item.Kind) {
        'Attivita'' pianificata' {
            if ($Enable) { Enable-ScheduledTask -TaskPath $Item.TaskPath -TaskName $Item.TaskName -ErrorAction Stop | Out-Null }
            else { Disable-ScheduledTask -TaskPath $Item.TaskPath -TaskName $Item.TaskName -ErrorAction Stop | Out-Null }
            $now = Get-ScheduledTask -TaskPath $Item.TaskPath -TaskName $Item.TaskName -ErrorAction Stop
            return ([string]$now.State -ne 'Disabled')
        }
        'App dello Store' {
            $v = if ($Enable) { 2 } else { 1 }
            Set-ItemProperty -LiteralPath $Item.StateKey -Name State -Value $v -Type DWord -ErrorAction Stop
            $s = (Get-ItemProperty -LiteralPath $Item.StateKey -Name State -ErrorAction Stop).State
            return ($s -eq 2 -or $s -eq 4)
        }
        default {
            if (-not (Test-Path -LiteralPath $Item.ApprovedKey)) { New-Item -Path $Item.ApprovedKey -Force -ErrorAction Stop | Out-Null }
            $bytes = New-FMApprovedBytes $Enable (Get-Date)
            New-ItemProperty -LiteralPath $Item.ApprovedKey -Name $Item.ApprovedName -PropertyType Binary -Value $bytes -Force -ErrorAction Stop | Out-Null
            return (Test-FMApprovedEnabled (Get-FMApprovedValue $Item.ApprovedKey $Item.ApprovedName))
        }
    }
}

# --- Interfaccia -------------------------------------------------------------------------------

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

# Scarta i tasti rimasti in coda, per esempio un Invio di troppo o la coda di un incolla.
function Clear-FMKeys { try { $Host.UI.RawUI.FlushInputBuffer() } catch { $null = $_ } }
function Read-FMKey { return [string]$Host.UI.RawUI.ReadKey('NoEcho,IncludeKeyDown').Character }

# Una sola domanda a tasto singolo: gli altri tasti vengono ignorati senza ripeterla.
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
function Read-FMMode { return (Read-FMChoice 'Premi 1, 2 o Q (1 parte subito):' '12Q') }

function Invoke-FMDisable([object[]]$Chosen, [System.Collections.Generic.List[object]]$Results) {
    $n = 0
    foreach ($c in $Chosen) {
        $n++
        $r = [pscustomobject]@{ Label = $c.Label; Kind = $c.Item.Kind; Scope = $c.Item.Scope; Outcome = ''; Note = '' }
        try {
            if (-not (Set-FMItemState $c.Item $false)) { $r.Outcome = 'Spento'; $c.Item.Enabled = $false; $c.Selected = $false }
            else { $r.Outcome = 'Non riuscito'; $r.Note = 'risulta ancora acceso' }
        } catch { $r.Outcome = 'Errore'; $r.Note = $_.Exception.Message }
        $Results.Add($r)
        Write-Host ("[{0}/{1}] {2} {3} {4}" -f $n, $Chosen.Count, $r.Outcome, $r.Label, $r.Note) -ForegroundColor $(if ($r.Outcome -eq 'Spento') { 'Green' } else { 'Red' })
    }
}

function Show-FMList([object[]]$Items) {
    $last = ''
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $c = $Items[$i]
        if ($c.Group -ne $last) {
            $last = $c.Group
            Write-Host ''
            Write-Host ("== {0} ==" -f $FMGroupLabels[$c.Group]) -ForegroundColor Cyan
        }
        $mark = if ($c.Locked) { '-' } elseif ($c.Selected) { 'X' } else { ' ' }
        $color = if ($c.Locked) { 'DarkGray' } elseif ($c.Selected) { 'Green' } elseif ($c.Group -eq 'keep') { 'Yellow' } else { 'Gray' }
        $flag = if ($c.Group -eq 'keep' -and -not $c.Locked) { ' (!)' } else { '' }
        Write-Host ('{0,3}. [{1}] {2}{3}  - {4}, {5}' -f ($i + 1), $mark, $c.Label, $flag, $c.Item.Kind, $c.Item.Scope) -ForegroundColor $color
    }
}

function Show-FMDetail([object]$C) {
    Write-Host ''
    Write-Host $C.Label -ForegroundColor Cyan
    Write-Host "Voce: $($C.Item.Name) - $($C.Item.Kind), $($C.Item.Scope)"
    Write-Host "Comando: $($C.Item.Command)"
    if ($C.Entry) {
        Write-Host "Produttore: $($C.Entry.vendor) - categoria: $($FMCategories[$C.Entry.category])"
        Write-Host "Giudizio: $(if ($C.Entry.safe) { 'si puo'' spegnere' } else { 'da lasciare attivo' })"
        Write-Host "Che cos'e': $($C.Entry.reason)"
        if ($C.Entry.warning) { Write-Host "Cosa si perde: $($C.Entry.warning)" -ForegroundColor Yellow }
        Write-Host "Voci StartupDB: $($C.EntryIds -join ', ')"
        Write-Host "Fonti: $(@($C.Entry.sources) -join ' ; ')"
    } else {
        Write-Host 'Non presente in StartupDB: verificare nome, percorso e produttore prima di spegnerlo.' -ForegroundColor Yellow
    }
    if ($C.Locked) { Write-Host "Non modificabile da qui: $($C.Locked)." -ForegroundColor DarkGray }
}

function Get-FMReportText([object]$Sys, [string]$DbSource, [object[]]$All, [object[]]$Results) {
    $sb = New-Object System.Text.StringBuilder
    [void]$sb.AppendLine("FERRUM MACHINA - CONTROLLO AVVIO $FMVersion")
    [void]$sb.AppendLine("PC: $($Sys.Computer) - $($Sys.Caption) build $($Sys.Build) - $(Get-Date -Format 'yyyy-MM-dd HH:mm')")
    [void]$sb.AppendLine("Database: $DbSource")
    [void]$sb.AppendLine('')
    if (@($Results).Count) {
        [void]$sb.AppendLine('MODIFICHE')
        foreach ($r in $Results) { [void]$sb.AppendLine(("{0,-14} {1} [{2}, {3}] {4}" -f $r.Outcome, $r.Label, $r.Kind, $r.Scope, $r.Note).TrimEnd()) }
        [void]$sb.AppendLine('Per annullare: rilanciare il Controllo avvio e usare R, oppure Gestione attivita'' > App di avvio.')
        [void]$sb.AppendLine('')
    }
    foreach ($g in $FMGroups) {
        $items = @($All | Where-Object { $_.Group -eq $g })
        if (-not $items.Count) { continue }
        [void]$sb.AppendLine($FMGroupLabels[$g])
        foreach ($c in $items) {
            $st = if ($c.Item.Enabled) { 'acceso' } else { 'spento' }
            [void]$sb.AppendLine(("  [{0}] {1} - {2}, {3} - {4}" -f $st, $c.Label, $c.Item.Kind, $c.Item.Scope, $c.Item.Command))
        }
        [void]$sb.AppendLine('')
    }
    return $sb.ToString()
}

function Save-FMReport([string]$Text, [string]$Computer) {
    $desk = [Environment]::GetFolderPath('Desktop')
    $safeName = (($Computer -replace '[\\/:*?"<>|\s]+', '_').Trim('_. '))
    if (-not $safeName) { $safeName = 'PC' }
    $file = Join-Path $desk ("FM_Avvio_{0}_{1}.txt" -f $safeName, (Get-Date -Format 'yyyyMMdd_HHmmss'))
    [IO.File]::WriteAllText($file, $Text, (New-Object System.Text.UTF8Encoding($true)))
    return $file
}

# Riattiva elementi spenti (da questo strumento, da Gestione attivita' o da altri).
function Invoke-FMReenable([object[]]$All, [System.Collections.Generic.List[object]]$Results) {
    $off = @($All | Where-Object { -not $_.Item.Enabled -and -not $_.Locked })
    if (-not $off.Count) { Write-Host 'Nessun elemento spento da riattivare.'; return }
    Write-Host "`nELEMENTI SPENTI" -ForegroundColor Cyan
    for ($i = 0; $i -lt $off.Count; $i++) { Write-Host ('{0,3}. {1}  - {2}, {3}' -f ($i + 1), $off[$i].Label, $off[$i].Item.Kind, $off[$i].Item.Scope) }
    $ans = "$(Read-Host 'Numeri da riattivare (es. 1,3-4), Invio per tornare')".Trim()
    if (-not $ans) { return }
    $idx = ConvertFrom-FMSelection $ans $off.Count
    if ($null -eq $idx) { Write-Warning 'Scelta non valida.'; return }
    foreach ($i in $idx) {
        $c = $off[$i]
        $r = [pscustomobject]@{ Label = $c.Label; Kind = $c.Item.Kind; Scope = $c.Item.Scope; Outcome = ''; Note = '' }
        try {
            if (Set-FMItemState $c.Item $true) { $r.Outcome = 'Riattivato'; $c.Item.Enabled = $true } else { $r.Outcome = 'Non riuscito'; $r.Note = 'stato invariato' }
        } catch { $r.Outcome = 'Errore'; $r.Note = $_.Exception.Message }
        $Results.Add($r)
        Write-Host ("    {0} {1} {2}" -f $r.Outcome, $r.Label, $r.Note) -ForegroundColor $(if ($r.Outcome -eq 'Riattivato') { 'Green' } else { 'Red' })
    }
}

function Get-FMSystem {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem
    $build = [int]$os.BuildNumber
    $label = ''
    if ([string]$os.Version -like '10.*') { if ($build -ge 22000) { $label = '11' } else { $label = '10' } }
    return [pscustomobject]@{ Os = $label; Build = $build; Caption = [string]$os.Caption; Computer = [string]$env:COMPUTERNAME }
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

function Start-FMSession {
    Write-Host "`nFERRUM MACHINA - CONTROLLO AVVIO $FMVersion" -ForegroundColor Cyan
    Write-Host 'Programmi che partono con Windows: da spegnere o da lasciare. Nessun dato del PC viene inviato.'
    $sys = Get-FMSystem
    if (-not $sys.Os) { Write-Warning "Sistema non supportato: $($sys.Caption)."; return }
    Write-Host "PC: $($sys.Computer) - $($sys.Caption) build $($sys.Build)"
    Write-Host 'Caricamento database...'
    $dbInfo = Get-FMDatabase
    foreach ($n in $dbInfo.Notes) { Write-Host $n -ForegroundColor DarkYellow }
    if (-not $dbInfo.Db) { Write-Warning 'Nessun database valido: impossibile classificare.'; return }
    Write-Host "Database: $($dbInfo.Source), $(@($dbInfo.Db.entries).Count) voci."
    $warnings = New-Object 'System.Collections.Generic.List[string]'
    Write-Host 'Lettura di registro, cartelle Esecuzione automatica, attivita'' pianificate e app dello Store...'
    $items = @(Get-FMStartupItems $warnings)
    foreach ($w in $warnings) { Write-Warning $w }
    $all = @(Get-FMCandidates @($dbInfo.Db.entries) $items)
    $active = @($all | Where-Object { $_.Item.Enabled })
    $off = @($all | Where-Object { -not $_.Item.Enabled })
    Write-Host ("Elementi di avvio: {0} accesi, {1} gia' spenti. Da spegnere: {2}, da lasciare: {3}, non classificati: {4}." -f $active.Count, $off.Count,
        @($active | Where-Object { $_.Group -eq 'safe' }).Count, @($active | Where-Object { $_.Group -eq 'keep' }).Count, @($active | Where-Object { $_.Group -eq 'unknown' }).Count)
    Write-Host 'Controllati i profili utente con accesso effettuato; gli altri profili non vengono letti.' -ForegroundColor DarkGray
    $results = New-Object 'System.Collections.Generic.List[object]'
    # Una sola domanda: 1 spegne subito tutto cio' che e' sicuro.
    $safe = @($active | Where-Object Selected)
    if ($safe.Count) { Write-Host "`nDA SPEGNERE:" -ForegroundColor Cyan; foreach ($c in $safe) { Write-Host " - $($c.Label)" -ForegroundColor Green } }
    else { Write-Host "`nNiente da spegnere: tutto a posto." -ForegroundColor Green }
    $unk = @($active | Where-Object { $_.Group -eq 'unknown' }).Count
    if ($unk) { Write-Host "Altri $unk programmi non sono nel database: restano accesi, elenco nel report." }
    Write-Host ''
    if ($safe.Count) { Write-Host "1 = SPEGNI          tutti e $($safe.Count), si puo' annullare" -ForegroundColor Green } else { Write-Host '1 = FINE            salva solo il report' -ForegroundColor Green }
    Write-Host '2 = Scelgo io       elenco completo, dettagli e riattivazione'
    Write-Host 'Q = Esci senza modifiche'
    $mode = Read-FMMode
    if ($mode -eq 'Q') { Write-Host 'Nessuna modifica.'; return }
    if ($mode -eq '1') { Invoke-FMDisable $safe $results }
    while ($mode -eq '2') {
        if ($active.Count) { Show-FMList $active } else { Write-Host "`nNessun programma acceso all'avvio." -ForegroundColor Green }
        $sel = @($active | Where-Object Selected).Count
        Write-Host "`nSelezionati da spegnere: $sel.  (!) = da lasciare: leggere l'avviso con D" -ForegroundColor Cyan
        Write-Host 'Numeri o intervalli (es. 1,4,7-9) = cambia selezione | P = solo sicuri | N = nessuno'
        Write-Host 'D numero = dettagli | R = riattiva elementi spenti | A = avanti | Q = esci senza modifiche'
        Clear-FMKeys
        $ans = "$(Read-Host 'Scelta')".Trim()
        if ($ans -match '^[Qq]$') { Write-Host 'Uscita: nessuna altra modifica.'; break }
        if ($ans -match '^[Aa]$') {
            $chosen = @($active | Where-Object Selected)
            if (-not $chosen.Count) { Write-Host 'Nessun elemento selezionato.'; break }
            Write-Host "`nVERRANNO SPENTI ALL'AVVIO (restano installati, si annulla con R):" -ForegroundColor Yellow
            foreach ($c in $chosen) {
                Write-Host (" - {0} [{1}, {2}]" -f $c.Label, $c.Item.Kind, $c.Item.Scope)
                if ($c.Group -ne 'safe') {
                    $why = if ($c.Entry) { $c.Entry.warning } else { 'non classificato: verificare che non serva' }
                    Write-Host ("     ! {0}" -f $why) -ForegroundColor Yellow
                }
            }
            $risky = @($chosen | Where-Object { $_.Group -eq 'keep' }).Count
            if ($risky) { Write-Host "Attenzione: $risky di questi sono DA LASCIARE." -ForegroundColor Red }
            if (-not (Read-FMYesNo 'Sei sicuro? Premi S o N:')) { Write-Host 'Annullato: nessuna modifica.'; continue }
            Invoke-FMDisable $chosen $results
            $active = @($all | Where-Object { $_.Item.Enabled })
            break
        }
        if ($ans -match '^[Pp]$') { foreach ($c in $active) { $c.Selected = ($c.Group -eq 'safe' -and -not $c.Locked) }; continue }
        if ($ans -match '^[Nn]$') { foreach ($c in $active) { $c.Selected = $false }; continue }
        if ($ans -match '^[Rr]$') { Invoke-FMReenable $all $results; $active = @($all | Where-Object { $_.Item.Enabled }); continue }
        if ($ans -match '^[Dd]\s*(\d+)$') {
            $i = [int]$Matches[1]
            if ($i -ge 1 -and $i -le $active.Count) { Show-FMDetail $active[$i - 1]; [void](Read-Host 'Invio per continuare') } else { Write-Warning 'Numero fuori elenco.' }
            continue
        }
        $idx = ConvertFrom-FMSelection $ans $active.Count
        if ($null -eq $idx) { Write-Warning 'Scelta non valida.'; continue }
        foreach ($i in $idx) {
            $c = $active[$i]
            if ($c.Locked) { Write-Warning "$($c.Label): $($c.Locked)."; continue }
            $c.Selected = -not $c.Selected
        }
    }
    Write-Host "`n========== RIEPILOGO ==========" -ForegroundColor Cyan
    if ($results.Count) {
        foreach ($r in $results) {
            $color = if ($r.Outcome -eq 'Spento' -or $r.Outcome -eq 'Riattivato') { 'Green' } else { 'Red' }
            Write-Host ("{0,-13} {1} [{2}, {3}] {4}" -f $r.Outcome, $r.Label, $r.Kind, $r.Scope, $r.Note) -ForegroundColor $color
        }
        Write-Host 'Le modifiche valgono dal prossimo accesso a Windows. Nulla e'' stato disinstallato.'
    } else { Write-Host 'Nessuna modifica.' }
    try { Write-Host "Report: $(Save-FMReport (Get-FMReportText $sys $dbInfo.Source $all $results.ToArray()) $sys.Computer)" -ForegroundColor Green }
    catch { Write-Warning "Report non salvato: $($_.Exception.Message)" }
}

# Update Manager riavvia il PC da solo: finche' lavora non si comincia altro.
function Test-FMUpdating {
    if (-not (Test-Path -LiteralPath (Join-Path $env:ProgramData 'FerrumMachina\UpdateManager\motore.ps1'))) { return $false }
    try { return [bool](Get-ScheduledTask -TaskName 'FerrumMachina Update Manager' -ErrorAction Stop) } catch { return $false }
}

function Invoke-FMAvvio {
    if (-not (Test-FMHost)) { return }
    if (Test-FMUpdating) { Write-Warning 'Update Manager sta ancora lavorando e puo'' riavviare il PC: aspettare che finisca, poi rilanciare. Per vedere a che punto e'', aprire Update Manager.'; return }
    Start-FMSession
}

Invoke-FMAvvio
