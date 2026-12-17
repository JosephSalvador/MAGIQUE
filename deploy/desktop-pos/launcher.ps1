$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$base = 'https://api.magiquegroup.com/api/v1/desktop/pos'
$root = Join-Path $env:LOCALAPPDATA 'Magique\BarPOS'
$versions = Join-Path $root 'versions'
New-Item -ItemType Directory -Force -Path $versions | Out-Null
$active = Join-Path $root 'active.txt'
$lastCheckFile = Join-Path $root 'last_check.txt'
$today = (Get-Date).ToString('yyyy-MM-dd')

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.Windows.Forms.Application]::EnableVisualStyles()

function New-UpdateWindow {
    $form = New-Object System.Windows.Forms.Form
    $form.Text = 'Magique Bar POS — Updating'
    $form.Size = New-Object System.Drawing.Size(460, 200)
    $form.StartPosition = 'CenterScreen'
    $form.FormBorderStyle = 'FixedDialog'
    $form.ControlBox = $false
    $form.TopMost = $true
    $form.BackColor = [System.Drawing.Color]::White
    $iconPath = Join-Path $PSScriptRoot 'app_icon.ico'
    if (Test-Path -LiteralPath $iconPath) {
        try { $form.Icon = New-Object System.Drawing.Icon($iconPath) } catch {}
    }

    $title = New-Object System.Windows.Forms.Label
    $title.Text = 'Magique Bar POS is updating — please wait...'
    $title.Font = New-Object System.Drawing.Font('Segoe UI', 12, [System.Drawing.FontStyle]::Bold)
    $title.ForeColor = [System.Drawing.Color]::FromArgb(15, 23, 42)
    $title.Location = New-Object System.Drawing.Point(22, 20)
    $title.Size = New-Object System.Drawing.Size(400, 26)
    $form.Controls.Add($title)

    $subtitle = New-Object System.Windows.Forms.Label
    $subtitle.Text = 'Inasasisha Magique Bar POS — tafadhali subiri. Programu itafunguka yenyewe.'
    $subtitle.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $subtitle.ForeColor = [System.Drawing.Color]::FromArgb(71, 85, 105)
    $subtitle.Location = New-Object System.Drawing.Point(22, 50)
    $subtitle.Size = New-Object System.Drawing.Size(400, 22)
    $form.Controls.Add($subtitle)

    $bar = New-Object System.Windows.Forms.ProgressBar
    $bar.Location = New-Object System.Drawing.Point(22, 86)
    $bar.Size = New-Object System.Drawing.Size(400, 24)
    $bar.Minimum = 0
    $bar.Maximum = 100
    $bar.Style = 'Marquee'
    $bar.MarqueeAnimationSpeed = 25
    $form.Controls.Add($bar)

    $status = New-Object System.Windows.Forms.Label
    $status.Text = 'Preparing update... / Inaandaa sasisho...'
    $status.Font = New-Object System.Drawing.Font('Segoe UI', 9)
    $status.ForeColor = [System.Drawing.Color]::FromArgb(30, 64, 175)
    $status.Location = New-Object System.Drawing.Point(22, 120)
    $status.Size = New-Object System.Drawing.Size(400, 24)
    $form.Controls.Add($status)

    $form.Show()
    $form.Refresh()
    [System.Windows.Forms.Application]::DoEvents()

    return @{ Form = $form; Bar = $bar; Status = $status }
}

function Set-UpdateProgress($ui, [string]$text, [int]$percent = -1) {
    if ($null -eq $ui) { return }
    $ui.Status.Text = $text
    if ($percent -ge 0 -and $percent -le 100) {
        if ($ui.Bar.Style -ne 'Continuous') { $ui.Bar.Style = 'Continuous' }
        $ui.Bar.Value = $percent
    } else {
        if ($ui.Bar.Style -ne 'Marquee') { $ui.Bar.Style = 'Marquee' }
    }
    $ui.Form.Refresh()
    [System.Windows.Forms.Application]::DoEvents()
}

function Close-UpdateWindow($ui) {
    if ($null -ne $ui -and $null -ne $ui.Form -and -not $ui.Form.IsDisposed) {
        $ui.Form.Close()
        $ui.Form.Dispose()
    }
}

