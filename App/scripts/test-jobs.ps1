$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
foreach ($test in @('fm_jobs_tests', 'fm_job_forms_tests')) {
  $scratch = Join-Path $projectRoot ("build/M02 dati citt$([char]0xE0) $([char]0x3A9) " + $test + ' ' + (Get-Date -Format yyyyMMdd-HHmmssfff))
  New-Item -ItemType Directory -Path $scratch | Out-Null
  Copy-Item -LiteralPath (Join-Path $projectRoot "dist/i386-win32/$test.exe") -Destination $scratch
  & (Join-Path $scratch "$test.exe")
  if ($LASTEXITCODE -ne 0) { throw "Test fallito: $test" }
  Write-Host "Dati sintetici conservati: $scratch"
}
