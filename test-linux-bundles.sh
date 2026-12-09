#!/bin/sh
# Installs each Linux bundle the way its README says (./install.sh) in clean
# Ubuntu 24.04, Debian 13 and Fedora 41 containers of its CPU, then checks
# that every app is there and starts:
#   test-linux-bundles.sh <work dir> <date>
# Reads <work dir>/bundles/bucaa-studio-<date>-linux-{x86_64,arm64}.tar.gz.
# A real system has its package lists already; the containers fetch them
# first (apt-get update), since install.sh doesn't.
set -e
work=$(cd "${1:?work dir}" && pwd); date=${2:?date}
name=bucaa-studio-$date
failed=
for cpu in arm64 x86_64; do
	platform=linux/$([ $cpu = arm64 ] && echo arm64 || echo amd64)
	for image in ubuntu:24.04 debian:13 fedora:41; do
		echo ">> $image $cpu"
		docker run --rm --platform $platform -v "$work/bundles":/b:ro $image sh -ec "
			export DEBIAN_FRONTEND=noninteractive
			command -v apt-get >/dev/null && apt-get update -qq >/dev/null
			cd /tmp && tar xzf /b/$name-linux-$cpu.tar.gz && cd $name-linux-$cpu
			./install.sh >/tmp/install.log 2>&1 || { tail -40 /tmp/install.log; exit 1; }
			grep -E '^(Installed|Not installed)' /tmp/install.log
			if command -v dpkg-query >/dev/null; then
				dpkg-query -W -f '\${Package} \${Version}\n' brainatlas temino kigo haikucode haiku-pinyin haiku-pinyin-data
			else
				rpm -q brainatlas temino kigo haikucode ibus-haiku-pinyin haiku-pinyin-data
			fi
			for bin in brainatlas temino; do
				if ldd /usr/bin/\$bin | grep 'not found'; then echo \"\$bin: missing libraries\"; exit 1; fi
			done
			haikucode --version
			python3 -c 'import sys; sys.path.insert(0, \"/usr/share/kigo\"); import gi; gi.require_version(\"Gtk\", \"3.0\"); from gi.repository import Gtk; import kigo.model'
			echo kigo \$(cat /usr/share/kigo/VERSION)
			engine=\$(sed -n 's|.*<exec>\([^ <]*\).*|\1|p' /usr/share/ibus/component/haiku-pinyin.xml)
			\"\$engine\" --version
			echo '$image $cpu: ok'" || failed="$failed $image/$cpu"
	done
done
[ -z "$failed" ] || { echo "failed:$failed" >&2; exit 1; }
