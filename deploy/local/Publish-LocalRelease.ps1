$script:LocalReleaseTools = $PSScriptRoot

function Invoke-LocalFlutterBuild([string]$Directory, [string[]]$Arguments) {
    Push-Location $Directory
    try { Invoke-Native flutter $Arguments } finally { Pop-Location }
}

function Write-ReleaseText([string]$Path, [string]$Text) {
    [IO.File]::WriteAllText($Path, $Text.Replace("`r`n","`n"), [Text.UTF8Encoding]::new($false))
}

function Copy-ReleaseScript([string]$Source, [string]$Destination) {
    Write-ReleaseText $Destination ([IO.File]::ReadAllText($Source))
}

function Get-ReleaseSshArgs($Config) {
    if ($Config.HostName -notmatch '^[a-zA-Z0-9.-]+$' -or $Config.UserName -notmatch '^[a-z_][a-z0-9_-]*$' -or
        $Config.DeployDir -notmatch '^/[a-zA-Z0-9_./-]+$' -or $Config.DeployDir.Contains('..')) {
        throw 'Invalid VPS configuration.'
    }
    foreach ($path in @($Config.SshKey, $Config.KnownHosts)) {
        if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw 'SSH key or verified known_hosts file is missing.' }
    }
    return @('-i', $Config.SshKey, '-o', 'BatchMode=yes', '-o', 'StrictHostKeyChecking=yes',
        '-o', ('UserKnownHostsFile="' + $Config.KnownHosts + '"'))
}

function Send-ReleaseFiles($Config, [string]$Remote, [string[]]$Files) {
    if ($Remote -notmatch '^/tmp/(magique-pos-[0-9]+|pos-[0-9]+-[0-9]+)$' -and
        $Remote -notmatch '^/[a-zA-Z0-9_./-]+/\.release-[0-9]+$') { throw 'Invalid release path.' }
    $sshArgs = Get-ReleaseSshArgs $Config
    $target = "$($Config.UserName)@$($Config.HostName)"
    Invoke-Native ssh ($sshArgs + @($target, "umask 077; mkdir '$Remote'"))
    foreach ($file in $Files) {
        Invoke-Native scp ($sshArgs + @($file, "${target}:$Remote/"))
    }
}

