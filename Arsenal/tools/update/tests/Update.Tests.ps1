# Test di Update Manager (eseguibili anche con pwsh su Linux): Windows Update, attivita' pianificate, ACL e riavvii sono simulati.
# Uso: pwsh -NoProfile -File tools/update/tests/Update.Tests.ps1
param([string]$Package = (Join-Path $PSScriptRoot '..\..\..\Windows\Configurazione\FM_Update_Manager.fmp'))
$ErrorActionPreference = 'Stop'
$pkg = Get-Content -Raw -LiteralPath $Package | ConvertFrom-Json
$c0 = $pkg.commands[0]; $cmd = $c0.command
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($cmd, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "Errori di sintassi: $($errors[0])" }
foreach ($s in $ast.EndBlock.Statements) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
. Set-FMConstants
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; [Console]::WriteLine("FALLITO: $Msg") } }

# 0. Pacchetto
Assert ($c0.category -eq 'configuration' -and $c0.requires_admin -and $c0.requires_internet -and $c0.risk) 'metadati'
Assert ($cmd.TrimEnd().EndsWith('Invoke-FMUpdateManager') -and -not $cmd.Contains('{{')) 'avvio e segnaposto'
Assert ($cmd -notmatch 'Invoke-WebRequest|DownloadFile|Invoke-Expression|Set-ExecutionPolicy|Set-Service|DisableRealtime') 'nessuna azione vietata'

# 0b. Comando incollato nella console (pulsante Copia): il motore ricostruito ha le stesse funzioni e si puo' eseguire da file
$FMSelf = ''
$built = Get-FMEngineText
$e2 = $null; $ast2 = [System.Management.Automation.Language.Parser]::ParseInput($built, [ref]$null, [ref]$e2)
$fn = { param($a) @($a.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] }) }
$orig = @(& $fn $ast); $copy = @(& $fn $ast2)
Assert (-not $e2.Count -and $orig.Count -gt 50 -and -not (Compare-Object $orig.Name $copy.Name)) 'incollato: stesse funzioni'
foreach ($o in $orig) {
    $k = $copy | Where-Object { $_.Name -eq $o.Name }
    Assert (((& { $o.Body.EndBlock.Statements }) -join "`n") -ceq ((& { $k.Body.EndBlock.Statements }) -join "`n")) "incollato: corpo di $($o.Name)"
    $pa = @(if ($o.Parameters) { $o.Parameters.Extent.Text }); $pb = @(if ($k.Body.ParamBlock) { $k.Body.ParamBlock.Parameters.Extent.Text })
    Assert (($pa -join ',') -ceq ($pb -join ',')) "incollato: parametri di $($o.Name)"
}
Assert ($ast2.ParamBlock.Parameters.Count -eq 2 -and $built.TrimEnd().EndsWith('Invoke-FMUpdateManager')) 'incollato: parametri di avvio'
# Eseguito davvero da file, in un altro processo: con -Lavora arriva al motore e chiude senza lavorazioni.
$probe = Join-Path ([IO.Path]::GetTempPath()) ('fmcopy_' + [guid]::NewGuid().ToString('N'))
try {
    [void][IO.Directory]::CreateDirectory($probe)
    $stub = "function Get-FMDir { return '$probe' }`nfunction Remove-FMTasks { [IO.File]::WriteAllText('$probe/tolte', `$FMVersion) }`n"
    [IO.File]::WriteAllText("$probe/motore.ps1", $built.Replace('. Set-FMConstants', "$stub. Set-FMConstants"), (New-Object Text.UTF8Encoding($true)))
    & (Get-Process -Id $PID).Path -NoProfile -File "$probe/motore.ps1" -Lavora
    Assert ((Test-Path "$probe/tolte") -and [IO.File]::ReadAllText("$probe/tolte") -eq $FMVersion) 'incollato: il motore parte da file'
} finally { Remove-Item -LiteralPath $probe -Recurse -Force -ErrorAction SilentlyContinue }

# 1. Codici e tempi
Assert ((Format-FMCode (-2145107924)) -eq '0x8024402C') 'HRESULT negativo in esadecimale'
Assert ((Test-FMNetCode (-2145107924)) -and -not (Test-FMNetCode 0) -and -not (Test-FMNetCode (-2145124330))) 'codici di rete'
Assert ((Get-FMCodeText '0x80072F8F') -match 'data e ora') 'errore di data'
Assert ((ConvertFrom-FMStamp (ConvertTo-FMStamp ([datetime]'2026-12-28 21:03:04'))) -eq [datetime]'2026-12-28 21:03:04') 'data andata e ritorno'
Assert ($null -eq (ConvertFrom-FMStamp 'ieri')) 'data non valida'

