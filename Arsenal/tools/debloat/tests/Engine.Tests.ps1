# Test statici/logici del motore Debloat Modern (eseguibili anche con pwsh su Linux).
# Uso: pwsh -NoProfile -File tools/debloat/tests/Engine.Tests.ps1 [Windows/Pulizia/FM_Debloat_OEM.fmp]
param([string]$Package = (Join-Path $PSScriptRoot '..\..\..\Windows\Pulizia\FM_Debloat_OEM.fmp'))
$ErrorActionPreference = 'Stop'
$pkg = Get-Content -Raw -LiteralPath $Package | ConvertFrom-Json
$cmd = $pkg.commands[0].command
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($cmd, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "Errori di sintassi: $($errors[0])" }
# Carica variabili e funzioni senza eseguire Invoke-FMDebloat.
foreach ($s in $ast.EndBlock.Statements) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; Write-Host "FALLITO: $Msg" -ForegroundColor Red } }

# 1. Database incorporato
$db = ConvertFrom-FMEmbedded $FMEmbeddedDb | ConvertFrom-Json
Assert ($null -eq (Test-FMDatabase $db)) "DB incorporato valido: $(Test-FMDatabase $db)"
Assert (@($db.entries).Count -gt 100) 'DB incorporato popolato'

# 2. Validazione negativa
function Mut([scriptblock]$Change) { $c = ConvertFrom-FMEmbedded $FMEmbeddedDb | ConvertFrom-Json; & $Change $c; return (Test-FMDatabase $c) }
Assert ([bool](Mut { param($c) $c.schema = 1 })) 'schema 1 rifiutato'
Assert ([bool](Mut { param($c) $c.format = 'altro' })) 'format errato rifiutato'
Assert ([bool](Mut { param($c) $c.entries[1].id = $c.entries[0].id })) 'id duplicato rifiutato'
Assert ([bool](Mut { param($c) $h = $c.entries | Where-Object category -eq 'hardware_utility' | Select-Object -First 1; $h.recommended = $true })) 'hardware consigliato rifiutato'
Assert ([bool](Mut { param($c) $c.entries[0].scope.families = @('X') ; $c.entries[0].scope.manufacturers = @() })) 'famiglia senza produttore rifiutata'
Assert ([bool](Mut { param($c) $c.entries[0].match.appx_names = @('Microsoft.*') })) 'wildcard rifiutata'
Assert ([bool](Mut { param($c) $c.entries[0].sources = @('http://example.com') })) 'fonte non HTTPS rifiutata'
Assert ([bool](Mut { param($c) $c.entries[0] | Add-Member -NotePropertyName extra -NotePropertyValue 1 })) 'campo extra rifiutato'
Assert ([bool](Mut { param($c) $c.entries[0].scope.os_versions = @('7') })) 'os 7 rifiutato'
Assert ([bool](Mut { param($c) $c.entries[0].recommended = 'true' })) 'recommended stringa rifiutato'

# 2b. Chiavi normalizzate per nomi e publisher
Assert ((ConvertTo-FMNameKey "McAfee$([char]0x00AE) Total  Protection ") -eq 'mcafee total protection') 'nome senza (R) e spazi'
Assert ((ConvertTo-FMPublisherKey 'McAfee, LLC') -eq 'mcafee') 'McAfee, LLC'
Assert ((ConvertTo-FMPublisherKey 'McAfee, Inc.') -eq 'mcafee') 'McAfee, Inc.'
Assert ((ConvertTo-FMPublisherKey 'McAfee') -eq 'mcafee') 'McAfee'
Assert ((ConvertTo-FMPublisherKey 'Avast Software s.r.o.') -eq 'avast software') 'Avast s.r.o.'
Assert ((ConvertTo-FMPublisherKey 'Gen Digital Inc.') -eq 'gen digital') 'Gen Digital'
Assert ((ConvertTo-FMPublisherKey 'Inc.') -eq 'inc') 'publisher solo forma societaria'
$mcSys = [pscustomobject]@{ Os = '11'; Manufacturer = 'Other'; Family = ''; Models = @() }
$mcIdx = New-FMIndex @($db.entries | Where-Object { Test-FMScope $_ $mcSys })
foreach ($case in @(
    @("McAfee$([char]0x00AE) Total Protection", 'McAfee, LLC', 'sec.mcafee-suite'),
    @('McAfee LiveSafe', 'McAfee', 'sec.mcafee-suite'),
    @('McAfee Total Protection 2025', 'McAfee, Inc.', 'sec.mcafee-suite'),
    @('McAfee WebAdvisor', 'McAfee', 'promo.mcafee-webadvisor'),
    @('WebAdvisor by McAfee', 'McAfee, LLC', 'promo.mcafee-webadvisor'),
    @('McAfee Security Scan Plus', 'McAfee, LLC', 'promo.mcafee-webadvisor'),
    @('Avast Free Antivirus', 'Avast Software s.r.o.', 'sec.avast-avg'))) {
    $h = @(Find-FMDesktopMatches $mcIdx $case[0] $case[1])
    Assert ($h.Count -ge 1 -and $h[0].Entry.id -eq $case[2]) "riconosciuto: $($case[0]) | $($case[1])"
}
Assert (@(Find-FMDesktopMatches $mcIdx 'McAfee WebAdvisor' 'Contoso').Count -eq 0) 'publisher diverso: nessun abbinamento'

