[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

$source = Join-Path $PSScriptRoot '..\terminal-stats\terminal-stats.ps1'
$targetDir = Join-Path $env:USERPROFILE '.terminal-stats'
$target = Join-Path $targetDir 'terminal-stats.ps1'
$utf8NoBom = New-Object System.Text.UTF8Encoding $false

$content = [System.IO.File]::ReadAllText($source)
if ((Test-Path $target) -and ([System.IO.File]::ReadAllText($target) -eq $content)) {
    Write-Skip "$target already up to date"
} else {
    New-Item -ItemType Directory -Path $targetDir -Force | Out-Null
    [System.IO.File]::WriteAllText($target, $content, $utf8NoBom)
    Write-Ok "Copied terminal-stats.ps1 to $target"
}

if (-not (Test-Path $PROFILE)) {
    New-Item -ItemType File -Path $PROFILE -Force | Out-Null
}

$profileContent = Get-Content $PROFILE -Raw -ErrorAction SilentlyContinue
if ($profileContent -match 'terminal-stats\.ps1') {
    Write-Skip "PowerShell profile already loads terminal-stats"
} else {
    $loadLine = 'if (Test-Path "$env:USERPROFILE\.terminal-stats\terminal-stats.ps1") { . "$env:USERPROFILE\.terminal-stats\terminal-stats.ps1" }'
    Add-Content -Path $PROFILE -Value "`n$loadLine"
    Write-Ok "Added terminal-stats to $PROFILE"
}

Write-Ok "terminal-stats installed. Open a new PowerShell tab to see CPU, RAM, disk and network in the tab title."