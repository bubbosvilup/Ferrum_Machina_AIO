# Test del kit di intervento (funzioni comuni e motori), eseguibili con pwsh su Linux.
# Carica solo variabili e funzioni, senza eseguire gli Invoke-* finali.
# Uso: pwsh -NoProfile -File tools/kit/tests/Kit.Tests.ps1
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$root = (Resolve-Path (Join-Path $here '..\..\..')).Path
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; Write-Host "FALLITO: $Msg" -ForegroundColor Red } }

# Variabili d'ambiente presenti solo su Windows: valori fittizi per il collaudo su Linux.
if (-not $env:windir) { $env:windir = [IO.Path]::GetTempPath() }
if (-not $env:USERPROFILE) { $env:USERPROFILE = [IO.Path]::GetTempPath() }
if (-not $env:LOCALAPPDATA) { $env:LOCALAPPDATA = [IO.Path]::GetTempPath() }
if (-not $env:APPDATA) { $env:APPDATA = [IO.Path]::GetTempPath() }

function Get-FMDefsText([string]$Path) {
    $text = Get-Content -Raw -LiteralPath $Path
    $t = $null; $e = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$t, [ref]$e)
    if ($e.Count) { throw "Errori di sintassi in ${Path}: $($e[0])" }
    $parts = foreach ($s in $ast.EndBlock.Statements) {
        if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or
            $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { $s.Extent.Text }
    }
    return ($parts -join "`n")
}

# I pacchetti FMP generati devono corrispondere ai sorgenti e avere sintassi valida.
function Import-FMPackageCommand([string]$Fmp) {
    $cmd = (Get-Content -Raw -LiteralPath $Fmp | ConvertFrom-Json).commands[0].command
    $t = $null; $e = $null
    [void][System.Management.Automation.Language.Parser]::ParseInput($cmd, [ref]$t, [ref]$e)
    Assert ($e.Count -eq 0) "FMP sintatticamente valido: $(Split-Path -Leaf $Fmp)"
}

. ([scriptblock]::Create((Get-FMDefsText (Join-Path $root 'tools\kit\common.ps1'))))
. ([scriptblock]::Create((Get-FMDefsText (Join-Path $root 'tools\kit\FM_Sicurezza_Pre_Intervento.ps1'))))
. ([scriptblock]::Create((Get-FMDefsText (Join-Path $root 'tools\kit\FM_Salvataggio_Dati.ps1'))))

# --- Format-FMSize
Assert ((Format-FMSize 500) -eq '1 KB') 'size < 1KB arrotonda a 1 KB'
Assert ((Format-FMSize 1536) -match '^2 KB$') 'size KB'
Assert ((Format-FMSize (5 * 1MB)) -eq '5 MB') 'size MB'
Assert ((Format-FMSize (3.5 * 1GB)) -eq '3,5 GB' -or (Format-FMSize (3.5 * 1GB)) -eq '3.5 GB') 'size GB'
Assert ((Format-FMSize (2 * 1TB)) -match 'TB$') 'size TB'

# --- ConvertTo-FMSafeName
Assert ((ConvertTo-FMSafeName 'Dell Inc. XPS 13') -eq 'Dell_Inc._XPS_13') 'nome con spazi e punto'
Assert ((ConvertTo-FMSafeName 'a/b:c*?') -eq 'a_b_c') 'caratteri non ammessi'
Assert ((ConvertTo-FMSafeName '   ') -eq 'PC') 'vuoto -> PC'

# --- ConvertFrom-FMSelection
Assert ((@(ConvertFrom-FMSelection '1,3-5' 10) -join ',') -eq '0,2,3,4') 'selezione con intervallo'
Assert ($null -eq (ConvertFrom-FMSelection '0' 10)) 'fuori intervallo'
Assert ($null -eq (ConvertFrom-FMSelection 'x' 10)) 'non valida'
Assert ((@(ConvertFrom-FMSelection '2,2,2' 5) -join ',') -eq '1') 'duplicati rimossi'

# --- Get-FMSystemTool: nome dello strumento di sistema
Assert ((Get-FMSystemTool 'pnputil.exe') -match 'pnputil\.exe$') 'strumento di sistema per nome'

# --- Rilevamento robusto fuori da Windows: nessuna eccezione, risultati prudenti
Assert ((Get-FMSecureBootState) -is [string]) 'Secure Boot: stato come stringa, senza eccezioni'
function Get-Command { }
function Get-CimInstance { param($Namespace, $ClassName, $ErrorAction) return @([pscustomobject]@{ DriveLetter = 'C:'; ProtectionStatus = 1 }, [pscustomobject]@{ DriveLetter = 'D:'; ProtectionStatus = 0 }, [pscustomobject]@{ DriveLetter = $null; ProtectionStatus = 1 }) }
$bl = @(Get-FMBitLockerVolumes); Remove-Item Function:\Get-Command, Function:\Get-CimInstance
Assert ($bl.Count -eq 2 -and $bl[0].On -and -not $bl[1].On) 'BitLocker senza cmdlet: stato letto in qualsiasi lingua'

# --- Menu salvataggio: elenco coerente e preselezione delle sole cartelle con contenuti
$items = New-FMItemList
Assert ($items.Count -eq 9) "voci del menu: $($items.Count)"
Assert (($items | Where-Object Key -eq 'driver').Selected) 'driver preselezionato'
Assert (($items | Where-Object Key -eq 'browser').Selected) 'browser preselezionato'
$empty = $items | Where-Object { $_.Kind -eq 'folder' -and $_.Count -eq 0 }
Assert (@($empty | Where-Object { $_.Selected }).Count -eq 0) 'cartelle vuote non preselezionate'

# --- Misura cartella su un albero temporaneo
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('fmkit-' + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path (Join-Path $tmp 'sub') -Force | Out-Null
Set-Content -LiteralPath (Join-Path $tmp 'a.txt') -Value ('x' * 1000)
Set-Content -LiteralPath (Join-Path $tmp 'sub\b.txt') -Value ('y' * 2000)
$m = Measure-FMFolder $tmp
Assert ($m.Count -eq 2 -and $m.Bytes -ge 3000) "misura cartella: $($m.Count) file, $($m.Bytes) byte"
[IO.File]::WriteAllText((Join-Path $tmp 'posta.pst'), 'x')
Assert ((Get-FMFreeName $tmp 'posta.pst') -match 'posta_2\.pst$' -and (Get-FMFreeName $tmp 'altra.pst') -match 'altra\.pst$') 'archivi omonimi: nessuna sovrascrittura'
$script:FMMissed.Clear(); $lock = [IO.File]::Open((Join-Path $tmp 'posta.pst'), 'Open', 'ReadWrite', 'None')
function Copy-Item { throw 'file in uso' }
[void](Copy-FMFiles $tmp (Join-Path $tmp 'dst') @('posta.pst', 'manca.txt')); Remove-Item Function:\Copy-Item
Assert ($script:FMMissed.Count -eq 1 -and $script:FMMissed[0] -match 'posta\.pst') 'file in uso: segnalato'
$lock.Close()
Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue

Import-FMPackageCommand (Join-Path $root 'Windows\OperazioniCritiche\FM_Sicurezza_Pre_Intervento.fmp')
Import-FMPackageCommand (Join-Path $root 'Windows\Configurazione\FM_Salvataggio_Dati.fmp')

Write-Host "Test kit superati: $script:pass, falliti: $script:fail"
if ($script:fail) { exit 1 }
