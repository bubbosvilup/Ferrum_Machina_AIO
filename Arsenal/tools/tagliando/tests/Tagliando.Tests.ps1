# Test del motore Tagliando (eseguibili anche con pwsh su Linux): nessuna modifica reale al sistema.
# Uso: pwsh -NoProfile -File tools/tagliando/tests/Tagliando.Tests.ps1
param([string]$Package = (Join-Path $PSScriptRoot '..\..\..\Windows\Ottimizzazione\FM_Tagliando_PC.fmp'))
$ErrorActionPreference = 'Stop'
$pkg = Get-Content -Raw -LiteralPath $Package | ConvertFrom-Json
$c0 = $pkg.commands | Where-Object id -eq 'fm-win-tagliando'
$cmd = $c0.command
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($cmd, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "Errori di sintassi: $($errors[0])" }
foreach ($s in $ast.EndBlock.Statements) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
$env:windir = 'C:\Windows'; $env:SystemDrive = 'C:'; $env:ProgramData = 'C:\ProgramData'
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; [Console]::WriteLine("FALLITO: $Msg") } }

# 0. Pacchetto e coerenza delle tabelle
Assert ($c0.category -eq 'optimization' -and $c0.requires_admin -and $c0.risk) 'metadati'
Assert ($cmd.TrimEnd().EndsWith('Invoke-FMTagliando') -and -not $cmd.Contains('{{')) 'avvio e segnaposto'
Assert (($pkg.procedures[0].command_ids -join ',') -eq 'fm-win-health-xray,fm-win-oem-debloat,fm-win-startup-check,fm-win-update-manager,fm-win-tagliando') 'ordine procedura'
foreach ($s in $FMSteps) { Assert ([bool](Get-Command $s.Run -ErrorAction SilentlyContinue)) "funzione $($s.Run)" }
Assert (@($FMSteps.Id | Select-Object -Unique).Count -eq $FMSteps.Count) 'id operazioni univoci'
Assert ($cmd -notmatch '/ResetBase''|Set-MpPreference|Set-Service|takeown') 'nessuna azione vietata'

