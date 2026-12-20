param([switch]$InstallWatcher)
$ErrorActionPreference = 'Stop'
$dir = Join-Path $env:LOCALAPPDATA 'MagiqueDeploy'
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$configPath = Join-Path $dir 'production.xml'
if (Test-Path -LiteralPath $configPath) {
    Write-Output "Configuration already exists: $configPath"
    if ($InstallWatcher) { & (Join-Path $PSScriptRoot 'Install-LocalReleaseWatcher.ps1') }
    return
}

# Read existing Git credentials only to access non-secret repository variables.
$oldPrompt = $env:GIT_TERMINAL_PROMPT
$oldInteractive = $env:GCM_INTERACTIVE
$oldToken = $env:GH_TOKEN
try {
    $env:GIT_TERMINAL_PROMPT = '0'
    $env:GCM_INTERACTIVE = 'Never'
    $credential = "protocol=https`nhost=github.com`n`n" | git credential fill 2>$null
    $env:GH_TOKEN = (($credential | Where-Object { $_ -like 'password=*' }) -replace '^password=','')
    if (!$env:GH_TOKEN) { throw 'No existing GitHub login is available.' }
    $variables = gh api repos/JosephSalvador/MAGIQUE/environments/production/variables --jq '.variables | map({key:.name,value:.value}) | from_entries'
    if ($LASTEXITCODE -ne 0) { throw 'Could not read production variables.' }
    $vars = $variables | ConvertFrom-Json
} finally {
    $env:GH_TOKEN = $oldToken
    $env:GIT_TERMINAL_PROMPT = $oldPrompt
    $env:GCM_INTERACTIVE = $oldInteractive
    $credential = $null
}
$key = Join-Path $env:USERPROFILE '.ssh\magique_github'
$known = Join-Path $env:USERPROFILE '.ssh\known_hosts'
$inno = Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'
foreach ($path in @($key,$known,$inno)) {
    if (!(Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required local file missing: $path" }
}
if ($vars.VPS_HOST -notmatch '^[a-zA-Z0-9.-]+$' -or $vars.VPS_USER -notmatch '^[a-z_][a-z0-9_-]*$' -or
    $vars.VPS_DEPLOY_DIR -notmatch '^/[a-zA-Z0-9_./-]+$' -or $vars.VPS_DEPLOY_DIR.Contains('..')) { throw 'Invalid production variables.' }
& ssh -i $key -o BatchMode=yes -o StrictHostKeyChecking=yes -o ConnectTimeout=10 "$($vars.VPS_USER)@$($vars.VPS_HOST)" "test -f '$($vars.VPS_DEPLOY_DIR)/docker-compose.prod.yml' && test -f '$($vars.VPS_DEPLOY_DIR)/.env'"
if ($LASTEXITCODE -ne 0) { throw 'Existing SSH access or production directory could not be verified.' }

# Only enable targets for which the existing credentials are available.
$config = [pscustomobject]@{
    HostName = $vars.VPS_HOST
    UserName = $vars.VPS_USER
    DeployDir = $vars.VPS_DEPLOY_DIR
    SshKey = $key
    KnownHosts = $known
    InnoCompiler = $inno
    EnabledTargets = @('api','windows')
}
$config | Export-Clixml -LiteralPath $configPath
Write-Output 'Configured API and Windows POS using verified existing SSH access. Web and Android require separate publishing credentials.'
if ($InstallWatcher) { & (Join-Path $PSScriptRoot 'Install-LocalReleaseWatcher.ps1') }