# 3. Normalizzazione produttore
Assert ((ConvertTo-FMManufacturer 'HP') -eq 'HP') 'HP'
Assert ((ConvertTo-FMManufacturer 'Hewlett-Packard') -eq 'HP') 'Hewlett-Packard'
Assert ((ConvertTo-FMManufacturer 'ASUSTeK COMPUTER INC.') -eq 'ASUS') 'ASUS'
Assert ((ConvertTo-FMManufacturer 'LENOVO') -eq 'Lenovo') 'Lenovo'
Assert ((ConvertTo-FMManufacturer 'Micro-Star International Co., Ltd.') -eq 'MSI') 'MSI'
Assert ((ConvertTo-FMManufacturer 'System manufacturer') -eq '') 'sconosciuto'
Assert ((ConvertTo-FMManufacturer 'Gigabyte Technology Co., Ltd.') -eq 'Other') 'Other'

# 4. Abbinamento su inventario simulato
function D($n, $p, $extra) {
    $o = [pscustomobject]@{ Name = $n; Publisher = $p; Version = '1.0'; KeyPath = "Registry::HKLM\X\$n|$p"; KeyName = 'k'; Scope = 'Macchina'; Sid = ''; WindowsInstaller = $false; NoRemove = $false; UninstallString = 'C:\x.exe'; QuietUninstallString = '' }
    if ($extra) { foreach ($k in $extra.Keys) { $o.$k = $extra[$k] } }
    return $o
}
function X($n, [switch]$System, [switch]$ProvOnly) {
    $i = New-Object 'System.Collections.Generic.List[object]'; $p = New-Object 'System.Collections.Generic.List[object]'
    if (-not $ProvOnly) { $i.Add([pscustomobject]@{ PackageFullName = "$n_1.0_x64__abc"; Name = $n; IsBundle = $false }) }
    $p.Add([pscustomobject]@{ PackageName = "$n_1.0_neutral_~_abc"; DisplayName = $n })
    return [pscustomobject]@{ Name = $n; Installed = $i; Provisioned = $p; System = [bool]$System }
}
$sys = [pscustomobject]@{ Os = '11'; Build = 22631; Caption = 'Windows 11'; RawManufacturer = 'HP'; Manufacturer = 'HP'; Family = '103C_5335KV HP Pavilion'; Models = @('HP Pavilion Laptop 15-eg0xxx') }
$desktop = @(
    (D 'McAfee LiveSafe' 'McAfee, LLC'),
    (D 'McAfee LiveSafe' 'Fake Publisher'),
    (D 'McAfee WebAdvisor' 'McAfee, LLC'),
    (D 'Microsoft 365 - it-it' 'Microsoft Corporation'),
    (D 'Microsoft 365 - it-it' 'Microsoft Corporation ' @{ KeyPath = 'dup2' }),
    (D 'Norton 360' 'NortonLifeLock Inc'),
    (D 'HP Wolf Security' 'HP Inc.'),
    (D 'HP Wolf Security - Console' 'HP Inc.'),
    (D 'HP System Event Utility' 'HP Inc.'),
    (D 'Realtek Audio Driver' 'Realtek Semiconductor Corp.'),
    (D 'HP Sure Click' 'HP Inc.'),
    (D 'HP JumpStart Apps' 'hp inc.'),
    (D 'Driver Booster' 'IObit'),
    (D 'WildTangent Games App (HP Games)' 'WildTangent'),
    (D '7-Zip 24.08 (x64)' 'Igor Pavlov'),
    (D 'Microsoft Visual C++ 2015-2022 Redistributable (x64)' 'Microsoft Corporation'),
    (D 'HP Smart Something Nuovo' 'HP Inc.'),
    (D 'Microsoft OneDrive' 'Microsoft Corporation' @{ Scope = 'Utente' }),
    (D 'Dropbox 25 GB' 'Dropbox, Inc.' @{ NoRemove = $true })
)
$appx = @(
    (X 'Microsoft.BingNews'), (X 'Microsoft.WindowsStore'), (X 'MicrosoftWindows.Client.WebExperience'),
    (X 'king.com.CandyCrushSaga' -ProvOnly), (X 'AD2F1837.myHP'), (X 'AD2F1837.HPUnknownApp'),
    (X 'Microsoft.MicrosoftSolitaireCollection' -System), (X 'Microsoft.Windows.Photos'), (X 'Clipchamp.Clipchamp')
)
$r = Get-FMCandidates @($db.entries) $sys $desktop $appx
$byLabel = @{}; foreach ($c in $r.Candidates) { $byLabel[$c.Detail + '#' + $c.Kind + '#' + $c.Identity] = $c }
function Has([string]$Ident) { return [bool](@($r.Candidates | Where-Object { $_.Identity -like "*$Ident*" }).Count) }
function Get([string]$Ident) { return @($r.Candidates | Where-Object { $_.Identity -like "*$Ident*" })[0] }
Assert (Has 'McAfee LiveSafe|McAfee, LLC') 'McAfee LiveSafe riconosciuto'
Assert (-not (Has 'McAfee LiveSafe|Fake Publisher')) 'publisher errato NON riconosciuto'
Assert ((Get 'McAfee LiveSafe|McAfee').Recommended -eq $false) 'antivirus non preselezionato'
Assert ((Get 'McAfee WebAdvisor').Recommended -eq $true) 'WebAdvisor preselezionato'
Assert (Has 'Microsoft 365 - it-it') 'Office per prefisso riconosciuto'
Assert ((Get 'Microsoft 365 - it-it').Recommended -eq $false) 'Office non preselezionato'
Assert (Has 'Norton 360') 'Norton per prefisso'
Assert (Has 'HP Wolf Security|') 'HP Wolf'
Assert ((Get 'HP Wolf Security|').Rank -lt (Get 'HP Wolf Security - Console').Rank) 'ordine Wolf prima della Console'
Assert ((Get 'HP System Event Utility').Category -eq 'hardware_utility') 'hotkey HP manuale'
Assert (-not (Has 'Realtek Audio Driver')) 'driver non proposto'
Assert (-not (Has 'HP Sure Click')) 'Sure Click non proposto'
Assert (Has 'HP JumpStart Apps|hp inc.') 'publisher case-insensitive'
Assert ((Get 'HP JumpStart Apps').Recommended) 'JumpStart preselezionato'
Assert (Has 'Driver Booster') 'Driver Booster (PUP) non bloccato dalla protezione driver'
Assert (Has 'WildTangent Games App') 'WildTangent per prefisso'
Assert (-not (Has '7-Zip')) 'software normale ignorato'
Assert (-not (Has 'Visual C++')) 'runtime ignorato'
Assert (-not (Has 'Dropbox 25 GB')) 'NoRemove non proposto'
Assert (@($r.Protected | Where-Object { $_ -like '*Dropbox*' }).Count -eq 1) 'NoRemove tra i protetti'
Assert ((Get 'Microsoft OneDrive').Detail -like '*profilo utente*') 'OneDrive per-utente segnalato'
Assert (Has 'Microsoft.BingNews') 'AppX BingNews'
Assert ((Get 'Microsoft.BingNews').Recommended) 'BingNews preselezionato'
Assert (-not (Has 'Microsoft.WindowsStore')) 'Store mai proposto'
Assert ((Get 'MicrosoftWindows.Client.WebExperience').Recommended -eq $false) 'Widget manuale'
Assert ((Get 'king.com.CandyCrushSaga').Detail -like '*solo provisioning*') 'solo provisioning segnalato'
Assert (Has 'AD2F1837.myHP') 'myHP'
Assert (-not (Has 'Microsoft.MicrosoftSolitaireCollection')) 'pacchetto di sistema protetto'
Assert (-not (Has 'Microsoft.Windows.Photos')) 'Foto protetta'
Assert (@($r.Unknown | Where-Object { $_ -like '*HPUnknownApp*' }).Count -eq 1) 'AppX OEM sconosciuta in elenco informativo'
Assert (@($r.Unknown | Where-Object { $_ -like '*HP Smart Something Nuovo*' }).Count -eq 1) 'desktop OEM sconosciuto in elenco informativo'
Assert (@($r.Unknown | Where-Object { $_ -like '*Realtek*' }).Count -eq 0) 'driver non in elenco informativo'
$cats = @($r.Candidates | ForEach-Object { $FMCategoryOrder.IndexOf($_.Category) })
Assert ((($cats | Sort-Object) -join ',') -eq ($cats -join ',')) 'elenco ordinato per categoria'

