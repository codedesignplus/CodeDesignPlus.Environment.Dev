<#
.SYNOPSIS
    Installs the tools needed to develop the CodeDesignPlus microservices on Windows.

.DESCRIPTION
    Uses winget with exact package ids, so it never picks the wrong package. Already installed packages are skipped.
    After installing, it checks every CLI and reports the ones that are missing.

    Run it from an elevated PowerShell. Afterwards open a new terminal (so the PATH is refreshed) and start the
    local resources with up.ps1.
#>
[CmdletBinding()]
param(
    # Skips the Visual Studio Code extensions.
    [switch] $SkipExtensions
)

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

$principal = [Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()

if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script from an elevated PowerShell (Run as administrator).'
}

if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    throw 'winget is not installed. Install "App Installer" from https://aka.ms/getwinget and run this script again.'
}

# Exact winget ids: a name such as "Node.js" can match several packages.
$packages = @(
    'Microsoft.PowerShell',       # pwsh 7.3+ is required by up.ps1 and the config-vault scripts
    'Microsoft.DotNet.SDK.10',
    'OpenJS.NodeJS.LTS',
    'Git.Git',
    'GitHub.cli',
    'Microsoft.VisualStudioCode',
    'Docker.DockerDesktop',
    'Hashicorp.Vault',
    'MongoDB.Compass.Full',
    'GrafanaLabs.k6',
    'Postman.Postman',
    'JGraph.Draw',
    'pnpm.pnpm',
    'Yarn.Yarn'
)

foreach ($package in $packages) {
    winget list --id $package -e --accept-source-agreements --disable-interactivity *> $null

    if ($LASTEXITCODE -eq 0) {
        Write-Host "$package is already installed."
        continue
    }

    Write-Host "Installing $package..." -ForegroundColor Blue
    winget install --id $package -e --silent --accept-package-agreements --accept-source-agreements --disable-interactivity

    if ($LASTEXITCODE -ne 0) {
        Write-Warning "$package could not be installed (exit code $LASTEXITCODE)."
    }
}

# Refresh the PATH of this session with what the installers added.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

# Yeoman is not published in winget.
if (Get-Command npm -ErrorAction SilentlyContinue) {
    if (-not (Get-Command yo -ErrorAction SilentlyContinue)) {
        Write-Host 'Installing Yeoman...' -ForegroundColor Blue
        npm install -g yo
    }
}

Write-Host ''
Write-Host 'Verifying the installed CLIs...' -ForegroundColor Blue

$checks = [ordered]@{
    'pwsh'   = { pwsh -NoProfile -Command '$PSVersionTable.PSVersion.ToString()' }
    'dotnet' = { dotnet --version }
    'node'   = { node --version }
    'npm'    = { npm --version }
    'git'    = { git --version }
    'gh'     = { (gh --version)[0] }
    'code'   = { (code --version)[0] }
    'docker' = { docker --version }
    'vault'  = { vault --version }
    'k6'     = { k6 version }
    'pnpm'   = { pnpm --version }
    'yarn'   = { yarn --version }
    'yo'     = { yo --version }
}

$missing = @()

foreach ($check in $checks.GetEnumerator()) {
    if (-not (Get-Command $check.Key -ErrorAction SilentlyContinue)) {
        Write-Host ("  {0,-7} not found" -f $check.Key) -ForegroundColor Red
        $missing += $check.Key
        continue
    }

    $version = try { (& $check.Value 2>$null | Out-String).Trim() } catch { 'installed' }
    Write-Host ("  {0,-7} {1}" -f $check.Key, $version)
}

$dotnet10 = (Get-Command dotnet -ErrorAction SilentlyContinue) -and (dotnet --list-sdks | Select-String -Pattern '^10\.' -Quiet)

if (-not $dotnet10) {
    Write-Host '  The .NET 10 SDK is not installed.' -ForegroundColor Red
    $missing += 'dotnet 10'
}

if (-not $SkipExtensions -and (Get-Command code -ErrorAction SilentlyContinue)) {
    Write-Host ''
    Write-Host 'Installing the Visual Studio Code extensions...' -ForegroundColor Blue

    $extensions = @(
        'ms-dotnettools.csdevkit',
        'ms-dotnettools.csharp',
        'ms-dotnettools.vscode-dotnet-runtime',
        'ms-azuretools.vscode-containers',
        'github.vscode-github-actions',
        'github.copilot-chat',
        'pkief.material-icon-theme',
        'vivaxy.vscode-conventional-commits'
    )

    $installed = code --list-extensions

    foreach ($extension in $extensions) {
        if ($installed -contains $extension) {
            Write-Host "  $extension is already installed."
        }
        else {
            code --install-extension $extension
        }
    }
}

Write-Host ''

if ($missing.Count -gt 0) {
    Write-Warning "Missing: $($missing -join ', '). Open a new terminal and run the script again; if it persists, install them by hand."
    exit 1
}

Write-Host 'Done. Open a new terminal and start the local resources with ./up.ps1.' -ForegroundColor Green
