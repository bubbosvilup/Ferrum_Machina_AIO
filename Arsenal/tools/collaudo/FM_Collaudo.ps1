# FM Collaudo rapido 1.1 - Windows PowerShell 5.1 - Windows 10/11
# Prova veloce prima della consegna: controlli, processore e memoria sotto sforzo, report. Nessuna domanda e nessuna modifica al PC.
# Trova i difetti evidenti: non certifica la stabilita' e non sostituisce un test lungo della memoria.
$ErrorActionPreference = 'Stop'
$FMVersion = '1.1.0'
$FMCpuSeconds = 180
$FMRamSeconds = 120
$FMDays = 7
$FMByHand = 'tastiera, touchpad, schermo, audio, microfono, webcam, porte USB, Wi-Fi e Bluetooth'
$FMDeviceText = @{ 1 = 'non configurato'; 10 = 'non si avvia'; 14 = 'serve un riavvio'; 18 = 'driver da reinstallare'; 28 = 'driver mancante'; 31 = 'driver non caricato'; 39 = 'driver danneggiato'; 43 = 'segnala un guasto'; 52 = 'firma del driver non valida' }

# Il carico gira in thread propri con una scadenza interna: finisce da solo anche se la finestra viene messa in pausa.
$FMSource = @'
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Threading;
namespace FMCollaudo {
    public static class Native {
        [DllImport("kernel32.dll")] public static extern uint SetThreadExecutionState(uint f);
        [DllImport("kernel32.dll")] public static extern IntPtr GetStdHandle(int n);
        [DllImport("kernel32.dll")] public static extern bool GetConsoleMode(IntPtr h, out uint m);
        [DllImport("kernel32.dll")] public static extern bool SetConsoleMode(IntPtr h, uint m);
    }
    public static class Load {
        static volatile bool stop;
        static long ops, errors, bytes, passes;
        static List<Thread> threads = new List<Thread>();
        static Stopwatch clock = new Stopwatch();
        static long limit;
        public static long Ops { get { return Interlocked.Read(ref ops); } }
        public static long Errors { get { return Interlocked.Read(ref errors); } }
        public static long Bytes { get { return Interlocked.Read(ref bytes); } }
        public static long Passes { get { return Interlocked.Read(ref passes); } }
        public static bool Running { get { foreach (Thread t in threads) if (t.IsAlive) return true; return false; } }
        static bool Expired { get { return stop || clock.ElapsedMilliseconds >= limit; } }
        static void Reset(int seconds) {
            Stop();
            stop = false; ops = 0; errors = 0; bytes = 0; passes = 0;
            limit = seconds * 1000L; clock.Reset(); clock.Start();
        }
        static void Launch(ThreadStart body) {
            Thread t = new Thread(body); t.IsBackground = true; t.Priority = ThreadPriority.BelowNormal; threads.Add(t);
        }
        public static void Stop() {
            stop = true;
            foreach (Thread t in threads) if (t.IsAlive) t.Join(10000);
            threads.Clear();
        }
        // Calcolo sempre uguale (matrici in virgola mobile piu' interi): un risultato diverso e' un errore del processore.
        public static long Kernel(double[] a, double[] b, double[] c) {
            const int n = 48;
            ulong x = 88172645463325252UL;
            for (int i = 0; i < n * n; i++) { x ^= x << 13; x ^= x >> 7; x ^= x << 17; a[i] = (x % 1000) / 7.0; b[i] = (x % 777) / 3.0; }
            for (int i = 0; i < n; i++) for (int j = 0; j < n; j++) {
                double s = 0; for (int k = 0; k < n; k++) s += a[i * n + k] * b[k * n + j];
                c[i * n + j] = Math.Sqrt(s);
            }
            long h = (long)x;
            for (int i = 0; i < n * n; i++) h = unchecked(h * 31 + BitConverter.DoubleToInt64Bits(c[i]));
            return h;
        }
        public static void StartCpu(int count, int seconds) {
            long good = Kernel(new double[2304], new double[2304], new double[2304]);
            Reset(seconds);
            for (int i = 0; i < count; i++) Launch(delegate() {
                double[] a = new double[2304], b = new double[2304], c = new double[2304];
                while (!Expired) { if (Kernel(a, b, c) != good) Interlocked.Increment(ref errors); Interlocked.Increment(ref ops); }
            });
            foreach (Thread t in threads) t.Start();
        }
        static ulong Pattern(int pass, int block, int i) {
            switch (pass % 4) {
                case 0: return 0x5555555555555555UL;
                case 1: return 0xAAAAAAAAAAAAAAAAUL;
                case 2: return unchecked(((ulong)block << 32 | (uint)i) * 0x9E3779B97F4A7C15UL);
                default: return ~unchecked(((ulong)block << 32 | (uint)i) * 0x9E3779B97F4A7C15UL);
            }
        }
        // Riempie tutti i blocchi e solo dopo li rilegge: cosi' i dati passano davvero dalla RAM e non dalla cache.
        public static void StartRam(int blocks, int blockMb, int count, int seconds) {
            Reset(seconds);
            Launch(delegate() {
                List<ulong[]> mem = new List<ulong[]>();
                try { for (int i = 0; i < blocks && !Expired; i++) mem.Add(new ulong[blockMb * 131072]); }
                catch (OutOfMemoryException) { }
                Interlocked.Exchange(ref bytes, (long)mem.Count * blockMb * 1048576L);
                for (int pass = 0; mem.Count > 0 && !stop && (pass == 0 || !Expired); pass++) {
                    int p = pass;
                    Sweep(mem, count, delegate(int b) { ulong[] m = mem[b]; for (int i = 0; i < m.Length; i++) m[i] = Pattern(p, b, i); });
                    Sweep(mem, count, delegate(int b) {
                        ulong[] m = mem[b]; long bad = 0;
                        for (int i = 0; i < m.Length; i++) if (m[i] != Pattern(p, b, i)) bad++;
                        if (bad > 0) Interlocked.Add(ref errors, bad);
                    });
                    if (!stop) Interlocked.Increment(ref passes);
                }
                mem.Clear();
            });
            threads[0].Start();
        }
        static void Sweep(List<ulong[]> mem, int count, Action<int> work) {
            int next = -1; List<Thread> ts = new List<Thread>();
            for (int t = 0; t < count; t++) {
                Thread th = new Thread(delegate() { int b; while (!stop && (b = Interlocked.Increment(ref next)) < mem.Count) work(b); });
                th.IsBackground = true; th.Priority = ThreadPriority.BelowNormal; ts.Add(th); th.Start();
            }
            foreach (Thread th in ts) th.Join();
        }
    }
}
'@

