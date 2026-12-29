# Test del Report finale (eseguibili anche con pwsh su Linux). I report letti sono generati dai motori veri degli altri moduli:
# se uno di loro cambia formato, questi test falliscono.
# Uso: pwsh -NoProfile -File tools/report/tests/Report.Tests.ps1
param([string]$Keep = '')
$ErrorActionPreference = 'Stop'
$tools = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
function Get-Defs([string]$Text) {
    $t = $null; $e = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($Text, [ref]$t, [ref]$e)
    if ($e.Count) { throw "Errori di sintassi: $($e[0])" }
    return (@(foreach ($s in $ast.EndBlock.Statements) { if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { $s.Extent.Text } }) -join "`n")
}
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; [Console]::WriteLine("FALLITO: $Msg") } }
function O([hashtable]$H) { return [pscustomobject]$H }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('fmrep_' + [guid]::NewGuid().ToString('N'))
$desk = Join-Path $tmp 'desk'; $user = Join-Path $tmp 'user'
foreach ($d in $desk, $user) { [void][IO.Directory]::CreateDirectory($d) }
$env:ProgramData = Join-Path $tmp 'pd'; $env:SystemDrive = 'C:'; $env:COMPUTERNAME = 'PC1'
$now = Get-Date; $script:now = $now
function Stamp([int]$MinutesAgo) { return $script:now.AddMinutes(-$MinutesAgo).ToString('yyyyMMdd_HHmmss') }
function Put([string]$Dir, [string]$Name, [string]$Text) { [IO.File]::WriteAllText((Join-Path $Dir $Name), $Text, (New-Object Text.UTF8Encoding($true))) }
# Esegue un blocco con le funzioni di un altro motore, senza sporcare questo test.
function With([string]$Engine, [scriptblock]$Do) { $defs = Get-Defs (Get-Content -Raw -LiteralPath (Join-Path $tools $Engine)); return (& { . ([scriptblock]::Create($defs)); & ([scriptblock]::Create($Do.ToString())) }) }

# --- Report veri dei moduli
$updOk = With 'update/FM_Update_Manager.ps1' {
    . Set-FMConstants
    function Get-FMSummary { return [pscustomobject]@{ Ok = @([pscustomobject]@{ title = 'KB1 & <b>'; kind = 'windows' }); Ko = @(); Manual = @() } }
    Get-FMReportHtml ([pscustomobject]@{ computer = 'PC1'; model = 'HP'; windows = 'Windows 11'; started = '2026-12-29 10:00:00'; finished = '2026-12-29 11:00:00'; status = 'finito'; reason = ''; build_before = '26100.1'; build_after = '26200.2'; reboots = 2; no_driver = @() })
}
$updBad = With 'update/FM_Update_Manager.ps1' {
    . Set-FMConstants
    function Get-FMItemReason { return 'errore di rete' }
    function Get-FMSummary { return [pscustomobject]@{ Ok = @(); Ko = @([pscustomobject]@{ title = 'KB9'; kind = 'windows' }); Manual = @([pscustomobject]@{ title = 'BIOS HP'; why = @($FMSkip.Keys)[0] }) } }
    Get-FMReportHtml ([pscustomobject]@{ computer = 'PC1'; model = 'HP'; windows = 'Windows 11'; started = '2026-12-29 10:00:00'; finished = '2026-12-29 11:00:00'; status = 'finito'; reason = ''; build_before = '1'; build_after = '2'; reboots = 0; no_driver = @('Lettore impronte') })
}
$debText = {
    param($Status, $Ko)
    $r = @([pscustomobject]@{ Name = 'Candy Crush'; Kind = 'AppX'; Outcome = 'Rimosso'; Note = '' }); if ($Ko) { $r += [pscustomobject]@{ Name = 'McAfee LiveSafe'; Kind = 'Desktop'; Outcome = 'Ancora presente'; Note = 'serve il codice' } }
    Get-FMReportHtml ([pscustomobject]@{ Computer = 'PC1'; Model = 'HP'; Os = '11'; Started = (Get-Date); Status = $Status; Results = $r; Planned = 2; Mode = @($FMModes.Keys)[0]; Reboot = $false; Defender = ''; Left = @(); Unknown = @(); Database = '0.7.0' })
}
$debOk = With 'debloat/FM_Debloat_Modern.ps1' ([scriptblock]::Create("& { $debText } 'finito' `$false"))
$debKo = With 'debloat/FM_Debloat_Modern.ps1' ([scriptblock]::Create("& { $debText } 'finito' `$true"))
$debCut = With 'debloat/FM_Debloat_Modern.ps1' ([scriptblock]::Create("& { $debText } 'incorso' `$false"))
$setText = { param($Bad) $r = @([pscustomobject]@{ Name = '7-Zip'; Outcome = 'Installato'; Note = ''; Reboot = $false }); if ($Bad) { $r += [pscustomobject]@{ Name = 'VLC'; Outcome = 'Errore'; Note = 'codice 5'; Reboot = $false } }
    Get-FMReportHtml ([pscustomobject]@{ Computer = 'PC1'; Started = (Get-Date); Status = 'finito'; Results = $r; Planned = 2; McAfee = $(if ($Bad) { @('McAfee WebAdvisor') } else { @() }); Adobe = @() }) }
