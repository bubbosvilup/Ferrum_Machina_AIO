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
function Start-Sleep { }
function Test-FMExePath { return $null }
function Get-AuthenticodeSignature { [pscustomobject]@{ Status = 'Valid' } }
function Start-Process {
    param($FilePath, $ArgumentList, [switch]$PassThru, [switch]$Wait)
    $script:log.Add("Start-Process $FilePath | $($ArgumentList -join ' ')")
    if ("$ArgumentList" -like '*11111111*') { $script:present['K1'] = $false }
    if ($FilePath -like '*WebAdvisor*' -and "$ArgumentList" -eq '/s') { $script:present['K2'] = $false }
    if ($FilePath -like '*mcuihost*') { $script:present['K3'] = $false }
    $o = [pscustomobject]@{ ExitCode = 0 }
    $o | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { }
    return $o
}
$script:answers = New-Object 'System.Collections.Generic.Queue[string]'
function Read-Host([string]$Prompt) { if ($script:answers.Count -eq 0) { throw "Read-Host inatteso: $Prompt" }; $a = $script:answers.Dequeue(); $script:log.Add("Q: $Prompt -> $a"); return $a }
function Write-Host { param([Parameter(ValueFromRemainingArguments)]$Rest) if ($env:FM_TEST_VERBOSE) { $script:log.Add("H: $($Rest -join " ")") } }

# --- Scenario 1: preselezione consigliata + punto di ripristino
New-World
foreach ($a in @('D 1', '', 'U', '', 'V', '', 'P', 'A', 'RIMUOVI', 'S', '')) { $script:answers.Enqueue($a) }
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
foreach ($a in @('T', 'A', 'rimuovi')) { $script:answers.Enqueue($a) }
Start-FMSession
Assert (-not ($script:log -match '^(Remove-|Start-Process|Checkpoint)')) 'conferma errata: nessuna operazione'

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
foreach ($a in @('N', "$n,$w", 'A', 'RIMUOVI', 'n', '')) { $script:answers.Enqueue($a) }
Start-FMSession
$L = ($script:log | Where-Object { $_ -notlike 'H: *' }) -join "`n"; if ($env:FM_TEST_VERBOSE) { [Console]::WriteLine($L) }
Assert ($L -notmatch 'Checkpoint-Computer') 'punto di ripristino saltato su richiesta'
Assert ($L -match 'mcuihost.exe \| /body:misp://MSCJsRes.dll::uninstall.html') 'disinstallatore McAfee avviato con la riga registrata'
Assert ($L -match 'WildTangent Games\\App\\Uninstall.exe') 'WildTangent avviato'
Assert ($L -match 'Q: Completare eventuali finestre') 'ricontrollo finale richiesto per programma ancora presente'
Assert ($L -notmatch 'BingNews') 'deselezionati non toccati'
Assert ($script:answers.Count -eq 0) 'tutte le risposte consumate (scenario 4)'

Write-Host -ForegroundColor Cyan ''
[Console]::WriteLine(("Test sessione superati: {0}, falliti: {1}" -f $script:pass, $script:fail))
if ($script:fail) { exit 1 }
