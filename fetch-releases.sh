#!/bin/zsh
# Downloads the files the bundles are made of from each app's latest GitHub
# release, and unpacks the Mac apps:
#   fetch-releases.sh <work dir>
# Writes (see README.md):
#   <work>/mac/        universal DMGs, iSay's two DMGs, Saddle Island's DMG,
#                      Portal's zip and Haiku Pinyin's .pkg
#   <work>/mac/x/<app> the contents of each of those, unpacked
#   <work>/linux/      .deb, .rpm and Brain Atlas's .flatpak files
#   <work>/haiku/      .hpkg files
# and prints each app's release tag. Exits 1 if a release lacks a file the
# bundle needs (an app whose release has no universal DMG or no .deb/.rpm:
# make it with mac-universal.sh or linux-packages.sh; Haiku Pinyin's .rpm
# files come from haiku-pinyin-rpms.sh).
# Needs gh signed in to an account that can read bluevisor's releases
# (GH_TOKEN=$(gh auth token --user bluevisor)).
set -o pipefail
work=$(mkdir -p ${1:?work dir} && cd $1 && pwd)
mkdir -p $work/mac/x $work/linux $work/haiku
missing=()

get() { # repo dir pattern...
	local repo=$1 dir=$2 tag p; shift 2
	tag=$(gh release view -R bluevisor/$repo --json tagName -q .tagName) || { missing+=($repo); return; }
	echo "$repo $tag"
	for p in $@; do
		gh release download $tag -R bluevisor/$repo -D $work/$dir -p $p --clobber 2>/dev/null \
			|| missing+=("$repo $tag: $p")
	done
}

get BrainAtlas-releases mac '*-macos-universal.dmg'
get BrainAtlas-releases linux '*.deb' '*.rpm' '*.flatpak'
get BrainAtlas-releases haiku '*.hpkg'
for repo in temino kigo haikucode; do
	get $repo mac '*-macos-universal.dmg'
	get $repo linux '*.deb' '*.rpm'
	get $repo haiku '*.hpkg'
done
get haiku-pinyin mac 'HaikuPinyin-*.pkg'
get haiku-pinyin linux '*.deb'
get haiku-pinyin haiku '*.hpkg'
get iSay-releases mac iSay.dmg iSay-Intel.dmg
get SaddleIsland-releases mac SaddleIsland.dmg
get Portal-releases mac Portal.zip

# Fetching into a folder used before leaves older versions next to the new
# ones: keep only the newest file of each package.
setopt null_glob
prune() { (( $# > 1 )) && rm -f ${@[1,-2]}; return 0; } # files, sorted oldest first
for arch in amd64 arm64 all; do
	for app in brainatlas temino kigo haikucode haiku-pinyin haiku-pinyin-data fcitx5-haiku-pinyin; do
		prune $work/linux/${app}_[0-9]*_$arch.deb(n)
	done
done
for arch in x86_64 aarch64 noarch; do
	for app in brainatlas temino kigo haikucode; do prune $work/linux/$app-[0-9]*.$arch.rpm(n); done
done
for cpu in x86_64 arm64 x86_gcc2; do
	prune $work/linux/brainatlas-[0-9]*-linux-$cpu.flatpak(n)
	for app in brainatlas temino kigo haikucode haiku_pinyin; do prune $work/haiku/$app-[0-9]*-$cpu.hpkg(n); done
done
for app in brainatlas temino kigo haikucode; do prune $work/mac/$app-[0-9]*-macos-universal.dmg(n); done
prune $work/mac/HaikuPinyin-[0-9]*.pkg(n)

# The Mac apps, unpacked: mac/x/<file name without version and extension>.
unpack() { # file name
	local d=$work/mac/x/$2 m
	rm -rf $d; mkdir -p $d
	case $1 in
	*.zip) ditto -x -k $1 $d || return 1 ;;
	*.dmg)
		m=$(hdiutil attach -nobrowse -readonly $1 | tail -1 | cut -f3) || return 1
		ditto "$m" $d; local ok=$?
		hdiutil detach -quiet "$m"
		(( ok == 0 )) || return 1
		rm -f $d/Applications ;;
	esac
	echo "unpacked ${1:t} -> mac/x/$2"
}
for app in brainatlas temino kigo haikucode; do
	f=($work/mac/$app-*-macos-universal.dmg)
	(( $#f )) && unpack $f[1] $app
done
for f in $work/mac/{iSay,iSay-Intel,SaddleIsland}.dmg $work/mac/Portal.zip; do
	unpack $f ${f:t:r}
done

if (( $#missing )); then
	printf 'missing: %s\n' $missing >&2
	exit 1
fi
