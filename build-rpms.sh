#!/bin/sh
# Runs inside a Fedora 41 container of the target CPU (see linux-packages.sh):
#   build-rpms.sh <dir> <aarch64|x86_64>
# Wraps the trees stage-debs.sh left in <dir>/stage into <dir>/out/*.rpm.
# rpmbuild adds the shared-library Requires of each binary itself.
set -e
w=$1; cpu=$2
arch=$([ "$cpu" = aarch64 ] && echo arm64 || echo amd64)
top=/root/rpmbuild; mkdir -p $top/SPECS

rpm() { # name version buildarch root summary requires description
	{
		cat <<EOF
Name:           $1
Version:        $2
Release:        1
Summary:        $5
License:        MIT
URL:            https://www.bucaastudio.com/work/$( [ "$1" = haikucode ] && echo haiku-code || echo "$1")
BuildArch:      $3
EOF
		[ -n "$6" ] && echo "Requires:       $6"
		[ "$1" = temino ] && echo "Recommends:     mesa-vulkan-drivers"
		cat <<EOF
%global debug_package %{nil}
%global __os_install_post %{nil}
%define _build_id_links none

%description
$7

%install
cp -a $4/. %{buildroot}/

%files
EOF
		(cd "$4" && find . -type f -o -type l | sed 's|^\.||' | sort)
	} > $top/SPECS/$1.spec
	command rpmbuild -bb --target "$3" $top/SPECS/$1.spec >/tmp/rpm-$1.log 2>&1 || { tail -20 /tmp/rpm-$1.log; exit 1; }
	cp $top/RPMS/$3/$1-$2-1.$3.rpm "$w/out/"
	echo "rpm $1 $2 $3"
}

ver() { ls "$w/out" | sed -nE "s/^$1_([^_]+)_.*\.deb$/\1/p" | head -1; }

rpm temino "$(ver temino)" "$cpu" "$w/stage/temino-$arch/root" \
	"ADHD-friendly, GPU-accelerated terminal for the AI age" \
	"vulkan-loader, libxkbcommon, libxkbcommon-x11, libwayland-client, libX11, libX11-xcb, libXcursor, libXi" \
	"Temino is a terminal that keeps track of your AI agents: each tab's header names the agent at work, how many messages are queued and whether it's busy, and idle panes show their last command, exit code and git changes."
rpm haikucode "$(ver haikucode)" "$cpu" "$w/stage/haikucode-$arch/root" \
	"Agentic coding CLI" "" \
	"Haiku Code is a coding agent for the terminal: describe a task and it reads and edits files, runs shell commands, searches the web and calls MCP servers, showing a diff and asking before each change."
if [ "$cpu" = aarch64 ]; then
	rpm kigo "$(ver kigo)" noarch "$w/stage/kigo-all/root" \
		"Spotlight and Raycast style launcher" "python3, python3-gobject, gtk3" \
		"Press Alt+Space anywhere, type a few letters and press Enter: Kigo finds applications, settings and files, does arithmetic, opens links and runs shell commands."
fi
