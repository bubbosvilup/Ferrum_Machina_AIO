# Test del motore Controllo avvio (eseguibili anche con pwsh su Linux): nessuna modifica reale al sistema.
# Uso: pwsh -NoProfile -File tools/avvio/tests/Avvio.Tests.ps1 [Windows/Ottimizzazione/FM_Controllo_Avvio.fmp]
param([string]$Package = (Join-Path $PSScriptRoot '..\..\..\Windows\Ottimizzazione\FM_Controllo_Avvio.fmp'))
$ErrorActionPreference = 'Stop'
$pkg = Get-Content -Raw -LiteralPath $Package | ConvertFrom-Json
$cmd = $pkg.commands[0].command
$tokens = $null; $errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseInput($cmd, [ref]$tokens, [ref]$errors)
if ($errors.Count) { throw "Errori di sintassi: $($errors[0])" }
# Carica variabili e funzioni senza eseguire Invoke-FMAvvio.
foreach ($s in $ast.EndBlock.Statements) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst] -or $s -is [System.Management.Automation.Language.FunctionDefinitionAst]) { . ([scriptblock]::Create($s.Extent.Text)) }
}
if (-not $env:windir) { $env:windir = 'C:\Windows' }
$script:fail = 0; $script:pass = 0
function Assert([bool]$Cond, [string]$Msg) { if ($Cond) { $script:pass++ } else { $script:fail++; [Console]::WriteLine("FALLITO: $Msg") } }

# 0. Pacchetto FMP
$c0 = $pkg.commands[0]
Assert ($pkg.format -eq 'ferrum-machina-package' -and $pkg.schema -eq 1) 'formato pacchetto'
Assert ($c0.id -eq 'fm-win-startup-check' -and $c0.category -eq 'optimization') 'id e categoria'
Assert ($c0.requires_admin -eq $true -and $c0.risk -eq $true -and $c0.requires_internet -eq $false) 'admin, rischio, internet'
Assert (-not $cmd.Contains('{{')) 'nessun segnaposto FM nel comando'
Assert ($cmd.TrimEnd().EndsWith('Invoke-FMAvvio')) 'il comando termina con l''avvio della sessione'

# 1. Database incorporato
$db = ConvertFrom-FMEmbedded $FMEmbeddedDb | ConvertFrom-Json
Assert ($null -eq (Test-FMDatabase $db)) "DB incorporato valido: $(Test-FMDatabase $db)"
Assert (@($db.entries).Count -ge 200) 'DB incorporato popolato'
Assert (@($db.entries | Where-Object safe).Count -ge 80) 'molte voci da spegnere'
Assert (@($db.entries | Where-Object { $_.category -eq 'security' -and $_.safe }).Count -eq 0) 'nessuna voce di sicurezza da spegnere'

# 2. Validazione negativa
function Mut([scriptblock]$Change) { $c = ConvertFrom-FMEmbedded $FMEmbeddedDb | ConvertFrom-Json; & $Change $c; return (Test-FMDatabase $c) }
Assert ([bool](Mut { param($c) $c.schema = 2 })) 'schema 2 rifiutato'
Assert ([bool](Mut { param($c) $c.format = 'ferrum-machina-bloatdb' })) 'format di BloatDB rifiutato'
Assert ([bool](Mut { param($c) $c.entries[1].id = $c.entries[0].id })) 'id duplicato rifiutato'
Assert ([bool](Mut { param($c) $s = $c.entries | Where-Object category -eq 'security' | Select-Object -First 1; $s.safe = $true })) 'sicurezza da spegnere rifiutata'
Assert ([bool](Mut { param($c) $k = $c.entries | Where-Object { -not $_.safe } | Select-Object -First 1; $k.warning = '' })) 'voce da lasciare senza avviso rifiutata'
Assert ([bool](Mut { param($c) $c.entries[0].match.exe_names = @('rundll32.exe') })) 'launcher come identita'' rifiutato'
Assert ([bool](Mut { param($c) $c.entries[0].match.exe_names = @('Update.exe'); $c.entries[0].match.path_hints = @() })) 'eseguibile generico senza cartella rifiutato'
Assert ([bool](Mut { param($c) $c.entries[0].match.entry_names = @('Spot*') })) 'jolly rifiutato'
Assert ([bool](Mut { param($c) $c.entries[0].sources = @('http://example.com') })) 'fonte non HTTPS rifiutata'
Assert ([bool](Mut { param($c) $c.entries[0] | Add-Member -NotePropertyName extra -NotePropertyValue 1 })) 'campo extra rifiutato'
Assert ([bool](Mut { param($c) $c.entries[0].safe = 'true' })) 'safe stringa rifiutato'
Assert ([bool](Mut { param($c) $c.entries[0].category = 'altro' })) 'categoria sconosciuta rifiutata'