$setOk = With 'setup/FM_Allestimento.ps1' ([scriptblock]::Create("& { $setText } `$false"))
$setKo = With 'setup/FM_Allestimento.ps1' ([scriptblock]::Create("& { $setText } `$true"))
$tagText = { param($Done, $Bad) $r = @([pscustomobject]@{ Title = 'File temporanei'; Status = 'ok'; Note = 'Eliminati 5 file' }); if ($Bad) { $r += [pscustomobject]@{ Title = 'Ripara i file di sistema (SFC)'; Status = 'warn'; Note = 'Saltato, serve prima un riavvio' } }
    Get-FMReportHtml ([pscustomobject]@{ Pc = [pscustomobject]@{ Computer = 'PC1'; Model = 'HP'; Caption = 'Windows 10'; Boot = 70 }; Start = (Get-Date); FreeBefore = 40GB; FreeAfter = 52GB; Done = $Done; Results = $r; Advice = @('Passare a un SSD.') }) }
$tagOk = With 'tagliando/FM_Tagliando.ps1' ([scriptblock]::Create("& { $tagText } `$true `$false"))
$tagKo = With 'tagliando/FM_Tagliando.ps1' ([scriptblock]::Create("& { $tagText } `$true `$true"))
$tagCut = With 'tagliando/FM_Tagliando.ps1' ([scriptblock]::Create("& { $tagText } `$false `$false"))
$colText = { param($Done, $Status) $i = @((New-FMItem 'ok' 'Internet' 'Funzionante')); if ($Status) { $i += New-FMItem $Status 'Memoria sotto sforzo' '3 errori' 'Provare un modulo alla volta.' }
    Get-FMReportHtml ([pscustomobject]@{ Computer = 'PC1'; Model = 'HP'; Started = (Get-Date); Phase = 'processore sotto sforzo'; Done = $Done; Items = $i }) }
$colOk = With 'collaudo/FM_Collaudo.ps1' ([scriptblock]::Create("& { $colText } `$true ''"))
$colBad = With 'collaudo/FM_Collaudo.ps1' ([scriptblock]::Create("& { $colText } `$true 'crit'"))
$colCut = With 'collaudo/FM_Collaudo.ps1' ([scriptblock]::Create("& { $colText } `$false ''"))
$avv = With 'avvio/FM_Controllo_Avvio.ps1' {
    $x = @(@('Spento', 'Spotify [beta]', ''), @('Non riuscito', 'Steam', 'risulta ancora acceso'), @('Riattivato', 'OneDrive', '')) | ForEach-Object { [pscustomobject]@{ Outcome = $_[0]; Label = $_[1]; Kind = 'Registro'; Scope = 'utente'; Note = $_[2] } }
    Get-FMReportText ([pscustomobject]@{ Computer = 'PC1'; Caption = 'W'; Build = 1 }) 'db' @() $x
}
$rad = With 'radiografia/FM_Radiografia.ps1' {
    $script:FMNow = Get-Date; $script:FMSections = New-Object 'System.Collections.Generic.List[object]'; $script:FMInfo = @{ Computer = 'HP'; Windows = 'W10' }
    $a = New-FMSection 'dischi' 'Dischi' ''; Add-FMItem $a 'crit' 'Disco 0' 'guasto' '' 'Sostituirlo.'
    $b = New-FMSection 'sicurezza' 'Sicurezza' ''; Add-FMItem $b 'crit' 'Antivirus' 'nessuno' '' 'Attivarlo'; Add-FMItem $b 'ok' 'Firewall' 'attivo'
    Add-FMItem $a 'crit' 'Volume C:' '2 GB'; $c = New-FMSection 'batteria' 'Batteria' ''; Add-FMItem $c 'crit' 'Batteria' '30%'; $d = New-FMSection 'stabilita' 'S' ''; Add-FMItem $d 'crit' 'Schermate blu' '4'
    Get-FMReportData | ConvertTo-Json -Depth 12
}

