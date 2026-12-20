$ErrorActionPreference = 'Continue'
$logDir = Join-Path $env:LOCALAPPDATA 'MagiqueDeploy\logs'
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$log = Join-Path $logDir 'watcher.log'
if ((Test-Path -LiteralPath $log) -and (Get-Item -LiteralPath $log).Length -gt 5MB) {
    Move-Item -LiteralPath $log -Destination (Join-Path $logDir 'watcher.previous.log') -Force
}
Add-Content -LiteralPath $log -Encoding UTF8 -Value ("Run " + [DateTime]::UtcNow.ToString('o'))
$global:LASTEXITCODE = 0
& (Join-Path $PSScriptRoot 'Deploy-Production.ps1') -Watch *>&1 | Out-File -FilePath $log -Append -Encoding UTF8
exit $LASTEXITCODE
