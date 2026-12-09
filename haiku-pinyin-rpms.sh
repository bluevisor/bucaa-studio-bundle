#!/bin/sh
# Haiku Pinyin's Fedora packages, which its releases don't carry: built the
# way its own linux/rpm.sh --release does (the spec, source tarball and data
# asset of the release), on Fedora 41 for each CPU:
#   haiku-pinyin-rpms.sh <work dir> [version]   (default: the latest release)
# Writes haiku-pinyin-data, ibus-haiku-pinyin and fcitx5-haiku-pinyin .rpm
# files to <work dir>/linux/, after installing them in a clean Fedora 41
# container and running the release's linux/check-install.sh.
set -e
work=$(cd "${1:?work dir}" && pwd)
v=${2:-$(gh release view -R bluevisor/haiku-pinyin --json tagName -q .tagName | sed 's/^v//')}
url=https://github.com/bluevisor/haiku-pinyin
b=$work/hp-rpm; rm -rf "$b"; mkdir -p "$b/src" "$work/linux"
curl -fsSL -o "$b/src/haiku-pinyin-$v.tar.gz" "$url/archive/v$v/haiku-pinyin-$v.tar.gz"
curl -fsSL -o "$b/src/haiku-pinyin-data-$v.tar.xz" "$url/releases/download/v$v/haiku-pinyin-data-$v.tar.xz"
tar xzf "$b/src/haiku-pinyin-$v.tar.gz" -C "$b" "haiku-pinyin-$v/linux/fedora/haiku-pinyin.spec.in" "haiku-pinyin-$v/linux/check-install.sh"
sed -e "s|@VERSION@|$v|g" -e "s|@DATE@|$(LC_ALL=C date -u '+%a %b %d %Y')|" \
	"$b/haiku-pinyin-$v/linux/fedora/haiku-pinyin.spec.in" > "$b/src/haiku-pinyin.spec"

rm -f "$work/linux"/*haiku-pinyin*.rpm # older versions from an earlier run
for arch in arm64 amd64; do
	mkdir -p "$b/$arch"
	docker run --rm --platform linux/$arch -v "$b/src":/src:ro -v "$b/$arch":/out fedora:41 sh -ec '
		dnf -q -y install rpm-build gcc-c++ make "pkgconfig(ibus-1.0)" "pkgconfig(gtk+-3.0)" \
			"pkgconfig(Fcitx5Core)" "pkgconfig(Fcitx5Config)" "pkgconfig(Fcitx5Utils)" >/dev/null
		top=/root/rpmbuild; mkdir -p $top/SOURCES $top/SPECS
		cp /src/*.tar.* $top/SOURCES/ && cp /src/haiku-pinyin.spec $top/SPECS/
		rpmbuild -bb $top/SPECS/haiku-pinyin.spec >/tmp/rpmbuild.log 2>&1 || { tail -30 /tmp/rpmbuild.log; exit 1; }
		cp $top/RPMS/*/*.rpm /out/'
	rm -f "$b/$arch"/*-debug*.rpm
	docker run --rm --platform linux/$arch -v "$b/$arch":/out:ro \
		-v "$b/haiku-pinyin-$v/linux/check-install.sh":/check-install.sh:ro fedora:41 sh -ec '
		dnf -q -y install /out/*.rpm >/dev/null
		rpm -q haiku-pinyin-data ibus-haiku-pinyin fcitx5-haiku-pinyin
		sh /check-install.sh'
	cp "$b/$arch"/*.rpm "$work/linux/"
done
ls -la "$work/linux"/*haiku-pinyin*.rpm
