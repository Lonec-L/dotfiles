#!/usr/bin/env bash
# Language toolchains: Rust (rustup + rustfmt, clippy, rust-analyzer; then
# alacritty, eza, git-absorb, zoxide via cargo), Ghostty (the default
# terminal), lazygit, Node via nvm, Python via pyenv, and pipx CLI tools.
set -euo pipefail
. "$(dirname "$0")/../lib.sh"

NVM_VERSION="v0.40.3"

log "Rust (rustup)"
if ! have rustup && [[ ! -x "$HOME/.cargo/bin/rustup" ]]; then
	curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --no-modify-path
fi
. "$HOME/.cargo/env"
rustup update stable
rustup component add rustfmt clippy rust-analyzer

log "Alacritty build deps"
apt_install cmake g++ pkg-config libfreetype6-dev libfontconfig1-dev \
	libxcb-xfixes0-dev libxkbcommon-dev python3 desktop-file-utils

log "cargo tools: alacritty eza git-absorb zoxide"
for crate in alacritty eza git-absorb zoxide; do
	have "$crate" || cargo install --locked "$crate"
done

log "lazygit (latest GitHub release)"
lazygit_url="$(curl -fsSL https://api.github.com/repos/jesseduffield/lazygit/releases/latest |
	grep -oiE 'https://[^"]+_linux_x86_64\.tar\.gz' | head -1)"
[[ -n "$lazygit_url" ]] || die "could not find the latest lazygit release"
lazygit_version="$(sed -E 's|.*/download/v([^/]+)/.*|\1|' <<<"$lazygit_url")"
if [[ "$(lazygit --version 2>/dev/null | grep -oE 'version=[^,]+' | cut -d= -f2)" != "$lazygit_version" ]]; then
	mkdir -p "$HOME/.local/bin"
	curl -fsSL "$lazygit_url" | tar -xz -C "$HOME/.local/bin" lazygit
fi
echo "   lazygit $lazygit_version"

log "Alacritty menu entry, icon, completions and terminfo"
# Official files for the installed version. Rewritten on every run, so a stale
# or hand-made entry gets fixed (wrong icon name, missing StartupWMClass).
alacritty_version="$(alacritty --version | awk '{print $2}')"
alacritty_raw="https://raw.githubusercontent.com/alacritty/alacritty/v$alacritty_version/extra"
mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps" "$HOME/.zsh_functions"
curl -fsSL -o "$HOME/.local/share/icons/hicolor/scalable/apps/Alacritty.svg" "$alacritty_raw/logo/alacritty-term.svg"
# Icon by full path: an icon named "Alacritty" elsewhere (e.g. a 64px PNG in
# /usr/share/icons/hicolor/scalable) would otherwise win and look blurry.
curl -fsSL "$alacritty_raw/linux/Alacritty.desktop" |
	sed "s|^Exec=alacritty|Exec=$HOME/.cargo/bin/alacritty|; s|^TryExec=alacritty|TryExec=$HOME/.cargo/bin/alacritty|; s|^Icon=.*|Icon=$HOME/.local/share/icons/hicolor/scalable/apps/Alacritty.svg|" \
		>"$HOME/.local/share/applications/Alacritty.desktop"
update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
curl -fsSL -o "$HOME/.zsh_functions/_alacritty" "$alacritty_raw/completions/_alacritty"
if ! infocmp alacritty >/dev/null 2>&1; then
	tmp="$(mktemp -d)"
	curl -fsSL -o "$tmp/alacritty.info" "$alacritty_raw/alacritty.info"
	sudo tic -xe alacritty,alacritty-direct "$tmp/alacritty.info"
	rm -rf "$tmp"
fi

