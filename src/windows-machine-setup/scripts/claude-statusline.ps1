[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

$sourceDir = Join-Path $PSScriptRoot '..\claude-statusline'
$claudeDir = Join-Path $env:USERPROFILE '.claude'
$settingsPath = Join-Path $claudeDir 'settings.json'
$utf8NoBom = New-Object System.Text.UTF8Encoding $false

# Claude Code runs the status line through Git Bash, which comes with Git for Windows
if (-not (Test-CommandExists 'git')) {
    throw "git not found on PATH. Run 'make setup' first, then open a new terminal and re-run this step."
}

# Copies with LF endings, a CRLF checkout (core.autocrlf) would break the script under bash
function Copy-ShellScript {
    param([string]$Source, [string]$Destination)

    $content = [System.IO.File]::ReadAllText($Source) -replace "`r`n", "`n"
    if ((Test-Path $Destination) -and ([System.IO.File]::ReadAllText($Destination) -eq $content)) {
        Write-Skip "$Destination already up to date"
        return
    }

    New-Item -ItemType Directory -Path (Split-Path $Destination) -Force | Out-Null
    [System.IO.File]::WriteAllText($Destination, $content, $utf8NoBom)
    Write-Ok "Copied $(Split-Path $Source -Leaf) to $Destination"
}

Copy-ShellScript -Source (Join-Path $sourceDir 'statusline-command.sh') -Destination (Join-Path $claudeDir 'statusline-command.sh')
Copy-ShellScript -Source (Join-Path $sourceDir 'hooks\statusline-track-repo.sh') -Destination (Join-Path $claudeDir 'hooks\statusline-track-repo.sh')

# settings.json wants forward slashes in these paths
$claudeDirUnix = $claudeDir -replace '\\', '/'
$statusLineCommand = "bash `"$claudeDirUnix/statusline-command.sh`""
$hookCommand = "bash `"$claudeDirUnix/hooks/statusline-track-repo.sh`""

$raw = ''
if (Test-Path $settingsPath) {
    $raw = [System.IO.File]::ReadAllText($settingsPath)
}
if ($raw.Trim()) {
    $settings = $raw | ConvertFrom-Json
} else {
    $settings = [pscustomobject]@{}
}

$changed = $false

if ($settings.statusLine.command -eq $statusLineCommand) {
    Write-Skip "statusLine already set in settings.json"
} else {
    if ($settings.statusLine) {
        Write-Host "  Replacing existing statusLine: $($settings.statusLine.command)"
    }
    $settings | Add-Member -NotePropertyName statusLine -NotePropertyValue ([pscustomobject]@{ type = 'command'; command = $statusLineCommand }) -Force
    $changed = $true
    Write-Ok "statusLine set in settings.json"
}

if (-not $settings.hooks) {
    $settings | Add-Member -NotePropertyName hooks -NotePropertyValue ([pscustomobject]@{}) -Force
}
$postToolUse = @($settings.hooks.PostToolUse | Where-Object { $_ })

if ($postToolUse | Where-Object { $_.hooks.command -match 'statusline-track-repo\.sh' }) {
    Write-Skip "PostToolUse hook already set in settings.json"
} else {
    # Appended, so any PostToolUse hooks already there are kept
    $entry = [pscustomobject]@{
        matcher = 'Read|Edit|Write|NotebookEdit|Glob|Grep'
        hooks = @([pscustomobject]@{ type = 'command'; command = $hookCommand; timeout = 10; async = $true })
    }
    $settings.hooks | Add-Member -NotePropertyName PostToolUse -NotePropertyValue (@($postToolUse) + $entry) -Force
    $changed = $true
    Write-Ok "PostToolUse hook added to settings.json"
}

if ($changed) {
    if (Test-Path $settingsPath) {
        Copy-Item $settingsPath "$settingsPath.bak" -Force
        Write-Ok "Previous settings saved as $settingsPath.bak"
    }
    [System.IO.File]::WriteAllText($settingsPath, ($settings | ConvertTo-Json -Depth 20), $utf8NoBom)
}

Write-Ok "Claude Code status line installed. Restart Claude Code to see it."