[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

# Compatibility check: https://www.rabbitmq.com/docs/which-erlang
$erlangVersion = '27.3.4.13'
$rabbitMqVersion = '4.3.4'
$erlangHome = "$env:ProgramFiles\Erlang OTP"

$erlangInstalled = winget list --id Erlang.ErlangOTP -e --accept-source-agreements 2>$null | Select-String -SimpleMatch 'Erlang.ErlangOTP'
if ($erlangInstalled) {
    Write-Skip "Erlang/OTP already installed"
} else {
    Write-Host "  Installing Erlang/OTP $erlangVersion..."
    winget install --id Erlang.ErlangOTP -e --version $erlangVersion --accept-source-agreements --accept-package-agreements --silent
    if ($LASTEXITCODE -ne 0) {
        throw "Erlang/OTP install failed (exit $LASTEXITCODE)"
    }
    Write-Ok "Erlang/OTP $erlangVersion installed"
}

if ([Environment]::GetEnvironmentVariable('ERLANG_HOME', 'Machine') -ne $erlangHome) {
    [Environment]::SetEnvironmentVariable('ERLANG_HOME', $erlangHome, 'Machine')
    Write-Ok "ERLANG_HOME set to $erlangHome"
}
$env:ERLANG_HOME = $erlangHome

$rabbitMqService = Get-Service -Name 'RabbitMQ' -ErrorAction SilentlyContinue
if ($rabbitMqService) {
    Write-Skip "RabbitMQ already installed (Windows service 'RabbitMQ' found)"
} else {
    if (-not (Test-Path "$erlangHome\bin\erl.exe")) {
        throw "Erlang not found at '$erlangHome'. Open a new terminal and re-run this script."
    }

    $installerName = "rabbitmq-server-$rabbitMqVersion.exe"
    $downloadUrl = "https://github.com/rabbitmq/rabbitmq-server/releases/download/v$rabbitMqVersion/$installerName"
    $installerPath = Join-Path $env:TEMP $installerName

    Write-Host "  Downloading RabbitMQ $rabbitMqVersion..."
    Invoke-WebRequest -Uri $downloadUrl -OutFile $installerPath

    Write-Host "  Running RabbitMQ installer silently..."
    # -Wait would also wait for epmd, which the installer leaves running for good
    $installer = Start-Process -FilePath $installerPath -ArgumentList '/S' -PassThru
    $installer.WaitForExit()
    Remove-Item $installerPath -Force

    $rabbitMqService = Get-Service -Name 'RabbitMQ' -ErrorAction SilentlyContinue
    if (-not $rabbitMqService) {
        throw "RabbitMQ install did not complete, the 'RabbitMQ' Windows service was not found."
    }
    Write-Ok "RabbitMQ $rabbitMqVersion installed"
}

$sbinDir = Get-ChildItem "$env:ProgramFiles\RabbitMQ Server\rabbitmq_server-*\sbin" -Directory -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $sbinDir) {
    throw "Could not find RabbitMQ's sbin directory under '$env:ProgramFiles\RabbitMQ Server'"
}
$env:Path = "$($sbinDir.FullName);$env:Path"

# the service runs as LocalSystem with its own cookie, rabbitmqctl reads the one in your profile
# they have to match or the CLI can't talk to the node
$serviceCookie = "$env:SystemRoot\System32\config\systemprofile\.erlang.cookie"
$userCookie = "$env:USERPROFILE\.erlang.cookie"
if (Test-Path $serviceCookie) {
    if (-not (Test-Path $userCookie) -or (Get-FileHash $serviceCookie).Hash -ne (Get-FileHash $userCookie).Hash) {
        Copy-Item $serviceCookie $userCookie -Force
        Write-Ok "Erlang cookie copied from the RabbitMQ service to $userCookie"
    }
}

# rabbitmqctl writes to stderr while the node is still booting, don't let 'Stop' end the retry loop
$ErrorActionPreference = 'Continue'
Write-Host "  Waiting for the RabbitMQ service to become responsive..."
$ready = $false
for ($i = 0; $i -lt 10; $i++) {
    rabbitmqctl status *> $null
    if ($LASTEXITCODE -eq 0) {
        $ready = $true
        break
    }
    Start-Sleep -Seconds 3
}
$ErrorActionPreference = 'Stop'
if (-not $ready) {
    throw "RabbitMQ service did not become responsive in time"
}

Write-Host "  Enabling the management plugin..."
rabbitmq-plugins enable rabbitmq_management | Out-Null

$ErrorActionPreference = 'Continue'
$existingUsers = rabbitmqctl list_users 2>$null
$ErrorActionPreference = 'Stop'
if ($existingUsers -match '^rabbitmq\s') {
    Write-Skip "RabbitMQ user 'rabbitmq' already exists"
} else {
    rabbitmqctl add_user rabbitmq rabbitmq
    rabbitmqctl set_user_tags rabbitmq administrator
    rabbitmqctl set_permissions -p / rabbitmq ".*" ".*" ".*"
    Write-Ok "RabbitMQ user 'rabbitmq' created with administrator tag and full permissions"
}