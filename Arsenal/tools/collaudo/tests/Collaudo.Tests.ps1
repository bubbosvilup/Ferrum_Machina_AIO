# Test del Collaudo rapido (eseguibili anche con pwsh su Linux). Il carico e' vero ma breve; i controlli di Windows sono simulati.
# Uso: pwsh -NoProfile -File tools/collaudo/tests/Collaudo.Tests.ps1
param([string]$Package = (Join-Path $PSScriptRoot '..\..\..\Windows\Diagnostica\FM_Collaudo_Rapido.fmp'))
$ErrorActionPreference = 'Stop'
$pkg = Get-Content -Raw -LiteralPath $Package | ConvertFrom-Json
$cmd = $pkg.commands[0].command
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($cmd, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "Errori di sintassi: $($errors[0])" }
foreach ($s in $ast.EndBlock.Statements) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; [Console]::WriteLine("FALLITO: $Msg") } }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('fmcol_' + [guid]::NewGuid().ToString('N')); [void][IO.Directory]::CreateDirectory($tmp)
$env:SystemDrive = 'C:'; $env:COMPUTERNAME = 'PC-<X>'

# 0. Pacchetto: sola lettura
Assert ($pkg.commands[0].requires_admin -and -not $pkg.commands[0].risk -and $cmd.TrimEnd().EndsWith('Invoke-FMCollaudo')) 'metadati e avvio'
Assert ($cmd -notmatch 'Read-Host|ReadKey|Set-ItemProperty|New-ItemProperty|Remove-Item|Set-Service|Start-Process') 'nessuna domanda, nessuna modifica'

# 1. Carico vero
Add-Type -TypeDefinition $FMSource
$z = { New-Object 'double[]' 2304 }
$k1 = [FMCollaudo.Load]::Kernel((& $z), (& $z), (& $z)); $k2 = [FMCollaudo.Load]::Kernel((& $z), (& $z), (& $z))
Assert ($k1 -eq $k2) 'calcolo ripetibile'
$w = [Diagnostics.Stopwatch]::StartNew(); [FMCollaudo.Load]::StartCpu(2, 2); Start-Sleep -Milliseconds 500
Assert ([FMCollaudo.Load]::Running) 'CPU al lavoro'
Start-Sleep -Milliseconds 2500
Assert (-not [FMCollaudo.Load]::Running) 'CPU: si ferma da sola alla scadenza, anche senza controllo'
Assert ([FMCollaudo.Load]::Ops -gt 10 -and [FMCollaudo.Load]::Errors -eq 0) "CPU: $([FMCollaudo.Load]::Ops) calcoli, $([FMCollaudo.Load]::Errors) errori"
[FMCollaudo.Load]::StartCpu(2, 60); Start-Sleep -Milliseconds 300; $w.Restart(); [FMCollaudo.Load]::Stop()
Assert (-not [FMCollaudo.Load]::Running -and $w.Elapsed.TotalSeconds -lt 3) 'CPU: arresto immediato'
[FMCollaudo.Load]::StartRam(4, 16, 2, 2); while ([FMCollaudo.Load]::Running -and $w.Elapsed.TotalSeconds -lt 30) { Start-Sleep -Milliseconds 100 }
Assert ([FMCollaudo.Load]::Bytes -eq 64MB -and [FMCollaudo.Load]::Passes -ge 1 -and [FMCollaudo.Load]::Errors -eq 0) "RAM: $([FMCollaudo.Load]::Passes) passaggi"
[FMCollaudo.Load]::StartRam(4, 16, 2, 0); while ([FMCollaudo.Load]::Running) { Start-Sleep -Milliseconds 50 }
Assert ([FMCollaudo.Load]::Passes -le 1 -and [FMCollaudo.Load]::Errors -eq 0) 'RAM: scadenza immediata'
# Errori provocati: stesso codice, con un guasto inserito tra scrittura e rilettura o nel calcolo.
$bad = $FMSource.Replace('namespace FMCollaudo', 'namespace FMGuasto').Replace('ulong[] m = mem[b]; long bad = 0;', 'ulong[] m = mem[b]; long bad = 0; if (b == 1 && p == 0) m[12345] ^= 4;').Replace('return h;', 'return h + (Interlocked.Increment(ref tick) % 50 == 0 ? 1 : 0);').Replace('static long limit;', 'static long limit; static long tick;')
Assert ($bad.Contains('^= 4') -and $bad.Contains('static long tick')) 'guasti inseriti'
Add-Type -TypeDefinition $bad
[FMGuasto.Load]::StartRam(4, 16, 2, 1); while ([FMGuasto.Load]::Running) { Start-Sleep -Milliseconds 50 }
Assert ([FMGuasto.Load]::Errors -eq 1) "RAM: un bit sbagliato viene trovato ($([FMGuasto.Load]::Errors))"
[FMGuasto.Load]::StartCpu(2, 1); while ([FMGuasto.Load]::Running) { Start-Sleep -Milliseconds 50 }
Assert ([FMGuasto.Load]::Errors -gt 0) 'CPU: calcolo sbagliato trovato'