# 2. Classificazione degli oggetti di Windows Update
function RawUpdate([string]$Id, [int]$Type, [string]$Cat, [string]$Title, [string]$Class = '', [bool]$Browse = $false, [bool]$Ask = $false, [string]$Hw = '') {
    [pscustomobject]@{ Type = $Type; Categories = @([pscustomobject]@{ CategoryID = $Cat }); DriverClass = $Class; Title = $Title; KBArticleIDs = @('5000001'); MaxDownloadSize = 10
        Identity = [pscustomobject]@{ UpdateID = $Id; RevisionNumber = 1 }; BrowseOnly = $Browse; InstallationBehavior = [pscustomobject]@{ CanRequestUserInput = $Ask }; DriverHardwareID = $Hw }
}
$sec = '0fa1201d-4330-4fa8-8ae9-b877473b6441'
$cu = ConvertTo-FMUpdate (RawUpdate 'a' 1 $sec 'Cumulativo')
Assert ($cu.Kind -eq 'windows' -and $cu.Key -eq 'a:1' -and $cu.Kb -eq 'KB5000001' -and (Get-FMSkipReason $cu 'Windows 11 Home') -eq '') 'cumulativo installato'
Assert ((Get-FMSkipReason (ConvertTo-FMUpdate (RawUpdate 'b' 1 $sec 'Anteprima' '' $true)) 'Windows 11 Home') -eq '') 'anteprima e facoltativi installati'
Assert ((Get-FMSkipReason (ConvertTo-FMUpdate (RawUpdate 'c' 1 '3689BDC8-B205-4AF4-8D4A-A63924C5E9D5' 'Windows 11, version 26H2')) 'Windows 11 Home') -eq '') 'nuova versione installata'
Assert ((Get-FMSkipReason (ConvertTo-FMUpdate (RawUpdate 'c' 1 '3689BDC8-B205-4AF4-8D4A-A63924C5E9D5' 'Aggiornamento a Windows 11')) 'Windows 10 Pro') -eq 'windows11' -and (Get-FMSkipReason (ConvertTo-FMUpdate (RawUpdate 'c' 1 '3689BDC8-B205-4AF4-8D4A-A63924C5E9D5' 'Windows 10, version 22H2')) 'Windows 10 Pro') -eq '') 'da 10 a 11 solo segnalato'
Assert ((Get-FMSkipReason (ConvertTo-FMUpdate (RawUpdate 'd' 1 $sec 'Con domande' '' $false $true)) 'Windows 11') -eq 'risposte') 'interattivo escluso'
$drv = ConvertTo-FMUpdate (RawUpdate 'e' 2 $sec 'Intel - net' 'Net' $false $false 'pci\ven_8086')
Assert ($drv.Kind -eq 'driver' -and (Get-FMSkipReason $drv 'Windows 11') -eq '') 'driver installato'
$opt = ConvertTo-FMUpdate (RawUpdate 'f' 2 $sec 'Realtek - audio' 'Media' $true $false 'hdaudio\func_01')
Assert ((Get-FMSkipReason $opt 'Windows 11') -eq '') 'driver facoltativo installato'
foreach ($f in @((RawUpdate 'g' 2 $sec 'Lenovo - 1.2' 'Firmware'), (RawUpdate 'h' 2 $sec 'HP System BIOS 1.3' 'System'))) { $x = ConvertTo-FMUpdate $f; Assert ($x.Kind -eq 'firmware' -and (Get-FMSkipReason $x 'Windows 11') -eq '') "firmware installato: $($f.Title)" }
foreach ($k in $FMSkip.Keys) { Assert ($cmd.Contains("'$k'")) "motivo usato: $k" }

# 2b. Le due ricerche vere: consigliati e facoltativi, senza doppioni; il secondo criterio puo' mancare
$script:crit = @(); $script:optError = 0
function Get-FMSession { $o = [pscustomobject]@{}; $o | Add-Member ScriptMethod CreateUpdateSearcher { $q = [pscustomobject]@{}; $q | Add-Member ScriptMethod Search { param($c) $script:crit += $c
            if ($c -match 'Optional') { if ($script:optError) { throw (New-Object Runtime.InteropServices.COMException('x', $script:optError)) }; $l = @((RawUpdate 'a' 1 $sec 'A'), (RawUpdate 'o' 1 $sec 'O')) } else { $l = @(RawUpdate 'a' 1 $sec 'A') }
            [pscustomobject]@{ ResultCode = 2; Updates = $l } }; return $q }; return $o }
