#!/usr/bin/env bash
# Optional desktop apps, asked one by one (ASSUME_YES=1 answers yes to all):
# Docker, VS Code, Signal and VLC from their official apt repos, Blender as
# the latest official tarball from blender.org, and GIMP as the latest
# official AppImage from gimp.org. Downloads are checked against published SHA256s.
set -euo pipefail
. "$(dirname "$0")/../lib.sh"

KEYRINGS=/etc/apt/keyrings
sudo install -d -m 0755 "$KEYRINGS"
ARCH="$(dpkg --print-architecture)"
CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"

# Usage: add_repo <name> <key url> <deb line without signed-by>
add_repo() {
	local name="$1" key_url="$2" line="$3"
	curl -fsSL "$key_url" | sudo gpg --dearmor --yes -o "$KEYRINGS/$name.gpg"
	echo "deb [arch=$ARCH signed-by=$KEYRINGS/$name.gpg] $line" |
		sudo tee "/etc/apt/sources.list.d/$name.list" >/dev/null
}

# Usage: want <name> <command> -> true when <command> is missing and the user
# says yes. Already installed apps are reported and skipped.
want() {
	if have "$2"; then
		echo "   $1: already installed, skipping"
		return 1
	fi
	ask "   Install $1?"
}

log "Desktop apps"
echo "   Asked one by one: Docker, VS Code, Signal, VLC (apt), Blender (latest"
echo "   official release from blender.org) and GIMP (latest official AppImage"
echo "   from gimp.org). Installed apps are skipped, except Blender and GIMP,"
echo "   which are offered as an update."

log "Optional apps"
if want "Docker Engine" docker; then
	add_repo docker https://download.docker.com/linux/ubuntu/gpg \
		"https://download.docker.com/linux/ubuntu $CODENAME stable"
	sudo apt-get update
	apt_install docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
	sudo usermod -aG docker "$USER"
	warn "added $USER to docker group, log out and back in"
fi

if want "VS Code" code; then
	add_repo vscode https://packages.microsoft.com/keys/microsoft.asc \
		"https://packages.microsoft.com/repos/code stable main"
	sudo apt-get update
	apt_install code
fi

if want Signal signal-desktop; then
	add_repo signal https://updates.signal.org/desktop/apt/keys.asc \
		"https://updates.signal.org/desktop/apt xenial main"
	sudo apt-get update
	apt_install signal-desktop
fi

if want VLC vlc; then
	apt_install vlc
fi

# GIMP: latest official AppImage from gimp.org, verified against the SHA256
# published on the downloads page.
# Re-running with "yes" updates it when a new release is out.
install_gimp() {
	apt_install libfuse2t64
	APP_DIR="$HOME/Applications"
	page="$(curl -fsSL https://www.gimp.org/downloads/)"
	gimp_path="$(grep -oE '//download\.gimp\.org/[^"]*-x86_64\.AppImage' <<<"$page" | head -1)"
	gimp_file="${gimp_path##*/}"
	gimp_sha="$(grep -oE "${gimp_file//./\\.}</code>: <kbd>[0-9a-f]{64}" <<<"$page" | grep -oE '[0-9a-f]{64}$' || true)"
	[[ -n "$gimp_path" && -n "$gimp_sha" ]] || die "could not find the GIMP AppImage link or hash on gimp.org"
	gimp="$APP_DIR/$gimp_file"

	if [[ -x "$gimp" ]]; then
		echo "   $gimp_file is already the latest"
	else
		echo "   downloading $gimp_file (about 250 MB)..."
		tmp="$(mktemp -d)"
		curl -fL --progress-bar -o "$tmp/$gimp_file" "https:$gimp_path"
		echo "$gimp_sha  $tmp/$gimp_file" | sha256sum -c --quiet || die "GIMP AppImage hash mismatch"
		chmod +x "$tmp/$gimp_file"
		mkdir -p "$APP_DIR"
		find "$APP_DIR" -maxdepth 1 -name 'GIMP-*-x86_64.AppImage' -delete
		mv "$tmp/$gimp_file" "$gimp"
		rm -rf "$tmp"
		echo "   installed $gimp"
	fi
	mkdir -p "$HOME/.local/bin"
	ln -sf "$gimp" "$HOME/.local/bin/gimp"

	# Menu entry and icon, taken from the AppImage. GIMP's window reports the
	# Wayland app id "gimp", so the entry must be gimp.desktop for the dock to
	# match the running window to its icon.
	tmp="$(mktemp -d)"
	(cd "$tmp" && "$gimp" --appimage-extract 'usr/share/applications/*' >/dev/null &&
		"$gimp" --appimage-extract 'org.gimp.GIMP.Stable.svg' >/dev/null)
	mkdir -p "$HOME/.local/share/applications" "$HOME/.local/share/icons/hicolor/scalable/apps"
	cp "$tmp/squashfs-root/org.gimp.GIMP.Stable.svg" "$HOME/.local/share/icons/hicolor/scalable/apps/"
	sed "s|^Exec=org.gimp.GIMP.Stable|Exec=$gimp|; s|^TryExec=.*|TryExec=$gimp|; s|^StartupWMClass=.*|StartupWMClass=gimp|" \
		"$tmp/squashfs-root/usr/share/applications/org.gimp.GIMP.Stable.desktop" \
		>"$HOME/.local/share/applications/gimp.desktop"
	rm -f "$HOME/.local/share/applications/org.gimp.GIMP.Stable.desktop"
	update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true
	rm -rf "$tmp"
	echo "   menu entry: ~/.local/share/applications/gimp.desktop"

	# Drop the old 2.10 apt package so `gimp` and file associations use the AppImage
	if dpkg -s gimp >/dev/null 2>&1; then
		echo "   removing the apt gimp 2.10 package"
		sudo apt-get purge -y -qq gimp gimp-data >/dev/null
	fi
}