# --- Base -----------------------------------------------------------------------------------------
function New-FMItem([string]$Status, [string]$Title, [string]$Value, [string]$Advice = '') {
    return [pscustomobject]@{ FMItem = $true; Status = $Status; Title = $Title; Value = $Value; Advice = $Advice }
}
function Get-FMCim([string]$Class, [string]$Namespace = 'root/cimv2', [string]$Filter = '') {
    $p = @{ ClassName = $Class; Namespace = $Namespace; ErrorAction = 'Stop' }
    if ($Filter) { $p.Filter = $Filter }
    return @(Get-CimInstance @p)
}
function Set-FMAwake([bool]$On) {
    try { [void][FMCollaudo.Native]::SetThreadExecutionState($(if ($On) { [uint32]2147483649 } else { [uint32]2147483648 })) } catch { $null = $_ }
}
# Un clic nella finestra la mette in pausa (QuickEdit): tolto durante la prova e poi rimesso. -1 = non modificato.
function Set-FMConsole([int64]$Mode) {
    try {
        $h = [FMCollaudo.Native]::GetStdHandle(-10)
        if ($Mode -ge 0) { [void][FMCollaudo.Native]::SetConsoleMode($h, [uint32]($Mode -bor 0x80)); return [int64]-1 }
        $old = [uint32]0
        if (-not [FMCollaudo.Native]::GetConsoleMode($h, [ref]$old)) { return [int64]-1 }
        if ([FMCollaudo.Native]::SetConsoleMode($h, [uint32](([int64]$old -band (-bnot [int64]0x40)) -bor 0x80))) { return [int64]$old }
    } catch { $null = $_ }
    return [int64]-1
}
function Show-FMProgress([string]$Text, [int]$Done, [int]$Total) {
    Write-Host ("`r    {0} {1}%   " -f $Text, [math]::Min(100, [int](100 * $Done / [math]::Max(1, $Total)))) -NoNewline
}

