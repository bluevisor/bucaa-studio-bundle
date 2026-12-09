#!/bin/zsh
# Builds the five "every app" bundles from the files fetch-releases.sh (and
# haiku-pinyin-rpms.sh) gathered in <work dir> (see README.md):
#   make-bundles.sh <work dir> <date, e.g. 2026.12.01> [mac] [linux] [haiku]
# Writes <work dir>/bundles/bucaa-studio-<date>-<os>-<cpu>.<ext>; the Mac DMG
# is signed, notarized and stapled.
set -o pipefail
setopt null_glob
work=$(cd ${1:?work dir} && pwd); date=${2:?date}; shift 2
# Not (${@:-mac linux haiku}): zsh keeps that default as one word, so no part
# matched and a run with no parts built nothing and still exited 0.
parts=($@); (( $#parts )) || parts=(mac linux haiku)
tools=${0:A:h}
id="Developer ID Application: Zheng Zheng (CKGXYS3R8N)"
out=$work/bundles; mkdir -p $out
name=bucaa-studio-$date
has() { (( $# )) } # a glob matched (null_glob: no match = no words)

if (( ${parts[(I)mac]} )); then
	stage=$work/bstage/mac; rm -rf $stage; mkdir -p $stage
	x=$work/mac/x
	for app in "$x/brainatlas/Brain Atlas.app" $x/temino/Temino.app $x/kigo/Kigo.app \
		$x/iSay/iSay.app "$x/SaddleIsland/Saddle Island.app" $x/Portal/Portal.app; do
		ditto "$app" "$stage/${app:t}" || exit 1
	done
	mkdir -p "$stage/For Intel Macs" && ditto $x/iSay-Intel/iSay.app "$stage/For Intel Macs/iSay.app" || exit 1
	[ -x $x/haikucode/haikucode ] && ditto $x/haikucode "$stage/Haiku Code" || exit 1
	pkg=($work/mac/HaikuPinyin-[0-9]*.pkg(n))
	(( $#pkg )) && cp $pkg[-1] "$stage/Install Haiku Pinyin.pkg" || exit 1
	ln -s /Applications $stage/Applications
	cat > "$stage/Read Me.txt" <<EOF
Bucaa Studio apps, $date

Drag the apps you want to Applications:
  Brain Atlas, Temino, Kigo, Saddle Island, Portal (Apple silicon only) and iSay.
  iSay comes in two builds: iSay.app here for Apple silicon, and the one in
  "For Intel Macs" for an Intel Mac.

Haiku Pinyin is an input method: open "Install Haiku Pinyin.pkg".
Haiku Code runs in Terminal: open the "Haiku Code" folder and double-click
"Install Haiku Code.command".

Every app is signed and notarized by Apple. More at https://www.bucaastudio.com
EOF
	for app in $stage/*.app "$stage/For Intel Macs/iSay.app"; do
		codesign --verify --deep --strict "$app" || { echo "bad signature: $app"; exit 1; }
	done
	codesign --verify --strict "$stage/Haiku Code/haikucode" || exit 1
	f=$out/$name-macos-universal.dmg; rm -f $f
	hdiutil create -quiet -volname "Bucaa Studio" -srcfolder $stage -format UDZO $f || exit 1
	codesign --timestamp -s "$id" $f || exit 1
	xcrun notarytool submit $f --keychain-profile terminal-cam-notary --wait 2>&1 | grep -E "status:" | tail -1
	xcrun stapler staple -q $f && spctl -a -t open --context context:primary-signature $f && echo "ok ${f:t}"
fi

if (( ${parts[(I)linux]} )); then
	for cpu in x86_64 arm64; do
		deb=$([ $cpu = arm64 ] && echo arm64 || echo amd64)
		rpm=$([ $cpu = arm64 ] && echo aarch64 || echo x86_64)
		d=$work/bstage/$name-linux-$cpu; rm -rf $d; mkdir -p $d/deb $d/rpm $d/flatpak
		cp $work/linux/*_{$deb,all}.deb $d/deb/ && cp $work/linux/*.{$rpm,noarch}.rpm $d/rpm/ \
			&& cp $work/linux/brainatlas-*-linux-$cpu.flatpak $d/flatpak/ || exit 1
		for p in brainatlas temino kigo haikucode haiku-pinyin haiku-pinyin-data fcitx5-haiku-pinyin; do
			has $d/deb/${p}_[0-9]*.deb || { echo "no $p .deb for $cpu"; exit 1; }
		done
		for p in brainatlas temino kigo haikucode haiku-pinyin-data ibus-haiku-pinyin fcitx5-haiku-pinyin; do
			has $d/rpm/$p-[0-9]*.rpm || { echo "no $p .rpm for $cpu"; exit 1; }
		done
		install -m 755 $tools/linux-install.sh $d/install.sh
		cat > $d/README.txt <<EOF
Bucaa Studio apps for Linux ($cpu), $date:
Brain Atlas, Temino, Kigo, Haiku Code and Haiku Pinyin.

Install them all:   ./install.sh
Or only some:       ./install.sh brainatlas temino

Ubuntu, Debian and Mint get the .deb packages in deb/, Fedora the .rpm
packages in rpm/. Brain Atlas needs GTK 4.14 (Ubuntu 24.04, Debian 13, Fedora 41
or later); on an older system with Flatpak, install.sh installs the Flatpak
in flatpak/ instead. More at https://www.bucaastudio.com
EOF
		COPYFILE_DISABLE=1 tar --no-xattrs --owner=0 --group=0 -czf $out/$name-linux-$cpu.tar.gz -C $work/bstage $name-linux-$cpu \
			&& echo "ok $name-linux-$cpu.tar.gz ($(ls $d/deb | wc -l | tr -d ' ') debs, $(ls $d/rpm | wc -l | tr -d ' ') rpms)"
	done
fi

if (( ${parts[(I)haiku]} )); then
	for cpu in x86_64 arm64; do
		d=$work/bstage/$name-haiku-$cpu; rm -rf $d; mkdir -p $d
		cp $work/haiku/*-$cpu.hpkg $d/ || exit 1
		for p in brainatlas temino kigo haikucode haiku_pinyin; do
			has $d/$p-[0-9]*.hpkg || { echo "no $p .hpkg for $cpu"; exit 1; }
		done
		install -m 755 $tools/haiku-install.sh $d/install.sh
		cat > $d/ReadMe.txt <<EOF
Bucaa Studio apps for Haiku ($cpu), $date:
Brain Atlas, Temino, Kigo, Haiku Code and Haiku Pinyin.

Install them all: open Terminal here and run  sh install.sh
Or copy the .hpkg files you want to ~/config/packages.
More at https://www.bucaastudio.com
EOF
		rm -f $out/$name-haiku-$cpu.zip
		(cd $work/bstage && zip -q -r -X $out/$name-haiku-$cpu.zip $name-haiku-$cpu) \
			&& echo "ok $name-haiku-$cpu.zip ($(ls $d/*.hpkg | wc -l | tr -d ' ') packages)"
	done
fi
ls -la $out
