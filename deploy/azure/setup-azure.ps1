<#
.SYNOPSIS
    Provisions the $0 Azure for Students infrastructure for Magique Business OS (MBOS):
      - Resource Group: mbos-prod-rg
      - Azure Database for PostgreSQL Flexible Server (Standard_B1ms - 12-mo Free Grant)
      - Azure Container Apps Environment + Container App (magique-api - Always Free Consumption Grant)
      - Service Principal credentials for GitHub Actions automated deployment
#>
param(
    [string]$ResourceGroup = "mbos-prod-rg",
    [string]$Region = "uaenorth",
    [string]$PostgresServerName = "mbos-pg-prod-$((Get-Random -Minimum 1000 -Maximum 9999))",
    [string]$PostgresAdminUser = "mbosadmin",
    [string]$DatabaseName = "magique_business_os",
    [string]$ContainerEnvName = "mbos-env",
    [string]$ContainerAppName = "magique-api",
    [string]$FrontendOrigin = "https://magique.joberthix.xyz",
    [string]$ApiCustomDomain = "magique-api.joberthix.xyz",
    [string]$R2Endpoint = "",
    [string]$R2AccessKeyId = "",
    [string]$R2SecretAccessKey = "",
    [string]$R2BucketName = "mbos-media",
    [string]$R2PublicBaseUrl = "https://magique-media.joberthix.xyz"
)

$ErrorActionPreference = "Stop"

function New-RandomSecret([int]$Length = 32) {
    $chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789"
    -join ((1..$Length) | ForEach-Object { $chars[(Get-Random -Maximum $chars.Length)] })
}

Write-Host "=== 1. Checking Azure CLI Login ===" -ForegroundColor Cyan
$account = az account show --output json | ConvertFrom-Json
Write-Host "Logged in as: $($account.user.name) | Subscription: $($account.name) ($($account.id))" -ForegroundColor Green

Write-Host "`n=== 2. Registering Required Azure Providers ===" -ForegroundColor Cyan
az provider register --namespace Microsoft.App --wait
az provider register --namespace Microsoft.DBforPostgreSQL --wait
az provider register --namespace Microsoft.OperationalInsights --wait
az extension add --name containerapp --upgrade --only-show-errors

Write-Host "`n=== 3. Creating Resource Group ($ResourceGroup in $Region) ===" -ForegroundColor Cyan
az group create --name $ResourceGroup --location $Region --output none

Write-Host "`n=== 4. Creating PostgreSQL 16 Flexible Server ($PostgresServerName - B1ms Free Tier) ===" -ForegroundColor Cyan
$pgPassword = New-RandomSecret 24
$jwtSecret = New-RandomSecret 64

az postgres flexible-server create `
    --resource-group $ResourceGroup `
    --name $PostgresServerName `
    --location $Region `
    --admin-user $PostgresAdminUser `
    --admin-password $pgPassword `
    --sku-name Standard_B1ms `
    --tier Burstable `
    --version 16 `
    --storage-size 32 `
    --public-access 0.0.0.0 `
    --yes

az postgres flexible-server db create `
    --resource-group $ResourceGroup `
    --server-name $PostgresServerName `
    --name $DatabaseName `
    --output none

$pgHost = "$PostgresServerName.postgres.database.azure.com"
$pgConnectionString = "Host=$pgHost;Port=5432;Database=$DatabaseName;Username=$PostgresAdminUser;Password=$pgPassword;SSL Mode=Require;Trust Server Certificate=true"
$pgBackupUrl = "postgresql://${PostgresAdminUser}:${pgPassword}@${pgHost}:5432/${DatabaseName}?sslmode=require"

Write-Host "`n=== 5. Creating Azure Container Apps Environment ($ContainerEnvName) ===" -ForegroundColor Cyan
az containerapp env create `
    --name $ContainerEnvName `
    --resource-group $ResourceGroup `
    --location $Region `
    --environment-mode WorkloadProfiles `
    --output none

Write-Host "`n=== 6. Creating Container App ($ContainerAppName) ===" -ForegroundColor Cyan
$storageProvider = if ($R2Endpoint -and $R2AccessKeyId -and $R2SecretAccessKey) { "R2" } else { "Local" }