# --- Controlli veloci -----------------------------------------------------------------------------
function Test-FMDisk([object]$Run) {
    $out = New-Object 'System.Collections.Generic.List[object]'
    $predict = $false
    try { $predict = [bool]@(Get-FMCim 'MSStorageDriver_FailurePredictStatus' 'root/wmi' | Where-Object { $_.PredictFailure }).Count } catch { $null = $_ }
    if ($predict) { $out.Add((New-FMItem 'crit' 'Allarme SMART' 'Un disco prevede il proprio guasto' 'Salvare i dati e sostituire il disco.')) }
    foreach ($d in @(Get-PhysicalDisk -ErrorAction Stop)) {
        if (@('USB', 'SD', 'MMC') -contains [string]$d.BusType -and [string]$d.DeviceId -ne $Run.SystemDisk) { continue }
        $st = 'ok'; $notes = @(); $adv = ''
        $rel = $null
        try { $rel = Get-StorageReliabilityCounter -PhysicalDisk $d -ErrorAction Stop } catch { $null = $_ }
        if ($rel) {
            if ($null -ne $rel.Temperature -and [int]$rel.Temperature -gt 0) { $notes += "$([int]$rel.Temperature) °C"; if ([int]$rel.Temperature -ge 70) { $st = 'warn'; $adv = 'Disco molto caldo: controllare la ventilazione.' } }
            if ($null -ne $rel.Wear) { $notes += "usura $([int]$rel.Wear)%"; if ([int]$rel.Wear -ge 80) { $st = 'warn'; $adv = 'SSD molto usurato: programmare la sostituzione.' } }
            if ($null -ne $rel.ReadErrorsUncorrected -and [int64]$rel.ReadErrorsUncorrected -gt 0) { $notes += "$([int64]$rel.ReadErrorsUncorrected) errori di lettura"; $st = 'warn'; $adv = 'Il disco ha avuto errori di lettura: fare il backup e verificarlo.' }
        }
        $h = [string]$d.HealthStatus
        if ($h -eq 'Unhealthy') { $st = 'crit'; $notes += 'GUASTO'; $adv = 'Salvare i dati e sostituire il disco.' }
        elseif ($h -eq 'Warning') { if ($st -eq 'ok') { $st = 'warn' }; $notes += 'in allarme'; $adv = 'Fare il backup e verificare il disco.' }
        elseif ($h -eq 'Healthy') { $notes += 'salute buona' }
        else { $notes += 'salute non dichiarata' }
        $out.Add((New-FMItem $st "Disco $(([string]$d.FriendlyName).Trim())" ($notes -join ', ') $adv))
    }
    return $out.ToArray()
}

function Test-FMDevices([object]$Run) {
    # 22 = disattivato apposta, 45 = non collegato.
    $bad = @(Get-FMCim 'Win32_PnPEntity' 'root/cimv2' 'ConfigManagerErrorCode <> 0' | Where-Object { @(22, 45) -notcontains [int]$_.ConfigManagerErrorCode })
    if (-not $bad.Count) { return (New-FMItem 'ok' 'Dispositivi e driver' 'Tutti funzionanti') }
    $names = @($bad | Select-Object -First 6 | ForEach-Object {
        $c = [int]$_.ConfigManagerErrorCode
        '{0} ({1})' -f $(if ($_.Name) { [string]$_.Name } else { [string]$_.DeviceID }), $(if ($FMDeviceText.ContainsKey($c)) { $FMDeviceText[$c] } else { "codice $c" })
    })
    if ($bad.Count -gt 6) { $names += "e altri $($bad.Count - 6)" }
    return (New-FMItem 'warn' 'Dispositivi e driver' ($names -join '; ') 'Installare i driver dal sito del produttore del PC.')
}

function Get-FMWebText {
    $q = [Net.WebRequest]::Create('http://www.msftconnecttest.com/connecttest.txt')
    $q.Timeout = 8000; $q.ReadWriteTimeout = 8000
    $r = $q.GetResponse()
    try { return (New-Object IO.StreamReader($r.GetResponseStream())).ReadToEnd() } finally { $r.Close() }
}
function Test-FMInternet([object]$Run) {
    $text = ''
    for ($i = 0; $i -lt 2; $i++) {
        try { $text = Get-FMWebText; break } catch { if ($i -eq 0) { Start-Sleep -Seconds 3 } }
    }
    if ($text -eq 'Microsoft Connect Test') { return (New-FMItem 'ok' 'Internet' 'Funzionante') }
    if ($text) { return (New-FMItem 'warn' 'Internet' 'La rete chiede un accesso o filtra la navigazione' 'Aprire il browser e completare l''accesso alla rete.') }
    return (New-FMItem 'warn' 'Internet' 'Non raggiungibile' 'Controllare cavo, Wi-Fi e driver di rete.')
}

# Ora e fuso sbagliati, frequenti sui PC nuovi, bloccano siti, posta e aggiornamenti.
function Get-FMWebDate {
    $q = [Net.WebRequest]::Create('http://www.msftconnecttest.com/connecttest.txt'); $q.Timeout = 8000
    $r = $q.GetResponse()
    try { return [datetime]::ParseExact($r.Headers['Date'], 'r', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).ToUniversalTime() } finally { $r.Close() }
}
function Test-FMClock([object]$Run) {
    $zone = [TimeZoneInfo]::Local
    if ($zone.Id -ne 'W. Europe Standard Time') { return (New-FMItem 'warn' 'Data e ora' "Fuso orario non italiano: $($zone.DisplayName)" 'Impostazioni > Data/ora > Fuso orario: scegliere Roma.') }
    try { $diff = [int][math]::Abs(([datetime]::UtcNow - (Get-FMWebDate)).TotalMinutes) } catch { return (New-FMItem 'ok' 'Data e ora' 'Fuso italiano; ora non confrontata con Internet') }
    if ($diff -ge 3) { return (New-FMItem 'warn' 'Data e ora' "Orologio sbagliato di $diff minuti" 'Impostazioni > Data/ora > Sincronizza ora. Se si ripete, controllare la batteria della scheda madre.') }
    return (New-FMItem 'ok' 'Data e ora' 'Corrette')
}

