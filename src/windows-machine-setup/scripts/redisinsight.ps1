[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

Install-WingetPackage -Id 'RedisInsight.RedisInsight' -DisplayName 'RedisInsight'