$envVars = @(
    "ASPNETCORE_ENVIRONMENT=Production",
    "ConnectionStrings__DefaultConnection=secretref:db-connection",
    "JwtSettings__Secret=secretref:jwt-secret",
    "JwtSettings__Issuer=MagiqueBusinessOS",
    "JwtSettings__Audience=MagiqueClients",
    "JwtSettings__ExpiryHours=24",
    "Cors__AllowedOrigins=$FrontendOrigin",
    "Storage__Provider=$storageProvider",
    "Storage__R2__Endpoint=$R2Endpoint",
    "Storage__R2__BucketName=$R2BucketName",
    "Storage__R2__PublicBaseUrl=$R2PublicBaseUrl"
)

$secrets = @(
    "db-connection=$pgConnectionString",
    "jwt-secret=$jwtSecret"
)

if ($storageProvider -eq "R2") {
    $secrets += "r2-access-key=$R2AccessKeyId"
    $secrets += "r2-secret-key=$R2SecretAccessKey"
    $envVars += "Storage__R2__AccessKeyId=secretref:r2-access-key"
    $envVars += "Storage__R2__SecretAccessKey=secretref:r2-secret-key"
}

az containerapp create `
    --name $ContainerAppName `
    --resource-group $ResourceGroup `
    --environment $ContainerEnvName `
    --image mcr.microsoft.com/dotnet/samples:aspnetapp `
    --target-port 8080 `
    --ingress external `
    --min-replicas 0 `
    --max-replicas 2 `
    --cpu 0.5 `
    --memory 1.0Gi `
    --secrets @secrets `
    --env-vars @envVars `
    --output none

$appFqdn = az containerapp show --name $ContainerAppName --resource-group $ResourceGroup --query "properties.configuration.ingress.fqdn" -o tsv
$verificationId = az containerapp show --name $ContainerAppName --resource-group $ResourceGroup --query "properties.customDomainVerificationId" -o tsv

Write-Host "`n=== 7. Creating GitHub Actions Service Principal (AZURE_CREDENTIALS) ===" -ForegroundColor Cyan
$spJson = az ad sp create-for-rbac `
    --name "mbos-github-actions-sp" `
    --role contributor `
    --scopes "/subscriptions/$($account.id)/resourceGroups/$ResourceGroup" `
    --sdk-auth

$backupKey = New-RandomSecret 32
$secretsFile = Join-Path $PSScriptRoot ".secrets.local.txt"

$summary = @"
============================================================
  AZURE PROVISIONING COMPLETE! (DO NOT COMMIT THIS FILE)
============================================================
Resource Group:        $ResourceGroup
Region:                $Region
Default API URL:       https://$appFqdn
PostgreSQL Host:       $pgHost
PostgreSQL Admin User: $PostgresAdminUser
PostgreSQL Database:   $DatabaseName

--- STEP A: ADD THESE 2 DNS RECORDS IN CLOUDFLARE (joberthix.xyz) ---
1) CNAME | Name: magique-api       | Target: $appFqdn | Proxy: DNS Only (Grey cloud first until SSL binds)
2) TXT   | Name: asuid.magique-api | Content: $verificationId

Then run:
  az containerapp hostname add --name $ContainerAppName --resource-group $ResourceGroup --hostname $ApiCustomDomain
  az containerapp hostname bind --name $ContainerAppName --resource-group $ResourceGroup --hostname $ApiCustomDomain --environment $ContainerEnvName --validation-method CNAME

--- STEP B: SAVE THESE SECRETS IN GITHUB REPO SETTINGS -> SECRETS ---
BACKUP_DATABASE_URL   = $pgBackupUrl
BACKUP_ENCRYPTION_KEY = $backupKey

AZURE_CREDENTIALS JSON:
$spJson
"@

Set-Content -Path $secretsFile -Value $summary -Encoding UTF8
Write-Host "`n============================================================" -ForegroundColor Green
Write-Host "  AZURE PROVISIONING COMPLETE!" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host "Default API URL:  https://$appFqdn"
Write-Host "PostgreSQL Host:  $pgHost"
Write-Host "Cloudflare CNAME: magique-api -> $appFqdn"
Write-Host "Cloudflare TXT:   asuid.magique-api -> $verificationId"
Write-Host "Full secrets & GitHub Actions JSON saved locally (git-ignored) to:" -ForegroundColor Yellow
Write-Host "  $secretsFile" -ForegroundColor Yellow
