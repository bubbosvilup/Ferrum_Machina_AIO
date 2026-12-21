$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceExe = Join-Path $projectRoot 'dist/i386-win32/FerrumMachina.exe'
if (-not (Test-Path -LiteralPath $sourceExe -PathType Leaf)) { throw 'Eseguire prima la build i386.' }

$portableDir = Join-Path $projectRoot 'dist/Ferrum Machina M07 R3'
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
  [IO.File]::WriteAllText((Join-Path $catalogDir $file), ('{"schema":1,"' + $key + '":[]}'+ "`n"), $utf8)
}

Copy-Item -LiteralPath $sourceExe -Destination (Join-Path $portableDir 'FerrumMachina.exe')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/M07_R3_PORTABLE_README.txt') -Destination (Join-Path $portableDir 'LEGGIMI.txt')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/M07_R2.md') -Destination $packageDir
$formatText = [IO.File]::ReadAllText((Join-Path $projectRoot 'docs/FMP_FORMAT.md'))
# La specifica sorgente conserva i collegamenti ai fixture, assenti nella portable.
$formatText = $formatText -replace '(?m)^- \[[^\r\n]+\]\(examples/[^\r\n]+\.fmp\)\.\r?\n',''
$formatText = $formatText.Replace('## Esempi completi validi','## Creare pacchetti')
[IO.File]::WriteAllText((Join-Path $packageDir 'FMP_FORMAT.md'), $formatText, $utf8)

$lines = foreach ($file in @('FerrumMachina.exe', 'LEGGIMI.txt', 'Catalogo/windows.json', 'Catalogo/macos.json', 'Catalogo/procedure.json', 'Pacchetti/FMP_FORMAT.md', 'Pacchetti/M07_R2.md')) {
  $hash = Get-FileHash -LiteralPath (Join-Path $portableDir $file) -Algorithm SHA256
  "$($hash.Hash)  $file"
}
[IO.File]::WriteAllText((Join-Path $portableDir 'SHA256.txt'), ($lines -join "`n") + "`n", $utf8)
Write-Host "Distribuzione: $portableDir"
