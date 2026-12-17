<#
.SYNOPSIS
    Provisions the isolated $0 Live Staging Environment inside Azure Resource Group mbos-prod-rg:
      - Isolated PostgreSQL Database: magique_business_os_staging (on existing mbos-pg-db-4995)
      - Isolated Azure Container App: magique-api-staging (in existing mbos-env-v2, uaenorth)
      - Independent Staging JWT Secret, Staging Seed Enabled, Swagger Enabled, Staging CORS
#>
param(
    [string]$ResourceGroup = "mbos-prod-rg",
    [string]$ProdContainerApp = "magique-api",
    [string]$StagingContainerApp = "magique-api-staging",
    [string]$ContainerEnvName = "mbos-env-v2",
    [string]$PostgresServerName = "mbos-pg-db-4995",
    [string]$StagingDatabaseName = "magique_business_os_staging",
    [string]$CorsOrigins = "https://staging.magique-business-os.pages.dev,https://staging.magique-client-portal.pages.dev,https://magique-staging.joberthix.xyz,https://clients-staging.joberthix.xyz"
)

$ErrorActionPreference = "Stop"

function New-RandomSecret([int]$Length = 64) {
    $chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789"
    -join ((1..$Length) | ForEach-Object { $chars[(Get-Random -Maximum $chars.Length)] })
}

Write-Host "=== 1. Verifying Azure Account & Extension ===" -ForegroundColor Cyan
$account = az account show --output json | ConvertFrom-Json
Write-Host "Using subscription: $($account.name) ($($account.id))" -ForegroundColor Green

Write-Host "=== 2. Creating Isolated Staging Database ($StagingDatabaseName) ===" -ForegroundColor Cyan
$existingDbs = az postgres flexible-server db list --resource-group $ResourceGroup --server-name $PostgresServerName --query "[].name" -o tsv
if ($existingDbs -notcontains $StagingDatabaseName) {
    az postgres flexible-server db create `
        --resource-group $ResourceGroup `
        --server-name $PostgresServerName `
        --name $StagingDatabaseName `
        --output none
    Write-Host "Created database: $StagingDatabaseName" -ForegroundColor Green
} else {
    Write-Host "Database $StagingDatabaseName already exists." -ForegroundColor Yellow
}

Write-Host "=== 3. Reading Non-Sensitive Config & Preparing Isolated Staging Secrets ===" -ForegroundColor Cyan
$prodApp = az containerapp show --name $ProdContainerApp --resource-group $ResourceGroup --output json | ConvertFrom-Json
$prodConn = az containerapp secret show --name $ProdContainerApp --resource-group $ResourceGroup --secret-name db-connection --query "value" -o tsv
if (-not $prodConn) {
    throw "Could not resolve base db-connection secret from $ProdContainerApp."
}
$stagingConn = $prodConn -replace 'Database=[^;]+', "Database=$StagingDatabaseName"
$stagingJwt = New-RandomSecret 64

$prodImage = $prodApp.properties.template.containers[0].image
$ghcrUser = $prodApp.properties.configuration.registries[0].username
$ghcrSecretName = $prodApp.properties.configuration.registries[0].passwordSecretRef
$ghcrToken = $null
if ($ghcrSecretName) {
    $ghcrToken = az containerapp secret show --name $ProdContainerApp --resource-group $ResourceGroup --secret-name $ghcrSecretName --query "value" -o tsv
}

$r2Access = az containerapp secret show --name $ProdContainerApp --resource-group $ResourceGroup --secret-name r2-access-key --query "value" -o tsv 2>$null
$r2Secret = az containerapp secret show --name $ProdContainerApp --resource-group $ResourceGroup --secret-name r2-secret-key --query "value" -o tsv 2>$null

$secrets = @(
    "db-connection=$stagingConn",
    "jwt-secret=$stagingJwt"
)

$envVars = @(
    "ASPNETCORE_ENVIRONMENT=Staging",
    "ConnectionStrings__DefaultConnection=secretref:db-connection",
    "JwtSettings__Secret=secretref:jwt-secret",
    "JwtSettings__Issuer=MagiqueBusinessOS",
    "JwtSettings__Audience=MagiqueClients",
    "JwtSettings__ExpiryHours=24",
    "Cors__AllowedOrigins=$CorsOrigins",
    "Seed__EnableInitialSeed=true",
    "Maintenance__WipeDataToSuperAdminOnly=false",
    "Google__ClientId=95174260227-e5tbegvvg9ur2hg9d4ro75r579p308ab.apps.googleusercontent.com",
    "GoogleAuth__ClientId=95174260227-e5tbegvvg9ur2hg9d4ro75r579p308ab.apps.googleusercontent.com"
)

if ($r2Access -and $r2Secret) {
    $secrets += "r2-access-key=$r2Access"
    $secrets += "r2-secret-key=$r2Secret"
    $envVars += "Storage__Provider=R2"
    $envVars += "Storage__R2__Endpoint=https://f30c28de87437abbe6b487082c163cc0.r2.cloudflarestorage.com"
    $envVars += "Storage__R2__BucketName=mbos-media"
    $envVars += "Storage__R2__PublicBaseUrl=https://magique-media.joberthix.xyz"
    $envVars += "Storage__R2__AccessKeyId=secretref:r2-access-key"
    $envVars += "Storage__R2__SecretAccessKey=secretref:r2-secret-key"
} else {
    $envVars += "Storage__Provider=Local"
}

Write-Host "=== 4. Provisioning Container App ($StagingContainerApp) ===" -ForegroundColor Cyan
$exists = az containerapp list --resource-group $ResourceGroup --query "[?name=='$StagingContainerApp'].name" -o tsv
if (-not $exists) {
    $createArgs = @(
        "containerapp", "create",
        "--name", $StagingContainerApp,
        "--resource-group", $ResourceGroup,
        "--environment", $ContainerEnvName,
        "--image", $prodImage,
        "--target-port", "8080",
        "--ingress", "external",
        "--min-replicas", "0",
        "--max-replicas", "1",
        "--cpu", "0.5",
        "--memory", "1.0Gi",
        "--secrets"
    ) + $secrets + @("--env-vars") + $envVars + @("--output", "none")

    if ($ghcrUser -and $ghcrToken) {
        $createArgs += @("--registry-server", "ghcr.io", "--registry-username", $ghcrUser, "--registry-password", $ghcrToken)
    }

    & az @createArgs
    if ($LASTEXITCODE -ne 0) { throw "Failed creating staging container app." }
} else {
    Write-Host "Container App $StagingContainerApp already exists — updating environment config..." -ForegroundColor Yellow
    az containerapp secret set --name $StagingContainerApp --resource-group $ResourceGroup --secrets @secrets --output none
    az containerapp update --name $StagingContainerApp --resource-group $ResourceGroup --set-env-vars @envVars --output none
}

$stagingFqdn = az containerapp show --name $StagingContainerApp --resource-group $ResourceGroup --query "properties.configuration.ingress.fqdn" -o tsv
Write-Host "`n============================================================" -ForegroundColor Green
Write-Host "  LIVE STAGING API READY" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host "Staging API URL: https://$stagingFqdn"
Write-Host "Swagger Docs:    https://$stagingFqdn/"
Write-Host "Health Endpoint: https://$stagingFqdn/health"
Write-Host "PostgreSQL DB:   $PostgresServerName/$StagingDatabaseName"
