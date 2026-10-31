#!/usr/bin/env bash
# Clone or update the Oh My Zsh plugins that .zshrc loads. Works on Linux and macOS.
set -euo pipefail
. "$(dirname "$0")/lib.sh"

[[ -d "$HOME/.oh-my-zsh" ]] || die "Oh My Zsh is not installed (~/.oh-my-zsh missing)"

log "Oh My Zsh plugins: autosuggestions, syntax highlighting"
zsh_custom="${ZSH_CUSTOM:-$HOME/.oh-my-zsh/custom}"
git_clone_or_pull https://github.com/zsh-users/zsh-autosuggestions "$zsh_custom/plugins/zsh-autosuggestions" --depth 1
git_clone_or_pull https://github.com/zsh-users/zsh-syntax-highlighting "$zsh_custom/plugins/zsh-syntax-highlighting" --depth 1
