#!/bin/sh
# Installs the apps in this bundle with your system's package manager.
#   ./install.sh                     every app
#   ./install.sh brainatlas temino   only these: brainatlas temino kigo haikucode haiku-pinyin
#                                    (mindmap = brainatlas, its name before 1.1)
# Ubuntu, Debian and Mint get the .deb packages (deb/), Fedora the .rpm ones
# (rpm/). Asks for your password through sudo.
set -u
here=$(cd "$(dirname "$0")" && pwd)
apps=$(echo "${*:-brainatlas temino kigo haikucode haiku-pinyin}" | sed -E 's/(^| )mindmap( |$)/\1brainatlas\2/g')
sudo=
[ "$(id -u)" = 0 ] || sudo=sudo

if command -v apt-get >/dev/null 2>&1; then
	fmt=deb
elif command -v dnf >/dev/null 2>&1; then
	fmt=rpm
else
	echo "install.sh: no apt or dnf here. The packages are in $here/deb and $here/rpm." >&2
	exit 1
fi

# Haiku Pinyin comes for IBus (GNOME's input framework) or Fcitx5; pick the
# one this desktop runs.
im=ibus
case "${XMODIFIERS:-}${GTK_IM_MODULE:-}" in *fcitx*) im=fcitx5 ;; esac
pgrep -x fcitx5 >/dev/null 2>&1 && im=fcitx5

files() {
	case $fmt.$1 in
	deb.haiku-pinyin)
		echo "$here"/deb/haiku-pinyin-data_*_all.deb
		if [ $im = fcitx5 ]; then echo "$here"/deb/fcitx5-haiku-pinyin_*.deb; else echo "$here"/deb/haiku-pinyin_*.deb; fi ;;
	deb.*) echo "$here"/deb/"$1"_*.deb ;;
	rpm.haiku-pinyin) echo "$here"/rpm/haiku-pinyin-data-*.rpm "$here"/rpm/$im-haiku-pinyin-[0-9]*.rpm ;;
	rpm.*) echo "$here"/rpm/"$1"-[0-9]*.rpm ;;
	esac
}

done_apps= failed=
for app in $apps; do
	set -- $(files "$app")
	[ -f "$1" ] || { echo "install.sh: no package for $app in this bundle" >&2; failed="$failed $app"; continue; }
	echo ">> $app"
	if [ $fmt = deb ]; then
		$sudo apt-get install -y "$@"
	else
		$sudo dnf install -y "$@"
	fi
	if [ $? = 0 ]; then
		done_apps="$done_apps $app"
	elif [ "$app" = brainatlas ] && command -v flatpak >/dev/null 2>&1; then
		# Older systems (Ubuntu 22.04) lack the GTK 4.14 Brain Atlas needs; the
		# Flatpak brings its own.
		echo ">> brainatlas: your GTK is too old for the package; installing the Flatpak instead"
		flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo &&
			flatpak install --user -y "$here"/flatpak/brainatlas-*.flatpak &&
			done_apps="$done_apps brainatlas(flatpak)" || failed="$failed brainatlas"
	else
		failed="$failed $app"
	fi
done

echo
[ -n "$done_apps" ] && echo "Installed:$done_apps"
case " $done_apps " in *" haiku-pinyin "*)
	echo "Haiku Pinyin: log out and back in, then add it as an input source ($im)." ;;
esac
if [ -n "$failed" ]; then
	echo "Not installed:$failed" >&2
	case " $failed " in *" brainatlas "*)
		echo "Brain Atlas needs GTK 4.14 and libadwaita 1.5 (Ubuntu 24.04, Debian 13, Fedora 41 or later)." \
			"On an older system, install Flatpak and run this again." >&2 ;;
	esac
	exit 1
fi