Write-FMFile "$tmp/r.html" 'più lungo di prima'; Write-FMFile "$tmp/r.html" 'è corto'
$raw = [IO.File]::ReadAllBytes("$tmp/r.html")
Assert ($raw[0] -eq 0xEF -and [IO.File]::ReadAllText("$tmp/r.html") -ceq 'è corto') 'report riscritto per intero, UTF-8 con BOM'

# 2. Giudizi
$flat = [double[]](1..36 | ForEach-Object { 100 }); $slow = [double[]](@(100) * 6 + @(40) * 30); $boost = [double[]](@(100) * 6 + @(65) * 30)
Assert ((Get-FMCpuResult $flat 0 40 80 $false).Status -eq 'ok') 'CPU stabile'
Assert ((Get-FMCpuResult $flat 0 40 80 $false).Value -match '80 °C') 'temperatura mostrata se varia'
Assert ((Get-FMCpuResult $flat 0 28 28 $false).Value -match 'non disponibile') 'temperatura fissa scartata'
Assert ((Get-FMCpuResult $flat 0 40 100 $false).Status -eq 'warn') 'CPU rovente'
Assert ((Get-FMCpuResult $boost 0 40 80 $false).Status -eq 'ok') 'calo del turbo normale'
Assert ((Get-FMCpuResult $slow 0 40 80 $false).Status -eq 'warn' -and (Get-FMCpuResult $slow 0 0 0 $true).Advice -match 'batteria') 'CPU che crolla'
Assert ((Get-FMCpuResult $flat 1 0 0 $false).Status -eq 'crit' -and (Get-FMCpuResult @() 0 0 0 $false).Status -eq 'warn') 'CPU: errori e prova breve'
Assert ((Get-FMRamBlocks 10GB) -eq 96 -and (Get-FMRamBlocks 200GB) -eq 256 -and (Get-FMRamBlocks 100MB) -eq 0) 'quota di memoria'
Assert ((Get-FMRamResult 6GB 3 0).Status -eq 'ok' -and (Get-FMRamResult 6GB 3 1).Status -eq 'crit' -and (Get-FMRamResult 6GB 0 0).Status -eq 'warn') 'esiti memoria'

