# FM Report finale 1.1 - Windows PowerShell 5.1 - Windows 10/11
# Riunisce i report lasciati dagli altri moduli in un solo foglio: verdetto, cosa resta da fare, cosa e' stato fatto.
# Nessuna domanda. I report riuniti vengono spostati dal Desktop all'archivio in ProgramData, mai cancellati.
$ErrorActionPreference = 'Stop'
$FMVersion = '1.1.0'
$FMDays = 7
$FMMaxBytes = 4MB
# Ordine nel foglio. Flow: P = Preparazione PC nuovo, T = Tagliando PC.
$FMModules = @(
    @{ Key = 'Radiografia'; Title = 'Controllo iniziale'; Ext = 'json'; Flow = 'T' }
    @{ Key = 'Aggiornamenti'; Title = 'Aggiornamenti di Windows'; Ext = 'html'; Flow = 'PT' }
    @{ Key = 'Debloat'; Title = 'Programmi superflui'; Ext = 'html'; Flow = 'PT' }
    @{ Key = 'Allestimento'; Title = 'Programmi installati'; Ext = 'html'; Flow = 'P' }
    @{ Key = 'Avvio'; Title = 'Programmi all''avvio'; Ext = 'txt'; Flow = 'PT' }
    @{ Key = 'Tagliando'; Title = 'Tagliando'; Ext = 'html'; Flow = 'T' }
    @{ Key = 'Collaudo'; Title = 'Collaudo'; Ext = 'html'; Flow = 'P' }
)
# Titoli delle tabelle che, nei report dei moduli, elencano lavoro ancora da fare.
$FMTodoTitles = @('Non riusciti', 'Da valutare a mano', 'Dispositivi ancora senza driver', 'Da togliere a mano', 'Da installare a mano')
$FMSidRe = '^S-1-(5-21|12-1)(-\d+)+$'

function Get-FMArchive { return (Join-Path $env:ProgramData 'FerrumMachina\Report') }

# --- Lettura dei report ---------------------------------------------------------------------------
# Dai file si prende solo testo: nessun pezzo di HTML viene ricopiato nel foglio finale.
function ConvertTo-FMText([string]$Html) {
    return ([Net.WebUtility]::HtmlDecode(($Html -replace '<br\s*/?>|</div>', ' ' -replace '<div[^>]*>', '. ' -replace '<[^>]+>', '')) -replace '\s+', ' ').Trim()
}

function New-FMPart { return [pscustomobject]@{ Status = 'ok'; Verdict = ''; Facts = @(); Todo = @(); Advice = @(); Tables = @() } }