log "Ghostty (default terminal; Alacritty stays installed as a fallback)"
# Ubuntu's own archive has no ghostty before 26.04; mkasberg's PPA is the
# Ubuntu package Ghostty's docs point to (noble and newer).
if ! dpkg -s ghostty >/dev/null 2>&1 && ! apt-cache show ghostty >/dev/null 2>&1; then
	add_ppa ppa:mkasberg/ghostty-ubuntu
	sudo apt-get update
fi
apt_install ghostty
# xdg-terminal-exec picks the terminal for Ctrl+Alt+T and for apps that open
# one; older GNOME reads the gsettings key.
mkdir -p "$HOME/.config"
echo com.mitchellh.ghostty.desktop >"$HOME/.config/xdg-terminals.list"
if have gsettings; then
	gsettings set org.gnome.desktop.default-applications.terminal exec ghostty || true
fi

log "Nautilus: 'Open in Ghostty' instead of 'Open in Terminal'"
if have nautilus; then
	apt_install python3-nautilus
	sudo apt-get purge -y nautilus-extension-gnome-terminal || true
	pip3 install --user --break-system-packages --upgrade nautilus-open-any-terminal
	glib-compile-schemas "$HOME/.local/share/glib-2.0/schemas/"
	gsettings set com.github.stunkymonkey.nautilus-open-any-terminal terminal ghostty
	gsettings set com.github.stunkymonkey.nautilus-open-any-terminal keybindings '<Ctrl><Alt>t'
	gsettings set com.github.stunkymonkey.nautilus-open-any-terminal new-tab true
	nautilus -q 2>/dev/null || true
fi

log "Node (nvm, latest LTS) + tree-sitter CLI"
if [[ ! -d "$HOME/.nvm" ]]; then
	PROFILE=/dev/null bash -c "$(curl -fsSL https://raw.githubusercontent.com/nvm-sh/nvm/$NVM_VERSION/install.sh)"
fi
export NVM_DIR="$HOME/.nvm"
set +u
. "$NVM_DIR/nvm.sh"
# Global npm packages (gt, ...) live per Node version, so carry them over
# when a new LTS gets installed
prev_node="$(nvm current)"
nvm install --lts
if [[ "$prev_node" != none && "$prev_node" != system && "$prev_node" != "$(nvm current)" ]]; then
	nvm reinstall-packages "$prev_node"
fi
nvm alias default 'lts/*'
set -u
# nvim-treesitter (main branch) needs the tree-sitter CLI to build parsers
have tree-sitter || npm install -g tree-sitter-cli

log "Python (pyenv)"
apt_install libssl-dev zlib1g-dev libbz2-dev libreadline-dev libsqlite3-dev \
	libncursesw5-dev tk-dev libxml2-dev libxmlsec1-dev libffi-dev liblzma-dev
PYENV_ROOT="$HOME/.pyenv"
if [[ ! -x "$PYENV_ROOT/bin/pyenv" ]]; then
	# A ~/.pyenv without bin/pyenv is a broken leftover (e.g. only shims/ and
	# versions/), and pyenv.run refuses to install over it. Move it aside, then
	# bring back the Pythons it had already built.
	old=""
	if [[ -e "$PYENV_ROOT" ]]; then
		old="$PYENV_ROOT.bak.$(date +%Y%m%d-%H%M%S)"
		warn "$PYENV_ROOT has no bin/pyenv, moving it to $old and reinstalling"
		mv "$PYENV_ROOT" "$old"
	fi
	curl -fsSL https://pyenv.run | bash
	if [[ -n "$old" && -d "$old/versions" ]]; then
		mkdir -p "$PYENV_ROOT/versions"
		cp -a "$old/versions/." "$PYENV_ROOT/versions/"
		"$PYENV_ROOT/bin/pyenv" rehash
	fi
fi

log "pipx tools"
# Latest pipx from PyPI in ~/.local/bin, ahead of apt's older one on PATH.
# Afterwards `pipx upgrade pipx` keeps it current. pipx install skips
# packages that are already installed.
pipx install pipx
hash -r
pipx install tldr pre-commit prek grip
