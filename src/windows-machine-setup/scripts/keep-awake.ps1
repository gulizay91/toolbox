[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

$loopScript = (Resolve-Path (Join-Path $PSScriptRoot '..\keep-awake\keep-awake-loop.ps1')).Path
$shortcutPath = Join-Path ([Environment]::GetFolderPath('Desktop')) 'kp.lnk'

if (Test-Path $shortcutPath) {
    Write-Skip "Desktop shortcut 'kp.lnk' already exists"
} else {
    $shell = New-Object -ComObject WScript.Shell
    $shortcut = $shell.CreateShortcut($shortcutPath)
    $shortcut.TargetPath = 'powershell.exe'
    $shortcut.Arguments = "-NoExit -ExecutionPolicy Bypass -File `"$loopScript`""
    $shortcut.WorkingDirectory = Split-Path $loopScript -Parent
    $shortcut.Description = 'Nudges the mouse every minute to prevent screen lock. Close the window to stop.'
    $shortcut.Save()

    Write-Ok "Desktop shortcut 'kp.lnk' created. Double-click to start, close the window to stop."
}