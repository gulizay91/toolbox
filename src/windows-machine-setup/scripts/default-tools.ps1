[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

$packages = @(
    @{ Id = 'Git.Git'; Name = 'Git' }
    @{ Id = 'Microsoft.DotNet.SDK.8'; Name = '.NET 8 SDK' }
    @{ Id = 'Microsoft.DotNet.SDK.10'; Name = '.NET 10 SDK' }
    @{ Id = 'Docker.DockerDesktop'; Name = 'Docker Desktop' }
    @{ Id = 'Python.Python.3.13'; Name = 'Python 3.13' }
)

foreach ($pkg in $packages) {
    Install-WingetPackage -Id $pkg.Id -DisplayName $pkg.Name
}

Update-SessionPath