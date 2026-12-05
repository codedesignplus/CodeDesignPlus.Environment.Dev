#Requires -Version 7.3
<#
.SYNOPSIS
    Runs a microservice in Development against the local resources started by up.ps1.

.DESCRIPTION
    .NET reads every environment variable with a double underscore (VAULT__ADDRESS, RABBITMQ__HOST,
    GRPCCLIENTS__USER...) as configuration, and it wins over appsettings.Development.json. A machine with such variables
    (for example, pointing to a cluster) would run the microservice against those servers instead of the local ones.

    This script starts `dotnet run` without those variables and with ASPNETCORE_ENVIRONMENT=Development, only for the
    process it launches: the variables of the machine and of the current terminal stay as they are.

.PARAMETER Project
    Folder or .csproj of the entry project (Rest, gRpc or Worker).

.PARAMETER LaunchProfile
    Profile of launchSettings.json. Default: http.

.PARAMETER Keep
    Names of variables with a double underscore to keep anyway.

.EXAMPLE
    ./run.ps1 ..\CodeDesignPlus.Net.Microservice.Catalogs\src\entrypoints\CodeDesignPlus.Net.Microservice.Catalogs.Rest
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory, Position = 0)]
    [string] $Project,

    [string] $LaunchProfile = 'http',

    [string[]] $Keep = @(),

    # Extra arguments for dotnet run, for example --no-build.
    [Parameter(ValueFromRemainingArguments)]
    [string[]] $DotnetArguments = @()
)

$ErrorActionPreference = 'Stop'

$path = Resolve-Path $Project

$psi = [System.Diagnostics.ProcessStartInfo]::new('dotnet')
$psi.UseShellExecute = $false

foreach ($argument in @('run', '--project', $path, '--launch-profile', $LaunchProfile) + $DotnetArguments) {
    $psi.ArgumentList.Add($argument)
}

$removed = @($psi.Environment.Keys | Where-Object {
        ($_ -like '*__*' -and $_ -notin $Keep) -or $_ -in 'ASPNETCORE_ENVIRONMENT', 'DOTNET_ENVIRONMENT'
    } | Sort-Object)

foreach ($name in $removed) {
    [void] $psi.Environment.Remove($name)
}

$psi.Environment['ASPNETCORE_ENVIRONMENT'] = 'Development'
$psi.Environment['DOTNET_ENVIRONMENT'] = 'Development'

if ($removed.Count -gt 0) {
    Write-Host "Running without: $($removed -join ', ')" -ForegroundColor DarkGray
}

$process = [System.Diagnostics.Process]::Start($psi)
$process.WaitForExit()
exit $process.ExitCode
