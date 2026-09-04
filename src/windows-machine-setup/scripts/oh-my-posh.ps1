[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

Install-WingetPackage -Id 'JanDeDobbeleer.OhMyPosh' -DisplayName 'Oh My Posh'
Update-SessionPath

if (-not (Test-CommandExists 'oh-my-posh')) {
    throw "oh-my-posh not found on PATH after install. Open a new terminal and re-run this step."
}

# oh-my-posh's own `font install` downloads via its Go HTTP client, which does
# not reliably work behind a corporate proxy. Download and install the font
# directly instead. Only the Mono variant is installed (4 files), the zip
# contains 72 (every size/width/style/DZ combination) which takes minutes to
# install one by one through the Shell.Application font installer.
$fontInstalled = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\Windows\Fonts", "$env:windir\Fonts" -Filter 'MesloLGMNerdFontMono-*' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($fontInstalled) {
    Write-Skip "MesloLGM Nerd Font Mono already installed"
} else {
    Write-Host "  Downloading MesloLGM Nerd Font..."
    $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/ryanoasis/nerd-fonts/releases/latest' -Headers @{ 'User-Agent' = 'machine-setup-script' }
    $asset = $release.assets | Where-Object { $_.name -eq 'Meslo.zip' } | Select-Object -First 1
    if (-not $asset) {
        throw "Could not find Meslo.zip in the latest nerd-fonts release"
    }

    $zipPath = Join-Path $env:TEMP 'Meslo.zip'
    $extractPath = Join-Path $env:TEMP 'MesloNerdFont'
    $ProgressPreference = 'SilentlyContinue'
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zipPath
    Expand-Archive -Path $zipPath -DestinationPath $extractPath -Force

    $fontFiles = Get-ChildItem $extractPath -Filter 'MesloLGMNerdFontMono-*.ttf'
    if (-not $fontFiles) {
        throw "Downloaded Meslo.zip but found no MesloLGMNerdFontMono-*.ttf files inside"
    }

    $shell = New-Object -ComObject Shell.Application
    $fontsFolder = $shell.Namespace(0x14)
    $fontFiles | ForEach-Object {
        $fontsFolder.CopyHere($_.FullName, 0x10)
    }

    Remove-Item $zipPath -Force
    Remove-Item $extractPath -Recurse -Force
    Write-Ok "MesloLGM Nerd Font Mono installed"
}

if (-not (Test-Path $PROFILE)) {
    New-Item -ItemType File -Path $PROFILE -Force | Out-Null
}

$profileContent = Get-Content $PROFILE -Raw -ErrorAction SilentlyContinue
if ($profileContent -match 'oh-my-posh init') {
    Write-Skip "PowerShell profile already initializes Oh My Posh"
} else {
    $initLine = 'oh-my-posh init pwsh | Invoke-Expression'
    Add-Content -Path $PROFILE -Value "`n$initLine"
    Write-Ok "Added Oh My Posh init to $PROFILE"
}

Write-Ok "Oh My Posh installed. Set your terminal's font to 'MesloLGM Nerd Font Mono' and open a new PowerShell window to see the prompt."