#!/bin/zsh
# Universal (Apple silicon + Intel) Mac DMGs built from the per-CPU release
# files, for apps whose release script still makes one DMG per CPU:
#   mac-universal.sh <work dir>
# <work dir>/x/ holds the unpacked releases (see README.md). Writes
# <work dir>/out/<app>-<version>-macos-universal.dmg, signed, notarized, stapled.
set -o pipefail
work=${1:?work dir}
id="Developer ID Application: Zheng Zheng (CKGXYS3R8N)"
x=$work/x; out=$work/out; mkdir -p $out

dmg() { # name volume stage
	local f=$out/$1
	rm -f $f
	hdiutil create -quiet -volname "$2" -srcfolder "$3" -format UDZO $f || return 1
	codesign --timestamp -s "$id" $f || return 1
	xcrun notarytool submit $f --keychain-profile terminal-cam-notary --wait 2>&1 | grep -E "status:" | tail -1 | sed "s|^|$1|"
	xcrun stapler staple -q $f && spctl -a -t open --context context:primary-signature $f && echo "ok $f"
}

merge_app() { # app-name arm-app x86-app stage version lowercase
	local stage=$4
	rm -rf $stage; mkdir -p $stage
	ditto $2 $stage/$1.app || return 1
	local exe=$(defaults read $PWD/$2/Contents/Info.plist CFBundleExecutable)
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

cd $work
# Temino: the per-CPU DMGs stay in the release, its updater fetches them.
( merge_app Temino x/Temino-0.3.8-macos-arm64/Temino.app x/Temino-0.3.8-macos-x86_64/Temino.app stage/temino \
	&& dmg temino-0.3.8-macos-universal.dmg Temino stage/temino ) &

# Kigo: its -macos.zip is already universal and stapled.
( rm -rf stage/kigo && mkdir -p stage/kigo && ditto x/kigo-macos/Kigo.app stage/kigo/Kigo.app \
	&& ln -s /Applications stage/kigo/Applications \
	&& dmg kigo-0.1.22-macos-universal.dmg Kigo stage/kigo ) &

# Haiku Code: a command-line binary plus its installer script.
(
	rm -rf stage/haikucode && mkdir -p stage/haikucode
	for a in arm64 x86_64; do
		m=$(hdiutil attach -nobrowse -readonly haikucode-0.2.8-macos-$a.dmg | tail -1 | cut -f3)
		cp "$m/haikucode" stage/hc-$a
		[ $a = arm64 ] && cp "$m/Install Haiku Code.command" "$m/LICENSE.txt" stage/haikucode/
		hdiutil detach -quiet "$m"
	done
	lipo -create stage/hc-arm64 stage/hc-x86_64 -output stage/haikucode/haikucode \
		&& codesign --force --timestamp --options runtime --identifier haikucode -s "$id" stage/haikucode/haikucode \
		&& lipo -archs stage/haikucode/haikucode \
		&& dmg haikucode-0.2.8-macos-universal.dmg "Haiku Code 0.2.8" stage/haikucode
) &
wait
ls -la $out