function Download-BundleWithProgress([string]$url, [string]$outFile, $ui) {
    $req = [System.Net.HttpWebRequest]::Create($url)
    $req.Timeout = 30000
    $req.ReadWriteTimeout = 180000
    $resp = $req.GetResponse()
    try {
        $total = $resp.ContentLength
        $inStream = $resp.GetResponseStream()
        $outStream = [System.IO.File]::Create($outFile)
        try {
            $buffer = New-Object byte[] 65536
            [long]$downloaded = 0
            $lastTick = [Environment]::TickCount
            while (($read = $inStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                $outStream.Write($buffer, 0, $read)
                $downloaded += $read
                $now = [Environment]::TickCount
                if (($now - $lastTick) -ge 100) {
                    $lastTick = $now
                    $mb = [math]::Round($downloaded / 1MB, 1)
                    if ($total -gt 0) {
                        $pct = [int][math]::Min(100, [math]::Floor(($downloaded * 100.0) / $total))
                        $totalMb = [math]::Round($total / 1MB, 1)
                        Set-UpdateProgress $ui "Downloading update: $pct% ($mb / $totalMb MB) — please wait..." $pct
                    } else {
                        Set-UpdateProgress $ui "Downloading update: $mb MB — please wait..." -1
                    }
                }
            }
        } finally {
            $outStream.Dispose()
            $inStream.Dispose()
        }
    } finally {
        $resp.Dispose()
    }
}

function Expand-ArchiveWithProgress([string]$archive, [string]$destDir, $ui) {
    $destFull = [System.IO.Path]::GetFullPath($destDir)
    if (-not $destFull.EndsWith([System.IO.Path]::DirectorySeparatorChar)) {
        $destFull += [System.IO.Path]::DirectorySeparatorChar
    }
    New-Item -ItemType Directory -Force -Path $destDir | Out-Null
    $zip = [System.IO.Compression.ZipFile]::OpenRead($archive)
    try {
        $entries = $zip.Entries
        $count = $entries.Count
        $i = 0
        $lastTick = [Environment]::TickCount
        foreach ($entry in $entries) {
            $i++
            $targetPath = [System.IO.Path]::GetFullPath((Join-Path $destDir $entry.FullName))
            if (-not $targetPath.StartsWith($destFull, [System.StringComparison]::OrdinalIgnoreCase)) {
                throw 'Unsafe path in POS bundle.'
            }
            if ([string]::IsNullOrEmpty($entry.Name)) {
                New-Item -ItemType Directory -Force -Path $targetPath | Out-Null
            } else {
                $parent = Split-Path -Parent $targetPath
                if (-not (Test-Path -LiteralPath $parent)) {
                    New-Item -ItemType Directory -Force -Path $parent | Out-Null
                }
                [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $targetPath, $true)
            }
            $now = [Environment]::TickCount
            if ($count -gt 0 -and (($now - $lastTick) -ge 100 -or $i -eq $count)) {
                $lastTick = $now
                $pct = [int][math]::Min(100, [math]::Floor(($i * 100.0) / $count))
                Set-UpdateProgress $ui "Installing update: $pct% — please wait..." $pct
            }
        }
    } finally {
        $zip.Dispose()
    }
}

function Install-Bundle([string]$hash, [string]$archive, $ui = $null) {
    if ($hash -notmatch '^[a-f0-9]{64}$') { throw 'Invalid release hash.' }
    Set-UpdateProgress $ui 'Verifying update integrity... / Inahakiki sasisho...' -1
    if ((Get-FileHash -Algorithm SHA256 -LiteralPath $archive).Hash.ToLowerInvariant() -ne $hash) {
        throw 'Release checksum mismatch.'
    }
    $dest = Join-Path $versions $hash
    if (-not (Test-Path -LiteralPath (Join-Path $dest 'magique_pos.exe'))) {
        $temp = Join-Path $versions ([Guid]::NewGuid().ToString('N'))
        Expand-ArchiveWithProgress $archive $temp $ui
        if (-not (Test-Path -LiteralPath (Join-Path $temp 'magique_pos.exe'))) { throw 'Invalid POS bundle.' }
        Move-Item -LiteralPath $temp -Destination $dest
    }
    Set-Content -LiteralPath $active -Value $hash -Encoding ascii
}

function Test-ActiveInstalled {
    if (-not (Test-Path -LiteralPath $active)) { return $false }
    $cur = (Get-Content -Raw -LiteralPath $active).Trim()
    if ($cur -notmatch '^[a-f0-9]{64}$') { return $false }
    return (Test-Path -LiteralPath (Join-Path (Join-Path $versions $cur) 'magique_pos.exe'))
}

$mutex = New-Object System.Threading.Mutex($false, 'Local\MagiqueBarPOSUpdater')
$locked = $mutex.WaitOne(0)
if (-not $locked) {
    $mutex.Dispose()
    [System.Windows.Forms.MessageBox]::Show(
        "Magique Bar POS is currently updating. Please wait a moment and try again.`r`n`r`nMagique Bar POS inasasishwa kwa sasa. Tafadhali subiri kidogo.",
        'Magique Bar POS — Updating',
        [System.Windows.Forms.MessageBoxButtons]::OK,
        [System.Windows.Forms.MessageBoxIcon]::Information
    ) | Out-Null
    exit 0
}

$ui = $null
try {
    if (-not (Test-ActiveInstalled)) {
        $seed = Join-Path $PSScriptRoot 'seed'
        $seedManifest = Join-Path $seed 'manifest.json'
        if (Test-Path -LiteralPath $seedManifest) {
            $seedRelease = Get-Content -Raw -LiteralPath $seedManifest | ConvertFrom-Json
            $seedHash = [string]$seedRelease.sha256
            if ($seedHash -notmatch '^[a-f0-9]{64}$') { throw 'Invalid seed manifest.' }
            $ui = New-UpdateWindow
            Set-UpdateProgress $ui 'Setting up Magique Bar POS for first launch...' -1
            Install-Bundle $seedHash (Join-Path $seed "$seedHash.zip") $ui
            Close-UpdateWindow $ui
            $ui = $null
        }
    }

    $checkedToday = $false
    if ((Test-ActiveInstalled) -and (Test-Path -LiteralPath $lastCheckFile)) {
        $lastDate = (Get-Content -Raw -LiteralPath $lastCheckFile).Trim()
        if ($lastDate -eq $today) {
            $checkedToday = $true
        }
    }

    if (-not $checkedToday) {
        try {
            $manifest = Invoke-RestMethod -Uri "$base/manifest" -TimeoutSec 15
            $hash = [string]$manifest.sha256
            if ($hash -notmatch '^[a-f0-9]{64}$') { throw 'Invalid release manifest.' }

            if (-not (Test-Path -LiteralPath (Join-Path (Join-Path $versions $hash) 'magique_pos.exe'))) {
                $ui = New-UpdateWindow
                Set-UpdateProgress $ui 'New update found! Downloading... / Sasisho jipya limepatikana!' 0
                $archive = Join-Path $root 'download.zip'
                Download-BundleWithProgress "$base/bundle/$hash" $archive $ui
                Install-Bundle $hash $archive $ui
                if (Test-Path -LiteralPath $archive) {
                    Remove-Item -LiteralPath $archive -Force -ErrorAction SilentlyContinue
                }
                Set-UpdateProgress $ui 'Update complete! Opening Magique Bar POS...' 100
                Start-Sleep -Milliseconds 600
            } else {
                Set-Content -LiteralPath $active -Value $hash -Encoding ascii
            }

            Set-Content -LiteralPath $lastCheckFile -Value $today -Encoding ascii
        } catch {
            # Keep the last verified release available during an outage.
            if (-not (Test-ActiveInstalled)) {
                $seed = Join-Path $PSScriptRoot 'seed'
                $seedManifest = Join-Path $seed 'manifest.json'
                if (Test-Path -LiteralPath $seedManifest) {
                    $seedRelease = Get-Content -Raw -LiteralPath $seedManifest | ConvertFrom-Json
                    $seedHash = [string]$seedRelease.sha256
                    if ($seedHash -notmatch '^[a-f0-9]{64}$') { throw 'Invalid seed manifest.' }
                    Install-Bundle $seedHash (Join-Path $seed "$seedHash.zip") $ui
                }
            }
        }
    }
} finally {
    Close-UpdateWindow $ui
    $mutex.ReleaseMutex()
    $mutex.Dispose()
}

$selected = (Get-Content -Raw -LiteralPath $active).Trim()
if ($selected -notmatch '^[a-f0-9]{64}$') { throw 'Invalid installed release.' }
$exe = Join-Path (Join-Path $versions $selected) 'magique_pos.exe'
Start-Process -FilePath $exe -WorkingDirectory (Split-Path $exe -Parent)
