# Bucaa Studio bundle

Every Bucaa Studio app for one system in a single download, from the [latest release](https://github.com/bluevisor/bucaa-studio-bundle/releases/latest):

| File | What's in it |
|---|---|
| `bucaa-studio-<date>-macos-universal.dmg` | Brain Atlas, Temino, Kigo, Haiku Code, Haiku Pinyin, iSay, Saddle Island, Portal (Apple silicon and Intel; signed and notarized) |
| `bucaa-studio-<date>-linux-x86_64.tar.gz`, `-linux-arm64.tar.gz` | Brain Atlas, Temino, Kigo, Haiku Code, Haiku Pinyin as `.deb` and `.rpm`, plus `install.sh` |
| `bucaa-studio-<date>-haiku-x86_64.zip`, `-haiku-arm64.zip` | the same five as `.hpkg`, plus `install.sh` |

- **Mac:** open the disk image and drag the apps you want to Applications; the Read Me inside covers the rest.
- **Linux:** unpack and run `./install.sh` (Ubuntu 24.04+, Debian 13+, Fedora 41+; on older systems Brain Atlas installs as a Flatpak).
- **Haiku:** unzip and run `sh install.sh`, or copy the `.hpkg` files to `~/config/packages`.

Each app also has its own release; [bucaastudio.com](https://www.bucaastudio.com) links to them.

## Making a bundle

The scripts here build the bundles from the apps' published release files. A work folder holds:

```
mac/x/<release>/<App>.app   apps unpacked from each Mac release (DMG or zip)
mac/stage/temino, haikucode  universal builds made by mac-universal.sh
linux/                       Linux release tarballs (temino, haikucode, kigo)
linux/out/                   .deb and .rpm made by linux-packages.sh
hp-rpm/                      Haiku Pinyin .rpm (its own linux/rpm.sh, on fedora:41)
in/                          every .hpkg, Haiku Pinyin's .deb and Mac .pkg
upload/brainatlas/           Brain Atlas's release files (Mindmap before 1.1)
```

1. `mac-universal.sh <work>`: merges per-CPU Mac builds (Temino, Haiku Code) into universal DMGs, and makes Kigo's DMG from its universal zip; signs, notarizes, staples.
2. `linux-packages.sh <work>`: wraps the Linux tarballs into `.deb` (Ubuntu 24.04 container per CPU, dependencies from `dpkg-shlibdeps`) and `.rpm` (Fedora 41), then installs each into clean Ubuntu 24.04, Debian 13 and Fedora 41 containers.
3. `make-bundles.sh <work> <date> [mac] [linux] [haiku]`: assembles the five files into `<work>/bundles/`.
4. `gh release create v<date> -R bluevisor/bucaa-studio-bundle <work>/bundles/*`.

Notes:

- Kigo's packages install its files under `/usr/share/kigo`; `/usr/bin/kigo` sets up the per-user copy in `~/.local` that Kigo's updater and login item use, on first run and whenever the package is newer.
- Docker's x86_64 emulation can't run `fedora:latest` (Fedora 45) `tar` ("Cannot open: Function not implemented"); build on `fedora:41`.
- iSay's Apple silicon and Intel builds differ (separate update feeds), so the Mac bundle carries both.