# 5. Ambito (voce sintetica ristretta a un modello)
$e = ConvertFrom-FMEmbedded $FMEmbeddedDb | ConvertFrom-Json
$t = $e.entries[0]
$t.scope.manufacturers = @('HP'); $t.scope.models = @('HP Pavilion Laptop 15-eg0xxx')
Assert (Test-FMScope $t $sys) 'modello corrispondente'
$t.scope.models = @('HP Pavilion Laptop 14')
Assert (-not (Test-FMScope $t $sys)) 'modello diverso escluso'
$t.scope.models = @(); $t.scope.manufacturers = @('Dell')
Assert (-not (Test-FMScope $t $sys)) 'produttore diverso escluso'
$unk = $sys.PSObject.Copy(); $unk.Manufacturer = ''
$t.scope.manufacturers = @('HP')
Assert (-not (Test-FMScope $t $unk)) 'produttore sconosciuto non soddisfa vincolo'
$t.scope.manufacturers = @(); $t.scope.os_versions = @('10')
Assert (-not (Test-FMScope $t $sys)) 'versione Windows esclusa'

# 6. Selezione, MSI, righe di comando
Assert ((@(ConvertFrom-FMSelection '1,3,5-7' 10) -join ',') -eq '0,2,4,5,6') 'selezione con intervallo'
Assert ($null -eq (ConvertFrom-FMSelection '0' 10)) 'zero rifiutato'
Assert ($null -eq (ConvertFrom-FMSelection '3-11' 10)) 'fuori intervallo rifiutato'
Assert ($null -eq (ConvertFrom-FMSelection 'abc' 10)) 'testo rifiutato'
$g = '{12345678-1234-1234-1234-123456789ABC}'
Assert ((Get-FMMsiCode (D 'a' 'b' @{ WindowsInstaller = $true; KeyName = $g })) -eq $g) 'MSI da chiave'
Assert ((Get-FMMsiCode (D 'a' 'b' @{ UninstallString = "MsiExec.exe /I$g" })) -eq $g) 'MSI da MsiExec /I'
Assert ($null -eq (Get-FMMsiCode (D 'a' 'b' @{ UninstallString = "MsiExec.exe /I$g REBOOT=1 && calc" }))) 'MSI con argomenti extra non accettato'
$p = Split-FMCommandLine '"C:\Program Files\X\uninst.exe" /S'
Assert ($p[0] -eq 'C:\Program Files\X\uninst.exe' -and $p[1] -eq '/S') 'riga quotata'
$p = Split-FMCommandLine 'C:\Program Files (x86)\Y Z\unins000.exe /SILENT'
Assert ($p[0] -eq 'C:\Program Files (x86)\Y Z\unins000.exe' -and $p[1] -eq '/SILENT') 'riga non quotata con spazi'
Assert ($null -eq (Split-FMCommandLine 'rundll32 setupapi,InstallHinfSection')) 'riga senza exe rifiutata'