function Read-FMHtmlReport([string]$Text) {
    $p = New-FMPart
    $i = $Text.IndexOf('<main>'); $j = $Text.LastIndexOf('</main>')
    if ($i -lt 0 -or $j -lt $i) { throw 'contenuto non riconosciuto' }
    $title = ''
    foreach ($m in [regex]::Matches($Text.Substring($i, $j - $i), '(?s)<h2>(?<h>.*?)</h2>|<p class="b (?<c>ok|warn|fail)">(?<p>.*?)</p>|<table>(?<t>.*?)</table>|<ul>(?<u>.*?)</ul>')) {
        if ($m.Groups['h'].Success) { $title = ConvertTo-FMText $m.Groups['h'].Value; continue }
        if ($m.Groups['p'].Success) {
            $t = ConvertTo-FMText $m.Groups['p'].Value; $c = $m.Groups['c'].Value
            $p.Verdict = ("$($p.Verdict) $t").Trim()
            if ($c -eq 'fail') { $p.Status = 'fail' } elseif ($c -eq 'warn' -and $p.Status -eq 'ok') { $p.Status = 'warn' }
            # Questi verdetti riassumono righe gia' elencate sotto; gli altri (per esempio "non finito") sono da fare loro stessi.
            if ($c -ne 'ok' -and $t -cnotmatch '^(Completato|DA CONTROLLARE|NON SUPERATO)') { $p.Todo += [pscustomobject]@{ Bad = ($c -eq 'fail'); Text = $t } }
            continue
        }
        $rows = @(); $flags = @()
        if ($m.Groups['u'].Success) { foreach ($l in [regex]::Matches($m.Groups['u'].Value, '(?s)<li>(.*?)</li>')) { $rows += , @(ConvertTo-FMText $l.Groups[1].Value); $flags += '' } }
        else {
            foreach ($r in [regex]::Matches($m.Groups['t'].Value, '(?s)<tr>(.*?)</tr>')) {
                $cells = @([regex]::Matches($r.Groups[1].Value, '(?s)<td(?<a>[^>]*)>(?<v>.*?)</td>'))
                if (-not $cells.Count) { continue }
                $rows += , @($cells | ForEach-Object { ConvertTo-FMText $_.Groups['v'].Value })
                $f = ''
                foreach ($x in $cells) { if ($x.Groups['a'].Value -match '\b(warn|fail)\b') { $f = $Matches[1] } }
                $flags += $f
            }
        }
        if (-not $rows.Count) { continue }
        if ($title -ceq 'Prima e dopo') { $p.Facts += @($rows | ForEach-Object { , @($_[0], "prima $($_[1]), dopo $($_[2])") }); continue }
        if ($title -eq 'Consigli') { $p.Advice += @($rows | ForEach-Object { $_[0] }); continue }
        for ($k = 0; $k -lt $rows.Count; $k++) {
            $r = @($rows[$k])
            if ($FMTodoTitles -ccontains $title) { $p.Todo += [pscustomobject]@{ Bad = $false; Text = $(if ($r.Count -gt 1) { "$($r[0]): $($r[1])" } else { "$($title): $($r[0])" }) } }
            elseif ($flags[$k]) { $p.Todo += [pscustomobject]@{ Bad = ($flags[$k] -eq 'fail'); Text = "$($r[0]): $($r[$r.Count - 1])" }; if ($p.Status -ne 'fail') { $p.Status = $flags[$k] } }
        }
        # Le righe a due colonne senza titolo sono il riassunto del modulo.
        if (-not $title -and @($rows | Where-Object { @($_).Count -ne 2 }).Count -eq 0) { $p.Facts += $rows }
        else { $p.Tables += [pscustomobject]@{ Title = $title; Rows = $rows } }
    }
    return $p
}

# La Radiografia fotografa il PC prima dei lavori. Guasti, schermate blu e licenza i lavori non li risolvono: sono da fare.
# Antivirus e driver video possono essersi sistemati da soli: da ricontrollare. Lo spazio lo misura gia' il Tagliando.
function Read-FMJsonReport([string]$Text) {
    $d = $Text | ConvertFrom-Json
    if ([string]$d.Tool -cne 'FM Radiografia') { throw 'contenuto non riconosciuto' }
    $p = New-FMPart; $rows = @()
    foreach ($s in @($d.Sections)) {
        foreach ($i in @($s.Items)) {
            if (@('crit', 'warn') -cnotcontains [string]$i.Status) { continue }
            $rows += , @([string]$i.Title, ("$($i.Value). $($i.Advice)").Trim(' .'))
            if ($i.Status -ne 'crit') { continue }
            $t = ("$($i.Title): $($i.Value). $($i.Advice)").Trim()
            if ($s.Id -eq 'batteria' -or $i.Title -ceq 'Memoria RAM') { $p.Advice += $t }
            elseif ($i.Title -match '^(Antivirus|Scheda video)') { $p.Todo += [pscustomobject]@{ Bad = $false; Text = "Ricontrollare, prima dei lavori risultava: $t" } }
            elseif (($s.Id -eq 'dischi' -and $i.Title -notmatch '^Volume ') -or @('Schermate blu', 'Spegnimenti improvvisi', 'Errori hardware (WHEA)', 'Licenza di Windows') -ccontains $i.Title) { $p.Todo += [pscustomobject]@{ Bad = $true; Text = $t }; $p.Status = 'fail' }
        }
    }
    $p.Verdict = "Prima dei lavori: $([int]$d.Critical) problemi e $([int]$d.Warnings) punti di attenzione."
    if ($rows.Count) { $p.Tables += [pscustomobject]@{ Title = 'Trovati prima dei lavori'; Rows = $rows } }
    return $p
}