# 3. Controlli su dati finti
$script:cim = @{}
function Get-FMCim([string]$Class) { if ($script:cim[$Class] -is [string]) { throw $script:cim[$Class] }; return @($script:cim[$Class] | Where-Object { $_ }) }
function O([hashtable]$H) { return [pscustomobject]$H }
$run = O @{ SystemDisk = '0'; Started = (Get-Date); OnBattery = $false }
function Get-PhysicalDisk { return $script:disks }
function Get-StorageReliabilityCounter { param($PhysicalDisk) if ($script:rel) { return $script:rel }; throw 'no' }
$good = O @{ DeviceId = '0'; FriendlyName = 'SSD A '; BusType = 'NVMe'; HealthStatus = 'Healthy' }
$script:disks = @($good, (O @{ DeviceId = '1'; FriendlyName = 'Chiavetta'; BusType = 'USB'; HealthStatus = 'Unhealthy' }))
$script:rel = O @{ Temperature = 41; Wear = 3; ReadErrorsUncorrected = 0 }
$d = @(Test-FMDisk $run); Assert ($d.Count -eq 1 -and $d[0].Status -eq 'ok' -and $d[0].Value -match 'salute buona') 'disco sano, chiavetta ignorata'
$script:rel = $null; Assert (@(Test-FMDisk $run)[0].Status -eq 'ok') 'contatori assenti'
$script:rel = O @{ Temperature = 0; Wear = 95; ReadErrorsUncorrected = 4 }; Assert (@(Test-FMDisk $run)[0].Status -eq 'warn') 'SSD usurato'
$script:disks = @(O @{ DeviceId = '0'; FriendlyName = 'X'; BusType = 'SATA'; HealthStatus = 'Unhealthy' }); Assert (@(Test-FMDisk $run)[0].Status -eq 'crit') 'disco guasto'
$script:cim['MSStorageDriver_FailurePredictStatus'] = @(O @{ PredictFailure = $true }); Assert (@(Test-FMDisk $run).Count -eq 2) 'allarme SMART'
Assert ((Test-FMDevices $run).Status -eq 'ok') 'driver a posto'
$script:cim['Win32_PnPEntity'] = @((O @{ Name = 'Spento'; ConfigManagerErrorCode = 22 }), (O @{ Name = ''; DeviceID = 'PCI\X'; ConfigManagerErrorCode = 28 }))
$x = Test-FMDevices $run; Assert ($x.Status -eq 'warn' -and $x.Value -eq 'PCI\X (driver mancante)') "driver mancante: $($x.Value)"
$rome = [TimeZoneInfo]::Local.Id
function Get-FMWebDate { return [datetime]::UtcNow.AddMinutes($script:drift) }
$script:drift = 0; $x = Test-FMClock $run; Assert ($(if ($rome -eq 'W. Europe Standard Time') { $x.Status -eq 'ok' } else { $x.Status -eq 'warn' -and $x.Value -match 'Fuso' })) 'fuso orario'
$clock = [scriptblock]::Create(${function:Test-FMClock}.ToString().Replace("'W. Europe Standard Time'", '$zone.Id'))
Assert ((& $clock $run).Status -eq 'ok') 'ora corretta'; $script:drift = 90; Assert ((& $clock $run).Value -match 'sbagliato di (89|90) minuti') 'ora sbagliata'; $script:drift = 0
foreach ($c in @(@(1, 1, 'ok', 'Attiva'), @(0, 1, 'ok', 'Pronta'), @(0, 0, 'ok', 'Non attiva'))) { $script:cim['Win32_EncryptableVolume'] = @(O @{ ProtectionStatus = $c[0]; ConversionStatus = $c[1] }); $x = Test-FMEncryption $run; Assert ($x.Status -eq $c[2] -and $x.Value -match "^$($c[3])") "cifratura: $($c[3])" }
$script:cim['Win32_EncryptableVolume'] = @(O @{ ProtectionStatus = 1; ConversionStatus = 1 }); $h = Get-FMReportHtml (O @{ Computer = 'P'; Model = 'M'; Started = (Get-Date); Phase = ''; Done = $true; Items = @(Test-FMEncryption $run) })
Assert ($h.Contains('SUPERATO') -and -not $h.Contains('DA CONTROLLARE') -and $h -match '<h2>Consigli</h2><ul><li>Cifratura.*chiave di ripristino.*</li></ul>') 'disco cifrato: consiglio, non un difetto'
$script:cim['Win32_EncryptableVolume'] = @(); Assert ((Test-FMEncryption $run).Status -eq 'ok') 'cifratura non disponibile'
$script:cim['SoftwareLicensingProduct'] = @(O @{ LicenseStatus = 5 }); Assert ((Test-FMActivation $run).Status -eq 'crit') 'non attivato'
$script:cim['SoftwareLicensingProduct'] = @(O @{ LicenseStatus = 1 }); Assert ((Test-FMActivation $run).Status -eq 'ok') 'attivato'
Assert ((Test-FMAntivirus $run).Status -eq 'crit') 'nessun antivirus'
$script:cim['AntiVirusProduct'] = @((O @{ displayName = 'Defender'; productState = 397568 }), (O @{ displayName = 'McAfee'; productState = 262144 })); $x = Test-FMAntivirus $run
Assert ($x.Status -eq 'ok' -and $x.Value -match '^Defender') "antivirus attivo: $($x.Value)"
$script:cim['AntiVirusProduct'] = @(O @{ displayName = 'Defender'; productState = 397584 }); Assert ((Test-FMAntivirus $run).Status -eq 'warn') 'definizioni vecchie'
function Start-Sleep { }
function Get-FMWebText { if ($script:web -eq '!') { throw 'rete' }; return $script:web }
$script:web = 'Microsoft Connect Test'; Assert ((Test-FMInternet $run).Status -eq 'ok') 'Internet'
$script:web = '<html>login'; Assert ((Test-FMInternet $run).Value -match 'accesso') 'rete con accesso'
$script:web = '!'; Assert ((Test-FMInternet $run).Value -eq 'Non raggiungibile') 'senza rete'