# --- Motore del report finale
$pkg = Get-Content -Raw -LiteralPath (Join-Path $tools '../Windows/Diagnostica/FM_Report_Finale.fmp') | ConvertFrom-Json
$cmd = $pkg.commands[0].command
. ([scriptblock]::Create((Get-Defs $cmd)))
Assert ($cmd.TrimEnd().EndsWith('Invoke-FMReport') -and $cmd -notmatch 'Read-Host|ReadKey') 'avvio, nessuna domanda'
$script:pending = $false; $script:updating = $false
function Test-FMPendingReboot { return $script:pending }
function Test-FMUpdating { return $script:updating }

# 1. Lettura dei singoli formati
$p = Read-FMHtmlReport $updOk
Assert ($p.Status -eq 'ok' -and $p.Todo.Count -eq 0 -and $p.Facts.Count -eq 4 -and $p.Facts[0][1] -match '26100.1 . 26200.2') 'aggiornamenti riusciti'
Assert ($p.Tables[0].Rows[0][0] -ceq 'KB1 & <b>') 'testo decodificato'
$p = Read-FMHtmlReport $updBad
Assert ($p.Status -eq 'warn' -and $p.Todo.Count -eq 3 -and $p.Todo[0].Text -eq 'KB9: errore di rete' -and $p.Todo[2].Text -eq 'Dispositivi ancora senza driver: Lettore impronte') "aggiornamenti: $(@($p.Todo | ForEach-Object Text) -join ' | ')"
Assert ((Read-FMHtmlReport $debOk).Todo.Count -eq 0) 'debloat riuscito'
$p = Read-FMHtmlReport $debKo; Assert ($p.Todo.Count -eq 1 -and $p.Todo[0].Text -eq 'McAfee LiveSafe: serve il codice' -and -not $p.Todo[0].Bad) 'debloat: da togliere a mano'
$p = Read-FMHtmlReport $debCut; Assert ($p.Status -eq 'fail' -and $p.Todo[0].Bad -and $p.Todo[0].Text -match 'non terminata') 'debloat interrotto'
Assert ((Read-FMHtmlReport $setOk).Todo.Count -eq 0) 'allestimento riuscito'
$p = Read-FMHtmlReport $setKo; Assert ($p.Todo.Count -eq 2 -and @($p.Todo | Where-Object { $_.Text -match 'McAfee WebAdvisor' -and $_.Bad }).Count -eq 1 -and @($p.Todo | Where-Object { $_.Text -eq 'VLC: codice 5' }).Count -eq 1) 'allestimento: errori e McAfee'
$p = Read-FMHtmlReport $tagOk; Assert ($p.Todo.Count -eq 0 -and $p.Advice.Count -eq 1 -and $p.Facts[0][1] -match '^prima 40.0 GB, dopo 52.0 GB') "tagliando: $($p.Facts[0][1])"
$p = Read-FMHtmlReport $tagKo; Assert ($p.Status -eq 'warn' -and $p.Todo.Count -eq 1 -and $p.Todo[0].Text -match '^Ripara i file.*: Saltato') 'tagliando: operazione da ripetere'
Assert ((Read-FMHtmlReport $tagCut).Todo[0].Text -match 'non ancora finito') 'tagliando interrotto'
Assert ((Read-FMHtmlReport $colOk).Todo.Count -eq 0) 'collaudo superato'
$p = Read-FMHtmlReport $colBad; Assert ($p.Status -eq 'fail' -and $p.Todo.Count -eq 1 -and $p.Todo[0].Bad -and $p.Todo[0].Text -eq 'Memoria sotto sforzo: 3 errori. Provare un modulo alla volta.') "collaudo: $($p.Todo[0].Text)"
Assert ((Read-FMHtmlReport $colCut).Todo[0].Text -match 'ferma a: processore') 'collaudo interrotto'
$p = Read-FMTextReport $avv; Assert ($p.Verdict -match '^2 programmi' -and $p.Todo.Count -eq 1 -and $p.Todo[0].Text -eq 'Steam: Non riuscito risulta ancora acceso' -and $p.Tables[0].Rows.Count -eq 3) "avvio: $($p.Verdict) $($p.Todo[0].Text)"
$p = Read-FMJsonReport $rad; Assert (@($p.Todo | Where-Object Bad).Count -eq 2 -and $p.Todo[0].Text -match '^Disco 0' -and @($p.Todo | Where-Object { -not $_.Bad -and $_.Text -match '^Ricontrollare.*Antivirus' }).Count -eq 1 -and $p.Advice.Count -eq 1 -and $p.Tables[0].Rows.Count -eq 5) "radiografia: $(@($p.Todo | ForEach-Object Text) -join ' | ')"