function Read-FMTextReport([string]$Text) {
    $lines = $Text -split '\r?\n'
    if ($lines[0] -cnotmatch 'CONTROLLO AVVIO') { throw 'contenuto non riconosciuto' }
    $p = New-FMPart; $rows = @(); $in = $false; $done = 0
    foreach ($l in $lines) {
        if ($l -ceq 'MODIFICHE') { $in = $true; continue }
        if (-not $in) { continue }
        if (-not $l -or $l -clike 'Per annullare*') { break }
        # L'esito occupa 14 caratteri fissi e puo' contenere spazi ("Non riuscito").
        if ($l -match '^(?<o>.{14}) (?<n>\S.*?) \[[^\]]*\]\s*(?<x>.*)$') {
            $o = $Matches['o'].Trim()
            $rows += , @($Matches['n'], ("$o $($Matches['x'])").Trim())
            if ($o -match '^(Errore|Non )') { $p.Status = 'warn'; $p.Todo += [pscustomobject]@{ Bad = $false; Text = "$($rows[$rows.Count - 1][0]): $($rows[$rows.Count - 1][1])" } } else { $done++ }
        }
    }
    $p.Verdict = if ($done) { "$done programmi modificati all'avvio." } else { 'Nessuna modifica.' }
    if ($rows.Count) { $p.Tables += [pscustomobject]@{ Title = 'Modifiche'; Rows = $rows } }
    return $p
}

function Read-FMReport([object]$File) {
    try {
        if ($File.Length -gt $FMMaxBytes) { throw 'file troppo grande' }
        $t = [IO.File]::ReadAllText($File.Path)
        $p = switch ($File.Ext) { 'json' { Read-FMJsonReport $t } 'txt' { Read-FMTextReport $t } default { Read-FMHtmlReport $t } }
    } catch {
        $p = New-FMPart; $p.Status = 'warn'; $p.Verdict = "Report non leggibile: $(([string]$_.Exception.Message).Trim())"
        $p.Todo = @([pscustomobject]@{ Bad = $false; Text = "Report non leggibile, aprirlo a mano: $($File.Name)" })
    }
    return $p
}

# --- Ricerca dei file -----------------------------------------------------------------------------
# Desktop pubblico, di chi ha avviato FM e di chi sta usando il PC, piu' l'archivio di un report finale precedente.
function Get-FMFolders {
    $out = @([Environment]::GetFolderPath('CommonDesktopDirectory'), [Environment]::GetFolderPath('Desktop'), (Get-FMArchive))
    try {
        $session = (Get-Process -Id $PID).SessionId
        foreach ($s in @(Get-CimInstance -ClassName Win32_Process -Filter "Name='explorer.exe'" -ErrorAction Stop | Where-Object { $_.SessionId -eq $session })) {
            $sid = [string](Invoke-CimMethod -InputObject $s -MethodName GetOwnerSid -ErrorAction Stop).Sid
            if ($sid -notmatch $FMSidRe) { continue }
            $prof = [string](Get-ItemProperty -LiteralPath "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList\$sid" -ErrorAction Stop).ProfileImagePath
            $k = [Microsoft.Win32.Registry]::Users.OpenSubKey("$sid\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders")
            if ($k) { try { $out += ([string]$k.GetValue('Desktop', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)) -replace '(?i)%USERPROFILE%', $prof.Replace('$', '$$') } finally { $k.Close() } }
        }
    } catch { $null = $_ }
    return @($out | Where-Object { $_ -and [IO.Directory]::Exists($_) } | Select-Object -Unique)
}

# La data e' quella nel nome del file, scritta dal modulo all'inizio del lavoro.
function Find-FMReports([string[]]$Folders, [datetime]$Now) {
    $out = @()
    foreach ($d in $Folders) {
        foreach ($f in @(Get-ChildItem -LiteralPath $d -Filter 'FM_*' -File -ErrorAction SilentlyContinue)) {
            if ($f.Name -notmatch '^FM_(?<k>[A-Za-z]+)_.*_(?<d>\d{8}_\d{6})\.(?<e>html|json|txt)$') { continue }
            $key = $Matches['k']; $ext = $Matches['e']; $stamp = $Matches['d']
            $mod = $FMModules | Where-Object { $_.Key -eq $key }
            if (-not $mod) { continue }
            $date = [datetime]::MinValue
            if (-not [datetime]::TryParseExact($stamp, 'yyyyMMdd_HHmmss', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$date)) { continue }
            if ($date -lt $Now.AddDays(-$FMDays) -or $date -gt $Now.AddHours(1)) { continue }
            # La Radiografia lascia anche l'HTML: non si legge, ma si archivia insieme al suo json.
            if (@($out | Where-Object { $_.Name -eq $f.Name }).Count) { continue }
            if ($f.Attributes -band [IO.FileAttributes]::ReparsePoint) { continue }
            $out += [pscustomobject]@{ Key = $mod.Key; Ext = $ext; Read = ($ext -eq $mod.Ext); Date = $date; Path = $f.FullName; Name = $f.Name; Length = $f.Length }
        }
    }
    return $out
}

