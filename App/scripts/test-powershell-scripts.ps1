param([switch]$Build)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
if ($Build) {
  New-Item -ItemType Directory -Force -Path (Join-Path $projectRoot 'build') | Out-Null
  Push-Location $projectRoot
  try {
    foreach ($project in @('src/FerrumMachina.lpi', 'tests/fm_powershell_scripts_tests.lpi')) {
      & C:\Lazarus\lazbuild.exe --pcp=build/lazarus-config --compiler=C:\Lazarus\fpc\3.2.2\bin\i386-win32\fpc.exe --build-all --cpu=i386 --os=win32 --widgetset=win32 --opt=-Xs $project *> (Join-Path $projectRoot "build/m07-r2-$(Split-Path -Leaf $project).log")
      if ($LASTEXITCODE -ne 0) { throw "Build fallita: $project (vedere build/m07-r2-*.log)" }
    }
  } finally { Pop-Location }
}
$scratch = Join-Path $projectRoot ('build/M07 R2 console ' + (Get-Date -Format yyyyMMdd-HHmmssfff))
New-Item -ItemType Directory -Force -Path $scratch | Out-Null
Copy-Item -LiteralPath (Join-Path $projectRoot 'dist/i386-win32/fm_powershell_scripts_tests.exe') -Destination $scratch
Copy-Item -LiteralPath (Join-Path $projectRoot 'Catalogo') -Destination $scratch -Recurse
& (Join-Path $scratch 'fm_powershell_scripts_tests.exe')
if ($LASTEXITCODE -ne 0) { throw 'Test script PowerShell estesi fallito' }
