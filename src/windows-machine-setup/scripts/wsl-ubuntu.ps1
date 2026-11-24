[CmdletBinding()]
param(
    [string]$WslUsername,
    [string]$WslPassword
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

while (-not $WslUsername) {
    $WslUsername = Read-Host "WSL username"
}

# wsl writes to stderr when it isn't installed yet, and 'Stop' turns that into a crash
$ErrorActionPreference = 'Continue'
$distroList = (wsl -l -q 2>$null | Out-String) -replace "`0", ""
$ErrorActionPreference = 'Stop'

if ($distroList -notmatch 'Ubuntu') {
    Write-Host "  Installing WSL + Ubuntu (a reboot may be required after this)..."
    wsl --install -d Ubuntu --no-launch
    if ($LASTEXITCODE -ne 0) {
        throw "wsl --install failed (exit $LASTEXITCODE). Reboot the machine and re-run this script."
    }
    Write-Ok "Ubuntu distro registered"
} else {
    Write-Skip "Ubuntu WSL distro already registered"
}

# same here, id -u writes to stderr when the user doesn't exist yet
$ErrorActionPreference = 'Continue'
$null = wsl -d Ubuntu -u root -- bash -c "id -u $WslUsername" 2>&1
$userExists = $LASTEXITCODE -eq 0
$ErrorActionPreference = 'Stop'
if ($userExists) {
    Write-Skip "WSL user '$WslUsername' already exists"
} else {
    Write-Host "  First launch of Ubuntu, this may take a minute..."

    if (-not $WslPassword) {
        $securePw = Read-Host -AsSecureString "Password for WSL user '$WslUsername'"
        $WslPassword = [System.Net.NetworkCredential]::new('', $securePw).Password
    }

    $createUserCmd = "useradd -m -s /bin/bash $WslUsername && echo '${WslUsername}:${WslPassword}' | chpasswd && usermod -aG sudo $WslUsername && echo '$WslUsername ALL=(ALL) NOPASSWD:ALL' > /etc/sudoers.d/$WslUsername"
    wsl -d Ubuntu -u root -- bash -c $createUserCmd
    if ($LASTEXITCODE -ne 0) {
        throw "Could not create WSL user. This usually means WSL2 needs a reboot to finish setting up - reboot and re-run this script."
    }

    wsl -d Ubuntu -u root -- bash -c "printf '[user]\ndefault=%s\n' '$WslUsername' > /etc/wsl.conf"
    wsl --terminate Ubuntu
    Write-Ok "WSL user '$WslUsername' created and set as default"
}