# --- Riunione -------------------------------------------------------------------------------------
function Test-FMPendingReboot {
    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { return $true }
    return (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired')
}
function Test-FMUpdating {
    if (-not (Test-Path -LiteralPath (Join-Path $env:ProgramData 'FerrumMachina\UpdateManager\motore.ps1'))) { return $false }
    try { return [bool](Get-ScheduledTask -TaskName 'FerrumMachina Update Manager' -ErrorAction Stop) } catch { return $false }
}

function New-FMFinal([object[]]$Files, [object]$Pc, [datetime]$Now) {
    $r = [pscustomobject]@{ Pc = $Pc; Now = $Now; Flow = ''; Modules = @(); Todo = @(); Advice = @(); Notes = @(); Css = 'ok'; Verdict = '' }
    foreach ($m in $FMModules) {
        $runs = @($Files | Where-Object { $_.Key -eq $m.Key -and $_.Read } | Sort-Object Date -Descending)
        if (-not $runs.Count) { continue }
        # Vale l'ultima esecuzione; le precedenti restano nel dettaglio, senza contare tra le cose da fare.
        $last = Read-FMReport $runs[0]
        $old = @($runs | Select-Object -Skip 1 | ForEach-Object { [pscustomobject]@{ Date = $_.Date; Part = (Read-FMReport $_) } })
        $r.Modules += [pscustomobject]@{ Key = $m.Key; Title = $m.Title; Date = $runs[0].Date; Part = $last; Old = $old }
        foreach ($t in $last.Todo) { $r.Todo += [pscustomobject]@{ Bad = $t.Bad; Where = $m.Title; Text = $t.Text } }
        $r.Advice += $last.Advice
    }
    $have = @($r.Modules | ForEach-Object { $_.Key })
    $isP = ($have -contains 'Allestimento' -or $have -contains 'Collaudo'); $isT = ($have -contains 'Tagliando')
    $flow = if ($isP -and -not $isT) { 'P' } elseif ($isT -and -not $isP) { 'T' } else { '' }
    if ($flow) {
        $r.Flow = if ($flow -eq 'P') { 'Preparazione PC nuovo' } else { 'Tagliando PC' }
        foreach ($m in @($FMModules | Where-Object { $_.Flow.Contains($flow) -and $have -notcontains $_.Key })) { $r.Todo += [pscustomobject]@{ Bad = $false; Where = $m.Title; Text = 'Nessun report trovato: il passo non risulta eseguito.' } }
    }
    $left = 0; foreach ($m in $r.Modules) { foreach ($t in $m.Part.Tables) { if ($t.Title -ceq 'Lasciati: da valutare') { $left += $t.Rows.Count } } }
    if ($left) { $r.Notes += "Programmi superflui: $left lasciati, decide il tecnico. Elenco nei dettagli." }
    if (Test-FMUpdating) { $r.Todo += [pscustomobject]@{ Bad = $true; Where = 'Aggiornamenti di Windows'; Text = 'Update Manager sta ancora lavorando: aspettare la fine e rifare il report finale.' } }
    elseif ((Test-FMPendingReboot) -or @($r.Modules | Where-Object { $_.Date -gt $Pc.Boot -and @($_.Part.Facts | Where-Object { $_[0] -ceq 'Riavvio' -and $_[1] -ceq 'Necessario' }).Count }).Count) { $r.Todo += [pscustomobject]@{ Bad = $false; Where = 'Windows'; Text = 'Riavviare il PC.' } }
    $n = $r.Todo.Count
    if (@($r.Todo | Where-Object { $_.Bad }).Count) { $r.Css = 'fail'; $r.Verdict = "NON PRONTO: ci sono problemi da risolvere ($n in tutto)." }
    elseif ($n) { $r.Css = 'warn'; $r.Verdict = "DA COMPLETARE: $(if ($n -eq 1) { 'resta una cosa' } else { "restano $n cose" }) da sistemare." }
    else { $r.Verdict = 'PRONTO: tutto completato.' }
    return $r
}

# --- Foglio ---------------------------------------------------------------------------------------
function Get-FMReportHtml([object]$R) {
    $e = { param($t) [Net.WebUtility]::HtmlEncode([string]$t) }
    $sb = New-Object Text.StringBuilder
    $add = { param($t) [void]$sb.Append($t) }
    $table = { param($rows) & $add '<table>'; foreach ($x in $rows) { & $add '<tr>'; foreach ($c in @($x)) { & $add ('<td>' + (& $e $c) + '</td>') }; & $add '</tr>' }; & $add '</table>' }
    $detail = { param($p) foreach ($t in $p.Tables) { if ($t.Title) { & $add ('<h4>' + (& $e $t.Title) + '</h4>') }; & $table $t.Rows } }
    & $add ('<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Report finale ' + (& $e $R.Pc.Computer) + '</title><style>')
    & $add 'body{font:16px/1.5 "Segoe UI",Arial,sans-serif;color:#1d2329;background:#eef1f3;margin:0}main{max-width:820px;margin:24px auto;background:#fff;padding:32px 40px}h1{margin:0;font-size:28px}h2{font-size:19px;margin:30px 0 8px}h3{font-size:16px;margin:0}h4{font-size:15px;margin:14px 0 4px}.sub{color:#56616b;margin:4px 0 0}.v{font-size:20px;font-weight:600;margin:20px 0 0}table{border-collapse:collapse;width:100%}td{text-align:left;padding:7px 8px;border-bottom:1px solid #dde2e6;vertical-align:top;overflow-wrap:anywhere}td:first-child{width:40%}.ok{color:#17703a}.warn{color:#935800}.fail{color:#b3261e}li{margin:6px 0;overflow-wrap:anywhere}section{border-top:1px solid #dde2e6;padding:14px 0}section p{margin:2px 0 6px}summary{cursor:pointer;color:#56616b}footer{margin-top:30px;color:#56616b;font-size:13px}@media(max-width:600px){main{margin:0;padding:20px 16px}}@media print{body{background:#fff}main{margin:0;padding:0;max-width:none}section,li{break-inside:avoid}details{display:none}}'
    & $add ('</style></head><body><main><h1>Report finale</h1><p class="sub">' + (& $e "$($R.Pc.Computer) - $($R.Pc.Model) - $($R.Pc.Windows)") + '<br>' + (& $e "$(if ($R.Flow) { "$($R.Flow) - " })$($R.Now.ToString('dd/MM/yyyy HH:mm'))") + '</p>')
    & $add ('<p class="v ' + $R.Css + '">' + (& $e $R.Verdict) + '</p>')
    if ($R.Todo.Count) {
        & $add '<h2>Da fare</h2><ul>'
        foreach ($t in @(@($R.Todo | Where-Object { $_.Bad }) + @($R.Todo | Where-Object { -not $_.Bad }))) { & $add ('<li' + $(if ($t.Bad) { ' class="fail"' }) + '><b>' + (& $e $t.Where) + '</b> - ' + (& $e $t.Text) + '</li>') }
        & $add '</ul>'
    }
    if ($R.Advice.Count) { & $add '<h2>Consigli</h2><ul>'; foreach ($a in $R.Advice) { & $add ('<li>' + (& $e $a) + '</li>') }; & $add '</ul>' }
    & $add '<h2>Lavori eseguiti</h2>'
    foreach ($m in $R.Modules) {
        & $add ('<section><h3>' + (& $e $m.Title) + '</h3><p class="' + $m.Part.Status + '">' + (& $e $m.Part.Verdict) + '</p>')
        if ($m.Part.Facts.Count) { & $table $m.Part.Facts }
        if ($m.Part.Tables.Count) { & $add '<details><summary>Dettagli</summary>'; & $detail $m.Part; & $add '</details>' }
        foreach ($o in $m.Old) { & $add ('<details><summary>Esecuzione precedente del ' + (& $e $o.Date.ToString('dd/MM/yyyy HH:mm')) + '</summary><p>' + (& $e $o.Part.Verdict) + '</p>'); if ($o.Part.Facts.Count) { & $table $o.Part.Facts }; & $detail $o.Part; & $add '</details>' }
        & $add '</section>'
    }
    foreach ($x in $R.Notes) { & $add ('<p class="sub">' + (& $e $x) + '</p>') }
    & $add ('<footer>Ferrum Machina, Report finale ' + $FMVersion + '</footer></main></body></html>')
    return $sb.ToString()
}

function Save-FMReport([object]$R) {
    $name = 'FM_Report_{0}_{1}.html' -f ($R.Pc.Computer -replace '[^A-Za-z0-9_-]', '_'), $R.Now.ToString('yyyyMMdd_HHmmss')
    $file = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) $name
    [IO.File]::WriteAllText($file, (Get-FMReportHtml $R), (New-Object Text.UTF8Encoding($true)))
    return $file
}