# 3. Lettura dei comandi
Assert ((Get-FMExeFromCommand '"C:\Program Files\Spotify\Spotify.exe" --autostart --minimized') -eq 'C:\Program Files\Spotify\Spotify.exe') 'comando tra virgolette'
Assert ((Get-FMExeFromCommand 'C:\Program Files\Steam\steam.exe -silent') -eq 'C:\Program Files\Steam\steam.exe') 'comando con spazi senza virgolette'
Assert ((Get-FMExeFromCommand 'C:\Windows\system32\SecurityHealthSystray.exe') -eq 'C:\Windows\system32\SecurityHealthSystray.exe') 'comando semplice'
Assert ((Get-FMExeFromCommand 'rundll32.exe C:\x\y.dll,Start') -eq 'rundll32.exe') 'launcher'
Assert ((Get-FMExeFromCommand '') -eq '') 'comando vuoto'
Assert ((Get-FMFileName 'C:\a\b\Discord\Update.exe') -eq 'Update.exe') 'nome file'

# 4. StartupApproved
Assert (Test-FMApprovedEnabled $null) 'valore assente = acceso'
Assert (Test-FMApprovedEnabled ([byte[]](2,0,0,0,0,0,0,0,0,0,0,0))) '02 = acceso'
Assert (Test-FMApprovedEnabled ([byte[]](6,0,0,0,0,0,0,0,0,0,0,0))) '06 = acceso'
Assert (-not (Test-FMApprovedEnabled ([byte[]](3,0,0,0,1,2,3,4,5,6,7,8)))) '03 = spento'
$off = New-FMApprovedBytes $false (Get-Date '2026-12-21T10:00:00Z')
Assert ($off.Length -eq 12 -and $off[0] -eq 3 -and -not (Test-FMApprovedEnabled $off)) 'byte di spegnimento'
Assert ([BitConverter]::ToInt64($off, 4) -eq (Get-Date '2026-12-21T10:00:00Z').ToFileTimeUtc()) 'data nel formato FILETIME'
$on = New-FMApprovedBytes $true (Get-Date)
Assert ($on.Length -eq 12 -and $on[0] -eq 2 -and (Test-FMApprovedEnabled $on)) 'byte di accensione'

