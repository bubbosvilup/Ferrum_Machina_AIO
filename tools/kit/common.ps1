# --- Funzioni comuni del kit FM (incorporate da tools/kit/build_fmp.py) ---
function Read-FMYesNo([string]$Prompt) {
    while ($true) {
        $a = "$(Read-Host $Prompt)".Trim()
        if ($a -match '^[sS]$') { return $true }
        if ($a -match '^[nN]$') { return $false }
        Write-Host 'Rispondere s oppure n.'
    }
}

function Format-FMSize([double]$Bytes) {
    if ($Bytes -ge 1TB) { return ('{0:N1} TB' -f ($Bytes / 1TB)) }
    if ($Bytes -ge 1GB) { return ('{0:N1} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N0} MB' -f ($Bytes / 1MB)) }
    return ('{0:N0} KB' -f [math]::Ceiling($Bytes / 1KB))
}

function ConvertTo-FMSafeName([string]$Text) {
    $t = ($Text -replace '[\\/:*?"<>|\s]+', '_').Trim('_. ')
    if (-not $t) { return 'PC' }
    return $t
}

# Strumenti di sistema a 64 bit anche se PowerShell gira a 32 bit (sfc, pnputil e DISM a 32 bit falliscono).
function Get-FMSystemTool([string]$Name) {
    $dir = 'System32'
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) { $dir = 'Sysnative' }
    return (Join-Path (Join-Path $env:windir $dir) $Name)
}

function Test-FMAdmin {
    return ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# Unita' di destinazione: chiavette e dischi diversi da quello di sistema, oppure un percorso digitato.
function Get-FMDestinations {
    $sys = "$env:SystemDrive".ToUpperInvariant()
    $out = New-Object 'System.Collections.Generic.List[object]'
    foreach ($d in @(Get-CimInstance -ClassName Win32_LogicalDisk -ErrorAction SilentlyContinue | Where-Object { $_.DriveType -eq 2 -or $_.DriveType -eq 3 } | Sort-Object DeviceID)) {
        if ("$($d.DeviceID)".ToUpperInvariant() -eq $sys) { continue }
        if (-not $d.Size) { continue }
        $kind = if ($d.DriveType -eq 2) { 'rimovibile' } else { 'disco' }
        $out.Add([pscustomobject]@{ Root = "$($d.DeviceID)\"; Label = "$($d.VolumeName)"; Free = [double]$d.FreeSpace; Kind = $kind; FileSystem = "$($d.FileSystem)" })
    }
    return $out.ToArray()
}

function Select-FMDestination([string]$What) {
    while ($true) {
        $list = @(Get-FMDestinations)
        Write-Host ''
        Write-Host ("Dove salvare $What?") -ForegroundColor Cyan
        for ($i = 0; $i -lt $list.Count; $i++) {
            $d = $list[$i]
            Write-Host ('{0,3}. {1}  {2,-20} {3,-10} libero {4}  {5}' -f ($i + 1), $d.Root, $d.Label, $d.Kind, (Format-FMSize $d.Free), $d.FileSystem)
        }
        if (-not $list.Count) { Write-Host 'Nessuna chiavetta o disco esterno trovato: collegarlo e premere Invio, oppure digitare un percorso.' -ForegroundColor Yellow }
        $a = "$(Read-Host 'Numero, percorso completo, Invio per aggiornare, Q per uscire')".Trim().Trim('"')
        if ($a -match '^[qQ]$') { return $null }
        if (-not $a) { continue }
        if ($a -match '^\d+$') {
            $n = [int]$a
            if ($n -ge 1 -and $n -le $list.Count) { return $list[$n - 1].Root }
            Write-Host 'Numero fuori elenco.' -ForegroundColor Red; continue
        }
        if (-not (Test-Path -LiteralPath $a -PathType Container)) { Write-Host 'Cartella inesistente.' -ForegroundColor Red; continue }
        $full = (Resolve-Path -LiteralPath $a).ProviderPath
        if ($full.ToUpperInvariant().StartsWith("$env:SystemDrive".ToUpperInvariant())) {
            Write-Warning 'La destinazione e'' sul disco di sistema: se il disco si guasta si perde anche la copia.'
            if (-not (Read-FMYesNo 'Usarla comunque? (s/n)')) { continue }
        }
        return $full
    }
}
function ConvertFrom-FMSelection([string]$Text, [int]$Max) {
    $out = New-Object 'System.Collections.Generic.List[int]'
    foreach ($part in ($Text -split ',')) {
        $t = $part.Trim()
        if ($t -match '^(\d+)\s*-\s*(\d+)$') {
            $a = [int]$Matches[1]; $b = [int]$Matches[2]
            if ($a -lt 1 -or $b -gt $Max -or $a -gt $b) { return $null }
            for ($i = $a; $i -le $b; $i++) { $out.Add($i - 1) }
        } elseif ($t -match '^\d+$') {
            $i = [int]$t
            if ($i -lt 1 -or $i -gt $Max) { return $null }
            $out.Add($i - 1)
        } else { return $null }
    }
    return @($out | Select-Object -Unique)
}
# --- Fine funzioni comuni ---