# 4. Eventi
function Ev([string]$P, [int]$Id, [string]$Bug = '') { $e = O @{ ProviderName = $P; Id = $Id; X = "<Event><EventData><Data Name='BugcheckCode'>$Bug</Data></EventData></Event>" }; $e | Add-Member ScriptMethod ToXml { return $this.X }; return $e }
function Get-FMSystemEvents { return $script:ev }
$script:ev = @(); Assert ((Test-FMHistory $run).Status -eq 'ok' -and (Test-FMAfter $run).Status -eq 'ok') 'nessun evento'
$script:ev = @((Ev 'Microsoft-Windows-Kernel-Power' 41 '0'), (Ev 'Microsoft-Windows-Kernel-Power' 41 '292'), (Ev 'Altro' 41)); $x = Test-FMHistory $run
Assert ($x.Status -eq 'warn' -and $x.Value -match '1 schermate blu, 1 spegnimenti') "arresti: $($x.Value)"
$script:ev = @(Ev 'Microsoft-Windows-WHEA-Logger' 17); Assert ((Test-FMHistory $run).Status -eq 'ok' -and (Test-FMAfter $run).Status -eq 'warn') 'errore corretto'
$script:ev = @(Ev 'Microsoft-Windows-WHEA-Logger' 18); Assert ((Test-FMHistory $run).Status -eq 'crit' -and (Test-FMAfter $run).Status -eq 'crit') 'errore fatale'
$script:ev = @(Ev 'disk' 7); Assert ((Test-FMAfter $run).Status -eq 'crit') 'errore disco durante la prova'

# 5. Sessione completa, con carico vero accorciato
$FMCpuSeconds = 2; $FMRamSeconds = 1
Remove-Item function:Start-Sleep
$script:screen = ''
function Write-Host { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) $script:screen += "$($Rest[0])`n" }
function Set-FMAwake([bool]$On) { $script:awake = $On }
function Set-FMConsole([int64]$Mode) { $script:con += "$Mode;"; if ($Mode -lt 0) { return [int64]487 }; return [int64]-1 }
function Get-FMRamBlocks { return 4 }
$script:saves = New-Object 'System.Collections.Generic.List[string]'
function Save-FMReport([object]$Run) { $script:saves.Add((Get-FMReportHtml $Run)); return 'C:\report.html' }
$script:ev = @(); $script:web = 'Microsoft Connect Test'; $script:disks = @($good); $script:rel = $null
$script:cim = @{ Win32_ComputerSystem = @(O @{ Manufacturer = 'HP'; Model = 'A&B' }); Win32_OperatingSystem = @(O @{ FreePhysicalMemory = 4000000 }); SoftwareLicensingProduct = @(O @{ LicenseStatus = 1 }); AntiVirusProduct = @(O @{ displayName = 'Defender'; productState = 397568 }) }
$script:con = ''; Start-FMSession
$last = $script:saves[$script:saves.Count - 1]
Assert ($script:saves.Count -eq 12 -and $script:con -eq '-1;487;' -and $script:awake -eq $false) 'report prima di ogni prova, console e sospensione ripristinate'
Assert ($script:saves[8].Contains('ferma a: processore sotto sforzo')) 'interruzione: il report dice a che punto era'
Assert ($last.Contains('PC-&lt;X&gt;') -and $last.Contains('A&amp;B') -and -not $last.Contains('ferma a')) 'report finale protetto'
Assert ($script:screen.Contains('[11/11]') -and $last.Contains('Memoria sotto sforzo') -and $last.Contains('Processore sotto sforzo')) 'tutte le prove'
$script:cim['AntiVirusProduct'] = 'accesso negato'; $script:saves.Clear(); Start-FMSession
Assert ($script:saves[11].Contains('Controllo non riuscito: accesso negato') -and $script:saves[11].Contains('DA CONTROLLARE')) 'un controllo rotto non ferma il resto'
$r = O @{ Done = $true; Phase = ''; Items = @(O @{ Status = 'ok' }) }
Assert ((Get-FMVerdict $r).Css -eq 'ok') 'superato'; $r.Items = @((O @{ Status = 'warn' }), (O @{ Status = 'crit' })); Assert ((Get-FMVerdict $r).Css -eq 'fail') 'non superato'
Remove-Item -LiteralPath $tmp -Recurse -Force
[Console]::WriteLine("Test Collaudo superati: $($script:pass), falliti: $($script:fail)")
if ($script:fail) { exit 1 }
