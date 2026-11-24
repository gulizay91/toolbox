[CmdletBinding()]
param(
    [string]$WslUsername
)

$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\common.ps1"

if (-not $WslUsername) {
    $WslUsername = (wsl -d Ubuntu -- whoami 2>$null | Out-String).Trim()
}
if (-not $WslUsername) {
    throw "Could not detect the default WSL user. Pass -WslUsername explicitly."
}

$checkCmd = "test -d /home/$WslUsername/.oh-my-zsh && echo yes || echo no"
$already = (wsl -d Ubuntu -u $WslUsername -- bash -c $checkCmd 2>$null | Out-String).Trim()

if ($already -eq 'yes') {
    Write-Skip "Oh My Zsh already installed"
    return
}

Write-Host "  Installing zsh, Oh My Zsh and Powerlevel10k (this can take a few minutes)..."

$installScript = @'
set -e
sudo apt-get update -y
sudo apt-get install -y zsh git curl fontconfig
sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
ZSH_CUSTOM="$HOME/.oh-my-zsh/custom"
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$ZSH_CUSTOM/themes/powerlevel10k"
sed -i 's/ZSH_THEME="robbyrussell"/ZSH_THEME="powerlevel10k\/powerlevel10k"/' "$HOME/.zshrc"
sudo chsh -s "$(which zsh)" "$USER"
'@

# PowerShell 5.1 mangles embedded quotes in native args, so ship the script as base64
$encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes(($installScript -replace "`r", '')))
wsl -d Ubuntu -u $WslUsername -- bash -c "echo $encoded | base64 -d | bash"
if ($LASTEXITCODE -ne 0) {
    throw "Oh My Zsh / Powerlevel10k install failed"
}

Write-Ok "zsh + Oh My Zsh + Powerlevel10k installed. The 'p10k configure' wizard will run on the first terminal launch."