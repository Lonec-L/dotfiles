#!/usr/bin/env bash
# Homebrew, the command-line tools the configs use (git, tmux, Neovim, ripgrep,
# fd, fzf...) and Git Credential Manager.
set -euo pipefail
. "$(dirname "$0")/../lib.sh"

log "Homebrew"
if ! have brew; then
	/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
brew_shellenv

log "Base tools"
brew_install git git-lfs gh tmux neovim ripgrep fd fzf zoxide lazygit eza jq tree-sitter-cli

log "Git Credential Manager (git/.gitconfig.macos)"
brew_install --cask git-credential-manager
