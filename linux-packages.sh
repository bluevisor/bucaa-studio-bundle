#!/bin/sh
# Wraps the Linux release tarballs of Temino, Haiku Code and Kigo into .deb and
# .rpm packages (their own build scripts only make tarballs; each app's release
# runs this and uploads its own packages):
#   linux-packages.sh <work dir>
# <work dir>/linux/ holds those three release tarballs; packages land in
# <work dir>/linux/out/, then each one is installed into clean Ubuntu 24.04,
# Debian 13 and Fedora 41 containers and its binary checked for missing
# libraries. Brain Atlas and Haiku Pinyin build their own (mindmap/linux/packages.sh,
# haiku-pinyin/linux/deb.sh + rpm.sh).
set -e
work=$(cd "${1:?work dir}" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
cd "$work/linux"
rm -rf out stage && mkdir -p out stage

# Stage each app's /usr tree and write the .deb, in a container of the
# package's CPU (dpkg-shlibdeps reads that CPU's libraries); rpmbuild reuses
# the staged trees.
for arch in arm64 amd64; do
	docker run --rm --platform linux/$arch -v "$work/linux":/w -v "$here":/tools:ro ubuntu:24.04 sh -ec "
		export DEBIAN_FRONTEND=noninteractive
		apt-get update -qq >/dev/null && apt-get install -y -qq dpkg-dev imagemagick >/dev/null
		sh /tools/stage-debs.sh /w $arch"
done

for arch in arm64 amd64; do
	rpmarch=$([ $arch = arm64 ] && echo aarch64 || echo x86_64)
	docker run --rm --platform linux/$arch -v "$work/linux":/w -v "$here":/tools:ro fedora:41 sh -ec "
		dnf -q -y install rpm-build >/dev/null
		sh /tools/build-rpms.sh /w $rpmarch"
done

for arch in arm64 amd64; do
	rpmarch=$([ $arch = arm64 ] && echo aarch64 || echo x86_64)
	for image in ubuntu:24.04 debian:13; do
		docker run --rm --platform linux/$arch -v "$work/linux/out":/out:ro $image sh -ec "
			export DEBIAN_FRONTEND=noninteractive
			apt-get update -qq >/dev/null
			apt-get install -y -qq /out/temino_*_$arch.deb /out/haikucode_*_$arch.deb /out/kigo_*_all.deb >/dev/null
			if ldd /usr/bin/temino | grep 'not found'; then exit 1; fi
			haikucode --version >/dev/null
			python3 -c 'import sys; sys.path.insert(0, \"/usr/share/kigo\"); import gi; gi.require_version(\"Gtk\", \"3.0\"); from gi.repository import Gtk; import kigo.model'
			echo '$image $arch: debs ok'"
	done
	docker run --rm --platform linux/$arch -v "$work/linux/out":/out:ro fedora:41 sh -ec "
		dnf -q -y install /out/temino-*.$rpmarch.rpm /out/haikucode-*.$rpmarch.rpm /out/kigo-*.noarch.rpm >/dev/null 2>&1
		if ldd /usr/bin/temino | grep 'not found'; then exit 1; fi
		haikucode --version >/dev/null
		python3 -c 'import sys; sys.path.insert(0, \"/usr/share/kigo\"); import gi; gi.require_version(\"Gtk\", \"3.0\"); from gi.repository import Gtk; import kigo.model'
		echo 'fedora:41 $arch: rpms ok'"
done
ls -la out
