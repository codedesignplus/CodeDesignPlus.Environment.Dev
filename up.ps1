#Requires -Version 7.3
<#
.SYNOPSIS
    Starts the local resources and seeds Vault for the given microservices.

.DESCRIPTION
    Brings up resources/docker-compose.yaml, waits until Vault, Mongo, RabbitMQ and Redis report healthy, and runs
    tools/vault/config-vault.ps1 of every microservice passed in -Microservice.

    Vault runs in dev mode and keeps everything in memory, so after any restart of its container the secrets are gone.
    Run this script again after restarting Docker: it is safe to run as many times as needed.

    PowerShell 7.3 or later is required: the config-vault scripts of the microservices pass JSON with nested quotes
    to the vault CLI, and Windows PowerShell 5.1 drops them.

.PARAMETER Microservice
    Folders of the microservice repositories to seed in Vault, for example ..\CodeDesignPlus.Net.Microservice.Catalogs.

.PARAMETER Sonar
    Also starts SonarQube and its database.

.EXAMPLE
    ./up.ps1 -Microservice ..\CodeDesignPlus.Net.Microservice.Catalogs
#>
[CmdletBinding()]
param(
    [string[]] $Microservice = @(),
    [switch] $Sonar
)

$ErrorActionPreference = 'Stop'

$compose = Join-Path $PSScriptRoot 'resources' 'docker-compose.yaml'

foreach ($command in 'docker', 'vault') {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        throw "'$command' is not installed or not in the PATH. Run script-environment.ps1 first."
    }
}

$arguments = @('compose', '-f', $compose)

if ($Sonar) {
    $arguments += @('--profile', 'sonar')
}

Write-Host 'Starting the local resources...' -ForegroundColor Blue
& docker @arguments up -d --wait --wait-timeout 300

if ($LASTEXITCODE -ne 0) {
    throw 'docker compose could not start every service. Check it with: docker compose -f resources/docker-compose.yaml ps'
}

$env:VAULT_ADDR = 'http://localhost:8200'
$env:VAULT_TOKEN = 'root'

foreach ($path in $Microservice) {
    $root = Resolve-Path $path
    $script = Join-Path $root 'tools' 'vault' 'config-vault.ps1'

    if (-not (Test-Path $script)) {
        throw "'$root' has no tools/vault/config-vault.ps1."
    }

    Write-Host "Seeding Vault for $(Split-Path $root -Leaf)..." -ForegroundColor Blue
    & pwsh -NoProfile -File $script

    if ($LASTEXITCODE -ne 0) {
        throw "The Vault configuration of '$root' failed."
    }
}

Write-Host ''
Write-Host 'Ready:' -ForegroundColor Green
Write-Host '  Vault         http://localhost:8200  (token: root)'
Write-Host '  RabbitMQ      amqp://localhost:5672  UI http://localhost:15672  (admin / password)'
Write-Host '  Mongo         mongodb://admin:password@localhost:27017'
Write-Host '  Redis         localhost:6379'
Write-Host '  OTLP          http://localhost:4317 (gRPC)  http://localhost:4318 (HTTP)'
Write-Host '  Grafana       http://localhost:3000'
Write-Host '  RedisInsight  http://localhost:5540'

if ($Sonar) {
    Write-Host '  SonarQube     http://localhost:9000'
}
