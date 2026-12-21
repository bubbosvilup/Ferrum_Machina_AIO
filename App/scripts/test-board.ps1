$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
foreach ($test in @('fm_board_tests', 'fm_workspace_tests')) {
  $scratch = Join-Path $projectRoot ("build/M03 banco citt$([char]0xE0) $([char]0x3A9) " + $test + ' ' + (Get-Date -Format yyyyMMdd-HHmmssfff))
  New-Item -ItemType Directory -Path $scratch | Out-Null
  Copy-Item -LiteralPath (Join-Path $projectRoot "dist/i386-win32/$test.exe") -Destination $scratch
  if ($test -eq 'fm_workspace_tests') {
    Copy-Item -LiteralPath (Join-Path $projectRoot 'Catalogo') -Destination $scratch -Recurse
  }
  & (Join-Path $scratch "$test.exe")
  if ($LASTEXITCODE -ne 0) { throw "Test fallito: $test" }
  Write-Host "Dati sintetici conservati: $scratch"
}
