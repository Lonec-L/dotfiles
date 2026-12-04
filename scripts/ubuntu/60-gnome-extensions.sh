#!/usr/bin/env bash
# GNOME top bar extensions from extensions.gnome.org: Astra Monitor (CPU, RAM,
# disk and network usage in the top bar). Skipped when GNOME Shell is not installed.
set -euo pipefail
. "$(dirname "$0")/../lib.sh"

EXTENSIONS=(
	monitor@astraext.github.io # Astra Monitor
)

if ! have gnome-shell; then
	echo "   GNOME Shell not installed, skipping"
	exit 0
fi

# Optional Astra Monitor backend: libgtop gives faster and more detailed stats
apt_install gir1.2-gtop-2.0

shell_major="$(gnome-shell --version | grep -oE '[0-9]+' | head -1)"

# Usage: install_extension <uuid>
# Downloads the newest release for this GNOME version and installs it for the
# current user. Re-running updates it.
install_extension() {
	local uuid="$1" info url tmp
	info="$(curl -fsSL "https://extensions.gnome.org/extension-info/?uuid=$uuid&shell_version=$shell_major")" ||
		die "$uuid has no release for GNOME $shell_major"
	url="$(python3 -I -c 'import json,sys; print(json.load(sys.stdin)["download_url"])' <<<"$info")"
	tmp="$(mktemp -d)"
	curl -fsSL -o "$tmp/ext.zip" "https://extensions.gnome.org$url"
	gnome-extensions install --force "$tmp/ext.zip"
	rm -rf "$tmp"
	echo "   installed $uuid"
}

# Usage: enable_extension <uuid>
# Adds the uuid to the enabled list in gsettings. `gnome-extensions enable`
# fails on Wayland until the shell has loaded a newly installed extension,
# which only happens after logging in again.
enable_extension() {
	local uuid="$1"
	python3 -I - "$uuid" <<-'EOF'
		import ast, subprocess, sys
		uuid = sys.argv[1]
		key = ["org.gnome.shell", "enabled-extensions"]
		raw = subprocess.check_output(["gsettings", "get", *key], text=True).strip()
		enabled = ast.literal_eval(raw.removeprefix("@as ")) or []
		if uuid not in enabled:
		    enabled.append(uuid)
		    subprocess.check_call(["gsettings", "set", *key, str(enabled)])
	EOF
}

log "GNOME extensions (GNOME $shell_major)"
for uuid in "${EXTENSIONS[@]}"; do
	install_extension "$uuid"
	enable_extension "$uuid"
done
warn "log out and back in to load newly installed GNOME extensions"
