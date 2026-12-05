#!/usr/bin/env bash
# Shared helpers, sourced by install.sh, link.sh and scripts/{ubuntu,macos}/*.sh.

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export DOTFILES

# User-installed tools (pipx, lazygit, GIMP, Blender...) live here. .zshrc adds
# it too, but install.sh may run from a shell that does not have it yet.
[[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || export PATH="$HOME/.local/bin:$PATH"

log() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
warn() { printf '\033[1;33m!!  %s\033[0m\n' "$*" >&2; }
die() {
	printf '\033[1;31mxx  %s\033[0m\n' "$*" >&2
	exit 1
}

have() { command -v "$1" >/dev/null 2>&1; }

# Usage: ask "Question?" -> returns 0 on yes. ASSUME_YES=1 answers yes to all.
ask() {
	[[ "${ASSUME_YES:-0}" == 1 ]] && return 0
	local reply
	read -r -p "$1 [y/N] " reply
	[[ "$reply" =~ ^[Yy]$ ]]
}

# Usage: apt_install pkg...  (skips packages that are already installed)
apt_install() {
	local missing=()
	for pkg in "$@"; do
		dpkg -s "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
	done
	((${#missing[@]})) || return 0
	sudo DEBIAN_FRONTEND=noninteractive apt-get install -y "${missing[@]}"
}

# macOS: put Homebrew on PATH for this run (a fresh install is not on it yet).
brew_shellenv() {
	local b
	for b in /opt/homebrew/bin/brew /usr/local/bin/brew; do
		[[ -x "$b" ]] && eval "$("$b" shellenv)" && return 0
	done
	die "Homebrew not found"
}

# Usage: brew_install [--cask] name...  (skips what is already installed)
brew_install() {
	local kind=--formula missing=()
	[[ "${1:-}" == --cask ]] && kind=--cask && shift
	for pkg in "$@"; do
		brew list "$kind" --versions "${pkg##*/}" >/dev/null 2>&1 || missing+=("$pkg")
	done
	((${#missing[@]})) || return 0
	brew install "$kind" "${missing[@]}"
}

# Usage: git_clone_or_pull url dir [extra git clone args...]
git_clone_or_pull() {
	local url="$1" dir="$2"
	shift 2
	if [[ -d "$dir/.git" ]]; then
		git -C "$dir" pull --ff-only --quiet || warn "could not update $dir"
	else
		git clone --quiet "$@" "$url" "$dir"
	fi
}

# Usage: add_ppa ppa:user/name  (does not run apt-get update)
# Skips PPAs that are already configured: add-apt-repository queries the
# Launchpad API, which can take minutes to answer.
add_ppa() {
	local spec="${1#ppa:}" codename
	codename="$(. /etc/os-release && echo "$VERSION_CODENAME")"
	if [[ -f "/etc/apt/sources.list.d/${spec%%/*}-ubuntu-${spec#*/}-$codename.sources" ]]; then
		echo "   $1: already configured"
		return 0
	fi
	sudo add-apt-repository -y -n "$1"
}

# Prints ubuntu, arch, ... from /etc/os-release, or macos on macOS.
distro_id() {
	if [[ "$(uname -s)" == Darwin ]]; then
		echo macos
	elif [[ -r /etc/os-release ]]; then
		(. /etc/os-release && echo "$ID")
	else
		echo unknown
	fi
}

# Ask for the git author name and email and store them in ~/.gitconfig.local,
# which is not tracked. Current values are offered as defaults, so pressing
# Enter keeps them. Without a terminal, existing values are kept as they are.
setup_git_identity() {
	local local_cfg="$HOME/.gitconfig.local" name email input
	name="$(git config --file "$local_cfg" user.name 2>/dev/null ||
		git config --global user.name 2>/dev/null || true)"
	email="$(git config --file "$local_cfg" user.email 2>/dev/null ||
		git config --global user.email 2>/dev/null || true)"

	if [[ -t 0 ]]; then
		log "Git author (stored in $local_cfg)"
		read -r -p "   name  [$name]: " input
		name="${input:-$name}"
		read -r -p "   email [$email]: " input
		email="${input:-$email}"
	fi
	if [[ -z "$name" || -z "$email" ]]; then
		warn "no git author set, run: git config --file $local_cfg user.name/user.email"
		return 0
	fi
	git config --file "$local_cfg" user.name "$name"
	git config --file "$local_cfg" user.email "$email"
	echo "   git author: $name <$email>"
}