# 1. Pulizia su cartelle vere
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("fmtag_" + [guid]::NewGuid().ToString('N'))
$script:past = (Get-Date).AddDays(-30)
function NewFile([string]$P, [int]$Size, [bool]$Aged) {
    [void][IO.Directory]::CreateDirectory((Split-Path -Parent $P)); [IO.File]::WriteAllBytes($P, (New-Object byte[] $Size))
    if ($Aged) { [IO.File]::SetCreationTime($P, $script:past); [IO.File]::SetLastWriteTime($P, $script:past) }
}
try {
    NewFile "$tmp/t/vecchio.tmp" 1000 $true
    NewFile "$tmp/t/sub/a/vecchio2.tmp" 500 $true
    NewFile "$tmp/t/nuovo.tmp" 100 $false
    NewFile "$tmp/t/desktop.ini" 10 $true
    NewFile "$tmp/t/FM/script.ps1" 10 $true
    NewFile "$tmp/fuori/documento.docx" 999 $true
    New-Item -ItemType SymbolicLink -Path "$tmp/t/link" -Target "$tmp/fuori" | Out-Null
    [IO.File]::SetAttributes("$tmp/t/vecchio.tmp", [IO.FileAttributes]::ReadOnly)
    $b = (Get-Date).AddDays(-7)
    $m = Invoke-FMFolder -Path "$tmp/t" -Before $b -Exclude @("$tmp/t/FM", '')
    Assert ($m.Bytes -eq 1500 -and $m.Files -eq 2) "misura: $($m.Bytes)/$($m.Files)"
    Assert (Test-Path "$tmp/t/vecchio.tmp") 'la misura non elimina'
    $d = Invoke-FMFolder -Path "$tmp/t" -Before $b -Delete -Exclude @("$tmp/t/FM")
    Assert ($d.Bytes -eq 1500 -and $d.Failed -eq 0) 'eliminazione'
    Assert (-not (Test-Path "$tmp/t/vecchio.tmp") -and -not (Test-Path "$tmp/t/sub/a/vecchio2.tmp")) 'vecchi eliminati, anche in sola lettura'
    Assert ((Test-Path "$tmp/t/nuovo.tmp") -and (Test-Path "$tmp/t/desktop.ini") -and (Test-Path "$tmp/t/FM/script.ps1")) 'recenti, desktop.ini ed esclusi restano'
    Assert (Test-Path "$tmp/fuori/documento.docx") 'i collegamenti non vengono seguiti'
    Assert ((Invoke-FMFolder -Path "$tmp/t/link" -Before $b -Delete).Files -eq 0) 'radice collegamento ignorata'
    Assert ((Invoke-FMFolder -Path "$tmp/assente" -Before $b).Files -eq 0) 'cartella assente'
    NewFile "$tmp/cbs/CbsPersist_1.cab" 50 $true; NewFile "$tmp/cbs/CBS.log" 50 $true; NewFile "$tmp/cbs/x/CbsPersist_2.cab" 50 $true
    Assert ((Invoke-FMFolder -Path "$tmp/cbs" -Before $b -Delete -Filter 'CbsPersist_*' -TopOnly).Files -eq 1) 'filtro e solo primo livello'
    Assert (Test-Path "$tmp/cbs/CBS.log") 'CBS.log resta'

    # 2. Memoria: andata e ritorno, contenuti ostili ignorati
    $script:stateFile = "$tmp/stato/tagliando.json"
    function Get-FMStatePath { return $script:stateFile }
    $sid = 'S-1-5-21-1-2-3-1001'
    Assert ($null -eq (Read-FMState).Date) 'stato assente'
    $st = Read-FMState; $st.Date = [datetime]'2026-12-03T10:20:30'; $st.Boot = 80; $st.Scheme = $FMPowerSaver
    $st.Tweaks = @([pscustomobject]@{ id = 'min-animate'; sid = $sid; existed = $true; value = '1' })
    Save-FMState $st; $rd = Read-FMState
    Assert ($rd.Date -eq [datetime]'2026-12-03T10:20:30' -and $rd.Boot -eq 80 -and $rd.Scheme -eq $FMPowerSaver -and @($rd.Tweaks).Count -eq 1) 'stato riletto (giorno e mese giusti)'
    [IO.File]::WriteAllText($script:stateFile, '{"format":"fm-tagliando","schema":1,"date":"","boot":0,"freed":0,"scheme":"x & calc","tweaks":[{"id":"evil","sid":"S-1-5-21-1","existed":true,"value":"1"},{"id":"min-animate","sid":"S-1-5-18","existed":true,"value":"1"},{"id":"min-animate","sid":"S-1-5-21-1-2","existed":true,"value":"calc.exe"}]}')
    $h = Read-FMState
    Assert (@($h.Tweaks).Count -eq 0 -and $h.Scheme -eq '') 'stato manomesso ignorato'
    [IO.File]::WriteAllText($script:stateFile, 'rotto{'); Assert (@((Read-FMState).Tweaks).Count -eq 0) 'stato illeggibile'
    Remove-Item -LiteralPath $script:stateFile

    # 3. Impostazioni utente e annullamento su registro finto
    $script:reg = @{}
    function Get-FMUserValue([string]$Sid, [hashtable]$Tweak) { return $script:reg["$Sid|$($Tweak.Name)"] }
    function Set-FMUserValue([string]$Sid, [hashtable]$Tweak, [object]$Value) { if ($null -eq $Value) { $script:reg.Remove("$Sid|$($Tweak.Name)") } else { $script:reg["$Sid|$($Tweak.Name)"] = $Value } }
    $script:scheme = $FMPowerSaver
    function Get-FMActiveScheme { return $script:scheme }
    function Set-FMScheme([string]$Guid) { $script:scheme = $Guid; return $true }
    function Write-Host { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) $script:screen += "$($Rest[0])`n" }
    function Write-Warning { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) $script:screen += "$($Rest[0])`n" }
    $script:screen = ''
    $script:reg["$sid|EnableTransparency"] = 1; $script:reg["$sid|MinAnimate"] = '1'
    $ctx = [pscustomobject]@{ Pc = [pscustomobject]@{ User = [pscustomobject]@{ Sid = $sid } }; State = (Read-FMState) }
    Assert ((Invoke-FMEffects $ctx).FMStatus -eq 'ok' -and $script:reg["$sid|EnableTransparency"] -eq 0 -and $script:reg["$sid|VisualFXSetting"] -eq 3) 'effetti applicati'
    Assert ((Invoke-FMPower $ctx).FMStatus -eq 'ok' -and $script:scheme -eq $FMBalanced) 'energia'
    Assert ((Invoke-FMEffects $ctx).Note -eq 'Già ridotte') 'seconda esecuzione senza modifiche'
    $script:reg["$sid|EnableTransparency"] = 5; [void](Invoke-FMEffects $ctx)
    Invoke-FMUndo (Read-FMState)
    Assert ($script:reg["$sid|EnableTransparency"] -eq 1 -and $script:reg["$sid|MinAnimate"] -eq '1') 'annullamento ai primi valori originali'
    Assert (-not $script:reg.ContainsKey("$sid|VisualFXSetting") -and $script:scheme -eq $FMPowerSaver) 'valori assenti rimossi, energia ripristinata'
    Assert (@((Read-FMState).Tweaks).Count -eq 0 -and (Read-FMState).Scheme -eq '') 'annullamento registrato'

    # 4. SFC e DISM
    Assert ((Get-FMSfcResult @('2026-12-28 10:00:00, Info CSI 1 [SR] Verify complete', 'x [SR] Repairing 0 components', 'x [SR] Repair complete')).Note -match '^Nessun') 'sfc pulito'
    Assert ((Get-FMSfcResult @('x [SR] Repairing 2 components', 'x [SR] Repair complete')).Note -match 'riparati$') 'sfc riparato'
    $w = Get-FMSfcResult @('x [SR] Cannot repair member file [l:11]"utilman.exe" of X, hash', 'x [SR] Cannot repair member file [l:11]"utilman.exe" of X', 'x [SR] Verify complete')
    Assert ($w.FMStatus -eq 'warn' -and $w.Note -match '^1 ') 'sfc non riparato, file contato una volta'
    Assert ((Get-FMSfcResult @()).FMStatus -eq 'warn') 'sfc senza righe non passa per buono'
    Assert ((Get-FMDismResult 0 'x').FMStatus -eq 'ok' -and (Get-FMDismResult 3010 'x').Note -match 'riavvio') 'dism riuscito'
    Assert ((Get-FMDismResult (-2146498529) 'x').Note -match '0x800F081F.*Internet') 'dism sorgente mancante'
    Assert ((Get-FMDismResult 87 'x').FMStatus -eq 'fail') 'dism altro errore'

    # 5. Piano secondo il PC
    function NewPc([hashtable]$H = @{}) {
        $p = [ordered]@{ Computer = 'PC-<PROVA>'; Model = 'HP Test'; Os = '10'; Build = 19045; Caption = 'Windows 10 Home'; Ram = 8; Cores = 4; Size = 250GB; Free = 100GB; DiskKind = 'SSD'
            Volumes = @([pscustomobject]@{ Letter = 'C'; Kind = 'SSD'; System = $true }); DiskAlarm = $false; Uptime = [timespan]::FromHours(2); Pending = $false; Boot = 40; OnBattery = $false
            Scheme = $FMBalanced; User = [pscustomobject]@{ Sid = $sid; Profile = ''; Desktop = $tmp }; Weak = $false }
        foreach ($k in $H.Keys) { $p[$k] = $H[$k] }
        return [pscustomobject]$p
    }
    $sz = @{ temporanei = 1GB; cacheupdate = 2GB; cestino = [double]0; windowsold = [double]0 }
    function Sel($Plan) { return (@($Plan | Where-Object Selected | ForEach-Object Id) -join ',') }
    Assert ((Sel (New-FMPlan (NewPc) $sz 1)) -eq 'ripristino,temporanei,cacheupdate,trim') "veloce: $(Sel (New-FMPlan (NewPc) $sz 1))"
    Assert ((Sel (New-FMPlan (NewPc) $sz 2)) -eq 'ripristino,temporanei,cacheupdate,chkdsk,dism,sfc,componenti,trim') 'completo'
    $hdd = @{ Weak = $true; DiskKind = 'HDD'; Volumes = @([pscustomobject]@{ Letter = 'C'; Kind = 'HDD'; System = $true }) }
    Assert ((Sel (New-FMPlan (NewPc $hdd) $sz 2)) -match 'effetti,background,defrag$') 'HDD modesto su Windows 10'
    Assert ((Sel (New-FMPlan (NewPc ($hdd + @{ Os = '11' })) $sz 2)) -notmatch 'background') 'background solo su Windows 10'
    Assert ((Sel (New-FMPlan (NewPc ($hdd + @{ DiskAlarm = $true })) $sz 2)) -notmatch 'dism|sfc|defrag|chkdsk|componenti') 'disco guasto: niente operazioni lunghe'
    Assert ((Sel (New-FMPlan (NewPc @{ Volumes = @([pscustomobject]@{ Letter = 'C'; Kind = ''; System = $true }) }) $sz 2)) -notmatch 'trim|defrag') 'disco sconosciuto: nessuna ottimizzazione'
    $full = $sz.Clone(); $full.cestino = 3GB; $full.windowsold = [double]1
    $pf = New-FMPlan (NewPc) $full 2
    Assert (@($pf | Where-Object { $_.Id -in 'cestino', 'windowsold' }).Count -eq 2 -and (Sel $pf) -notmatch 'cestino|windowsold') 'irreversibili mai preselezionati'
    Assert ((ConvertFrom-FMSelection '1,3 5-6' 6) -join ',' -eq '0,2,4,5') 'selezione'
    Assert ($null -eq (ConvertFrom-FMSelection '9' 6) -and $null -eq (ConvertFrom-FMSelection '' 6) -and $null -eq (ConvertFrom-FMSelection '99999999999' 6)) 'selezione non valida'

    # 6. Sessioni complete simulate
    $script:answers = New-Object 'System.Collections.Generic.Queue[string]'
    function Read-Host([string]$Prompt) { $script:screen += "$Prompt`n"; if (-not $script:answers.Count) { throw "Risposte finite: $Prompt" }; return $script:answers.Dequeue() }
    function Get-FMPc { return $script:pc }
    function Get-FMSizes { return $script:sizes }
    function Get-FMFree { return [double]($script:free += 5GB) }
    function Get-FMBootSeconds { return 25 }
    function Set-FMAwake([bool]$On) { $script:awake = $On }
    function Start-Process { param($FilePath) $script:opened = $FilePath }
    $script:ran = New-Object 'System.Collections.Generic.List[string]'
    $script:boom = ''; $script:restoreFail = $false
    foreach ($s in $FMSteps) {
        Set-Item "function:$($s.Run)" ([scriptblock]::Create("param(`$Ctx) `$script:ran.Add('$($s.Id)'); 'rumore'; if (`$script:boom -eq '$($s.Id)') { throw 'errore <finto>' }; if ('$($s.Id)' -eq 'ripristino' -and `$script:restoreFail) { return (New-FMResult 'fail' 'no') }; return (New-FMResult 'ok' 'fatto')"))
    }
    function Run([object]$Pc, [hashtable]$Sizes, [string[]]$Say) {
        $script:pc = $Pc; $script:sizes = $Sizes; $script:free = 95GB; $script:screen = ''; $script:opened = ''; $script:ran.Clear(); $script:answers.Clear()
        foreach ($x in $Say) { $script:answers.Enqueue($x) }
        Start-FMSession
        Assert ($script:answers.Count -eq 0) "risposte tutte usate ($($Say -join ' '))"
    }
    Run (NewPc) $sz @('q'); Assert ($script:ran.Count -eq 0) 'Q: nessuna operazione'
    Run (NewPc) $sz @('2', 'n'); Assert ($script:ran.Count -eq 0) 'conferma negata'
    Run (NewPc) $sz @('x', '4', '1', 's'); Assert (($script:ran -join ',') -eq 'ripristino,temporanei,cacheupdate,trim') 'veloce; scelte errate richieste di nuovo'
    Assert ((Test-Path $script:opened) -and $script:awake -eq $false) 'report aperto, sospensione ripristinata'
    $html = [IO.File]::ReadAllText($script:opened)
    Assert ($html.Contains('PC-&lt;PROVA&gt;') -and -not $html.Contains('<PROVA>')) 'HTML protetto'
    Assert ($html.Contains('5,0 GB') -or $html.Contains('5.0 GB')) 'guadagno nel report'
    Assert ($html.Contains('ESU') -and $html -notmatch 'fatto<finto') 'consiglio Windows 10'
    Run (NewPc) $sz @('q'); Assert ($script:screen.Contains('Ultimo Tagliando') -and $script:screen.Contains('prima 40 s, dopo quel Tagliando 25 s')) 'confronto avvio al rilancio'
    Run (NewPc) $full @('2', 'n', 's', 's'); Assert ($script:ran.Contains('windowsold') -and -not $script:ran.Contains('cestino')) 'domande su Cestino e Windows.old'
    Run (NewPc) $sz @('3', 'd 2', '99', '1-8', '2', 'a', 's'); Assert (($script:ran -join ',') -eq 'temporanei,effetti,trim') "scelgo io: $($script:ran -join ',')"
    Run (NewPc) $sz @('3', 'q'); Assert ($script:ran.Count -eq 0) 'uscita dall''elenco'
    $script:boom = 'sfc'
    Run (NewPc) $sz @('2', 's'); Assert ($script:ran[-1] -eq 'trim' -and $script:screen.Contains('NON RIUSCITO')) 'un errore non ferma il resto'
    Assert ([IO.File]::ReadAllText($script:opened).Contains('errore &lt;finto&gt;')) 'errore nel report'
    $script:boom = ''; $script:restoreFail = $true
    Run (NewPc) $sz @('1', 's', 'n'); Assert (($script:ran -join ',') -eq 'ripristino' -and -not $script:opened) 'senza ripristino ci si puo'' fermare'
    Run (NewPc) $sz @('1', 's', 's'); Assert ($script:ran.Count -eq 4) 'senza ripristino si puo'' continuare'
    $script:restoreFail = $false
    Run (NewPc @{ DiskAlarm = $true }) $sz @('n'); Assert ($script:ran.Count -eq 0 -and $script:screen.Contains('FERMATI')) 'disco guasto: stop'
    Run (NewPc @{ Pending = $true }) $sz @('n'); Assert ($script:ran.Count -eq 0) 'riavvio in sospeso: stop'
    Run (NewPc @{ Os = '' }) $sz @(); Assert ($script:ran.Count -eq 0) 'sistema non supportato'
    $st = Read-FMState; $st.Scheme = $FMPowerSaver; Save-FMState $st; $script:scheme = $FMBalanced
    Run (NewPc) $sz @('4'); Assert ($script:scheme -eq $FMPowerSaver -and $script:ran.Count -eq 0) 'annulla dal menu'
} finally { if (Test-Path $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force } }
[Console]::WriteLine("Test superati: $($script:pass), falliti: $($script:fail)")
if ($script:fail) { exit 1 }
