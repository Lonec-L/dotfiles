#!/usr/bin/env bash
# Homebrew and the command-line tools the configs use (git, tmux, Neovim, ripgrep, fd, fzf...).
set -euo pipefail
. "$(dirname "$0")/../lib.sh"

log "Homebrew"
if ! have brew; then
	/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
brew_shellenv

log "Base tools"
brew_install git git-lfs gh tmux neovim ripgrep fd fzf zoxide lazygit eza jq tree-sitter-cli
