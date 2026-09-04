[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

Install-WingetPackage -Id 'Hashicorp.Consul' -DisplayName 'Consul'
Update-SessionPath

$shortcutPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Consul.lnk'
if (Test-Path $shortcutPath) {
    Write-Skip "Desktop shortcut 'Consul.lnk' already exists"
} else {
    if (-not (Test-CommandExists 'consul')) {
        throw "consul not found on PATH after install. Open a new terminal and re-run this script."
    }
    $consulPath = (Get-Command consul).Source

    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = $consulPath
    $shortcut.Arguments = 'agent -dev -client=0.0.0.0 -ui'
    $shortcut.WorkingDirectory = Split-Path $consulPath -Parent
    $shortcut.Description = 'Start local Consul dev agent (UI: http://localhost:8500) - data is not persisted, closing the window wipes it'
    $shortcut.Save()

    Write-Ok "Desktop shortcut 'Consul.lnk' created - double-click it to start Consul, UI at http://localhost:8500"
}