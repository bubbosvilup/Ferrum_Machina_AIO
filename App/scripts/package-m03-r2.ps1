$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceExe = Join-Path $projectRoot 'dist/i386-win32/FerrumMachina.exe'
if (-not (Test-Path -LiteralPath $sourceExe)) { throw 'Eseguire prima la build i386.' }
$portableDir = Join-Path $projectRoot 'dist/Ferrum Machina M03 R2'
New-Item -ItemType Directory -Force -Path $portableDir | Out-Null
Copy-Item -LiteralPath $sourceExe -Destination (Join-Path $portableDir 'FerrumMachina.exe')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/M03_R2_PORTABLE_README.txt') -Destination (Join-Path $portableDir 'LEGGIMI.txt')
$hash = Get-FileHash -LiteralPath (Join-Path $portableDir 'FerrumMachina.exe') -Algorithm SHA256
[System.IO.File]::WriteAllText((Join-Path $portableDir 'SHA256.txt'), "$($hash.Hash)  FerrumMachina.exe`n", [System.Text.UTF8Encoding]::new($false))
Write-Host "Distribuzione: $portableDir"
