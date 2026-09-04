[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

$configPath = Join-Path $PSScriptRoot '..\config\nuget-sources.psd1'
$config = Import-PowerShellDataFile -Path $configPath

if (-not $config.Sources -or $config.Sources.Count -eq 0) {
    Write-Skip "No NuGet sources configured in config/nuget-sources.psd1 - edit that file and re-run this step"
    return
}

$existing = dotnet nuget list source

foreach ($src in $config.Sources) {
    if ($existing -match [regex]::Escape($src.Name)) {
        Write-Skip "NuGet source '$($src.Name)' already added"
        continue
    }
    dotnet nuget add source $src.Url -n $src.Name
    Write-Ok "NuGet source added: $($src.Name)"
}