# Collaudo simulato dell'intero flusso interattivo (nessuna modifica reale: tutte le operazioni di sistema sono simulate).
# Uso: pwsh -NoProfile -File tools/debloat/tests/Session.Tests.ps1 [Windows/Pulizia/FM_Debloat_OEM.fmp]
param([string]$Package = (Join-Path $PSScriptRoot '..\..\..\Windows\Pulizia\FM_Debloat_OEM.fmp'))
$ErrorActionPreference = 'Stop'
$pkg = Get-Content -Raw -LiteralPath $Package | ConvertFrom-Json
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($pkg.commands[0].command, [ref]$tokens, [ref]$errors)
foreach ($s in $ast.EndBlock.Statements) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
$script:fail = 0; $script:pass = 0
if (-not $env:windir) { $env:windir = "C:\Windows" }
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; [Console]::WriteLine("FALLITO: $Msg") } }

function New-World {
    $script:log = New-Object 'System.Collections.Generic.List[string]'
    $script:present = @{}
    $script:appxInstalled = New-Object 'System.Collections.Generic.List[object]'
    $script:appxProv = New-Object 'System.Collections.Generic.List[object]'
    $script:reg = @{}
    $g = '{11111111-2222-3333-4444-555555555555}'
    $script:desktop = @(
        [pscustomobject]@{ Name = 'HP JumpStart Apps'; Publisher = 'HP Inc.'; Version = '1'; KeyPath = 'K1'; KeyName = $g; Scope = 'Macchina'; Sid = ''; WindowsInstaller = $true; NoRemove = $false; UninstallString = "MsiExec.exe /X$g"; QuietUninstallString = '' },
        [pscustomobject]@{ Name = 'McAfee WebAdvisor'; Publisher = 'McAfee, LLC'; Version = '4'; KeyPath = 'K2'; KeyName = 'McAfee WebAdvisor'; Scope = 'Macchina'; Sid = ''; WindowsInstaller = $false; NoRemove = $false; UninstallString = '"C:\Program Files\McAfee\WebAdvisor\Uninstaller.exe"'; QuietUninstallString = '"C:\Program Files\McAfee\WebAdvisor\Uninstaller.exe" /s' },
        [pscustomobject]@{ Name = 'McAfee LiveSafe'; Publisher = 'McAfee, LLC'; Version = '16'; KeyPath = 'K3'; KeyName = 'MSC'; Scope = 'Macchina'; Sid = ''; WindowsInstaller = $false; NoRemove = $false; UninstallString = '"C:\Program Files\McAfee\MSC\mcuihost.exe" /body:misp://MSCJsRes.dll::uninstall.html'; QuietUninstallString = '' },
        [pscustomobject]@{ Name = 'WildTangent Games App (HP Games)'; Publisher = 'WildTangent'; Version = '5'; KeyPath = 'K4'; KeyName = 'WT'; Scope = 'Macchina'; Sid = ''; WindowsInstaller = $false; NoRemove = $false; UninstallString = '"C:\Program Files (x86)\WildTangent Games\App\Uninstall.exe"'; QuietUninstallString = '' }
    )
    foreach ($d in $script:desktop) { $script:present[$d.KeyPath] = $true; $script:reg[$d.KeyPath] = $d }
    foreach ($n in @('Microsoft.BingNews','Microsoft.WindowsStore','king.com.CandyCrushSaga','MicrosoftWindows.Client.WebExperience')) {
        $script:appxInstalled.Add([pscustomobject]@{ Name = $n; PackageFullName = "$($n)_1.0_x64__abc"; IsBundle = $false; IsFramework = $false; IsResourcePackage = $false; NonRemovable = $false; SignatureKind = 'Store' })
        $script:appxProv.Add([pscustomobject]@{ DisplayName = $n; PackageName = "$($n)_1.0_neutral_~_abc" })
    }
}

