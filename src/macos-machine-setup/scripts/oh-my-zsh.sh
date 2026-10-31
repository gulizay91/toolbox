#!/bin/bash
set -e
. "$(dirname "$0")/common.sh"

if [ -d "$HOME/.oh-my-zsh" ]; then
  write_skip "Oh My Zsh already installed"
  exit 0
fi

# git comes with the Xcode Command Line Tools, without them /usr/bin/git only pops an install dialog
if ! xcode-select -p >/dev/null 2>&1; then
  write_err "Xcode Command Line Tools missing, run 'xcode-select --install' and re-run this step"
  exit 1
fi

echo "  Installing Oh My Zsh and Powerlevel10k..."

sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
ZSH_CUSTOM="$HOME/.oh-my-zsh/custom"
git clone --depth=1 https://github.com/romkatv/powerlevel10k.git "$ZSH_CUSTOM/themes/powerlevel10k"
# BSD sed needs the empty suffix after -i
sed -i '' 's/ZSH_THEME="robbyrussell"/ZSH_THEME="powerlevel10k\/powerlevel10k"/' "$HOME/.zshrc"

# zsh is already the default shell on any recent macOS, this only covers a changed one
if [ "$(basename "$SHELL")" != "zsh" ]; then
  chsh -s /bin/zsh
fi

write_ok "Oh My Zsh + Powerlevel10k installed. The 'p10k configure' wizard will run on the next terminal launch."