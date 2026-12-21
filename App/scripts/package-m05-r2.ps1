$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$sourceExe = Join-Path $projectRoot 'dist/i386-win32/FerrumMachina.exe'
if (-not (Test-Path -LiteralPath $sourceExe)) { throw 'Eseguire prima la build i386.' }
$portableDir = Join-Path $projectRoot 'dist/Ferrum Machina M05 R2'
$catalogDir = Join-Path $portableDir 'Catalogo'
New-Item -ItemType Directory -Force -Path $catalogDir | Out-Null
# Conservare eventuali cataloghi modificati dal tecnico nelle distribuzioni esistenti.
foreach ($file in @('windows.json', 'macos.json', 'procedure.json')) {
  $source = Join-Path $projectRoot "Catalogo/$file"
  $target = Join-Path $catalogDir $file
  if (Test-Path -LiteralPath $target) {
    if ((Get-FileHash -LiteralPath $target).Hash -ne (Get-FileHash -LiteralPath $source).Hash) {
      throw "Catalogo preesistente diverso, conservato: $target. Preparare una nuova cartella di distribuzione."
    }
  }
}
Copy-Item -LiteralPath $sourceExe -Destination (Join-Path $portableDir 'FerrumMachina.exe')
Copy-Item -LiteralPath (Join-Path $projectRoot 'docs/M05_R2_PORTABLE_README.txt') -Destination (Join-Path $portableDir 'LEGGIMI.txt')
foreach ($file in @('windows.json', 'macos.json', 'procedure.json')) {
  Copy-Item -LiteralPath (Join-Path $projectRoot "Catalogo/$file") -Destination (Join-Path $catalogDir $file)
}
$lines = foreach ($file in @('FerrumMachina.exe', 'Catalogo/windows.json', 'Catalogo/macos.json', 'Catalogo/procedure.json')) {
  $hash = Get-FileHash -LiteralPath (Join-Path $portableDir $file) -Algorithm SHA256
  "$($hash.Hash)  $file"
}
[IO.File]::WriteAllText((Join-Path $portableDir 'SHA256.txt'), ($lines -join "`n")+"`n", [Text.UTF8Encoding]::new($false))
Write-Host "Distribuzione: $portableDir"
