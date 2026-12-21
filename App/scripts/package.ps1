$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceExe = Join-Path $projectRoot 'dist/i386-win32/ferrum_machina_m00.exe'
if (-not (Test-Path -LiteralPath $sourceExe)) { throw 'Eseguire prima la build i386.' }
$portableDir = Join-Path $projectRoot 'dist/Ferrum Machina M00a R3'
New-Item -ItemType Directory -Force -Path $portableDir | Out-Null
Copy-Item -LiteralPath $sourceExe -Destination (Join-Path $portableDir 'ferrum_machina_m00.exe')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/PORTABLE_README.txt') -Destination (Join-Path $portableDir 'LEGGIMI.txt')
$hash = Get-FileHash -LiteralPath (Join-Path $portableDir 'ferrum_machina_m00.exe') -Algorithm SHA256
[System.IO.File]::WriteAllText((Join-Path $portableDir 'SHA256.txt'), "$($hash.Hash)  ferrum_machina_m00.exe`n", [System.Text.UTF8Encoding]::new($false))
Write-Host "Distribuzione: $portableDir"