# Windows 11 cifra il disco da solo con l'account Microsoft: senza la chiave di ripristino i dati si possono perdere.
function Test-FMEncryption([object]$Run) {
    $v = @()
    try { $v = @(Get-FMCim 'Win32_EncryptableVolume' 'root/cimv2/Security/MicrosoftVolumeEncryption' "DriveLetter='$env:SystemDrive'") } catch { $null = $_ }
    if ($v.Count -and [int]$v[0].ProtectionStatus -eq 1) { return (New-FMItem 'ok' 'Cifratura del disco (BitLocker)' 'Attiva' 'Prima di consegnare verificare che il cliente abbia la chiave di ripristino: account.microsoft.com/devices/recoverykey') }
    if ($v.Count -and @(1, 2) -contains [int]$v[0].ConversionStatus) { return (New-FMItem 'ok' 'Cifratura del disco (BitLocker)' 'Pronta ma non attiva: si attiva quando il cliente accede con un account Microsoft') }
    return (New-FMItem 'ok' 'Cifratura del disco (BitLocker)' 'Non attiva')
}

function Test-FMActivation([object]$Run) {
    $lic = @(Get-FMCim 'SoftwareLicensingProduct' 'root/cimv2' "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL")
    if (@($lic | Where-Object { [int]$_.LicenseStatus -eq 1 }).Count) { return (New-FMItem 'ok' 'Attivazione di Windows' 'Attivato') }
    return (New-FMItem 'crit' 'Attivazione di Windows' 'Windows non è attivato' 'Impostazioni > Sistema > Attivazione.')
}

function Test-FMAntivirus([object]$Run) {
    $on = @(); $old = @()
    foreach ($a in @(Get-FMCim 'AntiVirusProduct' 'root/SecurityCenter2')) {
        $hex = '{0:X6}' -f [int]$a.productState
        if (@('10', '11') -notcontains $hex.Substring(2, 2)) { continue }
        $on += [string]$a.displayName
        if ($hex.Substring(4, 2) -ne '00') { $old += [string]$a.displayName }
    }
    if (-not $on.Count) { return (New-FMItem 'crit' 'Antivirus' 'Nessun antivirus attivo' 'Attivare Microsoft Defender da Sicurezza di Windows.') }
    if ($on.Count -gt 1) { return (New-FMItem 'warn' 'Antivirus' ($on -join ' + ') 'Tenerne attivo uno solo.') }
    if ($old.Count) { return (New-FMItem 'warn' 'Antivirus' "$($on[0]), definizioni non aggiornate" 'Aggiornare l''antivirus.') }
    return (New-FMItem 'ok' 'Antivirus' "$($on[0]), attivo e aggiornato")
}