# --- Simulazioni dei comandi di sistema
function Get-CimInstance([string]$ClassName) {
    switch ($ClassName) {
        'Win32_ComputerSystem' { [pscustomobject]@{ Manufacturer = 'HP'; Model = 'HP Laptop 15s-fq5xxx'; SystemFamily = '103C_5335KV HP Laptop' } }
        'Win32_ComputerSystemProduct' { [pscustomobject]@{ Version = '' } }
        'Win32_OperatingSystem' { [pscustomobject]@{ Version = '10.0.22631'; BuildNumber = '22631'; Caption = 'Microsoft Windows 11 Home' } }
    }
}
function Get-FMRemoteText { throw 'rete non disponibile (simulata)' }
function Get-FMDesktopInventory($Warnings) { return @($script:desktop | Where-Object { $script:present[$_.KeyPath] }) }
function Get-AppxPackage { param([switch]$AllUsers, $PackageTypeFilter, $Name, $ErrorAction) $x = @($script:appxInstalled | ForEach-Object { $_ }); if ($Name) { $x = @($x | Where-Object { $_.Name -eq $Name }) }; return $x }
function Get-AppxProvisionedPackage { param([switch]$Online, $ErrorAction) return @($script:appxProv | ForEach-Object { $_ }) }
function Remove-AppxPackage { param($Package, [switch]$AllUsers, $ErrorAction) $script:log.Add("Remove-AppxPackage $Package"); $t = @($script:appxInstalled | Where-Object { $_.PackageFullName -eq $Package }); foreach ($i in $t) { [void]$script:appxInstalled.Remove($i) } }
function Remove-AppxProvisionedPackage { param([switch]$Online, $PackageName, $ErrorAction) $script:log.Add("Remove-AppxProvisionedPackage $PackageName"); $t = @($script:appxProv | Where-Object { $_.PackageName -eq $PackageName }); foreach ($i in $t) { [void]$script:appxProv.Remove($i) }; [pscustomobject]@{} }
function Get-ItemProperty { param($LiteralPath, $Name, $ErrorAction) if ($script:reg.ContainsKey($LiteralPath) -and $script:present[$LiteralPath]) { $d = $script:reg[$LiteralPath]; return [pscustomobject]@{ DisplayName = $d.Name; UninstallString = $d.UninstallString; QuietUninstallString = $d.QuietUninstallString } }; if ($LiteralPath -like 'HKLM:*') { return [pscustomobject]@{} }; throw 'non trovato' }
function Test-Path { param($LiteralPath, $PathType) if ($script:present.ContainsKey($LiteralPath)) { return [bool]$script:present[$LiteralPath] }; return $true }
function New-ItemProperty { $script:log.Add('New-ItemProperty') }
function Set-ItemProperty { $script:log.Add('Set-ItemProperty') }
function Remove-ItemProperty { $script:log.Add('Remove-ItemProperty') }
function Checkpoint-Computer { $script:log.Add('Checkpoint-Computer') }
function Set-FMNoCheckpoint { $script:log.Add('MSI senza ripristino'); return 7 }
function Reset-FMCheckpoint([object]$Old) { $script:log.Add("criterio rimesso $Old") }
function Start-Sleep { }
function Test-FMExePath { return $null }
function Clear-FMKeys { }
function Read-FMKey { return (Read-Host 'tasto') }
function Set-FMAwake { }
function Clear-FMAwake { }
$script:hang = $false; $script:kinds = @{}; $script:signature = 'Valid'
function Get-FMInstallerKind([string]$Exe) { foreach ($k in $script:kinds.Keys) { if ($Exe -like "*$k*") { return $script:kinds[$k] } }; return '' }
$script:html = ''
$script:mcpr = 'finito'; $script:mcprClears = $true
function Invoke-FMMcpr { $script:log.Add('MCPR'); if ($script:mcpr -eq 'errore') { throw 'rete assente' }; if ($script:mcprClears) { $script:present['K3'] = $false }; return $script:mcpr }
function Remove-FMDeadKey([object]$D) { $script:log.Add("Chiave $($D.KeyPath)") }
function Clear-FMWebAdvisor([object]$D) { $script:log.Add('Residui WebAdvisor'); $script:present[$D.KeyPath] = $false; return $false }
function Get-FMDefender { return 'Microsoft Defender attivo' }
function Save-FMReport([object]$Run) { $script:run = $Run; $script:html = Get-FMReportHtml $Run; $script:log.Add('Report'); return 'C:\Users\Public\Desktop\r.html' }
function Get-AuthenticodeSignature { [pscustomobject]@{ Status = $script:signature } }
function Start-Process {
    param($FilePath, $ArgumentList, [switch]$PassThru, [switch]$Wait)
    $script:log.Add("Start-Process $FilePath | $($ArgumentList -join ' ')")
    if ("$ArgumentList" -like '*11111111*') { $script:present['K1'] = $false }
    if ($FilePath -like '*WebAdvisor*' -and "$ArgumentList" -eq '/s') { $script:present['K2'] = $false }
    if ($FilePath -like '*WildTangent*' -and "$ArgumentList" -eq '/S') { $script:present['K4'] = $false }
    if ($FilePath -like '*mcuihost*') { $script:present['K3'] = $false }
    $o = [pscustomobject]@{ ExitCode = 0 }
    $o | Add-Member -MemberType ScriptMethod -Name Kill -Value { $script:log.Add('Kill') }
    $o | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { param($Ms) return (-not $script:hang) }
    return $o
}
$script:answers = New-Object 'System.Collections.Generic.Queue[string]'
function Read-Host([string]$Prompt) { if ($script:answers.Count -eq 0) { throw "Read-Host inatteso: $Prompt" }; $a = $script:answers.Dequeue(); $script:log.Add("Q: $Prompt -> $a"); return $a }
function Write-Host { param([Parameter(ValueFromRemainingArguments)]$Rest) if ($env:FM_TEST_VERBOSE) { $script:log.Add("H: $($Rest -join " ")") } }