$f = @(Find-FMUpdates ([pscustomobject]@{ lcid = 0 }))
Assert (($f.Title -join ',') -eq 'A,O' -and $script:crit.Count -eq 2 -and $script:crit[1] -match "DeploymentAction='OptionalInstallation'") 'ricerca: consigliati piu'' facoltativi'
$script:optError = -2145124302; Assert (@(Find-FMUpdates ([pscustomobject]@{ lcid = 0 })).Count -eq 1) 'criterio non accettato: resta la prima ricerca'
$script:optError = -2145107924; $net = $false; try { [void](Find-FMUpdates ([pscustomobject]@{ lcid = 0 })) } catch { $net = $true }; Assert $net 'rete caduta tra le due ricerche: si riprova'
Assert ((ConvertTo-FMUpdate ((RawUpdate 'p' 1 $sec 'P') | Add-Member RebootRequired $true -PassThru)).Pending) 'in attesa di riavvio riconosciuto'

# 3. PC simulato: orologio, riavvii, Windows Update
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('fmupd_' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory($tmp)
$script:engine = Join-Path $tmp 'sorgente.ps1'; [IO.File]::WriteAllText($script:engine, $cmd, (New-Object Text.UTF8Encoding($true)))
$FMSelf = $script:engine
$script:out = New-Object 'System.Collections.Generic.List[string]'
function Get-FMDir { return $tmp }
function Get-FMNow { return $script:sim.Now }
function Wait-FMSeconds([int]$Seconds) { $script:sim.Now = $script:sim.Now.AddSeconds($Seconds); if ($script:sim.OnWait) { & $script:sim.OnWait } }
function Set-FMAwake {}
function Enable-FMMicrosoftUpdate { $script:sim.Mu++ }
function Sync-FMClock { $script:sim.Clock++ }
function Start-FMStoreUpdate { $script:sim.Store++ }
function Suspend-FMBitLocker { $script:sim.Log.Add('sospeso'); return $script:sim.Suspend }
function Test-FMInternet { return $script:sim.Web }
function Get-FMBuild { return "24H2 (26100.$($script:sim.Ubr))" }
function Get-FMBoot { return "avvio $($script:sim.Boots)" }
function Get-FMFree { return [double]$script:sim.Free }
function Get-FMBattery { return $script:sim.Battery }
function Get-FMNoDriver { return @($script:sim.NoDriver) }
function Test-FMRebootNeeded { return [bool]($script:sim.Pending -or $script:sim.Sticky) }
function Invoke-FMShutdown { $script:sim.Shutdowns++ }
function Remove-FMTasks { $script:sim.Tasks = $false }
function Save-FMReport([object]$State) { $f = Join-Path $tmp 'report.html'; [IO.File]::WriteAllText($f, (Get-FMReportHtml $State)); return $f }
function ComError([int]$Code) { throw (New-Object Runtime.InteropServices.COMException('errore simulato', $Code)) }
function Find-FMUpdates([object]$State) {
    $script:sim.Searches++
    if ($script:sim.Offline -gt 0) { $script:sim.Offline--; ComError (-2145107924) }
    if ($script:sim.SearchError) { ComError $script:sim.SearchError }
    return @($script:sim.Updates | Where-Object { -not $_.Done -and $script:sim.Boots -ge $_.Wave -and $script:sim.Now -ge $_.After } | ForEach-Object { $_.U.Pending = ($_.Staged -gt $script:sim.Boots); $_.U })
}
function Save-FMUpdate([object]$State, [object]$Update) { $x = $script:sim.Updates | Where-Object { $_.U.Key -eq $Update.Key }; if ($x.NoFile) { ComError (-2145107924) }; return [pscustomobject]@{ Ok = $true; Code = [int64]0; Reboot = $false } }
function Install-FMUpdate([object]$State, [object]$Update) {
    $x = $script:sim.Updates | Where-Object { $_.U.Key -eq $Update.Key }
    $script:sim.Log.Add($Update.Title)
    if ($script:sim.Pending -or $x.Refuse) { ComError (-2145124330) }
    if ($x.Fail) { return [pscustomobject]@{ Ok = $false; Code = [int64]$x.Fail; Reboot = $false } }
    if (-not $x.Ghost) { $x.Done = $true }
    if ($x.Reboot) { $script:sim.Pending = $true }
    if ($x.OnInstall) { & $x.OnInstall }
    return [pscustomobject]@{ Ok = $true; Code = [int64]0; Reboot = [bool]$x.Reboot }
}
function Upd([string]$Id, [hashtable]$Opt = @{}) {
    $type = if ($Opt.Driver) { 2 } else { 1 }; $cat = if ($Opt.Cat) { $Opt.Cat } else { $sec }; $class = if ($Opt.Bios) { 'Firmware' } else { '' }
    $h = @{ Wave = 0; After = [datetime]::MinValue; Staged = 0; Reboot = $false; Fail = 0; Ghost = $false; Refuse = $false; NoFile = $false; Done = $false; OnInstall = $null; U = (ConvertTo-FMUpdate (RawUpdate $Id $type $cat "Agg $Id" $class ([bool]$Opt.Browse))) }
    foreach ($k in $Opt.Keys) { if ($h.ContainsKey($k)) { $h[$k] = $Opt[$k] } }
    return [pscustomobject]$h
}
function NewSim([object[]]$Updates, [int]$Mode = 1) {
    Get-ChildItem -LiteralPath $tmp -File | Where-Object { $_.Name -ne 'sorgente.ps1' } | Remove-Item -Force
    $script:sim = @{ Now = [datetime]'2026-12-28 10:00:00'; Boots = 0; Pending = $false; Sticky = $false; Shutdowns = 0; Mu = 0; Clock = 0; Store = 0; Suspend = $true; Web = $true; Tasks = $true; Searches = 0; Offline = 0; SearchError = 0
        Free = 100GB; Battery = -1; NoDriver = @(); Ubr = 1; Updates = $Updates; Log = (New-Object 'System.Collections.Generic.List[string]'); OnWait = $null; OnBoot = $null }
    $st = New-FMState $Mode ([pscustomobject]@{ Computer = 'PC-PROVA'; Model = 'Prova & C.'; Caption = 'Windows 11 Home'; Build = (Get-FMBuild); Lcid = 1040 })
    $st.engine = Get-FMHash $script:engine
    Save-FMState $st
}
# Ogni avvio esegue il motore; se ha chiesto un riavvio il PC riparte.
function RunPc([int]$Max = 60) {
    for ($i = 0; $i -lt $Max; $i++) {
        $before = $script:sim.Shutdowns
        Invoke-FMWork
        if ($script:sim.Shutdowns -eq $before) { break }
        $script:sim.Boots++; $script:sim.Pending = $false; if ($script:sim.OnBoot) { & $script:sim.OnBoot }; $script:sim.Now = $script:sim.Now.AddMinutes(3)
    }
    return (Read-FMState)
}
try {
    # 3a. Percorso normale: tre ondate, due riavvii, driver per ultimi (rifiutati finche' c'e' un riavvio in sospeso, senza consumare tentativi)
    NewSim @((Upd 'driver' @{ Driver = $true }), (Upd 'cumulativo' @{ Reboot = $true }), (Upd 'net' @{ Wave = 1; Reboot = $true }), (Upd 'finale' @{ Wave = 2 }))
    $s = RunPc
    Assert ($s.status -eq 'finito' -and @($s.items).Count -eq 4 -and -not @($s.items | Where-Object { -not $_.ok }).Count) "percorso normale: $($s.status) $($s.reason)"
    Assert ($s.reboots -eq 3 -and $script:sim.Shutdowns -eq 3 -and $s.starts -eq 4 -and $script:sim.Mu -eq 1 -and $script:sim.Clock -eq 1 -and $script:sim.Store -eq 1) "due riavvii richiesti piu' quello di verifica: $($s.reboots)"
    Assert (($script:sim.Log -join ',') -eq 'Agg cumulativo,Agg driver,Agg net,Agg driver,Agg finale,Agg driver') "ordine: $($script:sim.Log -join ',')"
    Assert (-not $script:sim.Tasks) 'attivita'' temporanee eliminate alla fine'
    Assert ($script:sim.Searches -eq 7 -and $s.rounds -eq $script:sim.Searches) "tre ricerche vuote dopo l'ultimo riavvio: $($script:sim.Searches)"
    $html = [IO.File]::ReadAllText((Join-Path $tmp 'report.html'))
    Assert ($html.Contains('Prova &amp; C.') -and $html.Contains('Completato: nessun altro') -and $html.Contains('Agg finale')) 'report'
    # Dopo la fine una nuova partenza non fa nulla
    $n = $script:sim.Searches; Invoke-FMWork; Assert ($script:sim.Searches -eq $n) 'lavorazione finita: nessuna ripresa'

    # 3b. Nessun aggiornamento
    NewSim @(); $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.reboots -eq 0 -and @($s.items).Count -eq 0) 'PC gia'' aggiornato'

    # 3b2. Caso segnalato dal campo: facoltativi, driver, BIOS e ondate in ritardo vengono installati tutti
    $t0 = [datetime]'2026-12-28 10:00:00'
    NewSim @((Upd 'bios' @{ Driver = $true; Bios = $true }), (Upd 'cu' @{ Reboot = $true }), (Upd 'anteprima' @{ Browse = $true }), (Upd 'drvfac' @{ Driver = $true; Browse = $true }), (Upd 'versione' @{ Cat = '3689bdc8-b205-4af4-8d4a-a63924c5e9d5'; Reboot = $true; Wave = 1 }), (Upd 'tardivo' @{ Wave = 2; After = $t0.AddMinutes(17); Reboot = $true })); $s = RunPc
    Assert ($s.status -eq 'finito' -and @($s.items | Where-Object ok).Count -eq 6 -and @($s.left).Count -eq 0) "tutti installati, anche quelli arrivati dopo: $(@($s.items | Where-Object ok).Count)"
    Assert (@($script:sim.Log)[-1] -ne 'Agg cu' -and $script:sim.Log.IndexOf('Agg versione') -lt $script:sim.Log.LastIndexOf('Agg bios')) 'BIOS per ultimo'
    # Installato da Windows e in attesa di riavvio: riavvia prima di fare altro
    NewSim @((Upd 'suo' @{ Staged = 1 })); $script:sim.OnBoot = { $script:sim.Updates[0].Done = $true }; $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.reboots -eq 1 -and $script:sim.Log.Count -eq 0) 'in attesa di riavvio per conto di Windows: riavviato'
    # Fallisce, ma passa dopo il riavvio
    NewSim @((Upd 'timido' @{ Fail = -2145116149 })); $script:sim.OnBoot = { $script:sim.Updates[0].Fail = 0 }; $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.items[0].ok -and $s.items[0].attempts -eq 2) 'non riuscito: riprovato dopo un riavvio'
    # BIOS e nuova versione mai sopra un riavvio in sospeso; BitLocker sospeso prima del BIOS
    NewSim @((Upd 'bios' @{ Driver = $true; Bios = $true }), (Upd 'cu' @{ Reboot = $true }), (Upd 'ver' @{ Cat = '3689bdc8-b205-4af4-8d4a-a63924c5e9d5'; Reboot = $true })); $s = RunPc
    Assert (($script:sim.Log -join ',') -eq 'Agg cu,Agg ver,sospeso,Agg bios' -and $s.reboots -eq 3) "un riavvio prima di ogni fase delicata: $($script:sim.Log -join ',') $($s.reboots)"
    NewSim @((Upd 'bios' @{ Driver = $true; Bios = $true }), (Upd 'cu')); $script:sim.Suspend = $false; $s = RunPc
    Assert ($s.status -eq 'finito' -and $script:sim.Log -notcontains 'Agg bios' -and (Get-FMItemReason ($s.items | Where-Object { -not $_.ok })) -match 'BitLocker') 'BitLocker non sospeso: BIOS non toccato'
    # Un solo file irraggiungibile non ferma gli altri; senza Internet invece si aspetta
    NewSim @((Upd 'perso' @{ NoFile = $true }), (Upd 'sano')); $s = RunPc
    Assert ($s.status -eq 'finito' -and @($s.items | Where-Object ok).Count -eq 1 -and @($s.items | Where-Object { -not $_.ok }).Count -eq 1) "file irraggiungibile: gli altri vanno avanti ($($s.reason))"
    # Fallito e poi non piu' proposto (sostituito): non resta come problema
    NewSim @((Upd 'vecchio' @{ Fail = -2145116149 }), (Upd 'nuovo' @{ Wave = 1 })); $script:sim.OnBoot = { $script:sim.Updates[0].Done = $true }; $s = RunPc
    Assert ($s.status -eq 'finito' -and @($s.items | Where-Object { -not $_.ok }).Count -eq 0 -and $s.items[0].title -eq 'Agg nuovo') 'non riuscito e poi sostituito: nessun falso allarme'
    # Il passaggio a Windows 11 preparato da Windows non deve partire con un nostro riavvio
    NewSim @((Upd 'w11' @{ Staged = 9; Cat = '3689bdc8-b205-4af4-8d4a-a63924c5e9d5' })); $script:sim.Updates[0].U.Title = 'Windows 11, version 26H2'; $st = Read-FMState; $st.windows = 'Windows 10 Home'; Save-FMState $st; $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.reboots -eq 0 -and $s.left[0].why -eq 'windows11') 'Windows 11 su Windows 10: solo segnalato'
    # BIOS a batteria: aspetta l'alimentatore anche con carica alta
    NewSim @((Upd 'bios' @{ Driver = $true; Bios = $true })); $script:sim.Battery = 90; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $script:sim.Log.Count -eq 0 -and $s.reason -match 'alimentatore') 'BIOS mai a batteria'

    # 3c. Aggiornamento che fallisce sempre: due tentativi, gli altri proseguono
    NewSim @((Upd 'rotto' @{ Fail = -2145116149 }), (Upd 'sano')); $s = RunPc
    $ko = @($s.items | Where-Object { -not $_.ok })
    Assert ($s.status -eq 'finito' -and $ko.Count -eq 1 -and $ko[0].attempts -eq 3 -and $ko[0].code -eq '0x8024200B' -and $s.reboots -le 4) "fallito: tre tentativi, $($s.reboots) riavvii"
    Assert ([IO.File]::ReadAllText((Join-Path $tmp 'report.html')).Contains('alcuni aggiornamenti non sono riusciti')) 'report con falliti'

    # 3d. Riesce ma si ripresenta: niente giro infinito, segnalato
    NewSim @((Upd 'fantasma' @{ Ghost = $true; Reboot = $true })); $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.reboots -eq 3 -and -not $s.items[0].ok -and (Get-FMItemReason $s.items[0]) -match 'continua a proporlo') 'ripresentato: fermo dopo tre'

    # 3e. Richiesta di riavvio che non sparisce mai
    NewSim @((Upd 'uno')); $script:sim.Sticky = $true; $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.reboots -le 7 -and $s.items[0].ok) "riavvio fisso: $($s.status) $($s.reboots)"
    NewSim @((Upd 'uno' @{ Refuse = $true })); $script:sim.Sticky = $true; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reboots -eq 2 -and $s.reason -match 'sempre un riavvio') 'rifiuto continuo: due riavvii e stop'
    NewSim @((Upd 'uno' @{ Refuse = $true })); $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reboots -eq 2) 'installazione sempre rifiutata: stop'

    # 3f. Limiti: catena infinita di aggiornamenti sempre nuovi
    $many = @(0..40 | ForEach-Object { Upd "n$_" @{ Wave = $_; Reboot = $true } })
    NewSim $many; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reboots -eq $FMMaxReboots -and $script:sim.Shutdowns -eq $FMMaxReboots -and $s.reason -match 'riavvii') "limite riavvii: $($s.reason)"
    NewSim @((Upd 'x')); $st = Read-FMState; $st.starts = $FMMaxStarts; Save-FMState $st; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reason -match 'ripartenze' -and -not $script:sim.Tasks) 'limite ripartenze'
    NewSim @((Upd 'x')); $script:sim.Now = $script:sim.Now.AddHours(25); $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reason -match 'ore' -and $script:sim.Log.Count -eq 0) 'limite di tempo'

    # 3g. Internet che manca e torna; Internet che non torna
    NewSim @((Upd 'x')); $script:sim.Offline = 3; $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.items[0].ok -and $s.rounds -eq 5) 'connessione tornata: riprende senza consumare ricerche'
    NewSim @((Upd 'x')); $script:sim.Offline = 1000; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reason -match 'Internet' -and -not $script:sim.Tasks) 'connessione assente: stop ordinato'
    Assert (($script:sim.Now - [datetime]'2026-12-28 10:00:00').TotalMinutes -lt 90) 'attesa limitata'

    # 3h. Errore di ricerca non di rete: tre prove
    NewSim @(); $script:sim.SearchError = -2147023838; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $script:sim.Searches -eq 3 -and $s.reason -match '0x80070422' -and $s.reason -match 'disattivato') "errore di ricerca: $($s.reason)"

    NewSim @((Upd 'x')); $script:sim.SearchError = -2145124329; $script:sim.OnBoot = { $script:sim.SearchError = 0 }; $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.items[0].ok -and $s.reboots -ge 1) 'Windows Update bloccato: si riavvia e riprende'
    NewSim @(); $script:sim.SearchError = -2145124329; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reboots -eq 2) 'bloccato anche dopo due riavvii: stop'

    # 3i. Fermato dal tecnico a meta'
    NewSim @((Upd 'a' @{ OnInstall = { [IO.File]::WriteAllText((Get-FMFile 'ferma'), '') } }), (Upd 'b')); $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reason -match 'tecnico' -and $script:sim.Log.Count -eq 1 -and -not (Test-Path (Get-FMFile 'ferma'))) 'stop richiesto'

    # 3j. Batteria scarica, poi alimentatore; spazio esaurito
    NewSim @((Upd 'x')); $script:sim.Battery = 12; $script:sim.OnWait = { if ($script:sim.Now -gt [datetime]'2026-12-28 10:05:00') { $script:sim.Battery = -1 } }; $s = RunPc
    Assert ($s.status -eq 'finito' -and $s.items[0].ok) 'attesa alimentatore'
    NewSim @((Upd 'x')); $script:sim.Free = 1GB; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $s.reason -match 'Spazio') 'spazio esaurito'

    # 3k. Definizioni antivirus sempre nuove: un solo passaggio
    $def = 'E0789628-CE08-4437-BE74-2495B842F43B'
    NewSim @((Upd 'def1' @{ Cat = $def }), (Upd 'cu' @{ Reboot = $true }), (Upd 'def2' @{ Cat = $def; Wave = 1 })); $s = RunPc
    Assert ($s.status -eq 'finito' -and ($script:sim.Log -join ',') -eq 'Agg def1,Agg cu') 'definizioni: niente giri extra'

    # 3l. Dispositivo ancora scoperto e aggiornamento da valutare
    NewSim @((Upd 'drv' @{ Driver = $true }), (Upd 'cu')); $script:sim.Updates[0].U.Input = $true; $script:sim.NoDriver = @([pscustomobject]@{ Name = 'Controller SM Bus'; Ids = @('x') }); $s = RunPc
    Assert ($s.status -eq 'finito' -and ($script:sim.Log -join ',') -eq 'Agg cu' -and @($s.left).Count -eq 1 -and $s.left[0].why -eq 'risposte') 'interattivo segnalato'
    $html = [IO.File]::ReadAllText((Join-Path $tmp 'report.html'))
    Assert ($html.Contains('Controller SM Bus') -and $html.Contains('Da valutare a mano')) 'report con dispositivi scoperti'

    # 4. Riavvio annullato: si richiede di nuovo senza contarlo
    NewSim @((Upd 'cu' @{ Reboot = $true })); Invoke-FMWork
    $s = Read-FMState; Assert ($s.status -eq 'riavvio' -and $s.reboots -eq 1 -and $script:sim.Tasks) 'in attesa di riavvio'
    Invoke-FMWork; $s = Read-FMState
    Assert ($script:sim.Shutdowns -eq 2 -and $s.reboots -eq 1 -and $s.status -eq 'riavvio') 'riavvio annullato richiesto di nuovo'

    # 5. Spegnimento improvviso e file di stato rovinati
    NewSim @((Upd 'a'), (Upd 'b')); $st = Read-FMState; $st.status = 'lavoro'; Save-FMState $st
    [IO.File]::WriteAllText((Get-FMFile 'stato.json'), '{"format":"fm-upd')
    $s = RunPc; Assert ($s.status -eq 'finito' -and @($s.items).Count -eq 2) 'stato rovinato: ripresa dalla copia'
    NewSim @((Upd 'a')); foreach ($f in 'stato.json', 'stato.json.bak') { [IO.File]::WriteAllText((Get-FMFile $f), 'x') }
    Invoke-FMWork; Assert ($script:sim.Log.Count -eq 0 -and -not $script:sim.Tasks) 'stato illeggibile: nessun lavoro e attivita'' eliminate'
    NewSim @((Upd 'a')); $st = Read-FMState; $st.reboots = -5; Save-FMState $st; Remove-Item -Force -ErrorAction SilentlyContinue (Get-FMFile 'stato.json.bak')
    Assert ($null -eq (Read-FMState)) 'contatori alterati: rifiutati'
    NewSim @((Upd 'a')); $st = Read-FMState; $st.engine = 'ALTRO'; Save-FMState $st; $s = RunPc
    Assert ($s.status -eq 'fermato' -and $script:sim.Log.Count -eq 0 -and $s.reason -match 'modificato') 'motore diverso: non lavora'

    # 6. Doppia esecuzione: chi non ha il blocco esce subito
    NewSim @((Upd 'a'))
    $rs = [runspacefactory]::CreateRunspace(); $rs.ThreadOptions = 'ReuseThread'; $rs.Open(); $psx = [powershell]::Create(); $psx.Runspace = $rs
    [void]$psx.AddScript("`$m = New-Object Threading.Mutex(`$false, '$FMMutex'); [void]`$m.WaitOne()").Invoke()
    Invoke-FMWork; Assert ($script:sim.Searches -eq 0 -and $script:sim.Tasks) 'seconda copia: esce senza toccare nulla'
    [void]$psx.Commands.Clear(); [void]$psx.AddScript('$m.ReleaseMutex(); $m.Dispose()').Invoke(); $rs.Close()

    # 7. Sessione del tecnico
    $script:answers = New-Object 'System.Collections.Generic.Queue[string]'
    function Read-Host([string]$Prompt) { if ($script:answers.Count -eq 0) { throw "Risposte finite al prompt: $Prompt" }; return $script:answers.Dequeue() }
    function Clear-FMKeys {}
    function Read-FMKey { return (Read-Host 'tasto') }
    function Write-Host { param([Parameter(Position = 0)]$Object, $ForegroundColor, [switch]$NoNewline) $script:out.Add([string]$Object) }
    function Write-Warning([string]$Message) { $script:out.Add("AVVISO $Message") }
    function Write-Progress { param($Activity, $Status, $CurrentOperation, $PercentComplete, [switch]$Completed) }
    function Start-Process { param($FilePath) $script:opened = $FilePath }
    function Protect-FMFolder([string]$Path) {}
    function Get-FMRoot { return $tmp }
    function Register-FMTasks { $script:sim.Tasks = $true; $script:sim.Registered = $true }
    function Test-FMTaskRunning { return $false }
    function Start-FMTask { [void](RunPc) }
    $script:pc = [pscustomobject]@{ Computer = 'PC-PROVA'; Model = 'M'; Os = '11'; Caption = 'Windows 11 Home'; Build = '24H2'; Lcid = 1040; Free = 100GB; Battery = -1; DiskAlarm = $false; BootLock = $false; Encrypted = $false; Pending = $false; ServiceOff = $false; Wsus = '' }
    function Get-FMPc { return $script:pc }
    function Session([string[]]$Answers) { $script:out.Clear(); $script:opened = ''; foreach ($a in $Answers) { $script:answers.Enqueue($a) }; Start-FMSession; $left = $script:answers.Count; $script:answers.Clear(); return $left }

    NewSim @((Upd 'cu' @{ Reboot = $true }), (Upd 'b' @{ Wave = 1 })); Remove-Item (Get-FMFile 'stato.json')
    $l = Session @('2', '1', 's'); $t = $script:out -join "`n"
    Assert ($l -eq 0 -and $t.Contains('DA INSTALLARE (1)') -and $t.Contains('AGGIORNAMENTI FINITI') -and $script:sim.Registered) 'sessione completa'
    Assert ($script:opened -like '*report.html') 'report aperto alla fine'
    Assert ((Test-Path (Get-FMFile 'registro.txt')) -and -not (Test-Path (Get-FMFile 'motore.ps1'))) 'motore tolto, registro lasciato'
    $l = Session @('x', 'q'); Assert ($l -eq 0 -and ($script:out -join "`n").Contains('Ultima lavorazione')) 'ultima lavorazione ricordata'
    NewSim @((Upd 'a')); Remove-Item (Get-FMFile 'stato.json'); $script:sim.Registered = $false
    $l = Session @('3', '1', 'n'); Assert ($l -eq 0 -and -not $script:sim.Registered -and -not (Test-Path (Get-FMFile 'stato.json'))) 'conferma negata: nessuna traccia'
    $script:pc.ServiceOff = $true; $l = Session @(); Assert (($script:out -join "`n") -match 'disattivato') 'servizio spento'; $script:pc.ServiceOff = $false
    $script:pc.DiskAlarm = $true; $l = Session @('n'); Assert ($l -eq 0 -and ($script:out -join "`n") -match 'FERMATI') 'disco in allarme'; $script:pc.DiskAlarm = $false
    $script:pc.BootLock = $true; $l = Session @('q'); Assert (($script:out -join "`n") -match 'BitLocker') 'avviso BitLocker'; $script:pc.BootLock = $false
    $script:pc.Encrypted = $true; $l = Session @('q'); Assert (($script:out -join "`n") -match 'chiave di ripristino') 'avviso disco cifrato'; $script:pc.Encrypted = $false
    # Invio di troppo e tasti a caso: la domanda compare una volta sola
    $script:out.Clear(); foreach ($k in "`r", '', 'x', 'S') { $script:answers.Enqueue($k) }
    Assert ((Read-FMYesNo 'Parto?') -and @($script:out | Where-Object { $_ -match 'Parto' }).Count -eq 1 -and $script:out.Count -eq 2) 'domanda unica'
    function Read-FMKey { throw 'non disponibile' }
    $script:answers.Enqueue('n'); Assert (-not (Read-FMYesNo 'Parto?')) 'senza tasto singolo: risposta con Invio'
    function Read-FMKey { return (Read-Host 'tasto') }
    # Lavorazione gia' in corso: guarda/riprende, ferma
    NewSim @((Upd 'a')); $l = Session @('1'); Assert ($l -eq 0 -and (Read-FMState).status -eq 'finito') 'ripresa a mano'
    NewSim @((Upd 'a')); $l = Session @('2'); $s = Read-FMState; Assert ($s.status -eq 'fermato' -and $script:sim.Log.Count -eq 0 -and -not $script:sim.Tasks) 'fermata a mano'
    # Il motore non parte
    function Start-FMTask {}
    NewSim @((Upd 'a')); Remove-Item (Get-FMFile 'stato.json'); $l = Session @('1', 's')
    Assert ((Read-FMState).status -eq 'fermato' -and -not $script:sim.Tasks -and ($script:out -join "`n") -match 'non è partito') 'motore non partito: pulizia'
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue }

[Console]::WriteLine("Test Update Manager superati: $($script:pass), falliti: $($script:fail)")
if ($script:fail) { exit 1 }