# 7. Database online: fallback o validazione reale
$remoteNote = ''
try { $rt = Get-FMRemoteText $FMDbUrl $FMDbMaxBytes 8000 | ConvertFrom-Json; $remoteNote = "online raggiungibile, versione $($rt.version), validazione: $(if (Test-FMDatabase $rt) { Test-FMDatabase $rt } else { 'OK' })" } catch { $remoteNote = "online non raggiungibile: $($_.Exception.Message)" }
$info = Get-FMDatabase
Assert ($null -ne $info.Db) 'Get-FMDatabase restituisce sempre un DB valido (online o incorporato)'
Write-Host "Info: $remoteNote -> usato $($info.Source)"
# Modo automatico: scelta delle voci e riconoscimento dei disinstallatori
$mk = { param($cat, $rec, $w) [pscustomobject]@{ Category = $cat; Recommended = $rec; Warning = $w } }
$mix = @((& $mk 'promotion' $true ''), (& $mk 'optional_app' $true 'x'), (& $mk 'optional_app' $false ''), (& $mk 'security_trial' $true ''), (& $mk 'hardware_utility' $false ''))
Assert (@(Select-FMAuto $mix 1).Count -eq 2) 'PC nuovo: solo consigliate promozionali o opzionali'
Assert (@(Select-FMAuto $mix 2).Count -eq 1) 'PC del cliente: esclude quelle con avvertenza'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N')); [void](New-Item -ItemType Directory -Path $tmp)
try {
    [IO.File]::WriteAllText((Join-Path $tmp 'unins000.exe'), 'MZ'); Assert ((Get-FMInstallerKind (Join-Path $tmp 'unins000.exe')) -eq '') 'unins000 senza .dat: sconosciuto'
    [IO.File]::WriteAllText((Join-Path $tmp 'unins000.dat'), 'x'); Assert ((Get-FMInstallerKind (Join-Path $tmp 'unins000.exe')) -eq 'Inno') 'Inno Setup'
    [IO.File]::WriteAllText((Join-Path $tmp 'u.exe'), ('MZ' + ('x' * 100000) + 'NullsoftInst')); Assert ((Get-FMInstallerKind (Join-Path $tmp 'u.exe')) -eq 'NSIS') 'NSIS'
    [IO.File]::WriteAllText((Join-Path $tmp 'altro.exe'), 'MZ'); Assert ((Get-FMInstallerKind (Join-Path $tmp 'altro.exe')) -eq '') 'altro: sconosciuto'
    Assert ((Get-FMInstallerKind (Join-Path $tmp 'manca.exe')) -eq '') 'file assente: sconosciuto'
} finally { Remove-Item -LiteralPath $tmp -Recurse -Force }