# I titoli su cui si basano le regole devono esistere davvero nella Radiografia.
$src = Get-Content -Raw -LiteralPath (Join-Path $tools 'radiografia/FM_Radiografia.ps1')
foreach ($t in "'Memoria RAM'", "'Antivirus'", "'Scheda video'", '"Volume {0}', "'Schermate blu'", "'Spegnimenti improvvisi'", "'Errori hardware (WHEA)'", "'Licenza di Windows'", "'batteria'", "'dischi'") { Assert ($src.Contains($t)) "titolo della Radiografia: $t" }

# 2. Ricerca
Put $desk "FM_Debloat_PC_1_$(Stamp 200).html" $debKo; Put $desk "FM_Debloat_PC_1_$(Stamp 100).html" $debOk
Put $desk "FM_Aggiornamenti_PC1_$(Stamp 300).html" $updOk; Put $desk "FM_Allestimento_PC1_$(Stamp 60).html" $setOk
Put $desk "FM_Collaudo_PC1_$(Stamp 30).html" $colOk; Put $desk "FM_Avvio_PC1_$(Stamp 40).txt" ($avv -replace '(?m)^Non riuscito.*\r?\n', '')
Put $desk "FM_Tagliando_PC1_$(Stamp 14400).html" $tagKo; Put $desk 'FM_Foto_20261229_101010.html' 'x'; Put $desk 'FM_Debloat_PC1_99999999_999999.html' 'x'; Put $desk 'vacanze.html' 'x'
$f = @(Find-FMReports @($desk, $user) $now)
Assert ($f.Count -eq 6) "trovati solo report validi e recenti: $($f.Count)"
$pc = O @{ Computer = 'PC-<X>'; Model = 'HP & C'; Windows = 'Windows 11'; Boot = $now.AddMinutes(-50) }

# 3. Verdetti
$r = New-FMFinal $f $pc $now
Assert ($r.Css -eq 'ok' -and $r.Verdict -match '^PRONTO' -and $r.Flow -eq 'Preparazione PC nuovo') "preparazione completa: $($r.Verdict) $(@($r.Todo | ForEach-Object Text) -join ' | ')"
Assert (@($r.Modules | Where-Object Key -eq 'Debloat')[0].Old.Count -eq 1) 'esecuzione precedente nel dettaglio, senza pesare sul verdetto'
$html = Get-FMReportHtml $r
Assert ($html.Contains('PC-&lt;X&gt;') -and $html.Contains('KB1 &amp; &lt;b&gt;') -and $html.Contains('Esecuzione precedente')) 'foglio protetto'
Assert ((@($r.Modules | ForEach-Object Key) -join ',') -eq 'Aggiornamenti,Debloat,Allestimento,Avvio,Collaudo') 'ordine dei lavori'
$script:pending = $true; $x = New-FMFinal $f $pc $now; Assert ($x.Css -eq 'warn' -and $x.Verdict -match 'resta una cosa') 'riavvio in sospeso'; $script:pending = $false
$fr = @(Find-FMReports @($desk) $now); Put $desk "FM_Debloat_PC_1_$(Stamp 100).html" $debOk.Replace('Non richiesto', 'Necessario')
Assert ((New-FMFinal $fr $pc $now).Css -eq 'ok') 'riavvio chiesto e gia'' fatto'
$pc.Boot = $now.AddMinutes(-500); Assert (@((New-FMFinal $fr $pc $now).Todo | Where-Object Text -eq 'Riavviare il PC.').Count -eq 1) 'riavvio chiesto e non fatto'
$pc.Boot = $now.AddMinutes(-50); Put $desk "FM_Debloat_PC_1_$(Stamp 100).html" $debOk
$script:updating = $true; Assert ((New-FMFinal $f $pc $now).Css -eq 'fail') 'aggiornamenti ancora in corso'; $script:updating = $false
$x = New-FMFinal @($f | Where-Object { $_.Key -ne 'Aggiornamenti' -and $_.Key -ne 'Debloat' }) $pc $now
Assert ((@($x.Todo | ForEach-Object Where) -join ',') -eq 'Aggiornamenti di Windows,Programmi superflui' -and $x.Notes.Count -eq 0) 'passi saltati segnalati'
Put $user "FM_Tagliando_PC1_$(Stamp 10).html" $tagOk; Put $user "FM_Radiografia_PC1_$(Stamp 400).json" $rad; Put $user "FM_Radiografia_PC1_$(Stamp 400).html" '<html>'; Put $user "FM_Avvio_PC1_$(Stamp 350).txt" $avv
$g = @(Find-FMReports @($user) $now); $x = New-FMFinal $g $pc $now
Assert ($x.Flow -eq 'Tagliando PC' -and $x.Css -eq 'fail' -and $x.Advice.Count -eq 2 -and $x.Todo.Count -eq 6) "tagliando: $(@($x.Todo | ForEach-Object Text) -join ' | ')"
Put $user "FM_Collaudo_PC1_$(Stamp 5).html" 'troncato'; $x = New-FMFinal @(Find-FMReports @($user) $now) $pc $now
Assert (@($x.Todo | Where-Object { $_.Text -match 'non leggibile' }).Count -eq 1) 'report rovinato segnalato, gli altri restano'
[IO.File]::Delete((Join-Path $user "FM_Collaudo_PC1_$(Stamp 5).html"))
$evil = $setOk.Replace('7-Zip', '7-Zip<script>alert(1)</script><img src=x onerror=y>')
$e1 = O @{ Pc = $pc; Now = $now; Flow = ''; Todo = @(); Advice = @(); Notes = @(); Css = 'ok'; Verdict = 'x'; Modules = @(O @{ Title = 'A'; Part = (Read-FMHtmlReport $evil); Old = @() }) }
Assert ((Get-FMReportHtml $e1) -notmatch '<script|<img') 'nessun codice copiato dai report'

