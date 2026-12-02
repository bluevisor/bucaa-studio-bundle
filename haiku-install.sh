#!/bin/sh
# Installs every package in this folder for the current user: Haiku activates
# a package as soon as it's in ~/config/packages, no reboot needed.
#   sh install.sh
here=$(cd "$(dirname "$0")" && pwd)
dest=$(finddir B_USER_PACKAGES_DIRECTORY 2>/dev/null || echo /boot/home/config/packages)
mkdir -p "$dest"
for p in "$here"/*.hpkg; do
	file=$(basename "$p")
	name=$(echo "$file" | sed -E 's/-[0-9][^-]*-[0-9]+-[a-z0-9_]+\.hpkg$//')
	# A copy of the same package already there has to go first, and the
	# package daemon needs a moment between the two, or neither is activated.
	# Brain Atlas was called Mindmap (package mindmap) before 1.1.
	old=$(ls "$dest/$name"-[0-9]*.hpkg 2>/dev/null)
	[ "$name" = brainatlas ] && old="$old $(ls "$dest"/mindmap-[0-9]*.hpkg 2>/dev/null)"
	old=$(echo $old)
	if [ -n "$old" ]; then
		[ "$old" = "$dest/$file" ] && cmp -s "$p" "$old" && { echo "already installed: $file"; continue; }
		rm -f $old
		sleep 2
	fi
	cp "$p" "$dest/" && echo "installed: $file"
done
echo
echo "The apps are in the Deskbar's Applications menu."
echo "Haiku Pinyin shows in the input method menu after the next restart."
