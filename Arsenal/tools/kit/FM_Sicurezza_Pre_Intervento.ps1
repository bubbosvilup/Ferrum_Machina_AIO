# FM Sicurezza pre-intervento 1.0 - Windows PowerShell 5.1 - Windows 10/11
# Prima di un intervento che comporta riavvii (aggiornamenti firmware, riparazioni, reinstallazioni):
# controlla BitLocker/cifratura e Secure Boot, e offre di sospendere BitLocker per uno o piu' riavvii,
# cosi' il PC riparte senza chiedere la chiave di ripristino. Non disattiva nulla in modo permanente.
$ErrorActionPreference = 'Stop'
$FMVersion = '1.0.0'

# __FM_COMMON__

# Stato BitLocker tramite i cmdlet, con ripiego su manage-bde dove i cmdlet non ci sono (Windows Home).
function Get-FMBitLockerVolumes {
    $vols = New-Object 'System.Collections.Generic.List[object]'
    $haveCmdlet = [bool](Get-Command Get-BitLockerVolume -ErrorAction SilentlyContinue)
    if ($haveCmdlet) {
        foreach ($v in @(Get-BitLockerVolume -ErrorAction SilentlyContinue)) {
            $types = @($v.KeyProtector | ForEach-Object { "$($_.KeyProtectorType)" })
            $vols.Add([pscustomobject]@{
                Mount = "$($v.MountPoint)"; On = ("$($v.ProtectionStatus)" -eq 'On')
                Protectors = $types; HasTpm = [bool](@($types | Where-Object { $_ -like 'Tpm*' }).Count)
                Source = 'cmdlet'
            })
        }
        return $vols.ToArray()
    }
    # Ripiego manage-bde (nativo a 64 bit anche da PowerShell a 32 bit).
    $mbde = Get-FMSystemTool 'manage-bde.exe'
    if (-not (Test-Path -LiteralPath $mbde)) { return @() }
    $text = & $mbde -status 2>$null
    $cur = $null
    foreach ($line in $text) {
        if ($line -match '(?i)^Volume\s+([A-Z]:)') {
            if ($cur) { $vols.Add($cur) }
            $cur = [pscustomobject]@{ Mount = $Matches[1].ToUpperInvariant(); On = $false; Protectors = @(); HasTpm = $true; Source = 'manage-bde' }
        } elseif ($cur -and $line -match '(?i)Protection\s+Status.*:\s*(.+)$') {
            $cur.On = ($Matches[1] -match '(?i)\bOn\b|Attivata|Attiva')
        }
    }
    if ($cur) { $vols.Add($cur) }
    return $vols.ToArray()
}

function Get-FMSecureBootState {
    try { if (Confirm-SecureBootUEFI) { return 'attivo' } else { return 'disattivato' } }
    catch { return 'non disponibile (BIOS legacy o non UEFI)' }
}

function Invoke-FMSicurezza {
    Write-Host ('FM SICUREZZA PRE-INTERVENTO {0}' -f $FMVersion) -ForegroundColor Cyan
    if (-not (Test-FMAdmin)) { Write-Warning 'Avviare come amministratore.'; return }

    $sb = Get-FMSecureBootState
    Write-Host ("Secure Boot: {0}" -f $sb)

    $vols = @(Get-FMBitLockerVolumes)
    $enc = @($vols | Where-Object { $_.On })
    if (-not $enc.Count) {
        Write-Host 'BitLocker: nessun volume cifrato attivo.' -ForegroundColor Green
        Write-Host 'Nessuna sospensione necessaria: il PC riparte senza chiedere la chiave.'
        return
    }

    Write-Host ''
    Write-Host 'Volumi cifrati con BitLocker:' -ForegroundColor Yellow
    foreach ($v in $enc) {
        $prot = if ($v.Protectors.Count) { $v.Protectors -join ', ' } else { 'protezioni non elencabili' }
        Write-Host (' - {0}  [{1}]' -f $v.Mount, $prot)
    }

    # Senza TPM, al riavvio BitLocker chiede comunque chiave/PIN: la sospensione non eviterebbe il blocco.
    $senzaTpm = @($enc | Where-Object { $_.Source -eq 'cmdlet' -and -not $_.HasTpm })
    if ($senzaTpm.Count) {
        Write-Host ''
        $elenco = ($senzaTpm | ForEach-Object { $_.Mount }) -join ', '
        Write-Warning ("Questi volumi non hanno un protettore TPM, quindi chiederebbero comunque la chiave al riavvio: ${elenco}.")
        Write-Host 'Per questi tieni pronta la chiave di ripristino (account Microsoft / Azure AD / stampa) prima di riavviare.'
    }

    $sospendibili = @($enc | Where-Object { $_.Source -ne 'cmdlet' -or $_.HasTpm })
    if (-not $sospendibili.Count) {
        Write-Host ''
        Write-Host 'Nessun volume sospendibile in modo utile: procedere solo con la chiave di ripristino a portata di mano.' -ForegroundColor Yellow
        return
    }
    if (-not [bool](Get-Command Suspend-BitLocker -ErrorAction SilentlyContinue)) {
        Write-Host ''
        Write-Warning 'I cmdlet BitLocker non sono disponibili su questa edizione: sospendere da "manage-bde -protectors -disable C: -RebootCount N" o dal pannello BitLocker.'
        return
    }

    Write-Host ''
    if (-not (Read-FMYesNo 'Sospendere BitLocker per i riavvii dell''intervento? (s/n)')) { Write-Host 'Nessuna modifica.'; return }
    $n = 0
    while ($n -lt 1 -or $n -gt 15) {
        $a = "$(Read-Host 'Quanti riavvii coprire? (1-15, consigliato 1-2)')".Trim()
        if (-not [int]::TryParse($a, [ref]$n)) { $n = 0 }
        if ($n -lt 1 -or $n -gt 15) { Write-Host 'Indicare un numero tra 1 e 15.' }
    }

    foreach ($v in $sospendibili) {
        try {
            Suspend-BitLocker -MountPoint $v.Mount -RebootCount $n -ErrorAction Stop | Out-Null
            Write-Host ('Sospeso: {0} per {1} riavvio/i.' -f $v.Mount, $n) -ForegroundColor Green
        } catch {
            Write-Warning ('{0}: sospensione non riuscita: {1}' -f $v.Mount, $_.Exception.Message)
        }
    }
    Write-Host ''
    Write-Host 'BitLocker riprende da solo dopo i riavvii indicati, oppure subito con: Resume-BitLocker -MountPoint C:' -ForegroundColor Cyan
    Write-Host 'Verificare lo stato con: manage-bde -status' -ForegroundColor DarkCyan
}

Invoke-FMSicurezza