# 4. Sessione completa, spostamento e rilancio
$script:screen = ''; $script:opened = ''
function Write-Host { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) $script:screen += "$($Rest[0])`n" }
function Write-Warning { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) $script:screen += "$($Rest[0])`n" }
function Start-Process { param($FilePath) $script:opened = $FilePath }
function Get-FMArchive { return (Join-Path $tmp 'archivio') }
function Get-FMFolders { return @(@($desk, $user, (Get-FMArchive)) | Where-Object { [IO.Directory]::Exists($_) }) }
function Get-FMPc { return $pc }
function Save-FMReport([object]$R) { $script:last = $R; if ($script:full) { throw 'disco pieno' }; Put $desk "FM_Report_PC1_$($R.Now.ToString('yyyyMMdd_HHmmss')).html" (Get-FMReportHtml $R); return "$desk/finale.html" }
$script:full = $true; $err = ''; try { Start-FMSession } catch { $err = [string]$_ }
Assert ($err -match 'disco pieno' -and @(Get-ChildItem $desk -Filter 'FM_Debloat_PC_1*').Count -eq 2) 'foglio non salvato: i report singoli restano al loro posto'
$script:full = $false; Start-FMSession; $n1 = $script:last.Modules.Count
Assert ($script:opened -and @(Get-ChildItem (Get-FMArchive)).Count -eq 10) "report spostati nell'archivio: $(@(Get-ChildItem (Get-FMArchive)).Count)"
Assert ((@(Get-ChildItem $desk).Name -notmatch '^FM_(Debloat_PC_|Aggior|Alle|Colla|Avvio)').Count -eq 5 -and @(Get-ChildItem $user).Count -eq 0) "sul Desktop restano il foglio e i file non riuniti: $(@(Get-ChildItem $desk).Name -join ', ')"
if ($Keep) { Get-ChildItem $desk -Filter 'FM_Report_*' | Copy-Item -Destination (Join-Path $Keep 'r1.html') }
Start-FMSession; Assert ($script:last.Modules.Count -eq $n1) 'rilancio: ritrova tutto nell''archivio'
Remove-Item (Get-FMArchive) -Recurse; $script:screen = ''; $script:opened = ''; Start-FMSession
Assert ($script:screen -match 'prima avviare' -and -not $script:opened) 'nessun report'
Remove-Item -LiteralPath $tmp -Recurse -Force
[Console]::WriteLine("Test Report finale superati: $($script:pass), falliti: $($script:fail)")
if ($script:fail) { exit 1 }
