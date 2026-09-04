[CmdletBinding()]
param(
    [string]$GitUserName,
    [string]$GitUserEmail
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

if (-not $GitUserName) { $GitUserName = Read-Host "Git user.name" }
if (-not $GitUserEmail) { $GitUserEmail = Read-Host "Git user.email" }

git config --global user.name "$GitUserName"
git config --global user.email "$GitUserEmail"
git config --global init.defaultBranch main
git config --global core.autocrlf true

Write-Ok "Git configured: $GitUserName <$GitUserEmail>"