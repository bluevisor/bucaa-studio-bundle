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

The bundles are made from the apps' published release files, so release the apps first. A work folder holds:

```
mac/          each app's universal DMG, iSay.dmg + iSay-Intel.dmg, SaddleIsland.dmg,
              Portal.zip, HaikuPinyin-<version>.pkg
mac/x/<app>/  the contents of each, unpacked
linux/        .deb, .rpm and Brain Atlas's .flatpak files
haiku/        .hpkg files
bundles/      the five bundle files
```

1. `fetch-releases.sh <work>`: downloads those files from each app's latest release (gh signed in as bluevisor) and unpacks the Mac ones. It says which file a release lacks.
2. `haiku-pinyin-rpms.sh <work>`: Haiku Pinyin's releases have no `.rpm`; this builds them from the release (its spec, source and data) on Fedora 41 for both CPUs and install-tests them.
3. `make-bundles.sh <work> <date> [mac] [linux] [haiku]`: assembles the five files into `<work>/bundles/` and notarizes the Mac one.
4. `test-linux-bundles.sh <work> <date>`: runs each Linux bundle's `install.sh` in clean Ubuntu 24.04, Debian 13 and Fedora 41 containers of its CPU and checks that every app is installed, finds its libraries and runs.
5. `gh release create v<date> -R bluevisor/bucaa-studio-bundle <work>/bundles/*`.

The other scripts are for the app releases themselves, which upload what they make: `mac-universal.sh <dir> [temino] [haikucode] [kigo]` makes a universal DMG from per-CPU DMGs (or Kigo's universal zip), and `linux-packages.sh <work>` wraps the Linux tarballs of Temino, Haiku Code and Kigo into `.deb` and `.rpm` (Ubuntu 24.04 container per CPU, dependencies from `dpkg-shlibdeps`; Fedora 41) and install-tests them. Both take the versions from the file names. If a release lacks its universal DMG or packages, make them with these and put them in the work folder.

Notes:

- Kigo's packages install its files under `/usr/share/kigo`; `/usr/bin/kigo` sets up the per-user copy in `~/.local` that Kigo's updater and login item use, on first run and whenever the package is newer.
- Docker's x86_64 emulation can't run `fedora:latest` (Fedora 45) `tar` ("Cannot open: Function not implemented"); build on `fedora:41`.
- iSay's Apple silicon and Intel builds differ (separate update feeds), so the Mac bundle carries both.