# --- Scenario 1: preselezione consigliata + punto di ripristino
New-World
foreach ($a in @('3', 'D 1', '', 'U', '', 'V', '', 'P', 'A', 's', 'S', '')) { $script:answers.Enqueue($a) }
Start-FMSession
$L = ($script:log | Where-Object { $_ -notlike 'H: *' }) -join "`n"; if ($env:FM_TEST_VERBOSE) { [Console]::WriteLine($L) }
Assert ($L -match 'Checkpoint-Computer') 'punto di ripristino creato'
Assert ($L -match 'Remove-AppxPackage Microsoft.BingNews_') 'BingNews rimossa'
Assert ($L -match 'Remove-AppxProvisionedPackage king.com.CandyCrushSaga_') 'Candy Crush deprovisionata'
Assert ($L -notmatch 'WindowsStore') 'Store mai toccato'
Assert ($L -notmatch 'WebExperience') 'Widget (non consigliati) non rimossi'
Assert ($L -match 'msiexec.exe \| /x \{11111111-2222-3333-4444-555555555555\} /passive /norestart') 'MSI disinstallato con GUID'
Assert ($L -match 'WebAdvisor\\Uninstaller.exe \| /s') 'QuietUninstallString usata'
Assert ($L -notmatch 'mcuihost') 'antivirus (manuale) non rimosso con la preselezione'
Assert ($script:answers.Count -eq 0) 'tutte le risposte consumate'
Assert (-not $script:present['K1'] -and -not $script:present['K2'] -and $script:present['K3']) 'stato finale corretto'

# --- Scenario 2: annullamento alla conferma -> nessuna modifica
New-World
foreach ($a in @('x', '3', 'T', 'A', 'forse', 'n')) { $script:answers.Enqueue($a) }
Start-FMSession
Assert (-not ($script:log -match '^(Remove-|Start-Process|Checkpoint)')) 'risposta n: nessuna operazione'

# --- Scenario 3: uscita immediata
New-World
$script:answers.Enqueue('Q')
Start-FMSession
Assert (-not ($script:log -match '^(Remove-|Start-Process|Checkpoint)')) 'Q: nessuna operazione'

# --- Scenario 4: selezione manuale dell'antivirus, niente punto di ripristino, disinstallatore che resta aperto
New-World
# Elenco ordinato: individua il numero di McAfee LiveSafe dalla lista candidati
$sys = Get-FMSystem; $db = ConvertFrom-FMEmbedded $FMEmbeddedDb | ConvertFrom-Json
$r = Get-FMCandidates @($db.entries) $sys (Get-FMDesktopInventory $null) (Get-FMAppxInventory (New-Object 'System.Collections.Generic.List[string]'))
$items = @($r.Candidates)
$n = 0; for ($i = 0; $i -lt $items.Count; $i++) { if ($items[$i].Label -like 'McAfee (suite*') { $n = $i + 1 } }
$w = 0; for ($i = 0; $i -lt $items.Count; $i++) { if ($items[$i].Label -like 'WildTangent*') { $w = $i + 1 } }
Assert ($n -gt 0 -and $w -gt 0) 'McAfee e WildTangent in elenco'
foreach ($a in @('3', 'N', "$n,$w", 'A', 's', 'n', '')) { $script:answers.Enqueue($a) }
Start-FMSession
$L = ($script:log | Where-Object { $_ -notlike 'H: *' }) -join "`n"; if ($env:FM_TEST_VERBOSE) { [Console]::WriteLine($L) }
Assert ($L -notmatch 'Checkpoint-Computer') 'punto di ripristino saltato su richiesta'
Assert ($L -match 'mcuihost.exe \| /body:misp://MSCJsRes.dll::uninstall.html') 'disinstallatore McAfee avviato con la riga registrata'
Assert ($L -match 'WildTangent Games\\App\\Uninstall.exe') 'WildTangent avviato'
Assert ($L -match 'Q: Completare eventuali finestre') 'ricontrollo finale richiesto per programma ancora presente'
Assert ($L -notmatch 'BingNews') 'deselezionati non toccati'
Assert ($script:answers.Count -eq 0) 'tutte le risposte consumate (scenario 4)'

