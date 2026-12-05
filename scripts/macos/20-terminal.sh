#!/usr/bin/env bash
# Ghostty (+ Alacritty as a fallback), JetBrains Mono fonts, and skhd so that
# Ctrl+Option+T opens a Ghostty window from any app, even when Ghostty is not running.
set -euo pipefail
. "$(dirname "$0")/../lib.sh"
brew_shellenv

log "Ghostty, Alacritty"
brew_install --cask ghostty alacritty

log "Fonts: JetBrains Mono (from this repo), JetBrainsMono Nerd Font"
cp "$DOTFILES"/JetBrainsMono-2.304/fonts/ttf/*.ttf "$HOME/Library/Fonts/"
brew_install --cask font-jetbrains-mono-nerd-font

log "skhd: Ctrl+Option+T -> new Ghostty window (skhd/skhdrc, ghostty/ghostty-window)"
brew_install koekeishiya/formulae/skhd
# The service exits at once without Accessibility access, so (re)start it
# here and tell the user what to allow.
skhd --restart-service 2>/dev/null || skhd --start-service || true
sleep 1
if ! pgrep -xq skhd; then
	warn "skhd needs Accessibility access. In the settings page that opens, click +,"
	warn "press Cmd+Shift+G, paste $(readlink -f "$(command -v skhd)") and enable it."
	warn "Then run: skhd --restart-service"
	open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
fi
