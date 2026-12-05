#!/usr/bin/env bash
# Oh My Zsh (with autosuggestions and syntax highlighting) and the tmux plugin
# manager. Run after link.sh so the tmux plugins in ~/.tmux.conf get installed.
# zsh is already the default shell on macOS; fzf comes from Homebrew (00-base).
set -euo pipefail
. "$(dirname "$0")/../lib.sh"

log "Oh My Zsh"
if [[ ! -d "$HOME/.oh-my-zsh" ]]; then
	# KEEP_ZSHRC: our .zshrc is already linked, do not let the installer replace it.
	RUNZSH=no CHSH=no KEEP_ZSHRC=yes sh -c \
		"$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)"
fi

bash "$DOTFILES/scripts/zsh-plugins.sh"

log "tmux plugin manager + plugins"
git_clone_or_pull https://github.com/tmux-plugins/tpm "$HOME/.tmux/plugins/tpm"
"$HOME/.tmux/plugins/tpm/bin/install_plugins" || warn "tpm: open tmux and press prefix + I"