# Voci volute dal proprietario
$byId = @{}; foreach ($e in $db.entries) { $byId[$e.id] = $e }
foreach ($id in 'promo.dropbox-promo', 'promo.dropbox-oem-appx', 'ms.officehub', 'ms.m365companions') { Assert (-not $byId[$id].recommended) "conservato: $id" }
foreach ($id in 'ms.solitaire', 'ms.clipchamp', 'promo.candycrush', 'promo.wildtangent') { Assert ($byId[$id].recommended -and -not $byId[$id].warning) "tolto anche ai clienti: $id" }
$av = { param($id) [pscustomobject]@{ Category = 'security_trial'; Recommended = $false; Warning = 'x'; EntryIds = @($id) } }
Assert ((Test-FMAutoAv (& $av 'sec.mcafee-suite') 1) -and (Test-FMAutoAv (& $av 'sec.mcafee-suite') 2)) 'McAfee sempre'
Assert ((Test-FMAutoAv (& $av 'sec.norton') 1) -and -not (Test-FMAutoAv (& $av 'sec.norton') 2)) 'Norton solo PC nuovi'
Assert (-not (Test-FMAutoAv (& $av 'hp.wolf') 1)) 'HP Wolf mai in automatico'

# Attesa dello strumento McAfee
function Start-Sleep { }
$script:tick = 0
function Get-FMMcprProcess([string]$Name) { if ($Name -eq 'mccleanup') { $script:tick++ }; if (& $script:world $Name $script:tick) { return , @(1) } ; return , @() }
function Try-Mcpr([scriptblock]$W) { $script:world = $W; $script:tick = 0; return (Wait-FMMcpr) }
Assert ((Try-Mcpr { param($n, $t) if ($n -eq 'McClnUI') { $true } else { $n -eq 'mccleanup' -and $t -gt 20 -and $t -lt 90 } }) -eq 'finito' -and $script:tick -eq 93) 'MCPR: finito anche con la finestra aperta'
Assert ((Try-Mcpr { param($n, $t) $n -eq 'mccleanup' -and $t -gt 3 -and $t -lt 50 -and $t -ne 20 }) -eq 'finito' -and $script:tick -eq 53) 'MCPR: una pausa breve non conta come fine'
Assert ((Try-Mcpr { param($n, $t) $n -eq 'McClnUI' }) -eq 'nonpartito') 'MCPR: codice mai inserito'
Assert ((Try-Mcpr { param($n, $t) $n -eq 'McClnUI' -and $t -lt 10 }) -eq 'chiuso') 'MCPR: finestra chiusa'
Assert ((Try-Mcpr { param($n, $t) $n -eq 'mccleanup' }) -eq 'tempo') 'MCPR: limite di 60 minuti'

