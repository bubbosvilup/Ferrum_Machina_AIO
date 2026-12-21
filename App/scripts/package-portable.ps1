param(
  [string]$Name = 'Ferrum Machina M07 R4',
  [string]$Arsenal = ''
)
# Distribuzione portable con catalogo vuoto, documentazione FMP e kit chiavetta.
# -Arsenal: percorso facoltativo della cartella Arsenal (in Ferrum_Machina_AIO: ..\Arsenal); i pacchetti .fmp vengono copiati
# in Pacchetti\Arsenal per l'importazione dal menu CATALOGO (nessuna importazione automatica).
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceExe = Join-Path $projectRoot 'dist/i386-win32/FerrumMachina.exe'
if (-not (Test-Path -LiteralPath $sourceExe -PathType Leaf)) { throw 'Eseguire prima la build i386.' }
if ($Name -notmatch '^[A-Za-z0-9 ._-]+$') { throw "Nome distribuzione non valido: $Name" }

$portableDir = Join-Path $projectRoot "dist/$Name"
if (Test-Path -LiteralPath $portableDir) {
  throw "Distribuzione preesistente conservata: $portableDir"
}
# Senza -Force: anche una cartella creata dopo il controllo fa fallire il packaging.
New-Item -ItemType Directory -Path $portableDir | Out-Null
$catalogDir = Join-Path $portableDir 'Catalogo'
$packageDir = Join-Path $portableDir 'Pacchetti'
New-Item -ItemType Directory -Path $catalogDir, $packageDir | Out-Null
$utf8 = [Text.UTF8Encoding]::new($false)
foreach ($file in @('windows.json', 'macos.json', 'procedure.json')) {
  $key = if ($file -eq 'procedure.json') { 'procedures' } else { 'commands' }
  [IO.File]::WriteAllText((Join-Path $catalogDir $file), ('{"schema":1,"' + $key + '":[]}' + "`n"), $utf8)
}

Copy-Item -LiteralPath $sourceExe -Destination (Join-Path $portableDir 'FerrumMachina.exe')
# CRLF: leggibile anche dal Blocco note di XP/7.
$readme = [IO.File]::ReadAllText((Join-Path $projectRoot 'docs/PORTABLE_LEGGIMI.txt')) -replace "`r?`n", "`r`n"
[IO.File]::WriteAllText((Join-Path $portableDir 'LEGGIMI.txt'), $readme, $utf8)
foreach ($kitFile in @('FM_Avvia.cmd', 'FM_Chiudi.cmd')) {
  Copy-Item -LiteralPath (Join-Path $projectRoot "portable/$kitFile") -Destination (Join-Path $portableDir $kitFile)
}
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/M07_R2.md') -Destination $packageDir
$formatText = [IO.File]::ReadAllText((Join-Path $projectRoot 'docs/FMP_FORMAT.md'))
# La specifica sorgente conserva i collegamenti ai fixture, assenti nella portable.
$formatText = $formatText -replace '(?m)^- \[[^\r\n]+\]\(examples/[^\r\n]+\.fmp\)\.\r?\n', ''
$formatText = $formatText.Replace('## Esempi completi validi', '## Creare pacchetti')
[IO.File]::WriteAllText((Join-Path $packageDir 'FMP_FORMAT.md'), $formatText, $utf8)

$files = New-Object 'System.Collections.Generic.List[string]'
foreach ($f in @('FerrumMachina.exe', 'LEGGIMI.txt', 'FM_Avvia.cmd', 'FM_Chiudi.cmd', 'Catalogo/windows.json', 'Catalogo/macos.json', 'Catalogo/procedure.json', 'Pacchetti/FMP_FORMAT.md', 'Pacchetti/M07_R2.md')) { $files.Add($f) }

if ($Arsenal) {
  $arsenalWindows = Join-Path $Arsenal 'Windows'
  if (-not (Test-Path -LiteralPath $arsenalWindows -PathType Container)) { throw "Cartella Windows di Arsenal non trovata: $arsenalWindows" }
  $target = Join-Path $packageDir 'Arsenal'
  New-Item -ItemType Directory -Path $target | Out-Null
  foreach ($fmp in @(Get-ChildItem -LiteralPath $arsenalWindows -Recurse -File -Filter '*.fmp' | Sort-Object FullName)) {
    $sub = Split-Path -Leaf $fmp.DirectoryName
    $destDir = Join-Path $target $sub
    if (-not (Test-Path -LiteralPath $destDir)) { New-Item -ItemType Directory -Path $destDir | Out-Null }
    Copy-Item -LiteralPath $fmp.FullName -Destination $destDir
    $files.Add("Pacchetti/Arsenal/$sub/$($fmp.Name)")
  }
}

$lines = foreach ($file in $files) {
  $hash = Get-FileHash -LiteralPath (Join-Path $portableDir $file) -Algorithm SHA256
  "$($hash.Hash)  $file"
}
[IO.File]::WriteAllText((Join-Path $portableDir 'SHA256.txt'), ($lines -join "`n") + "`n", $utf8)
Write-Host "Distribuzione: $portableDir"