# 5. Abbinamento al database
function It([string]$Kind, [string]$Name, [string]$Command, [string]$Appx = '', [bool]$Enabled = $true, [string]$Scope = 'Utente prova') {
    return (New-FMItem @{ Kind = $Kind; Scope = $Scope; Name = $Name; Command = $Command; ExePath = (Get-FMExeFromCommand $Command); AppxName = $Appx; Enabled = $Enabled
            ApprovedKey = 'K'; ApprovedName = $Name; TaskPath = '\'; TaskName = $Name; StateKey = 'S' })
}
$run = 'Registro'; $task = 'Attivita'' pianificata'; $store = 'App dello Store'
$cases = @(
    @((It $run 'Spotify' '"C:\Users\p\AppData\Roaming\Spotify\Spotify.exe" --autostart'), 'media.spotify', 'safe'),
    @((It $run 'Discord' 'C:\Users\p\AppData\Local\Discord\Update.exe --processStart Discord.exe'), 'chat.discord', 'safe'),
    @((It $run 'MicrosoftEdgeAutoLaunch_0123ABCD' '"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe" --no-startup-window --win-session-start'), 'win.edge-autolaunch', 'safe'),
    @((It $run 'OneDrive' '"C:\Program Files\Microsoft OneDrive\OneDrive.exe" /background'), 'win.onedrive', 'keep'),
    @((It $run 'RtkAudUService' '"C:\Windows\System32\DriverStore\FileRepository\realtekservice.inf_amd64_x\RtkAudUService64.exe" -background'), 'hw.realtek-audio', 'keep'),
    @((It $task 'GoogleUpdateTaskMachineCore{11111111-2222-3333-4444-555555555555}' '"C:\Program Files (x86)\Google\Update\GoogleUpdate.exe" /c'), 'browser.google-update', 'keep'),
    @((It $task 'Adobe Acrobat Update Task' '"C:\Program Files (x86)\Common Files\Adobe\ARM\1.0\AdobeARM.exe"'), 'util.adobe-update', 'keep'),
    @((It $store 'SpotifyMusic (Spotify)' 'SpotifyAB.SpotifyMusic_zpdnekdrzrea0' 'SpotifyAB.SpotifyMusic'), 'media.spotify', 'safe'),
    @((It $store 'MSTeams (TeamsTfwStartupTask)' 'MSTeams_8wekyb3d8bbwe' 'MSTeams'), 'win.teams-new', 'safe'),
    @((It $run 'myHP' '"C:\Program Files\WindowsApps\AD2F1837.myHP_26.1.0.0_x64__v10z8vjag6ke6\myHP.exe"'), 'oem.hp.myhp', 'safe'),
    @((It $store 'ArmouryCrate (Startup)' 'B9ECED6F.ArmouryCrate_qmba6cd70vzyy' 'B9ECED6F.ArmouryCrate'), 'oem.asus.armourycrate', 'keep'),
    @((It $run 'AvastUI.exe' '"C:\Program Files\Avast Software\Avast\AvastUI.exe" /nogui'), 'sec.avast', 'keep'),
    @((It $run 'Steam' '"C:\Program Files (x86)\Steam\steam.exe" -silent'), 'game.steam', 'safe'),
    @((It $run 'SecurityHealth' '%windir%\system32\SecurityHealthSystray.exe'), 'win.securityhealth', 'keep'),
    # StartupDB 1.1.0: comandi reali (percorsi di log pubblici)
    @((It $run 'electron.app.Notion' '"C:\Users\p\AppData\Local\Programs\Notion\Notion.exe"'), 'util.notes', 'safe'),
    @((It $run 'electron.app.BlueStacks Services' '"C:\Users\p\AppData\Local\Programs\bluestacks-services\BlueStacksServices.exe" --hidden'), 'game.android-emulators', 'safe'),
    @((It $run 'Adobe CCXProcess' '"C:\Program Files (x86)\Adobe\Adobe Creative Cloud Experience\CCXProcess.exe"'), 'util.adobe-ccx', 'safe'),
    @((It $task 'NvTmRepOnLogon_{B2FE1952-0186-46C3-BAEC-A80AA35AC5B8}' '"C:\Program Files\NVIDIA Corporation\NvBackend\NvTmRep.exe" --logon'), 'game.nvidia-telemetry', 'safe'),
    @((It $run 'Logitech Download Assistant' 'C:\Windows\system32\rundll32.exe C:\Windows\System32\LogiLDA.dll,LogiFetch'), 'hw.logitech-download-assistant', 'safe'),
    @((It $task 'UEIPInvitation' '"C:\Program Files\Acer\User Experience Improvement Program Service\Framework\UEIPOOBECheck.exe"'), 'acer.ueip', 'safe'),
    @((It $run 'Cisco AnyConnect Secure Mobility Agent for Windows' '"C:\Program Files (x86)\Cisco\Cisco AnyConnect Secure Mobility Client\vpnui.exe" -minimized'), 'sec.corporate-vpn', 'keep'),
    @((It $run 'DisplayLinkTrayApp' '"C:\Program Files\DisplayLink Core Software\DisplayLinkTrayApp.exe"'), 'hw.displaylink', 'keep'),
    @((It $task 'MSI Task Host - LEDKeeper2_Host' '"C:\Program Files (x86)\MSI\One Dragon Center\Mystic_Light\LEDKeeper2.exe"'), 'msi.center-tasks', 'keep'),
    @((It $run 'Reflect UI' '"C:\Program Files\Macrium\Common\ReflectUI.exe"'), 'util.macrium-reflect', 'keep'),
    @((It $task 'AppleSoftwareUpdate' '"C:\Program Files (x86)\Apple Software Update\SoftwareUpdate.exe" -task'), 'media.apple-update', 'keep')
)
$items = @($cases | ForEach-Object { $_[0] })
$cand = @(Get-FMCandidates @($db.entries) $items)
foreach ($case in $cases) {
    $c = $cand | Where-Object { [object]::ReferenceEquals($_.Item, $case[0]) }
    $got = if ($c.Entry) { $c.Entry.id } else { '(nessuna)' }
    Assert ($got -eq $case[1]) "abbinamento $($case[0].Name): atteso $($case[1]), trovato $got"
    Assert ($c.Group -eq $case[2]) "gruppo $($case[0].Name): atteso $($case[2]), trovato $($c.Group)"
}
# Update.exe fuori dalla cartella di Discord non deve essere riconosciuto come Discord.
$foreign = It $run 'Qualcosa' 'C:\Users\p\AppData\Local\AltroProgramma\Update.exe --processStart x.exe'
$cf = @(Get-FMCandidates @($db.entries) @($foreign))[0]
Assert ($null -eq $cf.Entry -and $cf.Group -eq 'unknown' -and -not $cf.Selected) 'Update.exe sconosciuto: non classificato e non preselezionato'
# Eseguibili generici: riconosciuti soltanto nella cartella giusta.
foreach ($generic in @('C:\Altro\Monitor.exe', 'C:\Altro\browser.exe', 'C:\Altro\vpn.exe', 'C:\Altro\setup.exe', 'C:\Altro\Dashboard.exe')) {
    Assert ($null -eq (@(Get-FMCandidates @($db.entries) @((It $run 'Voce qualsiasi' $generic)))[0].Entry)) "eseguibile generico non riconosciuto: $generic"
}
# Regola del database: sicurezza e aggiornamenti mai tra le voci da spegnere.
Assert (@($db.entries | Where-Object { $_.safe -and ($_.category -eq 'security' -or $_.category -eq 'updater') }).Count -eq 0) 'sicurezza e aggiornamenti mai da spegnere'
# Il nome di una voce del registro vale solo per registro, cartella e attivita', non per le app dello Store.
$cs = @(Get-FMCandidates @($db.entries) @((It $store 'Steam' 'X_abc' 'X')))[0]
Assert ($null -eq $cs.Entry) 'nome di voce non usato per le app dello Store'
# Preselezione: solo sicuri e accesi; sicurezza e componenti di Windows bloccati.
foreach ($c in $cand) {
    if ($c.Group -eq 'safe') { Assert $c.Selected "preselezionato: $($c.Label)" } else { Assert (-not $c.Selected) "non preselezionato: $($c.Label)" }
}
Assert ([bool](($cand | Where-Object { $_.Entry.id -eq 'sec.avast' }).Locked)) 'antivirus bloccato'
Assert ([bool](($cand | Where-Object { $_.Entry.id -eq 'win.securityhealth' }).Locked)) 'componente di Windows bloccato'
$offItem = It $run 'Spotify' '"C:\x\Spotify.exe"' '' $false
Assert (-not (@(Get-FMCandidates @($db.entries) @($offItem))[0].Selected)) 'elemento gia'' spento non preselezionato'
# Conflitto: se un elemento corrisponde a una voce sicura e a una da lasciare, vince la piu' prudente.
$fake = [pscustomobject]@{ format = 'ferrum-machina-startupdb'; schema = 1; version = '9.9.9'; entries = @(
    [pscustomobject]@{ id = 'a.safe'; name = 'A'; vendor = 'V'; category = 'utility'; safe = $true; reason = 'r'; warning = ''; match = [pscustomobject]@{ exe_names = @('x.exe'); path_hints = @(); entry_names = @(); entry_prefixes = @(); appx_names = @() }; sources = @('https://example.com') },
    [pscustomobject]@{ id = 'b.keep'; name = 'B'; vendor = 'V'; category = 'utility'; safe = $false; reason = 'r'; warning = 'w'; match = [pscustomobject]@{ exe_names = @(); path_hints = @(); entry_names = @('Voce X'); entry_prefixes = @(); appx_names = @() }; sources = @('https://example.com') }) }
Assert ($null -eq (Test-FMDatabase $fake)) 'DB di prova valido'
$cx = @(Get-FMCandidates @($fake.entries) @((It $run 'Voce X' 'C:\p\x.exe')))[0]
Assert ($cx.Entry.id -eq 'b.keep' -and $cx.Group -eq 'keep' -and @($cx.EntryIds).Count -eq 2) 'conflitto: vince la voce da lasciare'

# 6. Sessione interattiva simulata (inventario, modifiche e report finti)
$script:answers = New-Object 'System.Collections.Generic.Queue[string]'
$script:changes = New-Object 'System.Collections.Generic.List[string]'
$script:savedReport = $null
function Read-Host([string]$Prompt) { if ($script:answers.Count -eq 0) { throw "Risposte finite al prompt: $Prompt" }; return $script:answers.Dequeue() }
function Write-Host { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) }
function Write-Warning { param([Parameter(ValueFromRemainingArguments = $true)]$Rest) }
function Get-FMSystem { [pscustomobject]@{ Os = '11'; Build = 22631; Caption = 'Microsoft Windows 11 Home'; Computer = 'PC-PROVA' } }
function Get-FMRemoteText { throw 'rete non disponibile nel test' }
function Get-FMStartupItems { param($Warnings) return @($script:world | ForEach-Object { $_ }) }
function Set-FMItemState([object]$Item, [bool]$Enable) { $script:changes.Add("$($Item.Name)=$Enable"); return $Enable }
function Save-FMReport([string]$Text, [string]$Computer) { $script:savedReport = $Text; return "C:\Users\p\Desktop\FM_Avvio_$Computer.txt" }
function New-World {
    $script:world = @(
        (It $run 'Spotify' '"C:\Users\p\AppData\Roaming\Spotify\Spotify.exe" --autostart'),
        (It $run 'OneDrive' '"C:\Program Files\Microsoft OneDrive\OneDrive.exe" /background'),
        (It $run 'AvastUI.exe' '"C:\Program Files\Avast Software\Avast\AvastUI.exe"'),
        (It $run 'Sconosciuto' '"C:\Programmi\Ignoto\ignoto.exe"'),
        (It $run 'Steam' '"C:\Program Files (x86)\Steam\steam.exe" -silent' '' $false)
    )
    $script:changes.Clear(); $script:savedReport = $null; $script:answers.Clear()
}
function Say([string[]]$A) { foreach ($x in $A) { $script:answers.Enqueue($x) } }
function Pos([string]$Name) { $all = @(Get-FMCandidates @($db.entries) @($script:world)); $act = @($all | Where-Object { $_.Item.Enabled }); for ($i = 0; $i -lt $act.Count; $i++) { if ($act[$i].Item.Name -eq $Name) { return $i + 1 } }; return 0 }

function Clear-FMKeys { }
function Read-FMKey { return (Read-Host 'tasto') }
# 6a. Uscita immediata: nessuna modifica e nessun report.
New-World; Say @('q'); Start-FMSession
Assert ($script:changes.Count -eq 0 -and $null -eq $script:savedReport) 'Q: nessuna modifica'

# 6b. Un tasto solo: spegne solo Spotify e salva il report, senza altre domande. I tasti a caso si ignorano.
New-World; Say @('x', '', '1'); Start-FMSession
Assert (($script:changes -join ',') -eq 'Spotify=False' -and $script:answers.Count -eq 0) "1: spento solo l'elemento sicuro ($($script:changes -join ','))"
Assert ($script:savedReport -match 'Spento\s+Spotify') 'report con la modifica'
Assert ($script:savedReport -match 'DA LASCIARE' -and $script:savedReport -match 'NON CLASSIFICATI') 'report con i gruppi'
New-World; $script:world = @($script:world | Where-Object { $_.Name -ne 'Spotify' }); Say @('1'); Start-FMSession
Assert ($script:changes.Count -eq 0 -and $script:savedReport) 'niente da spegnere: resta il report'

# 6c. Scelta a mano, conferma negata.
New-World; Say @('2', 'a', 'n', 'q'); Start-FMSession
Assert ($script:changes.Count -eq 0) 'conferma negata: nessuna modifica'

# 6d. Elemento da lasciare scelto a mano: una sola conferma, con avviso.
New-World; $p = Pos 'OneDrive'; Say @('2', "$p", 'a', 's'); Start-FMSession
Assert ((($script:changes | Sort-Object) -join ',') -eq 'OneDrive=False,Spotify=False' -and $script:answers.Count -eq 0) "spenti OneDrive e Spotify ($($script:changes -join ','))"

# 6e. L'antivirus non si seleziona; N deseleziona tutto.
New-World; $p = Pos 'AvastUI.exe'; Say @('2', "$p", 'n', 'a'); Start-FMSession
Assert ($script:changes.Count -eq 0) 'antivirus non selezionabile, N azzera la selezione'

# 6f. R riattiva un elemento spento (Steam), poi uscita.
New-World; Say @('2', 'r', '1', 'q'); Start-FMSession
Assert (($script:changes -join ',') -eq 'Steam=True') "R: Steam riattivato ($($script:changes -join ','))"
Assert ($script:savedReport -match 'Riattivato\s+Steam') 'report con la riattivazione'

# 6g. Dettagli e scelta non valida non modificano nulla.
New-World; Say @('2', 'd 1', '', '99', 'xyz', 'q'); Start-FMSession
Assert ($script:changes.Count -eq 0) 'D e scelte non valide: nessuna modifica'

# 6h. Update Manager al lavoro: non si comincia.
$env:ProgramData = Join-Path ([IO.Path]::GetTempPath()) ('fmav_' + [guid]::NewGuid().ToString('N'))
[void][IO.Directory]::CreateDirectory("$env:ProgramData/FerrumMachina/UpdateManager"); [IO.File]::WriteAllText((Join-Path $env:ProgramData 'FerrumMachina\UpdateManager\motore.ps1'), 'x')
function Test-FMHost { return $true }
$script:task = $true; function Get-ScheduledTask { param($TaskName, $ErrorAction) if (-not $script:task) { throw 'assente' }; return [pscustomobject]@{ State = 'Ready' } }
New-World; Invoke-FMAvvio; Assert ($script:changes.Count -eq 0 -and $null -eq $script:savedReport) 'aggiornamenti in corso: non parte'
$script:task = $false; New-World; Say @('1'); Invoke-FMAvvio; Assert ($script:changes.Count -eq 1) 'residuo di un lavoro vecchio: non blocca'
Remove-Item -LiteralPath $env:ProgramData -Recurse -Force

# 7. Database online (informativo: dipende dalla rete)
Remove-Item Function:\Get-FMRemoteText
. ([scriptblock]::Create(($ast.EndBlock.Statements | Where-Object { $_ -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $_.Name -eq 'Get-FMRemoteText' }).Extent.Text))
$info = Get-FMDatabase
Assert ($null -ne $info.Db) 'Get-FMDatabase restituisce sempre un DB valido (online o incorporato)'
[Console]::WriteLine("Info: database usato -> $($info.Source)")

[Console]::WriteLine("Test Controllo avvio superati: $script:pass, falliti: $script:fail")
if ($script:fail) { exit 1 }
