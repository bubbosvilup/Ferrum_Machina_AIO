param([switch]$Build)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if ($Build) {
  New-Item -ItemType Directory -Force -Path (Join-Path $projectRoot 'build') | Out-Null
  Push-Location $projectRoot
  try {
    foreach ($project in @('src/FerrumMachina.lpi', 'tests/fm_catalog_tests.lpi', 'tests/fm_board_tests.lpi', 'tests/fm_board_refinement_tests.lpi')) {
      & C:\Lazarus\lazbuild.exe --pcp=build/lazarus-config --compiler=C:\Lazarus\fpc\3.2.2\bin\i386-win32\fpc.exe --build-all --cpu=i386 --os=win32 --widgetset=win32 --opt=-Xs $project *> (Join-Path $projectRoot "build/m04-$(Split-Path -Leaf $project).log")
      if ($LASTEXITCODE -ne 0) { throw "Build fallita: $project (vedere build/m04-*.log)" }
    }
  } finally { Pop-Location }
}
$testRoot = Join-Path $projectRoot ('build/M04 console ' + (Get-Date -Format yyyyMMdd-HHmmssfff))
foreach ($test in @('fm_catalog_tests', 'fm_board_tests', 'fm_board_refinement_tests')) {
  $scratch = Join-Path $testRoot $test
  New-Item -ItemType Directory -Path $scratch -Force | Out-Null
  Copy-Item -LiteralPath (Join-Path $projectRoot "dist/i386-win32/$test.exe") -Destination $scratch
  if ($test -eq 'fm_catalog_tests') {
    Copy-Item -LiteralPath (Join-Path $projectRoot 'Catalogo') -Destination $scratch -Recurse
  }
  & (Join-Path $scratch "$test.exe")
  if ($LASTEXITCODE -ne 0) { throw "Test fallito: $test" }
}