# --- Scenario 5: automatico, PC nuovo -> un tasto solo, poi nessuna domanda
function Get-Log { return (($script:log | Where-Object { $_ -notlike 'H: *' }) -join "`n") }
New-World; $script:kinds = @{ 'WildTangent' = 'NSIS' }
$script:answers.Enqueue('1'); Start-FMSession; $L = Get-Log
Assert (@($script:log -match '^Q: ').Count -eq 1) 'automatico: una sola domanda'
Assert ($L -notmatch 'Checkpoint-Computer') 'automatico: mai il punto di ripristino'
Assert ($L.IndexOf('MSI senza ripristino') -ge 0 -and $L.IndexOf('MSI senza ripristino') -lt $L.IndexOf('MCPR') -and $L.IndexOf('criterio rimesso 7') -gt $L.LastIndexOf('Start-Process')) 'nemmeno quelli di Windows Installer; criterio rimesso alla fine'
Assert ($L -match 'Remove-AppxPackage king.com' -and $L -match 'Remove-AppxPackage Microsoft.BingNews') 'PC nuovo: app consigliate tolte, anche con avvertenza'
Assert ($L -match 'msiexec.exe \| /x \{11111111-2222-3333-4444-555555555555\} /qn /norestart') 'MSI senza finestre'
Assert ($L -match 'WildTangent Games\\App\\Uninstall.exe \| /S') 'NSIS silenzioso'
Assert ($L -notmatch 'mcuihost|WebExperience|WindowsStore') 'finestra McAfee, Widget e Store non toccati'
Assert (@($script:log -match '^MCPR').Count -eq 1 -and $L.IndexOf('MCPR') -lt $L.IndexOf('Remove-Appx')) 'McAfee per primo'
Assert ($script:run.Reboot -and $script:html -match 'Microsoft Defender attivo') 'dopo McAfee: riavvio e controllo Defender'
Assert ($script:run.Status -eq 'finito' -and @($script:run.Results | Where-Object Outcome -ne 'Rimosso').Count -eq 0) 'PC nuovo: tutto rimosso'
Assert ($script:html -match 'Widget' -and $script:html -match 'Lasciati: da valutare' -and $script:html -notmatch 'Da togliere a mano') 'report: Widget tra i lasciati'
Assert (@($script:log -match '^Report').Count -eq $script:run.Results.Count + 1) 'report aggiornato dopo ogni rimozione'

# --- Scenario 6: automatico, PC del cliente -> voci con avvertenza lasciate
New-World
$script:answers.Enqueue('2'); Start-FMSession 3>$null; $L = Get-Log
Assert (@($script:log -match '^Q: ').Count -eq 1) 'cliente: una sola domanda'
Assert ($L -match 'Remove-AppxPackage Microsoft.BingNews' -and $L -match 'WebAdvisor') 'cliente: voci sicure tolte'
Assert ($L -match 'king.com' -and $L -match 'WildTangent' -and $L -match 'MCPR') 'cliente: tolti anche giochi e McAfee'
Assert ($L -notmatch 'Checkpoint-Computer' -and $script:html -notmatch 'ipristino' -and $script:html -match 'widget e il meteo') 'cliente: nessun ripristino, report con i motivi'

# --- Scenario 6b: PC senza bloatware -> una domanda, e il report resta comunque
function Disable-FMAds { $script:log.Add('PUBBLICITA'); return $true }
foreach ($k in 's', 'n') {
    New-World; $script:desktop = @(); $script:appxInstalled.Clear(); $script:appxProv.Clear(); $script:html = ''
    $script:answers.Enqueue($k); Start-FMSession; $L = Get-Log
    Assert (@($script:log -match '^Q: ').Count -eq 1 -and $script:html -match 'Completato' -and ($L -match 'PUBBLICITA') -eq ($k -eq 's') -and ($script:html -match 'app automatiche') -eq ($k -eq 's')) "PC pulito, risposta $k"
}
# --- Scenario 6c: scelta a mano -> anche qui un report
New-World; $script:html = ''; foreach ($a in @('3', 'P', 'A', 's', 'n', '')) { $script:answers.Enqueue($a) }
Start-FMSession; $script:answers.Clear()
Assert ($script:html -match 'Scelto dal tecnico' -and $script:run.Status -eq 'finito' -and -not $script:run.Ads) 'scelta a mano: report salvato'

