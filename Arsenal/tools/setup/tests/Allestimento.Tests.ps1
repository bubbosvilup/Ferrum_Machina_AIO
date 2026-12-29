# Collaudo simulato dell'Allestimento (nessuna installazione reale: winget e il sistema sono simulati).
# Uso: pwsh -NoProfile -File tools/setup/tests/Allestimento.Tests.ps1 [Windows/Configurazione/FM_Allestimento.fmp]
param([string]$Package = (Join-Path $PSScriptRoot '..\..\..\Windows\Configurazione\FM_Allestimento.fmp'))
$ErrorActionPreference = 'Stop'
if (-not $env:ProgramData) { $env:ProgramData = [IO.Path]::GetTempPath() }
$pkg = Get-Content -Raw -LiteralPath $Package | ConvertFrom-Json
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($pkg.commands[0].command, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "Errori di sintassi: $($errors[0])" }
foreach ($s in $ast.EndBlock.Statements) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; [Console]::WriteLine("FALLITO: $Msg") } }
if (-not $env:TEMP) { $env:TEMP = [IO.Path]::GetTempPath().TrimEnd('/', '\') }

# --- Catalogo
$keys = @($FMApps | ForEach-Object { $_.Key }); $ids = @($FMApps | ForEach-Object { $_.Id })
Assert ($keys.Count -eq @($keys | Select-Object -Unique).Count) 'chiavi univoche'
Assert ($ids.Count -eq @($ids | Select-Object -Unique).Count) 'ID univoci'
foreach ($a in $FMApps) {
    Assert ($FMGroups.Contains($a.Group)) "gruppo valido per $($a.Key)"
    Assert ($a.Presets -match '^B?$') "preset validi per $($a.Key)"
    Assert ($a.Source -eq 'winget' -or $a.Source -eq 'msstore') "origine valida per $($a.Key)"
    if ($a.Source -eq 'winget') { Assert ($a.Id -match '^[A-Za-z0-9+._-]+\.[A-Za-z0-9+._-]+$') "ID winget valido: $($a.Id)" }
    else { Assert ($a.Id -match '^[0-9A-Z]{12}$') "ID Store valido: $($a.Id)" }
}
$base = @($FMApps | Where-Object { $_.Presets.Contains('B') } | ForEach-Object { $_.Key })
Assert (($base -join ',') -eq 'acrobat,7zip,chrome,vcredist64,vcredist86,vlc,libreoffice,dotnet10') "preset Base: $($base -join ',')"
Assert (@($FMApps | Where-Object { $_.Presets -eq 'B' -and $_.Group -ne 'base' }).Count -eq 0) 'Base solo nella lista base'
Assert (($FMApps | Where-Object Key -eq 'acrobat').Id -eq 'Adobe.Acrobat.Reader.64-bit' -and ($FMApps | Where-Object Key -eq 'acrobat').Source -eq 'winget') 'Acrobat: solo installer winget ufficiale 64 bit'
Assert (@($FMApps | Where-Object { $_.Id -match 'Photoshop|McAfee' }).Count -eq 0) 'nessun Photoshop Express o McAfee'
Assert (($FMApps | Where-Object Key -eq 'dotnet8').Presets -eq '') '.NET 8 fuori supporto: non standard'
Assert (@($FMApps | Where-Object { $_.Id -eq 'Spotify.Spotify' }).Count -eq 0) 'Spotify escluso (rifiuta installazione da amministratore)'

# --- Funzioni pure
Assert ((Get-FMOutcome 0).Outcome -eq 'Installato') 'codice 0'
Assert ((Get-FMOutcome -1978335189).Outcome -eq 'Gia presente') '0x8A15002B gia presente'
Assert ((Get-FMOutcome -1978335135).Outcome -eq 'Gia presente') '0x8A150061 gia presente'
$r = Get-FMOutcome -1978334967; Assert ($r.Outcome -eq 'Installato' -and $r.Reboot) '0x8A150109 riavvio'
$r = Get-FMOutcome 1603; Assert ($r.Outcome -eq 'Errore' -and $r.Note -like '*1603*') "codice 1603: $($r.Note)"
$r = Get-FMOutcome 42; Assert ($r.Note -eq 'codice 42') "codice positivo: $($r.Note)"
$r = Get-FMOutcome -2147024891; Assert ($r.Note -eq 'codice 0x80070005') "codice HRESULT: $($r.Note)"
$r = Get-FMOutcome -1978335212; Assert ($r.Outcome -eq 'Errore' -and $r.Note -match 'non trovato') '0x8A150014'
Assert ((Get-FMWingetVersion 'v1.9.25200') -eq (New-Object Version 1, 9, 25200)) 'versione winget'
Assert ((Get-FMWingetVersion 'v1.2') -lt (New-Object Version 1, 4, 0)) 'versione vecchia'
Assert ($null -eq (Get-FMWingetVersion 'boh')) 'versione illeggibile'
Assert ((@(ConvertFrom-FMSelection '1,3-5' 10) -join ',') -eq '0,2,3,4') 'selezione'
Assert ($null -eq (ConvertFrom-FMSelection '0' 10)) 'selezione fuori intervallo'
Assert ($null -eq (ConvertFrom-FMSelection 'x' 10)) 'selezione non valida'
$r = Get-FMOutcome -1978335215; Assert ($r.Outcome -eq 'Errore' -and $r.Note -match 'hash') '0x8A150011 hash'
Assert ((Get-FMMsiOutcome 0).Outcome -eq 'Installato') 'msi 0'
$r = Get-FMMsiOutcome 3010; Assert ($r.Outcome -eq 'Installato' -and $r.Reboot) 'msi 3010'
Assert ((Get-FMMsiOutcome 1638).Outcome -eq 'Gia presente') 'msi 1638'
Assert ((Get-FMMsiOutcome 1603).Note -match '1603') 'msi 1603'
Assert ($FMDirect.ContainsKey('chrome') -and $FMDirect['chrome'].Url64 -like 'https://dl.google.com/*') 'ripiego Chrome da dl.google.com'

# --- Codice di uscita mancante: mai considerato riuscito
function Start-Process { param($FilePath, $ArgumentList, [switch]$NoNewWindow, [switch]$PassThru) $p = [pscustomobject]@{ ExitCode = $null }; $p | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { return $true }; $p }
$c = Invoke-FMWinget 'w.exe' @('install'); Assert ($c -eq -1 -and (Get-FMOutcome $c).Outcome -eq 'Errore') 'ExitCode vuoto = errore'

# --- Simulazioni
function Write-Host { param([Parameter(Position = 0)]$Object, $ForegroundColor, [switch]$NoNewline) $script:out.Add([string]$Object) }
function Write-Warning { param([Parameter(Position = 0)]$Message) $script:out.Add('WARN ' + [string]$Message) }
function Read-Host { param([Parameter(Position = 0)]$Prompt) if (-not $script:answers.Count) { throw "Read-Host inatteso: $Prompt" }; $a = $script:answers[0]; $script:answers.RemoveAt(0); return $a }
function Start-Sleep { param($Seconds) $script:slept += $Seconds }
function Test-FMHost { return $true }
function Test-FMInternet { return $script:online }
function Get-Command { [CmdletBinding()] param([Parameter(Position = 0)]$Name, $CommandType) if ($script:wingetPath) { [pscustomobject]@{ Source = $script:wingetPath } } }
function Add-AppxPackage { [CmdletBinding()] param([switch]$RegisterByFamilyName, $MainPackage, $Path, $DependencyPath, [switch]$ForceApplicationShutdown) if ($Path) { if ($script:needDeps -and -not $DependencyPath) { throw 'manca VCLibs' }; $script:deps = @($DependencyPath); $script:appx += $Path; if ($Path -like '*.msixbundle' -and $script:bundleOk) { $script:wingetPath = 'w.exe' }; return }; $script:registered++; throw 'non registrabile' }
function Clear-FMKeys { }
function Read-FMKey { return (Read-Host 'tasto') }
function Set-FMAwake { }
function Clear-FMAwake { }
function Get-FMMcAfee { $script:mcCalls++; if ($script:mcCalls -gt 1) { return $script:mcAfter } }
function Get-AppxPackage { [CmdletBinding()] param([switch]$AllUsers) return @($script:store) }
function Remove-AppxPackage { [CmdletBinding()] param($Package, [switch]$AllUsers) $script:order.Add("tolto $Package"); if (-not $script:stuck) { $script:store = @($script:store | Where-Object { $_.PackageFullName -ne $Package }) } }
function Get-AppxProvisionedPackage { [CmdletBinding()] param([switch]$Online) return @() }
function Get-FMAdobePrograms { }
function Set-FMAdobePolicy { $script:order.Add('blocco Adobe') }
function Set-FMNoCheckpoint { $script:order.Add('MSI senza ripristino'); return $null }
function Reset-FMCheckpoint([object]$Old) { $script:order.Add('criterio rimesso') }
function Save-FMReport([object]$Run) { $script:run = $Run; $script:html = Get-FMReportHtml $Run; $script:reports++; return 'r.html' }
function Start-Process {
    param($FilePath, $ArgumentList, [switch]$NoNewWindow, [switch]$PassThru)
    if ($ArgumentList -isnot [array]) { $script:opened += $FilePath; return }
    $script:calls.Add(($ArgumentList -join ' '))
    $code = 0
    switch ($ArgumentList[0]) {
        'export' {
            $file = $ArgumentList[2].Trim('"')
            $doc = @{ Sources = @(@{ SourceDetails = @{ Name = 'winget' }; Packages = @($script:installed | ForEach-Object { @{ PackageIdentifier = $_ } }) }) }
            ($doc | ConvertTo-Json -Depth 6) | Set-Content -LiteralPath $file -Encoding UTF8
        }
        'install' {
            $script:order.Add("installo $($ArgumentList[2])")
            $id = $ArgumentList[2]
            if ($script:codes.ContainsKey($id)) { $q = $script:codes[$id]; $code = $q[0]; if ($q.Count -gt 1) { $script:codes[$id] = @($q[1..($q.Count - 1)]) } }
        }
        'upgrade' { $code = $script:upgradeCode }
        'search' { if ($script:searchCodes.Count) { $code = $script:searchCodes[0]; $script:searchCodes.RemoveAt(0) } }
    }
    $p = [pscustomobject]@{ ExitCode = $code }
    $p | Add-Member -MemberType ScriptMethod -Name Kill -Value { $script:killed++ }
    $hang = $ArgumentList[0] -eq 'install' -and $script:hang -contains $ArgumentList[2]
    $p | Add-Member -MemberType NoteProperty -Name Hang -Value $hang
    $p | Add-Member -MemberType ScriptMethod -Name WaitForExit -Value { return (-not $this.Hang) }
    return $p
}
function Reset-World {
    $script:order = New-Object 'System.Collections.Generic.List[string]'; $script:store = @(); $script:stuck = $false
    $script:out = New-Object 'System.Collections.Generic.List[string]'
    $script:answers = New-Object 'System.Collections.Generic.List[string]'
    $script:calls = New-Object 'System.Collections.Generic.List[string]'
    $script:opened = @(); $script:slept = 0; $script:registered = 0; $script:online = $true
    $script:wingetPath = 'C:\Users\tecnico\AppData\Local\Microsoft\WindowsApps\winget.exe'
    $script:installed = @('Google.Chrome'); $script:codes = @{}; $script:upgradeCode = -1978335189
    $script:FMResults = $null; $script:hang = @(); $script:killed = 0; $script:appx = @(); $script:bundleOk = $false
    $script:searchCodes = New-Object 'System.Collections.Generic.List[int]'; $script:mcCalls = 0; $script:mcAfter = @(); $script:reports = 0; $script:needDeps = $false; $script:deps = @(); $script:oldWinget = $false; $script:run = $null; $script:html = ''
}
function Get-FMWingetVersionText { param($Winget) if ($script:oldWinget -and $Winget -ne 'w.exe') { return 'v1.2.10691' }; 'v1.9.25200' }
function Save-FMDownload { param($Url, $Path) $script:downloads += $Url; if ($script:downloadFails) { throw 'rete giu' }; Set-Content -LiteralPath $Path -Value 'msi' }
function Test-FMSigner { param($Path, $Signer) $script:signers += $Signer; return $script:signatureOk }
function Invoke-FMMsi { param($Path) $script:msiRuns += $Path; return $script:msiCode }
function Reset-Direct { $script:downloads = @(); $script:signers = @(); $script:msiRuns = @(); $script:downloadFails = $false; $script:signatureOk = $true; $script:msiCode = 0 }
$chrome = $FMApps | Where-Object Key -eq 'chrome'

# --- Ripiego Chrome: winget fallisce per hash, MSI firmato riuscito
Reset-World; Reset-Direct; $script:codes = @{ 'Google.Chrome' = @(-1978335215) }
$r = Install-FMItem 'w.exe' $chrome @()
Assert ($r.Outcome -eq 'Installato' -and $r.Note -match 'MSI ufficiale' -and $r.Note -match 'hash') "Chrome via MSI: $($r.Outcome) $($r.Note)"
Assert ($script:downloads.Count -eq 1 -and $script:signers[0] -eq 'Google LLC' -and $script:msiRuns.Count -eq 1) 'MSI scaricato, firma controllata, installato'
Assert (@(Get-ChildItem -LiteralPath $env:TEMP -Filter 'fm-allestimento-chrome-*.msi' -ErrorAction SilentlyContinue).Count -eq 0) 'MSI temporaneo rimosso'
# Firma non valida: nessuna esecuzione
Reset-World; Reset-Direct; $script:codes = @{ 'Google.Chrome' = @(-1978335215) }; $script:signatureOk = $false
$r = Install-FMItem 'w.exe' $chrome @()
Assert ($r.Outcome -eq 'Errore' -and $r.Note -match 'firma' -and $script:msiRuns.Count -eq 0) "firma non valida: $($r.Note)"
# Download fallito
Reset-World; Reset-Direct; $script:codes = @{ 'Google.Chrome' = @(1603) }; $script:downloadFails = $true
$r = Install-FMItem 'w.exe' $chrome @()
Assert ($r.Outcome -eq 'Errore' -and $r.Note -match 'download' -and $script:msiRuns.Count -eq 0) "download fallito: $($r.Note)"
# winget riuscito: nessun ripiego
Reset-World; Reset-Direct
$r = Install-FMItem 'w.exe' $chrome @()
Assert ($r.Outcome -eq 'Installato' -and $script:downloads.Count -eq 0) 'winget ok: nessun MSI'
# Altri programmi: nessun ripiego
Reset-World; Reset-Direct; $script:codes = @{ '7zip.7zip' = @(1603) }
$r = Install-FMItem 'w.exe' ($FMApps | Where-Object Key -eq '7zip') @()
Assert ($r.Outcome -eq 'Errore' -and $script:downloads.Count -eq 0) '7-Zip: nessun ripiego'
Reset-Direct

# --- Sessione completa: preset Base, WhatsApp aggiunto, aggiornamenti attivi
Reset-World
$script:codes = @{
    'VideoLAN.VLC'                = @(-1978334974, 0)   # occupato, poi riuscito
    'Adobe.Acrobat.Reader.64-bit' = @(-1978334967)      # riavvio richiesto
    'Microsoft.VCRedist.2015+.x86' = @(1603)            # errore dell'installer
}
$wa = 0; $items = New-FMItems @{}; for ($i = 0; $i -lt $items.Count; $i++) { if ($items[$i].Key -eq 'whatsapp') { $wa = $i + 1 } }
foreach ($a in @('2', "$wa", 'A', 'I', 'S')) { $script:answers.Add($a) }
Invoke-FMAllestimento
if ($env:FM_TEST_VERBOSE) { $script:out | ForEach-Object { [Console]::WriteLine($_) }; $script:calls | ForEach-Object { [Console]::WriteLine('CALL ' + $_) } }
$res = @($script:FMResults)
$names = @($res | ForEach-Object { $_.Name })
Assert ($res.Count -eq 9) "esiti: $($res.Count) ($($names -join '; '))"
Assert (-not ($names -contains 'Google Chrome')) 'Chrome gia presente non riselezionato'
Assert (($res | Where-Object Name -eq '7-Zip').Outcome -eq 'Installato') '7-Zip installato'
Assert (($res | Where-Object Name -eq 'VLC media player').Outcome -eq 'Installato') 'VLC dopo nuovo tentativo'
Assert ($script:slept -eq 30) 'attesa prima del nuovo tentativo'
$ar = $res | Where-Object Name -eq 'Adobe Acrobat Reader (64 bit)'; Assert ($ar.Outcome -eq 'Installato' -and $ar.Reboot) 'Acrobat con riavvio'
Assert (($res | Where-Object Name -eq 'Visual C++ 2015 e successivi (32 bit)').Outcome -eq 'Errore') 'VC++ x86 errore'
Assert (@($FMApps | Where-Object { $_.Key -eq 'anydesk' -or $_.Key -eq 'discord' }).Count -eq 0) 'AnyDesk e Discord esclusi'
Assert (($res | Where-Object Name -eq 'WhatsApp').Outcome -eq 'Installato') 'WhatsApp installato'
$up = $res | Where-Object Name -eq 'Aggiornamento programmi presenti'; Assert ($up.Outcome -eq 'Aggiornato' -and $up.Note -eq 'tutto gia aggiornato') 'upgrade senza novita'
$waCall = @($script:calls | Where-Object { $_ -like 'install --id 9NKSQGP7F2NH*' })
Assert ($waCall.Count -eq 1 -and $waCall[0] -like '*--source msstore*') 'WhatsApp da msstore'
$inst = @($script:calls | Where-Object { $_ -like 'install *' })
Assert (@($inst | Where-Object { $_ -notlike '*--exact*' -or $_ -notlike '*--silent*' -or $_ -notlike '*--disable-interactivity*' -or $_ -notlike '*--accept-package-agreements*' }).Count -eq 0) 'argomenti di installazione completi'
Assert (@($script:calls | Where-Object { $_ -like 'source update*' }).Count -eq 1) 'catalogo aggiornato'
Assert (@($script:calls | Where-Object { $_ -like 'upgrade --all*' }).Count -eq 1) 'upgrade eseguito'
Assert (@($script:out | Where-Object { $_ -like 'WARN *riavvio*' }).Count -eq 1) 'avviso riavvio'
Assert (@(Get-ChildItem -LiteralPath $env:TEMP -Filter 'fm-allestimento-*.json' -ErrorAction SilentlyContinue).Count -eq 0) 'file di export rimosso'

# --- Comando non valido (G non esiste piu), conferma negata, poi Q: nessuna installazione
Reset-World
foreach ($a in @('2', 'G', 'I', 'N', 'Q')) { $script:answers.Add($a) }
Invoke-FMAllestimento
Assert (@($script:calls | Where-Object { $_ -like 'install *' }).Count -eq 0) 'annullato: nessuna installazione'
Assert ($null -eq $script:FMResults) 'annullato: nessun esito'

# --- Scelte non valide e conferma rifiutata
Reset-World
foreach ($a in @('2', '99', 'xyz', 'N', 'I', 'Q')) { $script:answers.Add($a) }
Invoke-FMAllestimento
Assert (@($script:out | Where-Object { $_ -eq 'Scelta non valida.' }).Count -eq 2) 'scelte non valide segnalate'
Assert (@($script:out | Where-Object { $_ -eq 'Nessun programma selezionato.' }).Count -eq 1) 'nessuna selezione'

# --- winget assente: tentativo di registrazione, poi Store su richiesta
Reset-World
$script:wingetPath = $null
$env:LOCALAPPDATA = Join-Path $env:TEMP ('fm-none-' + [guid]::NewGuid().ToString('N'))
$env:ProgramFiles = $env:LOCALAPPDATA
$script:answers.Add('2'); $script:answers.Add('S')
Invoke-FMAllestimento
Assert ($script:registered -eq 1) 'registrazione App Installer tentata'
Assert ($script:opened -contains $FMAppInstallerStore) 'pagina Store aperta'
Assert ($script:calls.Count -eq 0) 'nessun comando winget senza winget'

# --- Offline
Reset-World
$script:online = $false; $script:answers.Add('2')
Invoke-FMAllestimento
Assert (@($script:out | Where-Object { $_ -like 'WARN *Internet*' }).Count -eq 1) 'offline segnalato'
Assert ($script:calls.Count -eq 0) 'offline: nessun comando'

# --- Automatico: un tasto, nessun'altra domanda, errori riprovati
Reset-World
$script:codes = @{ 'VideoLAN.VLC' = @(-1978335224, 0); '7zip.7zip' = @(1603, 1603); 'Microsoft.VCRedist.2015+.x86' = @(-1978334961, 0) }
foreach ($a in @('x', '', '1')) { $script:answers.Add($a) }
Invoke-FMAllestimento
$res = @($script:FMResults)
Assert ($res.Count -eq 8 -and $script:answers.Count -eq 0) "automatico: otto programmi, una domanda ($($res.Count))"
Assert (($res | Where-Object Name -eq 'Google Chrome').Outcome -eq 'Gia presente') 'automatico: Chrome presente riportato'
Assert (($res | Where-Object Name -eq 'VLC media player').Outcome -eq 'Installato') 'automatico: rete caduta, riprovato'
Assert (@($script:calls | Where-Object { $_ -like 'install --id 7zip.7zip *' }).Count -eq 2 -and ($res | Where-Object Name -eq '7-Zip').Outcome -eq 'Errore') 'automatico: secondo tentativo, poi errore'
Assert (@($script:calls | Where-Object { $_ -like 'install --id Microsoft.VCRedist.2015+.x86 *' }).Count -eq 1) 'bloccato dai criteri: inutile riprovare'
Assert ($script:run.Status -eq 'finito' -and $script:html -match 'Da installare a mano' -and $script:html -match '6 su 8') 'report con errori'
Assert (@($script:calls | Where-Object { $_ -like 'upgrade*' }).Count -eq 0) 'automatico: non aggiorna altri programmi'

# --- Automatico: installazione bloccata e McAfee comparso
Reset-World; $script:hang = @('TheDocumentFoundation.LibreOffice'); $script:mcAfter = @('McAfee Security Scan Plus'); $script:answers.Add('1')
Invoke-FMAllestimento
$lo = $script:FMResults | Where-Object Name -eq 'LibreOffice'
Assert ($lo.Outcome -eq 'Errore' -and $lo.Note -match '45 minuti' -and $script:killed -eq 1) 'installazione bloccata: interrotta una volta e avanti'
Assert ($script:html -match 'McAfee Security Scan Plus' -and @($script:out | Where-Object { $_ -like 'WARN *McAfee*' }).Count -eq 1) 'McAfee comparso: segnalato'

# --- Adobe Express: vietato prima di Acrobat, tolto se compare comunque; Photoshop Express e altre app non si toccano
Reset-World; $script:answers.Add('1')
$script:store = @(@('AdobeInc.AdobeExpressPhotos', 'CN=Adobe Inc.'), @('AdobeSystemsIncorporated.AdobePhotoshopExpress', 'CN=Adobe'), @('Altro.ExpressVPN', 'CN=Altro')) | ForEach-Object { [pscustomobject]@{ Name = $_[0]; PackageFullName = "$($_[0])_1"; Publisher = $_[1] } }
Invoke-FMAllestimento; $o = $script:order
Assert ($o.IndexOf('blocco Adobe') -ge 0 -and $o.IndexOf('blocco Adobe') -lt $o.IndexOf('installo Adobe.Acrobat.Reader.64-bit')) 'Adobe Express vietato prima di installare Acrobat'
Assert (@($o -like 'tolto *').Count -eq 1 -and $o.Contains('tolto AdobeInc.AdobeExpressPhotos_1') -and -not $script:run.Adobe.Count) 'Adobe Express tolto, le altre app no'
Assert ($o[1] -eq 'MSI senza ripristino' -and $o[$o.Count - 1] -eq 'criterio rimesso') 'nessun punto di ripristino degli installer'
Reset-World; $script:answers.Add('1'); $script:stuck = $true; $script:store = @([pscustomobject]@{ Name = 'AdobeInc.AdobeExpressPhotos'; PackageFullName = 'x'; Publisher = 'Adobe' })
Invoke-FMAllestimento; Assert ($script:html -match 'da togliere a mano.*AdobeExpressPhotos') 'Adobe Express resistente: segnalato'
Reset-World; foreach ($a in @('2', 'N', '2', 'I', 'S')) { $script:answers.Add($a) }; $script:store = @([pscustomobject]@{ Name = 'AdobeInc.AdobeExpressPhotos'; PackageFullName = 'x'; Publisher = 'Adobe' })
Invoke-FMAllestimento; Assert (-not $script:order.Contains('blocco Adobe') -and $script:store.Count -eq 1) 'senza Acrobat: Adobe non si tocca'

# --- Automatico: catalogo guasto riparato
Reset-World; foreach ($c in -1978335217, -1978335217) { $script:searchCodes.Add($c) }; $script:answers.Add('1')
Invoke-FMAllestimento
Assert (@($script:calls | Where-Object { $_ -like 'source reset --force*' }).Count -eq 1 -and $script:appx -contains $FMSourceUrl) 'catalogo guasto: ripristino e reinstallazione'
Assert ($script:run.Status -eq 'finito' -and @($script:run.Results | Where-Object Outcome -eq 'Errore').Count -eq 0) 'catalogo riparato: tutto installato'

# --- Automatico: winget assente ma scaricabile
Reset-World; Reset-Direct; $script:wingetPath = $null; $script:bundleOk = $true; $script:answers.Add('1')
Invoke-FMAllestimento
Assert ($script:downloads -contains $FMAppInstallerUrl -and $script:signers -contains 'Microsoft Corporation' -and $script:run.Status -eq 'finito') 'App Installer scaricato e verificato'
Reset-World; Reset-Direct; $script:wingetPath = $null; $script:bundleOk = $true; $script:signatureOk = $false; $script:answers.Add('1')
Invoke-FMAllestimento
Assert ($script:appx.Count -eq 0 -and $script:run.Status -match 'winget' -and $script:html -match 'Non eseguito') 'App Installer con firma non valida: scartato, nessuna domanda'

# Windows 10 appena installato: mancano i componenti, scaricati e verificati solo quelli del processore giusto
function Expand-Archive { param($LiteralPath, $DestinationPath) foreach ($a in 'x64', 'arm64') { [void][IO.Directory]::CreateDirectory("$DestinationPath/$a"); [IO.File]::WriteAllText("$DestinationPath/$a/VCLibs_$a.appx", 'x'); [IO.File]::WriteAllText("$DestinationPath/$a/leggimi.txt", 'x') } }
Reset-World; Reset-Direct; $script:wingetPath = $null; $script:bundleOk = $true; $script:needDeps = $true; $script:answers.Add('1')
$oldArch = $env:PROCESSOR_ARCHITECTURE; $env:PROCESSOR_ARCHITECTURE = 'AMD64'; Invoke-FMAllestimento; $env:PROCESSOR_ARCHITECTURE = $oldArch
Assert ($script:run.Status -eq 'finito' -and $script:downloads -contains $FMAppInstallerDeps -and $script:deps.Count -eq 1 -and $script:deps[0] -match 'VCLibs_x64\.appx$') "Windows 10 pulito: componenti aggiunti ($($script:deps -join ','))"
Assert (@(Get-ChildItem -LiteralPath $env:TEMP -Directory -Filter 'fm-allestimento-*' -ErrorAction SilentlyContinue).Count -eq 0) 'cartella temporanea rimossa'
# winget di fabbrica troppo vecchio: aggiornato prima di cominciare; se non riesce si prova comunque con quello che c'e'
Reset-World; Reset-Direct; $script:oldWinget = $true; $script:bundleOk = $true; $script:answers.Add('1'); Invoke-FMAllestimento
Assert ($script:downloads -contains $FMAppInstallerUrl -and $script:wingetPath -eq 'w.exe' -and $script:run.Status -eq 'finito') 'winget vecchio aggiornato'
Reset-World; Reset-Direct; $script:oldWinget = $true; $script:signatureOk = $false; $script:answers.Add('1'); Invoke-FMAllestimento
Assert ($script:run.Status -eq 'finito' -and $script:appx.Count -eq 0) 'winget vecchio non aggiornabile: si va avanti'

# --- Automatico: offline, aspetta e poi lo scrive nel report
Reset-World; Reset-Direct; $script:online = $false; $script:answers.Add('1')
Invoke-FMAllestimento
Assert ($script:slept -eq 600 -and $script:run.Status -match 'Internet' -and $script:calls.Count -eq 0) 'offline: attesa di 10 minuti e report'
Reset-World; $script:answers.Add('q'); Invoke-FMAllestimento
Assert ($script:calls.Count -eq 0 -and $script:reports -eq 0) 'q: niente'

if ($env:FM_TEST_VERBOSE) { $script:out | ForEach-Object { [Console]::WriteLine($_) } }
[Console]::WriteLine("Test Allestimento superati: $script:pass, falliti: $script:fail")
if ($script:fail) { exit 1 }