# --- Registro eventi ------------------------------------------------------------------------------
function Get-FMSystemEvents([datetime]$Since) {
    try { return @(Get-WinEvent -FilterHashtable @{ LogName = 'System'; Level = 1, 2, 3; StartTime = $Since } -MaxEvents 5000 -ErrorAction Stop) }
    catch { if ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound') { return @() }; throw }
}
function Get-FMBugcheck([object]$Entry) {
    try { return [int64](([xml]$Entry.ToXml()).Event.EventData.Data | Where-Object { $_.Name -eq 'BugcheckCode' } | Select-Object -First 1).'#text' } catch { return [int64]0 }
}
function Get-FMFaults([object[]]$Events) {
    $f = [pscustomobject]@{ Fatal = 0; Fixed = 0; Blue = 0; Off = 0; Disk = 0 }
    foreach ($e in $Events) {
        $p = [string]$e.ProviderName; $id = [int]$e.Id
        if ($p -eq 'Microsoft-Windows-WHEA-Logger') { if ($id -eq 18 -or $id -eq 1) { $f.Fatal++ } else { $f.Fixed++ } }
        elseif ($p -eq 'Microsoft-Windows-Kernel-Power' -and $id -eq 41) { if ((Get-FMBugcheck $e) -ne 0) { $f.Blue++ } else { $f.Off++ } }
        elseif (($p -eq 'disk' -and $id -eq 7) -or ($p -match 'Ntfs$' -and $id -eq 55)) { $f.Disk++ }
    }
    return $f
}
function Test-FMHistory([object]$Run) {
    $f = Get-FMFaults @(Get-FMSystemEvents $Run.Started.AddDays(-$FMDays))
    $t = "Errori degli ultimi $FMDays giorni"
    $n = @()
    if ($f.Fatal) { $n += "$($f.Fatal) errori hardware gravi" }
    if ($f.Blue) { $n += "$($f.Blue) schermate blu" }
    if ($f.Disk) { $n += "$($f.Disk) errori del disco" }
    if ($f.Off) { $n += "$($f.Off) spegnimenti improvvisi" }
    # Pochi errori corretti da soli sono normali su molti PC.
    if ($f.Fixed -ge 20) { $n += "$($f.Fixed) errori hardware corretti" }
    if (-not $n.Count) { return (New-FMItem 'ok' $t 'Nessuno importante') }
    return (New-FMItem $(if ($f.Fatal) { 'crit' } else { 'warn' }) $t ($n -join ', ') 'Per i dettagli usare FM Radiografia. Uno spegnimento forzato a mano conta come improvviso; gli errori del disco possono venire da una chiavetta.')
}
function Test-FMAfter([object]$Run) {
    $f = Get-FMFaults @(Get-FMSystemEvents $Run.Started)
    if ($f.Fatal -or $f.Disk) { return (New-FMItem 'crit' 'Errori durante la prova' "$($f.Fatal + $f.Disk) errori gravi di hardware o disco" 'Non consegnare: verificare con FM Radiografia.') }
    if ($f.Fixed) { return (New-FMItem 'warn' 'Errori durante la prova' "$($f.Fixed) errori hardware corretti da soli" 'Aggiornare BIOS e driver, poi ripetere la prova.') }
    return (New-FMItem 'ok' 'Errori durante la prova' 'Nessuno')
}

# --- Prove sotto sforzo ---------------------------------------------------------------------------
# Windows non garantisce la temperatura del processore: valori fissi o assurdi vengono scartati.
function Get-FMTemperature {
    try {
        $v = @(Get-FMCim 'MSAcpi_ThermalZoneTemperature' 'root/wmi' | ForEach-Object { [double]$_.CurrentTemperature / 10 - 273.15 } | Where-Object { $_ -ge 15 -and $_ -le 115 })
        if ($v.Count) { return [double]($v | Measure-Object -Maximum).Maximum }
    } catch { $null = $_ }
    return [double]0
}

# Rates: lavoro al secondo, un valore per ogni intervallo di circa 5 secondi.
function Get-FMCpuResult([double[]]$Rates, [long]$Errors, [double]$Before, [double]$Peak, [bool]$OnBattery) {
    if ($Errors) { return (New-FMItem 'crit' 'Processore sotto sforzo' "$Errors calcoli sbagliati" 'Il processore non è affidabile: togliere overclock o undervolt, controllare raffreddamento e BIOS, ripetere.') }
    if ($Rates.Count -lt 4) { return (New-FMItem 'warn' 'Processore sotto sforzo' 'Prova troppo breve per un giudizio' 'Ripetere il collaudo.') }
    $best = ($Rates | Measure-Object -Maximum).Maximum
    $end = ($Rates | Select-Object -Last 4 | Measure-Object -Average).Average
    $drop = if ($best -gt 0) { [int][math]::Round(100 * (1 - $end / $best)) } else { 100 }
    $temp = if ($Peak -and ($Peak - $Before) -ge 3) { ", temperatura massima indicativa $([int]$Peak) °C" } else { ', temperatura non disponibile' }
    if ($drop -gt 50) {
        return (New-FMItem 'warn' 'Processore sotto sforzo' "Calcoli esatti, ma velocità calata del $drop%$temp" $(if ($OnBattery) { 'Prova fatta a batteria: collegare l''alimentatore e ripetere.' } else { 'Possibile surriscaldamento o alimentatore non adatto: controllare ventole, polvere e pasta termica.' }))
    }
    if ($temp -match 'massima' -and $Peak -ge 98) { return (New-FMItem 'warn' 'Processore sotto sforzo' "Calcoli esatti$temp" 'Molto caldo: controllare ventole, polvere e pasta termica.') }
    return (New-FMItem 'ok' 'Processore sotto sforzo' "Calcoli esatti, velocità $(if ($drop -ge 10) { "calata del $drop%, normale" } else { 'stabile' })$temp")
}

function Test-FMCpu([object]$Run) {
    $before = Get-FMTemperature; $peak = $before
    $rates = New-Object 'System.Collections.Generic.List[double]'
    [FMCollaudo.Load]::StartCpu([math]::Max(1, [Environment]::ProcessorCount), $FMCpuSeconds)
    $w = [Diagnostics.Stopwatch]::StartNew()
    $lastOps = [long]0; $lastT = 0.0
    try {
        while ([FMCollaudo.Load]::Running) {
            Start-Sleep -Milliseconds 1000
            $t = $w.Elapsed.TotalSeconds
            if ($t - $lastT -ge 5 -and [FMCollaudo.Load]::Running) {
                $n = [FMCollaudo.Load]::Ops
                $rates.Add(($n - $lastOps) / ($t - $lastT)); $lastOps = $n; $lastT = $t
                $peak = [math]::Max($peak, (Get-FMTemperature))
            }
            Show-FMProgress 'processore' $t $FMCpuSeconds
        }
    } finally { [FMCollaudo.Load]::Stop(); Write-Host '' }
    return (Get-FMCpuResult $rates.ToArray() ([FMCollaudo.Load]::Errors) $before $peak $Run.OnBattery)
}

# Usa il 60% della memoria libera, al massimo 16 GB, in blocchi da 64 MB: mai tanto da bloccare il PC.
function Get-FMRamBlocks([double]$FreeBytes) { return [int][math]::Floor([math]::Min($FreeBytes * 0.6, 16GB) / 64MB) }

function Get-FMRamResult([long]$Bytes, [long]$Passes, [long]$Errors) {
    $gb = '{0:N1} GB' -f ($Bytes / 1GB)
    if ($Errors) { return (New-FMItem 'crit' 'Memoria sotto sforzo' "$Errors errori su $gb provati" 'Memoria difettosa: togliere XMP/overclock, provare un modulo alla volta e confermare con MemTest86.') }
    if (-not $Passes) { return (New-FMItem 'warn' 'Memoria sotto sforzo' 'Prova non completata' 'Chiudere i programmi aperti e ripetere.') }
    return (New-FMItem 'ok' 'Memoria sotto sforzo' "Nessun errore su $gb, $Passes passaggi (prova parziale)")
}

function Test-FMRam([object]$Run) {
    $blocks = Get-FMRamBlocks ([double](Get-FMCim 'Win32_OperatingSystem')[0].FreePhysicalMemory * 1KB)
    if ($blocks -lt 4) { return (New-FMItem 'warn' 'Memoria sotto sforzo' 'Memoria libera insufficiente per la prova' 'Chiudere i programmi aperti e ripetere.') }
    [FMCollaudo.Load]::StartRam($blocks, 64, [math]::Max(1, [Environment]::ProcessorCount), $FMRamSeconds)
    $w = [Diagnostics.Stopwatch]::StartNew()
    try {
        # Il primo passaggio si completa sempre, ma un PC in forte affanno non deve restare bloccato qui.
        while ([FMCollaudo.Load]::Running -and $w.Elapsed.TotalSeconds -lt ($FMRamSeconds * 3)) {
            Start-Sleep -Milliseconds 1000
            Show-FMProgress 'memoria' $w.Elapsed.TotalSeconds $FMRamSeconds
        }
    } finally { [FMCollaudo.Load]::Stop(); Write-Host '' }
    $r = Get-FMRamResult ([FMCollaudo.Load]::Bytes) ([FMCollaudo.Load]::Passes) ([FMCollaudo.Load]::Errors)
    [GC]::Collect()
    return $r
}

# --- Report ---------------------------------------------------------------------------------------
function Get-FMVerdict([object]$Run) {
    if (-not $Run.Done) { return [pscustomobject]@{ Text = "Prova non finita, ferma a: $($Run.Phase). Se il PC si è spento o riavviato da solo in quel momento, è un difetto da cercare."; Css = 'fail'; Color = 'Red' } }
    if (@($Run.Items | Where-Object { $_.Status -eq 'crit' }).Count) { return [pscustomobject]@{ Text = 'NON SUPERATO: ci sono problemi da risolvere prima della consegna.'; Css = 'fail'; Color = 'Red' } }
    if (@($Run.Items | Where-Object { $_.Status -eq 'warn' }).Count) { return [pscustomobject]@{ Text = 'DA CONTROLLARE: ci sono punti da verificare.'; Css = 'warn'; Color = 'Yellow' } }
    return [pscustomobject]@{ Text = 'SUPERATO: nessun problema evidente.'; Css = 'ok'; Color = 'Green' }
}

function Get-FMReportHtml([object]$Run) {
    $e = { param($t) [System.Net.WebUtility]::HtmlEncode([string]$t) }
    $label = @{ ok = 'OK'; warn = 'Da controllare'; crit = 'Problema' }
    $css = @{ ok = 'ok'; warn = 'warn'; crit = 'fail' }
    $v = Get-FMVerdict $Run
    $sb = New-Object Text.StringBuilder
    $add = { param($t) [void]$sb.Append($t) }
    & $add ('<!DOCTYPE html><html lang="it"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Collaudo ' + (& $e $Run.Computer) + '</title><style>')
    & $add 'body{font:16px/1.5 "Segoe UI",Arial,sans-serif;color:#1d2329;background:#eef1f3;margin:0}main{max-width:820px;margin:24px auto;background:#fff;padding:32px 40px}h1{margin:0;font-size:28px}.sub{color:#56616b;margin:4px 0 0}table{border-collapse:collapse;width:100%}td,th{text-align:left;padding:9px 8px;border-bottom:1px solid #dde2e6;vertical-align:top;overflow-wrap:anywhere}th{color:#56616b;font-weight:600}.b{font-weight:600}.n{white-space:nowrap}.ok{color:#17703a}.warn{color:#935800}.fail{color:#b3261e}.a{color:#56616b;font-size:14px}footer{margin-top:30px;color:#56616b;font-size:13px}@media(max-width:600px){main{margin:0;padding:20px 16px}}@media print{body{background:#fff}main{margin:0;padding:0;max-width:none}tr{break-inside:avoid}}'
    & $add ('</style></head><body><main><h1>Collaudo rapido del PC</h1><p class="sub">' + (& $e "$($Run.Computer) - $($Run.Model)") + '<br>' + (& $e $Run.Started.ToString('dd/MM/yyyy HH:mm')) + '</p>')
    & $add ('<p class="b ' + $v.Css + '">' + (& $e $v.Text) + '</p><table><tr><th>Controllo</th><th>Esito</th><th>Dettagli</th></tr>')
    foreach ($i in $Run.Items) {
        & $add ('<tr><td>' + (& $e $i.Title) + '</td><td class="b n ' + $css[$i.Status] + '">' + $label[$i.Status] + '</td><td>' + (& $e $i.Value) + $(if ($i.Advice -and $i.Status -ne 'ok') { '<div class="a">' + (& $e $i.Advice) + '</div>' }) + '</td></tr>')
    }
    & $add '</table>'
    $tips = @($Run.Items | Where-Object { $_.Status -eq 'ok' -and $_.Advice })
    if ($tips.Count) { & $add '<h2>Consigli</h2><ul>'; foreach ($i in $tips) { & $add ('<li>' + (& $e "$($i.Title): $($i.Advice)") + '</li>') }; & $add '</ul>' }
    & $add ('<p class="sub">Da provare a mano: ' + $FMByHand + '.</p><footer>Prova veloce: trova i difetti evidenti, non garantisce la stabilità nel tempo.<br>Ferrum Machina, Collaudo rapido ' + $FMVersion + '</footer></main></body></html>')
    return $sb.ToString()
}

# Flush($true) scrive fino al disco: il file resta anche se il PC si spegne un attimo dopo.
function Write-FMFile([string]$File, [string]$Text) {
    $enc = New-Object Text.UTF8Encoding($true)
    [byte[]]$data = $enc.GetPreamble() + $enc.GetBytes($Text)
    $fs = New-Object IO.FileStream($File, [IO.FileMode]::Create, [IO.FileAccess]::Write)
    try { $fs.Write($data, 0, $data.Length); $fs.Flush($true) } finally { $fs.Close() }
}

# Scritto prima di ogni prova: se il PC si spegne, il report dice a che punto era.
function Save-FMReport([object]$Run) {
    try {
        $name = 'FM_Collaudo_{0}_{1}.html' -f ($Run.Computer -replace '[^A-Za-z0-9_-]', '_'), $Run.Started.ToString('yyyyMMdd_HHmmss')
        $file = Join-Path ([Environment]::GetFolderPath('CommonDesktopDirectory')) $name
        Write-FMFile $file (Get-FMReportHtml $Run)
        return $file
    } catch { Write-Warning "Report non salvato: $($_.Exception.Message)"; return '' }
}

# --- Sessione -------------------------------------------------------------------------------------
function New-FMRun {
    $cs = @(Get-FMCim 'Win32_ComputerSystem')[0]
    $disk = ''
    try { $disk = [string](Get-Partition -DriveLetter $env:SystemDrive.TrimEnd(':') -ErrorAction Stop).DiskNumber } catch { $null = $_ }
    $bat = $false
    try { $bat = [bool]@(Get-FMCim 'Win32_Battery' | Where-Object { [int]$_.BatteryStatus -eq 1 }).Count } catch { $null = $_ }
    return [pscustomobject]@{ Computer = [string]$env:COMPUTERNAME; Model = ("$($cs.Manufacturer) $($cs.Model)").Trim(); SystemDisk = $disk; OnBattery = $bat
        Started = (Get-Date); Phase = ''; Done = $false; Items = (New-Object 'System.Collections.Generic.List[object]') }
}

function Start-FMSession {
    Write-Host "FM COLLAUDO RAPIDO $FMVersion" -ForegroundColor Cyan
    Write-Host 'Circa 6 minuti, nessuna domanda e nessuna modifica al PC. Le ventole accelerano: è normale. Ctrl+C per fermare.'
    $run = New-FMRun
    if ($run.OnBattery) { Write-Host 'Il portatile va a batteria: collega l''alimentatore, altrimenti la prova del processore non è attendibile.' -ForegroundColor Yellow }
    $checks = @(
        , @('dischi', 'Test-FMDisk')
        , @('dispositivi e driver', 'Test-FMDevices')
        , @('Internet', 'Test-FMInternet')
        , @('data e ora', 'Test-FMClock')
        , @('attivazione di Windows', 'Test-FMActivation')
        , @('cifratura del disco', 'Test-FMEncryption')
        , @('antivirus', 'Test-FMAntivirus')
        , @('errori recenti', 'Test-FMHistory')
        , @('processore sotto sforzo', 'Test-FMCpu')
        , @('memoria sotto sforzo', 'Test-FMRam')
        , @('errori durante la prova', 'Test-FMAfter')
    )
    $look = @{ ok = @('OK', 'Green'); warn = @('DA CONTROLLARE', 'Yellow'); crit = @('PROBLEMA', 'Red') }
    Set-FMAwake $true
    $con = Set-FMConsole -1
    $n = 0
    try {
        foreach ($c in $checks) {
            $n++
            $run.Phase = $c[0]
            [void](Save-FMReport $run)
            Write-Host ("`n[{0}/{1}] {2}" -f $n, $checks.Count, $c[0]) -ForegroundColor Cyan
            try { $got = @(& $c[1] $run | Where-Object { $_ -and $_.PSObject.Properties['FMItem'] }) }
            catch { $got = @(New-FMItem 'warn' ($c[0].Substring(0, 1).ToUpperInvariant() + $c[0].Substring(1)) "Controllo non riuscito: $(([string]$_.Exception.Message).Trim())" 'Verificare a mano.') }
            foreach ($i in $got) {
                $run.Items.Add($i)
                Write-Host ("  {0}: {1} - {2}" -f $look[$i.Status][0], $i.Title, $i.Value) -ForegroundColor $look[$i.Status][1]
            }
        }
        $run.Done = $true
    } finally {
        if ($con -ge 0) { [void](Set-FMConsole $con) }
        Set-FMAwake $false
    }
    $v = Get-FMVerdict $run
    Write-Host "`n========== $($v.Text) ==========" -ForegroundColor $v.Color
    foreach ($i in @($run.Items | Where-Object { $_.Advice })) { Write-Host "  - $($i.Title): $($i.Advice)" }
    Write-Host "`nDa provare a mano, lo script non puo': $FMByHand."
    $file = Save-FMReport $run
    if ($file) { Write-Host "`nReport sul Desktop: $file" -ForegroundColor Green }
}

function Test-FMHost {
    if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Warning 'Avviare come amministratore.'; return $false }
    if ($PSVersionTable.PSVersion.Major -lt 5 -or $PSVersionTable.PSEdition -eq 'Core') { Write-Warning 'Serve Windows PowerShell 5.1.'; return $false }
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
        $native = Join-Path $env:windir 'Sysnative\WindowsPowerShell\v1.0\powershell.exe'
        if (-not $PSCommandPath -or -not (Test-Path -LiteralPath $native)) { Write-Warning 'Avviare con Windows PowerShell nativo a 64 bit.'; return $false }
        & $native -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
        return $false
    }
    return $true
}

# Update Manager riavvia il PC da solo: finche' lavora non si comincia altro.
function Test-FMUpdating {
    if (-not (Test-Path -LiteralPath (Join-Path $env:ProgramData 'FerrumMachina\UpdateManager\motore.ps1'))) { return $false }
    try { return [bool](Get-ScheduledTask -TaskName 'FerrumMachina Update Manager' -ErrorAction Stop) } catch { return $false }
}

function Invoke-FMCollaudo {
    if (-not (Test-FMHost)) { return }
    if (Test-FMUpdating) { Write-Warning 'Update Manager sta ancora lavorando e puo'' riavviare il PC: aspettare che finisca, poi rilanciare. Per vedere a che punto e'', aprire Update Manager.'; return }
    # Senza il modulo di carico (per esempio bloccato dai criteri del PC) restano i controlli veloci.
    if (-not ('FMCollaudo.Load' -as [type])) { try { Add-Type -TypeDefinition $FMSource } catch { Write-Warning "Prove sotto sforzo non disponibili: $($_.Exception.Message)" } }
    Start-FMSession
}

Invoke-FMCollaudo
