#!/bin/zsh
# Universal (Apple silicon + Intel) Mac DMGs, for an app release that has
# only per-CPU builds (Temino, Haiku Code) or a universal zip (Kigo):
#   mac-universal.sh <dir> [temino] [haikucode] [kigo]
# Reads the release files in <dir>: <app>-<version>-macos-{arm64,x86_64}.dmg
# for Temino and Haiku Code, kigo-<version>-macos.zip for Kigo; the version
# comes from the file names (the newest if there are several). With no app
# named, tries all three. Writes
# <dir>/out/<app>-<version>-macos-universal.dmg, signed, notarized, stapled.
set -o pipefail
setopt null_glob extended_glob
dir=$(cd ${1:?dir with the release files} && pwd); shift
apps=($@); (( $#apps )) || apps=(temino haikucode kigo)
id="Developer ID Application: Zheng Zheng (CKGXYS3R8N)"
out=$dir/out; mkdir -p $out $dir/stage
cd $dir

version() { # app suffix: version of the newest <app>-<version><suffix> here
	local f=((#i)$1-[0-9]*$2(n))
	(( $#f )) || { echo "$1: no $1-<version>$2 in $dir" >&2; return 1; }
	f=${f[-1]:t}; f=${f#(#i)$1-}; echo ${f%$2}
}

attach() { hdiutil attach -nobrowse -readonly $1 | tail -1 | cut -f3; }

dmg() { # name volume stage
	local f=$out/$1
	rm -f $f
	hdiutil create -quiet -volname "$2" -srcfolder "$3" -format UDZO $f || return 1
	codesign --timestamp -s "$id" $f || return 1
	xcrun notarytool submit $f --keychain-profile terminal-cam-notary --wait 2>&1 | grep -E "status:" | tail -1 | sed "s|^|$1|"
	xcrun stapler staple -q $f && spctl -a -t open --context context:primary-signature $f && echo "ok $f"
}

merge_app() { # app-name arm-app x86-app stage
	local stage=$4
	rm -rf $stage; mkdir -p $stage
	ditto $2 $stage/$1.app || return 1
	local exe=$(defaults read $2/Contents/Info.plist CFBundleExecutable)
	local ent=$(mktemp)
	codesign -d --entitlements - --xml $2 > $ent 2>/dev/null
	lipo -create $2/Contents/MacOS/$exe $3/Contents/MacOS/$exe -output $stage/$1.app/Contents/MacOS/$exe || return 1
	if [ -s $ent ]; then
		codesign --force --timestamp --options runtime --entitlements $ent -s "$id" $stage/$1.app || return 1
	else
		codesign --force --timestamp --options runtime -s "$id" $stage/$1.app || return 1
	fi
	rm -f $ent
	codesign --verify --strict --deep $stage/$1.app && lipo -archs $stage/$1.app/Contents/MacOS/$exe
	ln -s /Applications $stage/Applications
}

# Temino: the per-CPU DMGs stay in the release, its updater fetches them.
temino() {
	local v; v=$(version temino -macos-arm64.dmg) || return 1
	local a=$(attach (#i)temino-$v-macos-arm64.dmg) x=$(attach (#i)temino-$v-macos-x86_64.dmg) ok=0
	merge_app Temino $a/Temino.app $x/Temino.app stage/temino || ok=1
	hdiutil detach -quiet $a; hdiutil detach -quiet $x
	(( ok == 0 )) && dmg temino-$v-macos-universal.dmg Temino stage/temino
}

# Haiku Code: a command-line binary plus its installer script.
haikucode() {
	local v a m; v=$(version haikucode -macos-arm64.dmg) || return 1
	rm -rf stage/haikucode && mkdir -p stage/haikucode
	for a in arm64 x86_64; do
		m=$(attach haikucode-$v-macos-$a.dmg) || return 1
		cp "$m/haikucode" stage/hc-$a
		[ $a = arm64 ] && cp "$m/Install Haiku Code.command" "$m/LICENSE.txt" stage/haikucode/
		hdiutil detach -quiet "$m"
	done
	lipo -create stage/hc-arm64 stage/hc-x86_64 -output stage/haikucode/haikucode \
		&& codesign --force --timestamp --options runtime --identifier haikucode -s "$id" stage/haikucode/haikucode \
		&& lipo -archs stage/haikucode/haikucode \
		&& dmg haikucode-$v-macos-universal.dmg "Haiku Code $v" stage/haikucode
}

# Kigo: its -macos.zip is already universal and stapled.
kigo() {
	local v; v=$(version kigo -macos.zip) || return 1
	rm -rf stage/kigo && mkdir -p stage/kigo && ditto -x -k kigo-$v-macos.zip stage/kigo \
		&& ln -s /Applications stage/kigo/Applications \
		&& dmg kigo-$v-macos-universal.dmg Kigo stage/kigo
}

for app in $apps; do
	case $app in
	temino|haikucode|kigo) $app & ;;
	*) echo "mac-universal.sh: unknown app $app" >&2; exit 1 ;;
	esac
done
wait
ls -la $out
