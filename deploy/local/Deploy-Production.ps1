param(
    [switch]$BuildOnly,
    [switch]$Watch,
    [ValidateSet('api','portal','client','windows','android')][string[]]$Targets = @('api','portal','client','windows','android'),
    [switch]$SkipTests
)
$ErrorActionPreference = 'Stop'
if ($Watch -and ($BuildOnly -or $SkipTests -or $PSBoundParameters.ContainsKey('Targets'))) {
    throw 'Watch uses the full production release.'
}
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$homeDir = Join-Path $env:LOCALAPPDATA 'MagiqueDeploy'
$buildRoot = Join-Path $env:LOCALAPPDATA 'mqbuild'
$reports = Join-Path $homeDir 'reports'
New-Item -ItemType Directory -Force -Path $buildRoot,$reports | Out-Null
$configPath = Join-Path $homeDir 'production.xml'
if (!$BuildOnly -and !(Test-Path -LiteralPath $configPath)) {
    if ($Watch) { Write-Host 'Waiting for production configuration.'; return }
    throw 'Run Initialize-LocalRelease.ps1 to configure production access first.'
}
$config = if (!$BuildOnly) { Import-Clixml -LiteralPath $configPath } else { $null }
if (!$BuildOnly -and !$PSBoundParameters.ContainsKey('Targets') -and $config.EnabledTargets) {
    $Targets = @($config.EnabledTargets)
}
. (Join-Path $PSScriptRoot 'Publish-LocalRelease.ps1')
function Invoke-Native([string]$Program, [string[]]$Arguments) {
    $previousPreference = $ErrorActionPreference
    try {
        # Windows PowerShell 5.1 treats redirected native stderr as an error.
        $ErrorActionPreference = 'Continue'
        & $Program @Arguments
        $code = $LASTEXITCODE
    } finally { $ErrorActionPreference = $previousPreference }
    if ($code -ne 0) { throw "$Program failed with exit code $code." }
}
$results = [System.Collections.Generic.List[object]]::new()
function Invoke-Timed([string]$Name, [scriptblock]$Action) {
    $watch = [Diagnostics.Stopwatch]::StartNew()
    $status = 'success'
    try { & $Action } catch { $status = 'failed'; throw } finally {
        $watch.Stop()
        $entry = [pscustomobject]@{ Step = $Name; Seconds = [math]::Round($watch.Elapsed.TotalSeconds, 1); Status = $status }
        $results.Add($entry)
        Write-Host "$Name - $($entry.Seconds)s ($status)"
    }
}
$snapshot = $null
$total = [Diagnostics.Stopwatch]::StartNew()
$failed = $false
try {
    try {
        Invoke-Native git @('-C', $root, 'fetch', 'origin', 'main')
    } catch {
        # Retry DNS for this Git invocation only. HTTPS certificate verification remains enabled.
        $address = Resolve-DnsName github.com -Server 1.1.1.1 -Type A -DnsOnly -ErrorAction Stop |
            Where-Object IPAddress | Select-Object -First 1 -ExpandProperty IPAddress
        $parsed = $null
        if (!$address -or ![Net.IPAddress]::TryParse($address, [ref]$parsed)) { throw 'GitHub DNS lookup failed.' }
        Invoke-Native git @('-c', "http.curloptResolve=github.com:443:$address", '-C', $root, 'fetch', 'origin', 'main')
    }
    $sha = (& git -C $root rev-parse FETCH_HEAD).Trim()
    if ($LASTEXITCODE -ne 0 -or $sha -notmatch '^[a-f0-9]{40}$') { throw 'Could not resolve main.' }
    $pending = @($Targets | Where-Object {
        $BuildOnly -or !(Test-Path -LiteralPath (Join-Path $homeDir "done-$sha-$_"))
    })
    if ($pending.Count -eq 0) { Write-Host "Already deployed $sha"; return }
    if (!$BuildOnly) {
        $requiredTools = @('git','tar','ssh','scp')
        if ($Targets -contains 'api') { $requiredTools += @('dotnet','docker') }
        if (@($Targets | Where-Object { $_ -ne 'api' }).Count) { $requiredTools += 'flutter' }
        if (@($Targets | Where-Object { $_ -in @('portal','client') }).Count) { $requiredTools += 'npx' }
        if ($Targets -contains 'windows') { $requiredTools += 'python' }
        foreach ($tool in $requiredTools) {
            if (!(Get-Command $tool -ErrorAction SilentlyContinue)) { throw "Required tool missing: $tool" }
        }
        if ($Targets -contains 'windows' -and !(Test-Path -LiteralPath $config.InnoCompiler -PathType Leaf)) { throw 'Inno Setup compiler missing.' }
        if ($Targets -contains 'android' -and !(Test-Path -LiteralPath $config.AndroidKeystore -PathType Leaf)) { throw 'Android keystore missing.' }
        if ($Targets -contains 'api') { Invoke-Native docker @('info','--format','{{.ServerVersion}}') }
    }
    $snapshot = Join-Path $buildRoot ("r" + [guid]::NewGuid().ToString('N').Substring(0,8))
    New-Item -ItemType Directory -Path $snapshot | Out-Null
    $archive = Join-Path $snapshot 'source.tar'
    Invoke-Timed 'Snapshot' {
        Invoke-Native git @('-C', $root, 'archive', '--format=tar', '-o', $archive, $sha)
        Invoke-Native tar @('-xf', $archive, '-C', $snapshot)
        Remove-Item -LiteralPath $archive
    }
    Push-Location $snapshot
    try {
        if (@($pending | Where-Object { $_ -ne 'api' }).Count -gt 0) {
            Invoke-Timed 'Flutter dependencies' { Invoke-Native flutter @('pub','get') }
        }
        if (!$SkipTests) {
            if ($pending -contains 'api') {
                Invoke-Timed 'Backend tests' { Invoke-Native dotnet @('test','backend/Magique.Backend.slnx','-c','Release') }
            }
            if (@($pending | Where-Object { $_ -ne 'api' }).Count -gt 0) {
                Invoke-Timed 'Flutter analysis' { Invoke-Native flutter @('analyze','--no-fatal-infos','packages','apps') }
                foreach ($directory in @('packages/magique_core','packages/magique_bar_ui','apps/magique_portal','apps/magique_pos','apps/magique_client','apps/magique_ops')) {
                    Invoke-Timed "Tests $directory" {
                        Push-Location $directory
                        try { Invoke-Native flutter @('test','--no-pub') } finally { Pop-Location }
                    }
                }
            }
        }
        foreach ($target in $pending) {
          try {
            Invoke-Timed "Build $target" {
                switch ($target) {
                    'api' {
                        Invoke-Native dotnet @('publish','backend/src/Magique.Api/Magique.Api.csproj','-c','Release','-o','artifacts/api')
                    }
                    'portal' { Invoke-LocalFlutterBuild 'apps/magique_portal' @('build','web','--release','--no-tree-shake-icons','--dart-define=API_URL=https://api.magiquegroup.com') }
                    'client' { Invoke-LocalFlutterBuild 'apps/magique_client' @('build','web','--release','--no-tree-shake-icons','--dart-define=API_URL=https://api.magiquegroup.com') }
                    'windows' { Invoke-LocalFlutterBuild 'apps/magique_pos' @('build','windows','--release','--no-tree-shake-icons','--dart-define=API_URL=https://api.magiquegroup.com') }
                    'android' {
                        $number = [int](1000000 + [math]::Floor(([DateTime]::UtcNow - [datetime]'2020-01-01').TotalMinutes))
                        $version = "2.0.0+$number"
                        Invoke-LocalFlutterBuild 'apps/magique_pos' @('build','apk','--release','--no-tree-shake-icons',"--build-number=$number","--dart-define=APP_VERSION=$version",'--dart-define=API_URL=https://api.magiquegroup.com')
                        Set-Content -LiteralPath (Join-Path $snapshot 'android-version.txt') -Value $version -Encoding Ascii
                    }
                }
            }
            if (!$BuildOnly) {
                Invoke-Timed "Publish $target" { Publish-LocalTarget $target $snapshot $sha $config }
                Set-Content -LiteralPath (Join-Path $homeDir "done-$sha-$target") -Value ([DateTime]::UtcNow.ToString('o'))
            }
          } catch {
            if (!$BuildOnly) { throw }
            $failed = $true
            Write-Warning "$target benchmark failed: $($_.Exception.Message)"
          }
        }
    } finally { Pop-Location }
} catch {
    $failed = $true
    Write-Error -Message $_.Exception.Message -ErrorAction Continue
} finally {
    $total.Stop()
    $report = [pscustomobject]@{ Utc = [DateTime]::UtcNow.ToString('o'); Commit = $sha; BuildOnly = [bool]$BuildOnly;
        Success = !$failed; TotalSeconds = [math]::Round($total.Elapsed.TotalSeconds,1); Steps = $results }
    $reportPath = Join-Path $reports ("release-" + [DateTime]::UtcNow.ToString('yyyyMMdd-HHmmss') + '.json')
    $report | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath $reportPath
    Write-Host "Total $([math]::Round($total.Elapsed.TotalMinutes,1)) minutes. Report: $reportPath"
    if ($snapshot -and (Test-Path -LiteralPath $snapshot)) {
        $resolved = (Resolve-Path -LiteralPath $snapshot).Path
        $parent = (Resolve-Path -LiteralPath $buildRoot).Path
        if ((Split-Path -Parent $resolved) -ne $parent -or (Split-Path -Leaf $resolved) -notmatch '^r[a-f0-9]{8}$') {
            throw 'Unexpected build directory; cleanup refused.'
        }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
}
if ($failed) { exit 1 }