# Copia e poi toglie l'originale (cosi' il file prende i permessi dell'archivio), senza mai sovrascrivere.
function Move-FMReports([object[]]$Files) {
    $dir = Get-FMArchive; $n = 0
    try {
        [void][IO.Directory]::CreateDirectory($dir)
        if ((New-Object IO.DirectoryInfo $dir).Attributes -band [IO.FileAttributes]::ReparsePoint) { return 0 }
    } catch { return 0 }
    foreach ($f in $Files) {
        if ([IO.Path]::GetDirectoryName($f.Path) -eq $dir) { continue }
        try { [IO.File]::Copy($f.Path, (Join-Path $dir $f.Name), $false); [IO.File]::Delete($f.Path); $n++ } catch { $null = $_ }
    }
    return $n
}

# --- Sessione -------------------------------------------------------------------------------------
function Get-FMPc {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem; $cs = Get-CimInstance -ClassName Win32_ComputerSystem
    return [pscustomobject]@{ Computer = [string]$env:COMPUTERNAME; Model = ("$($cs.Manufacturer) $($cs.Model)").Trim(); Windows = ([string]$os.Caption -replace '^Microsoft ', ''); Boot = [datetime]$os.LastBootUpTime }
}

function Start-FMSession {
    Write-Host "FM REPORT FINALE $FMVersion" -ForegroundColor Cyan
    $now = Get-Date
    $files = @(Find-FMReports @(Get-FMFolders) $now)
    if (-not @($files | Where-Object { $_.Read }).Count) { Write-Warning "Nessun report di Ferrum Machina degli ultimi $FMDays giorni su questo PC: prima avviare le lavorazioni."; return }
    $r = New-FMFinal $files (Get-FMPc) $now
    foreach ($m in $r.Modules) { Write-Host ("  {0}: {1}" -f $m.Title, $m.Part.Verdict) -ForegroundColor $(switch ($m.Part.Status) { 'ok' { 'Green' } 'warn' { 'Yellow' } default { 'Red' } }) }
    Write-Host "`n========== $($r.Verdict) ==========" -ForegroundColor $(switch ($r.Css) { 'ok' { 'Green' } 'warn' { 'Yellow' } default { 'Red' } })
    foreach ($t in $r.Todo) { Write-Host "  - $($t.Where): $($t.Text)" }
    $file = Save-FMReport $r
    Write-Host "`nReport finale sul Desktop: $file" -ForegroundColor Green
    # Solo dopo aver salvato il foglio finale.
    $n = Move-FMReports $files
    if ($n) { Write-Host "I $n file dei singoli moduli sono ora in $(Get-FMArchive)" }
    try { Start-Process -FilePath $file } catch { Write-Warning "Report non aperto: $($_.Exception.Message)" }
}

function Test-FMHost {
    if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Warning 'Avviare come amministratore.'; return $false }
    if ($PSVersionTable.PSVersion.Major -lt 5) { Write-Warning 'Serve Windows PowerShell 5.1.'; return $false }
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
        $native = Join-Path $env:windir 'Sysnative\WindowsPowerShell\v1.0\powershell.exe'
        if (-not $PSCommandPath -or -not (Test-Path -LiteralPath $native)) { Write-Warning 'Avviare con Windows PowerShell nativo a 64 bit.'; return $false }
        & $native -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
        return $false
    }
    return $true
}

function Invoke-FMReport {
    if (-not (Test-FMHost)) { return }
    Start-FMSession
}

Invoke-FMReport
