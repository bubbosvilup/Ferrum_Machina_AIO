$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceExe = Join-Path $projectRoot 'dist/i386-win32/fm_layout_tests.exe'
if (-not (Test-Path -LiteralPath $sourceExe)) { throw 'Eseguire prima la build i386.' }
$testDir = Join-Path $projectRoot ('build/layout-test-' + (Get-Date -Format 'yyyyMMdd-HHmmssfff'))
New-Item -ItemType Directory -Path $testDir | Out-Null
Copy-Item -LiteralPath $sourceExe -Destination $testDir
& (Join-Path $testDir 'fm_layout_tests.exe')
if ($LASTEXITCODE -ne 0) { throw "Test layout fallito (codice $LASTEXITCODE). Dati: $testDir" }
Write-Host "Artefatti di test: $testDir"
