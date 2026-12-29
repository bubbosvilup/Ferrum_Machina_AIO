# FM Salvataggio dati 1.1 - Windows PowerShell 5.1 - Windows 10/11
# Copia su chiavetta o disco esterno, a scelta, i dati del cliente prima di una reinstallazione:
# driver di terze parti, cartelle personali (con rilevamento dei contenuti reali), preferiti ed
# estensioni dei browser e profilo di posta. Sola lettura sul PC di origine: copia, non sposta.
# Le password non vengono mai decifrate: Firefox le trasferisce col profilo; per Chrome/Edge lo
# script apre l'esportazione integrata del browser (chiede l'identita' Windows), che il tecnico reimporta.
$ErrorActionPreference = 'Stop'
$FMVersion = '1.1.0'

# __FM_COMMON__

function Measure-FMFolder([string]$Path) {
    $count = 0; $bytes = [double]0
    if ($Path -and (Test-Path -LiteralPath $Path -PathType Container)) {
        foreach ($f in @(Get-ChildItem -LiteralPath $Path -Recurse -File -Force -ErrorAction SilentlyContinue)) {
            $count++; $bytes += [double]$f.Length
        }
    }
    return [pscustomobject]@{ Count = $count; Bytes = $bytes }
}

function Get-FMDownloadsPath {
    try {
        $p = (Get-ItemProperty -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Shell Folders' -ErrorAction Stop).'{374DE290-123F-4565-9164-39C4925E467B}'
        if ($p) { return [Environment]::ExpandEnvironmentVariables($p) }
    } catch { }
    return (Join-Path $env:USERPROFILE 'Downloads')
}

# Copia robusta (robocopy nativo), senza /MIR: non cancella mai nulla sulla destinazione.
function Copy-FMTree([string]$Source, [string]$Dest, [string[]]$Extra) {
    if (-not (Test-Path -LiteralPath $Source -PathType Container)) { return $false }
    New-Item -ItemType Directory -Path $Dest -Force | Out-Null
    $rc = Get-FMSystemTool 'Robocopy.exe'
    $args = @($Source, $Dest, '/E', '/R:1', '/W:1', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/XJ') + $Extra
    & $rc @args | Out-Null
    return ($LASTEXITCODE -lt 8)   # robocopy: 0-7 = ok, >=8 = errore
}

# File che non si e' riusciti a copiare: elencati alla fine, mai taciuti.
$script:FMMissed = New-Object 'System.Collections.Generic.List[string]'

# Un programma aperto tiene bloccati i suoi archivi: si chiede di chiuderlo prima di copiare.
function Wait-FMClosed([hashtable]$Programs) {
    $open = @($Programs.Keys | Where-Object { @(Get-Process -Name $_ -ErrorAction SilentlyContinue).Count } | ForEach-Object { $Programs[$_] } | Sort-Object)
    if ($open.Count) { [void](Read-Host "Chiudere $($open -join ', '), altrimenti alcuni file restano fuori. Poi premere Invio") }
}

# Nome libero nella cartella: due archivi con lo stesso nome non si sovrascrivono.
function Get-FMFreeName([string]$Dir, [string]$Name) {
    $to = Join-Path $Dir $Name; $n = 1
    while (Test-Path -LiteralPath $to) { $n++; $to = Join-Path $Dir ('{0}_{1}{2}' -f [IO.Path]::GetFileNameWithoutExtension($Name), $n, [IO.Path]::GetExtension($Name)) }
    return $to
}

function Copy-FMFiles([string]$SourceDir, [string]$DestDir, [string[]]$Names) {
    $ok = 0
    foreach ($n in $Names) {
        $src = Join-Path $SourceDir $n
        if (Test-Path -LiteralPath $src -PathType Leaf) {
            New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
            try { Copy-Item -LiteralPath $src -Destination (Join-Path $DestDir $n) -Force -ErrorAction Stop; $ok++ } catch { $script:FMMissed.Add($src) }
        }
    }
    return $ok
}

# --- Driver di terze parti (gli oem*.inf: i driver Microsoft inbox si reinstallano da soli) ---
function Backup-FMDriver([string]$Dest, [System.Collections.Generic.List[string]]$Log) {
    $dir = Join-Path $Dest 'Driver'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    try { @(Get-WindowsDriver -Online -ErrorAction Stop) | Sort-Object ClassName, ProviderName |
        Select-Object ClassName, ProviderName, Version, Date, OriginalFileName, Driver |
        Export-Csv -LiteralPath (Join-Path $dir 'elenco_driver.csv') -NoTypeInformation -Encoding UTF8 } catch { }
    $pnp = Get-FMSystemTool 'pnputil.exe'
    & $pnp /export-driver * $dir | Out-Null
    $n = @(Get-ChildItem -LiteralPath $dir -Recurse -Filter '*.inf' -File -ErrorAction SilentlyContinue).Count
    if ($n -eq 0) { try { Export-WindowsDriver -Online -Destination $dir -ErrorAction Stop | Out-Null; $n = @(Get-ChildItem -LiteralPath $dir -Recurse -Filter '*.inf' -File).Count } catch { } }
    Set-Content -LiteralPath (Join-Path $dir 'RIPRISTINO.txt') -Encoding UTF8 -Value @(
        'Ripristino driver (prompt dei comandi come amministratore, da questa cartella):',
        '  pnputil /add-driver "*.inf" /subdirs /install',
        'Installare prima chipset e rete, poi il resto.')
    $Log.Add("Driver di terze parti: $n")
}

# --- Cartella personale ---
function Backup-FMFolder([string]$Source, [string]$Dest, [string]$Name, [System.Collections.Generic.List[string]]$Log) {
    if (Copy-FMTree $Source (Join-Path $Dest $Name) @()) {
        $m = Measure-FMFolder $Source
        $Log.Add(("{0}: {1} file, {2}" -f $Name, $m.Count, (Format-FMSize $m.Bytes)))
    } else { $Log.Add("${Name}: NON copiata del tutto"); $script:FMMissed.Add("$Name ($Source)") }
}

# --- Browser: profilo (preferiti, estensioni, archivio password cifrato) + elenchi leggibili ---
function Backup-FMBrowsers([string]$Dest, [System.Collections.Generic.List[string]]$Log) {
    $root = Join-Path $Dest 'Browser'
    $chromeFiles = @('Bookmarks', 'Favicons', 'Login Data', 'Web Data', 'Preferences', 'Secure Preferences', 'History')
    $openExport = $false
    Wait-FMClosed @{ chrome = 'Chrome'; msedge = 'Edge'; firefox = 'Firefox' }
    foreach ($b in @(
        @{ Name = 'Chrome'; Base = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'; Local = 'Local State'; Chromium = $true },
        @{ Name = 'Edge';   Base = Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\User Data';  Local = 'Local State'; Chromium = $true },
        @{ Name = 'Firefox';Base = Join-Path $env:APPDATA 'Mozilla\Firefox\Profiles';        Local = '';            Chromium = $false })) {
        if (-not (Test-Path -LiteralPath $b.Base)) { continue }
        $dst = Join-Path $root $b.Name
        if ($b.Chromium) {
            Copy-FMFiles $b.Base $dst @($b.Local) | Out-Null   # Local State: chiave per reimportare sullo stesso utente Windows
            $profiles = @(Get-ChildItem -LiteralPath $b.Base -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })
            $copied = 0
            foreach ($p in $profiles) {
                $c = Copy-FMFiles $p.FullName (Join-Path $dst $p.Name) $chromeFiles
                if ($c) { $copied++; Export-FMChromiumExtensions $p.FullName (Join-Path $dst ($p.Name + '_estensioni.txt')) }
            }
            if ($copied) { $Log.Add("$($b.Name): profilo copiato (preferiti, estensioni, autofill, archivio password cifrato)"); $openExport = $true }
        } else {
            $copied = 0
            foreach ($p in @(Get-ChildItem -LiteralPath $b.Base -Directory -ErrorAction SilentlyContinue)) {
                if (Copy-FMTree $p.FullName (Join-Path $dst $p.Name) @('/XD', 'cache2', 'startupCache', 'thumbnails', 'shader-cache')) { $copied++ }
            }
            if ($copied) { $Log.Add("Firefox: profilo copiato (le password si trasferiscono con logins.json + key4.db)") }
        }
    }
    if ($openExport) {
        Set-Content -LiteralPath (Join-Path $root 'PASSWORD_leggimi.txt') -Encoding UTF8 -Value @(
            'Le password di Chrome/Edge sono cifrate e legate a questo PC: l''archivio copiato NON si reimporta altrove.',
            'Per spostarle: nel browser aprire la Gestione password > Impostazioni > Esporta password (chiede l''identita'' di Windows),',
            'salvare il CSV su questa chiavetta e, sul PC nuovo, Importa password. Eliminare il CSV dopo l''importazione.',
            'Firefox invece le trasferisce da solo con il profilo copiato qui.')
        if (Read-FMYesNo 'Aprire ora l''esportazione password integrata del browser? (s/n)') {
            foreach ($cmd in @('chrome.exe', 'msedge.exe')) {
                try { Start-Process $cmd 'chrome://password-manager/passwords' -ErrorAction Stop } catch { }
            }
            Write-Host 'Nel browser: Esporta password, salva il CSV sulla chiavetta, poi chiudi.' -ForegroundColor Yellow
        }
    }
}

function Export-FMChromiumExtensions([string]$ProfileDir, [string]$OutFile) {
    $extRoot = Join-Path $ProfileDir 'Extensions'
    if (-not (Test-Path -LiteralPath $extRoot)) { return }
    $lines = New-Object 'System.Collections.Generic.List[string]'
    foreach ($id in @(Get-ChildItem -LiteralPath $extRoot -Directory -ErrorAction SilentlyContinue)) {
        $name = $id.Name
        $manifest = @(Get-ChildItem -LiteralPath $id.FullName -Recurse -Filter 'manifest.json' -File -ErrorAction SilentlyContinue | Select-Object -First 1)
        if ($manifest.Count) {
            try {
                $j = Get-Content -Raw -LiteralPath $manifest[0].FullName | ConvertFrom-Json
                $n = "$($j.name)"
                if ($n -and $n -notlike '__MSG_*') { $name = "$n  ($($id.Name))" }
            } catch { }
        }
        $lines.Add($name)
    }
    if ($lines.Count) { Set-Content -LiteralPath $OutFile -Value ($lines | Sort-Object -Unique) -Encoding UTF8 }
}

# --- Posta Outlook: firme, elenco account (senza password), PST/OST ---
function Backup-FMOutlook([string]$Dest, [System.Collections.Generic.List[string]]$Log) {
    $dir = Join-Path $Dest 'Outlook'
    $sig = Join-Path $env:APPDATA 'Microsoft\Signatures'
    if (Copy-FMTree $sig (Join-Path $dir 'Firme') @()) { $Log.Add('Outlook: firme copiate') }
    $accounts = New-Object 'System.Collections.Generic.List[string]'
    foreach ($ver in @('16.0', '15.0')) {
        $base = "HKCU:\Software\Microsoft\Office\$ver\Outlook\Profiles"
        if (-not (Test-Path -LiteralPath $base)) { continue }
        foreach ($acc in @(Get-ChildItem -LiteralPath $base -Recurse -ErrorAction SilentlyContinue | Where-Object { $_.Property -contains 'Email Address' -or $_.Property -contains '001f3001' })) {
            try {
                $p = Get-ItemProperty -LiteralPath $acc.PSPath -ErrorAction Stop
                $mail = "$($p.'Email Address')"
                if (-not $mail -and $p.'001f3001') { $mail = -join ([char[]]@($p.'001f3001' | Where-Object { $_ -ne 0 })) }
                if ($mail) { $accounts.Add($mail.Trim()) }
            } catch { }
        }
    }
    if ($accounts.Count) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
        Set-Content -LiteralPath (Join-Path $dir 'account.txt') -Encoding UTF8 -Value (@(
            'Account Outlook configurati (le password NON sono qui: sul PC nuovo si rifa'' l''accesso).') + @($accounts | Sort-Object -Unique))
        $Log.Add("Outlook: $(@($accounts | Sort-Object -Unique).Count) account elencati (senza password)")
    }
    $psts = @(Get-ChildItem -LiteralPath $env:LOCALAPPDATA -Recurse -Include '*.pst', '*.ost' -File -ErrorAction SilentlyContinue) +
            @(@((Join-Path $env:USERPROFILE 'Documents'), [Environment]::GetFolderPath('MyDocuments')) | Where-Object { $_ } | Select-Object -Unique | ForEach-Object { Get-ChildItem -LiteralPath $_ -Recurse -Include '*.pst' -File -ErrorAction SilentlyContinue })
    if ($psts.Count) {
        $tot = ($psts | Measure-Object Length -Sum).Sum
        $Log.Add(("Outlook: trovati {0} archivi PST/OST ({1})" -f $psts.Count, (Format-FMSize ([double]$tot))))
        if (Read-FMYesNo ("Copiare anche gli archivi PST/OST ({0})? (s/n)" -f (Format-FMSize ([double]$tot)))) {
            $pdir = Join-Path $dir 'Archivi'; New-Item -ItemType Directory -Path $pdir -Force | Out-Null
            Wait-FMClosed @{ OUTLOOK = 'Outlook' }
            foreach ($f in $psts) { try { Copy-Item -LiteralPath $f.FullName -Destination (Get-FMFreeName $pdir $f.Name) -ErrorAction Stop } catch { $script:FMMissed.Add($f.FullName) } }
            Write-Host 'Nota: gli .ost si rigenerano da soli; per gli account IMAP/Exchange di solito non serve copiarli.' -ForegroundColor DarkCyan
        }
    }
}

function New-FMItemList {
    $up = $env:USERPROFILE
    $items = @(
        [pscustomobject]@{ Key = 'driver';   Name = 'Driver di terze parti'; Path = $null; Kind = 'driver' }
        [pscustomobject]@{ Key = 'desktop';  Name = 'Desktop';   Path = [Environment]::GetFolderPath('Desktop');      Kind = 'folder' }
        [pscustomobject]@{ Key = 'documenti';Name = 'Documenti'; Path = [Environment]::GetFolderPath('MyDocuments');  Kind = 'folder' }
        [pscustomobject]@{ Key = 'immagini'; Name = 'Immagini';  Path = [Environment]::GetFolderPath('MyPictures');   Kind = 'folder' }
        [pscustomobject]@{ Key = 'video';    Name = 'Video';     Path = [Environment]::GetFolderPath('MyVideos');     Kind = 'folder' }
        [pscustomobject]@{ Key = 'musica';   Name = 'Musica';    Path = [Environment]::GetFolderPath('MyMusic');      Kind = 'folder' }
        [pscustomobject]@{ Key = 'download'; Name = 'Download';  Path = (Get-FMDownloadsPath);                        Kind = 'folder' }
        [pscustomobject]@{ Key = 'browser';  Name = 'Preferiti ed estensioni browser (Chrome/Edge/Firefox)'; Path = $null; Kind = 'browser' }
        [pscustomobject]@{ Key = 'outlook';  Name = 'Posta Outlook (firme, account, archivi)'; Path = $null; Kind = 'outlook' }
    )
    Write-Host 'Analisi dei contenuti...'
    foreach ($i in $items) {
        if ($i.Kind -eq 'folder') {
            $m = Measure-FMFolder $i.Path
            Add-Member -InputObject $i -NotePropertyName Count -NotePropertyValue $m.Count
            Add-Member -InputObject $i -NotePropertyName Bytes -NotePropertyValue $m.Bytes
            Add-Member -InputObject $i -NotePropertyName Selected -NotePropertyValue ($m.Count -gt 0)
        } else {
            Add-Member -InputObject $i -NotePropertyName Count -NotePropertyValue $null
            Add-Member -InputObject $i -NotePropertyName Bytes -NotePropertyValue ([double]0)
            Add-Member -InputObject $i -NotePropertyName Selected -NotePropertyValue $true
        }
    }
    return $items
}

function Show-FMItems([object[]]$Items) {
    for ($i = 0; $i -lt $Items.Count; $i++) {
        $it = $Items[$i]
        $mark = if ($it.Selected) { 'X' } else { ' ' }
        $info = ''
        if ($it.Kind -eq 'folder') {
            if ($it.Count -gt 0) { $info = "{0} file, {1}" -f $it.Count, (Format-FMSize $it.Bytes) }
            else { $info = 'vuota' }
        }
        $color = if (-not $it.Selected) { 'DarkGray' } elseif ($it.Kind -eq 'folder' -and $it.Count -eq 0) { 'Yellow' } else { 'Gray' }
        Write-Host ('{0,3}. [{1}] {2,-52} {3}' -f ($i + 1), $mark, $it.Name, $info) -ForegroundColor $color
    }
    $sel = @($Items | Where-Object { $_.Selected })
    $tot = ($sel | Where-Object { $_.Kind -eq 'folder' } | Measure-Object Bytes -Sum).Sum
    Write-Host ''
    Write-Host ('Selezionati: {0}   Dati cartelle: ~{1} (driver/browser/posta in piu'')' -f $sel.Count, (Format-FMSize ([double]$tot))) -ForegroundColor Cyan
    Write-Host 'Comandi: numeri (es. 1,3,5) per selezionare/deselezionare   T = tutti   N = nessuno   I = salva   Q = esci' -ForegroundColor DarkCyan
}

function Invoke-FMSalvataggio {
    Write-Host ('FM SALVATAGGIO DATI {0}' -f $FMVersion) -ForegroundColor Cyan
    if (-not (Test-FMAdmin)) { Write-Warning 'Avviare come amministratore (serve per i driver e per i file in uso).' }
    $items = New-FMItemList

    while ($true) {
        Write-Host ''
        Show-FMItems $items
        $in = "$(Read-Host 'Scelta')".Trim(); $u = $in.ToUpperInvariant()
        if ($u -eq 'Q') { Write-Host 'Nessun salvataggio eseguito.'; return }
        if ($u -eq 'T') { foreach ($i in $items) { $i.Selected = $true }; continue }
        if ($u -eq 'N') { foreach ($i in $items) { $i.Selected = $false }; continue }
        if ($u -eq 'I') {
            if (-not @($items | Where-Object { $_.Selected }).Count) { Write-Host 'Niente selezionato.' -ForegroundColor Yellow; continue }
            break
        }
        $idx = ConvertFrom-FMSelection $in $items.Count
        if ($null -eq $idx) { Write-Host 'Scelta non valida.' -ForegroundColor Red; continue }
        foreach ($k in $idx) { $items[$k].Selected = -not $items[$k].Selected }
    }

    $root = Select-FMDestination 'i dati del cliente'
    if (-not $root) { Write-Host 'Annullato: nessuna copia.'; return }
    $dest = Join-Path $root ('FM-Salvataggio\{0}_{1}' -f (ConvertTo-FMSafeName $env:USERNAME), (Get-Date -Format 'yyyyMMdd-HHmm'))
    Write-Host ''
    Write-Host "Destinazione: $dest"
    $need = [double](@($items | Where-Object { $_.Selected -and $_.Kind -eq 'folder' }) | Measure-Object Bytes -Sum).Sum
    $disk = @(Get-FMDestinations | Where-Object { "$root".StartsWith($_.Root, [StringComparison]::OrdinalIgnoreCase) })
    if ($disk.Count -and $disk[0].Free -lt $need + 500MB) { Write-Warning "Spazio insufficiente: servono almeno $(Format-FMSize ($need + 500MB)), liberi $(Format-FMSize $disk[0].Free). Usare un disco piu' grande o togliere qualcosa."; return }
    if ($disk.Count -and $disk[0].FileSystem -match '^FAT') { Write-Warning 'Supporto FAT32: i file oltre 4 GB non ci stanno e verranno elencati alla fine.' }
    $script:FMMissed.Clear()
    if (-not (Read-FMYesNo 'Avviare la copia? (s/n)')) { Write-Host 'Annullato: nessuna copia.'; return }
    New-Item -ItemType Directory -Path $dest -Force | Out-Null

    $log = New-Object 'System.Collections.Generic.List[string]'
    foreach ($it in @($items | Where-Object { $_.Selected })) {
        Write-Host ("`n> {0}..." -f $it.Name) -ForegroundColor Cyan
        try {
            switch ($it.Kind) {
                'driver'  { Backup-FMDriver $dest $log }
                'folder'  { Backup-FMFolder $it.Path $dest $it.Name $log }
                'browser' { Backup-FMBrowsers $dest $log }
                'outlook' { Backup-FMOutlook $dest $log }
            }
        } catch { $log.Add("$($it.Name): errore - $($_.Exception.Message)") }
    }

    $size = (Get-ChildItem -LiteralPath $dest -Recurse -File -ErrorAction SilentlyContinue | Measure-Object Length -Sum).Sum
    Set-Content -LiteralPath (Join-Path $dest 'RIEPILOGO.txt') -Encoding UTF8 -Value (@(
        "Salvataggio Ferrum Machina - $env:COMPUTERNAME\$env:USERNAME - $(Get-Date -Format 'dd/MM/yyyy HH:mm')",
        "Totale copiato: $(Format-FMSize ([double]$size))", '') + $log + @($script:FMMissed | ForEach-Object { "NON COPIATO: $_" }))
    Write-Host "`n========== RIEPILOGO ==========" -ForegroundColor Cyan
    foreach ($l in $log) { Write-Host (' - ' + $l) }
    Write-Host ("Totale: {0} in {1}" -f (Format-FMSize ([double]$size)), $dest) -ForegroundColor Green
    if ($script:FMMissed.Count) {
        Write-Host "`nATTENZIONE, NON COPIATI ($($script:FMMissed.Count)):" -ForegroundColor Red
        foreach ($m in $script:FMMissed) { Write-Host " - $m" -ForegroundColor Red }
        Write-Host 'Chiudere i programmi aperti e ripetere, prima di reinstallare.' -ForegroundColor Red
    }
    Write-Host 'Controllare i dati sul supporto prima di reinstallare. La copia non ha modificato il PC di origine.'
}

Invoke-FMSalvataggio