# Residui di WebAdvisor: solo la sua cartella
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N'))
$wa = Join-Path $tmp 'McAfee/WebAdvisor'; $other = Join-Path $tmp 'McAfee/Altro'
[void](New-Item -ItemType Directory -Path $wa -Force); [void](New-Item -ItemType Directory -Path $other -Force); [IO.File]::WriteAllText((Join-Path $wa 'a.dll'), 'x')
function Get-FMWebAdvisorDirs { return @($wa) }
function Get-CimInstance { }
$script:dead = 0; function Remove-FMDeadKey([object]$D) { $script:dead++ }
$rb = Clear-FMWebAdvisor ([pscustomobject]@{ KeyPath = 'X'; UninstallString = '' })
Assert (-not $rb -and -not (Test-Path $wa) -and (Test-Path $other) -and $script:dead -eq 1) 'WebAdvisor: cartella eliminata, resto intatto'
Remove-Item -LiteralPath $tmp -Recurse -Force

# --- Criterio di Windows Installer: rimesso com'era, anche dopo un lavoro interrotto (registro simulato)
$script:reg = @{}
function Test-Path { return $true }
function Get-ItemProperty { [CmdletBinding()] param($LiteralPath, $Name) if (-not $script:reg.ContainsKey($Name)) { throw 'assente' }; return [pscustomobject]@{ $Name = $script:reg[$Name] } }
function New-ItemProperty { param($LiteralPath, $Name, $PropertyType, $Value, [switch]$Force) $script:reg[$Name] = $Value }
function Set-ItemProperty { [CmdletBinding()] param($LiteralPath, $Name, $Value) $script:reg[$Name] = $Value }
function Remove-ItemProperty { [CmdletBinding()] param($LiteralPath, $Name) $script:reg.Remove($Name) }
$o = Set-FMNoCheckpoint; Assert ($script:reg['LimitSystemRestoreCheckpointing'] -eq 1) 'criterio impostato'
Reset-FMCheckpoint $o; Assert ($script:reg.Count -eq 0) 'criterio tolto alla fine'
[void](Set-FMNoCheckpoint); $o = Set-FMNoCheckpoint; Reset-FMCheckpoint $o; Assert ($script:reg.Count -eq 0) 'finestra chiusa a meta'': il lavoro dopo ripulisce'
foreach ($v in 0, 1) { $script:reg = @{ LimitSystemRestoreCheckpointing = $v }; $o = Set-FMNoCheckpoint; Reset-FMCheckpoint $o; Assert ($script:reg.Count -eq 1 -and $script:reg['LimitSystemRestoreCheckpointing'] -eq $v) "criterio gia' presente ($v): rimesso com'era" }

Write-Host ("Test superati: {0}, falliti: {1}" -f $script:pass, $script:fail)
if ($script:fail) { exit 1 }