function Publish-LocalTarget([string]$Target, [string]$Snapshot, [string]$Sha, $Config) {
    $stage = Join-Path $Snapshot 'release-stage'
    New-Item -ItemType Directory -Force -Path $stage | Out-Null
    $sshArgs = Get-ReleaseSshArgs $Config
    $server = "$($Config.UserName)@$($Config.HostName)"
    $run = [DateTime]::UtcNow.Ticks.ToString()
    switch ($Target) {
        'api' {
            Invoke-Native ssh ($sshArgs + @($server, "test -f '$($Config.DeployDir)/.env' && test -f '$($Config.DeployDir)/docker-compose.prod.yml'"))
            $image = "magique-local-api:$Sha"
            Invoke-Native docker @('build','--platform','linux/amd64','-f','backend/Dockerfile','-t',$image,'backend')
            $archive = Join-Path $stage 'api.tar'
            Invoke-Native docker @('save','--output',$archive,$image)
            $scriptPath = Join-Path $stage 'deploy-loaded-api.sh'
            Copy-ReleaseScript (Join-Path $script:LocalReleaseTools 'deploy-loaded-api.sh') $scriptPath
            $remote = "$($Config.DeployDir)/.release-$run"
            try {
                Send-ReleaseFiles $Config $remote @($archive,$scriptPath)
                Invoke-Native ssh ($sshArgs + @($server, "docker load -i '$remote/api.tar' && bash '$remote/deploy-loaded-api.sh' '$($Config.DeployDir)' '$image' https://api.magiquegroup.com/health"))
                Invoke-WebRequest -UseBasicParsing -Uri 'https://api.magiquegroup.com/health' -TimeoutSec 30 | Out-Null
            } finally {
                & ssh @sshArgs $server "rm -f '$remote/api.tar' '$remote/deploy-loaded-api.sh'; rmdir '$remote'" | Out-Null
            }
        }
        { $_ -in @('portal','client') } {
            $oldToken = $env:CLOUDFLARE_API_TOKEN
            $oldAccount = $env:CLOUDFLARE_ACCOUNT_ID
            try {
                $credential = [pscredential]::new('token', $Config.CloudflareToken)
                $env:CLOUDFLARE_API_TOKEN = $credential.GetNetworkCredential().Password
                $env:CLOUDFLARE_ACCOUNT_ID = $Config.CloudflareAccount
                $app = if ($Target -eq 'portal') { 'magique_portal' } else { 'magique_client' }
                $project = if ($Target -eq 'portal') { 'magique-group-production' } else { 'magique-group-clients-production' }
                Invoke-Native npx @('--yes','wrangler','pages','deploy',"$Snapshot/apps/$app/build/web","--project-name=$project",'--branch=main')
            } finally {
                $env:CLOUDFLARE_API_TOKEN = $oldToken
                $env:CLOUDFLARE_ACCOUNT_ID = $oldAccount
            }
        }
        'windows' {
            $dest = Join-Path $Snapshot 'apps/magique_pos/build/windows/x64/runner/Release'
            $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe'
            $vs = (& $vswhere -latest -property installationPath).Trim()
            if (!$vs) { throw 'Visual Studio build tools are required.' }
            $crt = Get-ChildItem (Join-Path $vs 'VC/Redist/MSVC') -Directory | Sort-Object Name -Descending |
                ForEach-Object { Get-ChildItem (Join-Path $_.FullName 'x64') -Directory -Filter 'Microsoft.VC*.CRT' -ErrorAction SilentlyContinue } |
                Select-Object -First 1
            if (!$crt) { throw 'Visual C++ runtime directory not found.' }
            Copy-Item (Join-Path $crt.FullName '*.dll') $dest -Force
            $out = Join-Path $Snapshot 'desktop-out'
            Invoke-Native python @('deploy/desktop-pos/build_release.py','--release-dir',$dest,'--output',$out,'--version',$Sha)
            $csc = Join-Path $env:WINDIR 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
            Push-Location 'deploy/desktop-pos'
            try { Invoke-Native $csc @('/nologo','/target:winexe','/win32icon:app_icon.ico','/r:System.IO.Compression.FileSystem.dll','/r:System.Web.Extensions.dll','/out:MagiqueBar.exe','Launcher.cs') }
            finally { Pop-Location }
            Expand-Archive -LiteralPath (Join-Path $out 'starter.zip') -DestinationPath (Join-Path $Snapshot 'desktop-seed')
            Invoke-Native $Config.InnoCompiler @('deploy/desktop-pos/setup.iss')
            $scriptPath = Join-Path $stage 'publish-desktop-pos.sh'
            Copy-ReleaseScript (Join-Path $Snapshot 'deploy/desktop-pos/publish-desktop-pos.sh') $scriptPath
            $files = @(Get-ChildItem -LiteralPath $out -File | ForEach-Object { $_.FullName }) + @($scriptPath)
            $remote = "/tmp/magique-pos-$run"
            Send-ReleaseFiles $Config $remote $files
            Invoke-Native ssh ($sshArgs + @($server, "bash '$remote/publish-desktop-pos.sh' '$remote'"))
        }
        'android' {
            $sdk = $env:ANDROID_HOME
            if (!$sdk) { $sdk = $env:ANDROID_SDK_ROOT }
            if (!$sdk) { throw 'Set ANDROID_HOME to the Android SDK.' }
            $tools = Get-ChildItem (Join-Path $sdk 'build-tools') -Directory | Sort-Object { [version]$_.Name } -Descending | Select-Object -First 1
            if (!$tools) { throw 'Android build tools not found.' }
            $oldPass = $env:MAGIQUE_ANDROID_PASS
            try {
                $credential = [pscredential]::new('key', $Config.AndroidPassword)
                $env:MAGIQUE_ANDROID_PASS = $credential.GetNetworkCredential().Password
                $apk = Join-Path $stage 'pos.apk'
                Invoke-Native (Join-Path $tools.FullName 'apksigner.bat') @('sign','--ks',$Config.AndroidKeystore,'--ks-key-alias','pos','--ks-pass','env:MAGIQUE_ANDROID_PASS','--key-pass','env:MAGIQUE_ANDROID_PASS','--out',$apk,'apps/magique_pos/build/app/outputs/flutter-apk/app-release.apk')
                Invoke-Native (Join-Path $tools.FullName 'apksigner.bat') @('verify',$apk)
                $badging = & (Join-Path $tools.FullName 'aapt.exe') dump badging $apk
                if ($LASTEXITCODE -ne 0 -or ($badging -join "`n") -notmatch "package: name='com\.magiquegroup\.pos'" -or
                    ($badging -join "`n") -notmatch "sdkVersion:'([0-9]+)'") { throw 'APK metadata validation failed.' }
                $minSdk = $Matches[1]
                $hash = (Get-FileHash -Algorithm SHA256 -LiteralPath $apk).Hash.ToLowerInvariant()
                $version = (Get-Content -LiteralPath (Join-Path $Snapshot 'android-version.txt') -Raw).Trim()
                $current = Join-Path $stage 'current.txt'
                Write-ReleaseText $current "$hash $version $minSdk`n"
                $scriptPath = Join-Path $stage 'publish-android.sh'
                Copy-ReleaseScript (Join-Path $script:LocalReleaseTools 'publish-android.sh') $scriptPath
                $remote = "/tmp/pos-$run-1"
                Send-ReleaseFiles $Config $remote @($apk,$current,$scriptPath)
                Invoke-Native ssh ($sshArgs + @($server, "bash '$remote/publish-android.sh' '$remote'"))
            } finally { $env:MAGIQUE_ANDROID_PASS = $oldPass }
        }
    }
}
