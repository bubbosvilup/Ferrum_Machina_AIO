$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
# Solo programmi console: nessuna finestra, mouse, tastiera o appunti.
$testRoot = Join-Path $projectRoot ('build/headless ' + (Get-Date -Format yyyyMMdd-HHmmssfff))
foreach ($test in @('fm_storage_tests', 'fm_jobs_tests', 'fm_board_tests')) {
  $scratch = Join-Path $testRoot $test
  New-Item -ItemType Directory -Path $scratch -Force | Out-Null
  Copy-Item -LiteralPath (Join-Path $projectRoot "dist/i386-win32/$test.exe") -Destination $scratch
  & (Join-Path $scratch "$test.exe")
  if ($LASTEXITCODE -ne 0) { throw "Test fallito: $test" }
}
