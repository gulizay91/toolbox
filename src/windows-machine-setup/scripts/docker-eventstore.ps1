[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

if (-not (Test-CommandExists 'docker')) {
    throw "Docker not found. Docker Desktop may need a reboot to finish installing."
}

docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "  Starting Docker Desktop..."
    Start-Process "$env:ProgramFiles\Docker\Docker\Docker Desktop.exe"

    $maxWaitSeconds = 60
    $waited = 0
    do {
        Start-Sleep -Seconds 3
        $waited += 3
        docker info *> $null
    } while ($LASTEXITCODE -ne 0 -and $waited -lt $maxWaitSeconds)

    if ($LASTEXITCODE -ne 0) {
        throw "Docker Desktop did not start within $maxWaitSeconds seconds"
    }
}

$composeFile = Join-Path $PSScriptRoot '..\docker\eventstore-local.yml'
docker compose -f $composeFile up -d
if ($LASTEXITCODE -ne 0) {
    throw "docker compose up failed"
}

Write-Ok "EventStore is up on http://localhost:2113"