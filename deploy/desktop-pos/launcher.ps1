$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
trap {
    Add-Type -AssemblyName PresentationFramework
    [System.Windows.MessageBox]::Show($_.Exception.Message, 'Magique Bar POS') | Out-Null
    exit 1
}
$base = 'https://api.magiquegroup.com/api/v1/desktop/pos'
$root = Join-Path $env:LOCALAPPDATA 'Magique\BarPOS'
$versions = Join-Path $root 'versions'
New-Item -ItemType Directory -Force -Path $versions | Out-Null
$active = Join-Path $root 'active.txt'

function Install-Bundle([string]$hash, [string]$archive) {
    if ($hash -notmatch '^[a-f0-9]{64}$') { throw 'Invalid release hash.' }
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash.ToLowerInvariant() -ne $hash) {
        throw 'Release checksum mismatch.'
    }
    $dest = Join-Path $versions $hash
    if (-not (Test-Path -LiteralPath (Join-Path $dest 'magique_pos.exe'))) {
        $temp = Join-Path $versions ([Guid]::NewGuid().ToString('N'))
        Expand-Archive -LiteralPath $archive -DestinationPath $temp
        if (-not (Test-Path -LiteralPath (Join-Path $temp 'magique_pos.exe'))) { throw 'Invalid POS bundle.' }
        Move-Item -LiteralPath $temp -Destination $dest
    }
    Set-Content -LiteralPath $active -Value $hash -Encoding ascii
}

$mutex = New-Object System.Threading.Mutex($false, 'Local\MagiqueBarPOSUpdater')
$locked = $mutex.WaitOne(210000)
if (-not $locked) { $mutex.Dispose(); throw 'Another update is in progress.' }
try {
  if (-not (Test-Path -LiteralPath $active) -or
      !(Test-Path -LiteralPath (Join-Path (Join-Path $versions ((Get-Content -Raw -LiteralPath $active).Trim())) 'magique_pos.exe'))) {
    $seed = Join-Path $PSScriptRoot 'seed'
    $seedManifest = Join-Path $seed 'manifest.json'
    if (Test-Path -LiteralPath $seedManifest) {
        $seedRelease = Get-Content -Raw -LiteralPath $seedManifest | ConvertFrom-Json
        $seedHash = [string]$seedRelease.sha256
        if ($seedHash -notmatch '^[a-f0-9]{64}$') { throw 'Invalid seed manifest.' }
        Install-Bundle $seedHash (Join-Path $seed "$seedHash.zip")
    }
  }
  try {
    $manifest = Invoke-RestMethod -Uri "$base/manifest" -TimeoutSec 15
    $hash = [string]$manifest.sha256
    if ($hash -notmatch '^[a-f0-9]{64}$') { throw 'Invalid release manifest.' }
    if (-not (Test-Path -LiteralPath (Join-Path (Join-Path $versions $hash) 'magique_pos.exe'))) {
        $archive = Join-Path $root 'download.zip'
        Invoke-WebRequest -UseBasicParsing -Uri "$base/bundle/$hash" -OutFile $archive -TimeoutSec 180
        Install-Bundle $hash $archive
    } else {
        Set-Content -LiteralPath $active -Value $hash -Encoding ascii
    }
  } catch {
    # Keep the last verified release available during an outage.
    if (-not (Test-Path -LiteralPath $active) -or
      !(Test-Path -LiteralPath (Join-Path (Join-Path $versions ((Get-Content -Raw -LiteralPath $active).Trim())) 'magique_pos.exe'))) {
        $seed = Join-Path $PSScriptRoot 'seed'
        $manifest = Get-Content -Raw -LiteralPath (Join-Path $seed 'manifest.json') | ConvertFrom-Json
        $hash = [string]$manifest.sha256
        if ($hash -notmatch '^[a-f0-9]{64}$') { throw 'Invalid seed manifest.' }
        Install-Bundle $hash (Join-Path $seed "$hash.zip")
    }
  }
} finally {
    $mutex.ReleaseMutex()
    $mutex.Dispose()
}
$selected = (Get-Content -Raw -LiteralPath $active).Trim()
if ($selected -notmatch '^[a-f0-9]{64}$') { throw 'Invalid installed release.' }
$exe = Join-Path (Join-Path $versions $selected) 'magique_pos.exe'
$pos = Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe -Parent) -PassThru
if ($pos.WaitForExit(5000) -and $pos.ExitCode -ne 0) { throw "POS stopped at startup. Windows code: $($pos.ExitCode)" }
