param([Parameter(Mandatory=$true)][int]$TargetPid)
$ErrorActionPreference = 'Stop'
# Per un eseguibile i386 usare Windows PowerShell i386 (SysWOW64) anche su host x64.
(Get-Process -Id $TargetPid).Modules | Select-Object ModuleName,FileName | ConvertTo-Json