# --- Scenario 7: disinstallatore che vuole la finestra, bloccato o con firma non valida -> segnalato, mai avviato o chiuso
New-World; $script:kinds = @{}
$script:answers.Enqueue('1'); Start-FMSession; $L = Get-Log
Assert ($L -notmatch 'Start-Process .*WildTangent' -and $script:html -match 'Da togliere a mano' -and $script:html -match 'richiede la sua finestra') 'finestra del produttore: non avviata'
New-World; $script:signature = 'NotSigned'
$script:kinds = @{ 'WildTangent' = 'NSIS' }; $script:answers.Enqueue('1'); Start-FMSession; $L = Get-Log; $script:signature = 'Valid'
Assert ($L -notmatch 'Start-Process .*(WebAdvisor|WildTangent)' -and $script:html -match 'firma del disinstallatore non valida') 'firma non valida: non avviato e nessuna domanda'
New-World; $script:hang = $true
foreach ($d in $script:desktop) { if ($d.KeyPath -eq 'K2') { $d.QuietUninstallString = '"C:\Program Files\McAfee\WebAdvisor\Uninstaller.exe" /lento' } }
$script:answers.Enqueue('1'); Start-FMSession; $script:hang = $false
$k2 = @($script:run.Results | Where-Object { $_.Name -eq 'McAfee WebAdvisor' })[0]
Assert ($k2.Outcome -eq 'Rimosso' -and ($script:log -match '^Residui WebAdvisor') -and $script:run.Status -eq 'finito') 'WebAdvisor bloccato: chiuso e sterminato'

# --- Scenario 7b: McAfee senza rete, resistente, e Norton
New-World; $script:mcpr = 'errore'
$script:answers.Enqueue('2'); Start-FMSession 3>$null; $L = Get-Log; $script:mcpr = 'finito'
Assert ($L -match 'mcuihost.exe \| /body:misp' -and -not $script:present['K3']) 'senza rete: si apre il disinstallatore McAfee'
New-World; $script:mcprClears = $false
$script:answers.Enqueue('1'); Start-FMSession; $script:mcprClears = $true
Assert ($script:html -match 'McAfee LiveSafe</td><td>strumento McAfee: finito; riavviare') 'McAfee resistente: segnalato'
function Add-Norton { $script:desktop += [pscustomobject]@{ Name = 'Norton 360'; Publisher = 'NortonLifeLock Inc'; Version = '22'; KeyPath = 'K5'; KeyName = 'N360'; Scope = 'Macchina'; Sid = ''; WindowsInstaller = $false; NoRemove = $false; UninstallString = '"C:\Program Files\NortonInstaller\InstStub.exe" /X /ARP'; QuietUninstallString = '' }; $script:present['K5'] = $true; $script:reg['K5'] = $script:desktop[-1] }
New-World; Add-Norton; $script:answers.Enqueue('1'); Start-FMSession; $L = Get-Log
Assert ($L -match 'InstStub.exe \| /X /ARP' -and $L.IndexOf('InstStub') -lt $L.IndexOf('Remove-Appx')) 'Norton su PC nuovo: finestra aperta subito'
New-World; Add-Norton; $script:answers.Enqueue('2'); Start-FMSession; $L = Get-Log
Assert ($L -notmatch 'InstStub' -and $script:html -match 'Norton 360') 'Norton su PC del cliente: solo segnalato'

# --- Scenario 8: tasto Q nel menu iniziale; tasti sbagliati ignorati
New-World; foreach ($a in @('', '9', 'q')) { $script:answers.Enqueue($a) }
Start-FMSession
Assert (-not ($script:log -match '^(Remove-|Start-Process|Checkpoint|Report|MCPR)') -and $script:answers.Count -eq 0) 'q: nessuna operazione'

Write-Host -ForegroundColor Cyan ''
[Console]::WriteLine(("Test sessione superati: {0}, falliti: {1}" -f $script:pass, $script:fail))
if ($script:fail) { exit 1 }