# Blender: latest official Linux tarball from download.blender.org, verified
# against the release's published SHA256 list, unpacked to ~/.local/opt.
# Re-running with "yes" updates it when a new release is out.
install_blender() {
	OPT_DIR="$HOME/.local/opt"
	releases="https://download.blender.org/release"
	series="$(curl -fsSL "$releases/" | grep -oE 'Blender[0-9]+\.[0-9]+/' | sort -uV | tail -1)"
	[[ -n "$series" ]] || die "could not find the latest Blender release on download.blender.org"
	listing="$(curl -fsSL "$releases/$series")"
	blender_file="$(grep -oE 'blender-[0-9.]+-linux-x64\.tar\.xz' <<<"$listing" | sort -uV | tail -1)"
	[[ -n "$blender_file" ]] || die "no Linux tarball in $releases/$series yet"
	blender_version="${blender_file#blender-}"
	blender_version="${blender_version%-linux-x64.tar.xz}"
	blender_dir="$OPT_DIR/${blender_file%.tar.xz}"

	if [[ -x "$blender_dir/blender" ]]; then
		echo "   Blender $blender_version is already the latest"
	else
		blender_sha="$(curl -fsSL "$releases/${series}blender-$blender_version.sha256" |
			awk -v f="$blender_file" '$2 == f {print $1}')"
		[[ -n "$blender_sha" ]] || die "could not find the SHA256 for $blender_file"
		echo "   downloading $blender_file (about 400 MB)..."
		tmp="$(mktemp -d)"
		curl -fL --progress-bar -o "$tmp/$blender_file" "$releases/$series$blender_file"
		echo "$blender_sha  $tmp/$blender_file" | sha256sum -c --quiet || die "Blender tarball hash mismatch"
		mkdir -p "$OPT_DIR"
		tar -xf "$tmp/$blender_file" -C "$tmp"
		find "$OPT_DIR" -maxdepth 1 -name 'blender-*-linux-x64' -type d -exec rm -rf {} +
		mv "$tmp/${blender_file%.tar.xz}" "$blender_dir"
		rm -rf "$tmp"
		echo "   installed $blender_dir"
	fi
	mkdir -p "$HOME/.local/bin"
	ln -sf "$blender_dir/blender" "$HOME/.local/bin/blender"

	# Menu entry and icon from the tarball. Icon by full path so it survives
	# version changes and no other "blender" icon can win.
	apps="$HOME/.local/share/applications"
	icons="$HOME/.local/share/icons/hicolor/scalable/apps"
	mkdir -p "$apps" "$icons"
	cp "$blender_dir/blender.svg" "$icons/blender.svg"
	sed "s|^Exec=blender|Exec=$blender_dir/blender|; s|^Icon=.*|Icon=$icons/blender.svg|" \
		"$blender_dir/blender.desktop" >"$apps/blender.desktop"
	# Drop per-version entries made by Blender's own "Register" button, they
	# would show up as duplicates and break after an update
	find "$apps" -maxdepth 1 -name 'blender-[0-9]*.desktop' -delete
	update-desktop-database "$apps" 2>/dev/null || true
	echo "   menu entry: ~/.local/share/applications/blender.desktop"
}

log "Blender"
if have blender; then
	blender_question="Update Blender to the latest official release (if newer)?"
else
	blender_question="Install Blender (latest official release from blender.org)?"
fi
if ask "   $blender_question"; then
	install_blender
else
	echo "   Blender: skipped"
fi

log "GIMP"
if have gimp; then
	gimp_question="Update GIMP to the latest official AppImage (if newer)?"
else
	gimp_question="Install GIMP (latest official AppImage, replaces apt GIMP 2.10)?"
fi
if ask "   $gimp_question"; then
	install_gimp
else
	echo "   GIMP: skipped"
fi
