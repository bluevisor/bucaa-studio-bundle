#!/bin/sh
# Runs inside an Ubuntu 24.04 container of the target CPU (see linux-packages.sh):
#   stage-debs.sh <dir> <arm64|amd64>
# Unpacks the release tarballs in <dir>, stages each app's /usr tree under
# <dir>/stage/<app>-<arch>/root (rpmbuild reuses it) and writes <dir>/out/*.deb.
set -e
w=$1; arch=$2
cd "$w"
# Temino names its ARM tarball linux-arm64 from 0.4.0 on, linux-aarch64 before.
tcpu=$([ "$arch" = arm64 ] && { ls temino-*-linux-arm64.tar.gz >/dev/null 2>&1 && echo arm64 || echo aarch64; } || echo x86_64)
hcpu=$([ "$arch" = arm64 ] && echo arm64 || echo x86_64)
maint="John Zheng <bluevisor@gmail.com>"
mkdir -p debian && printf 'Source: x\n\nPackage: x\nArchitecture: any\n' > debian/control

# Temino: GPU terminal. Vulkan, Wayland and X libraries are loaded at run time,
# so they are listed by hand on top of what dpkg-shlibdeps finds.
f=$(ls temino-*-linux-$tcpu.tar.gz); ver=$(echo "$f" | sed -E 's/^temino-(.*)-linux-.*/\1/')
s=stage/temino-$arch; root=$s/root; rm -rf "$s"; mkdir -p "$s"
tar xzf "$f" -C "$s"; src=$s/temino-$ver-linux-$tcpu
install -Dm755 "$src/temino" "$root/usr/bin/temino"
install -Dm644 "$src/temino.desktop" "$root/usr/share/applications/temino.desktop"
install -Dm644 "$src/LICENSE" "$root/usr/share/doc/temino/copyright"
for px in 512 256 128 64 48 32; do
	mkdir -p "$root/usr/share/icons/hicolor/${px}x$px/apps"
	convert "$src/icon.png" -resize "${px}x$px" "$root/usr/share/icons/hicolor/${px}x$px/apps/temino.png"
done
deps=$(dpkg-shlibdeps -O -e"$root/usr/bin/temino" | sed 's/^shlibs:Depends=//')
mkdir -p "$root/DEBIAN"
cat > "$root/DEBIAN/control" <<EOF
Package: temino
Version: $ver
Architecture: $arch
Maintainer: $maint
Installed-Size: $(du -sk "$root/usr" | cut -f1)
Depends: $deps, libvulkan1, libxkbcommon0, libxkbcommon-x11-0, libwayland-client0, libx11-6, libx11-xcb1, libxcursor1, libxi6
Recommends: mesa-vulkan-drivers
Section: x11
Priority: optional
Homepage: https://www.bucaastudio.com/work/temino
Description: ADHD-friendly, GPU-accelerated terminal for the AI age
 Temino is a terminal that keeps track of your AI agents: each tab's header
 names the agent at work, how many messages are queued and whether it's
 busy, and idle panes show their last command, exit code and git changes.
EOF
dpkg-deb --root-owner-group -Zxz --build "$root" "out/temino_${ver}_$arch.deb" >/dev/null
rm -rf "$root/DEBIAN"; echo "deb temino $ver $arch"

# Haiku Code: one static binary.
f=$(ls haikucode-*-linux-$hcpu.tar.gz); ver=$(echo "$f" | sed -E 's/^haikucode-(.*)-linux-.*/\1/')
s=stage/haikucode-$arch; root=$s/root; rm -rf "$s"; mkdir -p "$s"
tar xzf "$f" -C "$s"
install -Dm755 "$s/haikucode" "$root/usr/bin/haikucode"
mkdir -p "$root/DEBIAN"
cat > "$root/DEBIAN/control" <<EOF
Package: haikucode
Version: $ver
Architecture: $arch
Maintainer: $maint
Installed-Size: $(du -sk "$root/usr" | cut -f1)
Section: devel
Priority: optional
Homepage: https://www.bucaastudio.com/work/haiku-code
Description: Agentic coding CLI
 Haiku Code is a coding agent for the terminal: describe a task and it reads
 and edits files, runs shell commands, searches the web and calls MCP
 servers, showing a diff and asking before each change.
EOF
dpkg-deb --root-owner-group -Zxz --build "$root" "out/haikucode_${ver}_$arch.deb" >/dev/null
rm -rf "$root/DEBIAN"; echo "deb haikucode $ver $arch"

# Kigo: Python + GTK 3, the same files for every CPU, so it's built once.
[ "$arch" = arm64 ] || exit 0
f=$(ls kigo-*-linux.tar.gz); ver=$(echo "$f" | sed -E 's/^kigo-(.*)-linux\.tar\.gz/\1/')
s=stage/kigo-all; root=$s/root; rm -rf "$s"; mkdir -p "$s"
tar xzf "$f" -C "$s"; src=$s/kigo-$ver
mkdir -p "$root/usr/share/kigo" "$root/usr/bin"
cp -R "$src/kigo" "$src/kigo.svg" "$src/com.bluevisor.kigo.png" "$src/VERSION" "$src/install.sh" "$root/usr/share/kigo/"
find "$root/usr/share/kigo" -name __pycache__ -prune -exec rm -rf {} +
install -Dm644 "$src/LICENSE" "$root/usr/share/doc/kigo/copyright"
install -Dm644 "$src/com.bluevisor.kigo.png" "$root/usr/share/icons/hicolor/512x512/apps/com.bluevisor.kigo.png"
# Kigo runs from a per-user copy in ~/.local (its updater and its login item
# point there), so the command sets that copy up from the package on first
# run, and again when the package is newer than the copy.
cat > "$root/usr/bin/kigo" <<'EOF'
#!/bin/sh
pkg=/usr/share/kigo
user=${XDG_DATA_HOME:-$HOME/.local/share}/kigo/app
newer() { [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | tail -1)" = "$1" ] && [ "$1" != "$2" ]; }
if [ ! -x "$HOME/.local/bin/kigo" ] || [ ! -f "$user/VERSION" ] ||
	newer "$(cat $pkg/VERSION)" "$(cat "$user/VERSION")"; then
	sh "$pkg/install.sh" --update >/dev/null || exit 1
fi
exec "$HOME/.local/bin/kigo" "$@"
EOF
chmod 755 "$root/usr/bin/kigo"
mkdir -p "$root/usr/share/applications"
cat > "$root/usr/share/applications/com.bluevisor.kigo.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Kigo
Comment=Launcher: Alt+Space, type, Enter
Exec=kigo
Icon=com.bluevisor.kigo
Categories=Utility;
Keywords=launcher;search;spotlight;raycast;
StartupNotify=false
EOF
mkdir -p "$root/DEBIAN"
cat > "$root/DEBIAN/control" <<EOF
Package: kigo
Version: $ver
Architecture: all
Maintainer: $maint
Installed-Size: $(du -sk "$root/usr" | cut -f1)
Depends: python3, python3-gi, gir1.2-gtk-3.0
Recommends: xdg-user-dirs
Section: utils
Priority: optional
Homepage: https://www.bucaastudio.com/work/kigo
Description: Spotlight and Raycast style launcher
 Press Alt+Space anywhere, type a few letters and press Enter: Kigo finds
 applications, settings and files, does arithmetic, opens links and runs
 shell commands.
EOF
dpkg-deb --root-owner-group -Zxz --build "$root" "out/kigo_${ver}_all.deb" >/dev/null
rm -rf "$root/DEBIAN"; echo "deb kigo $ver all"
