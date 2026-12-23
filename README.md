# TorrentX

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-f71uday-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/f71uday)

A cross-platform Flutter BitTorrent client powered by `libtorrent` 2.1.1 (via `libtorrent_flutter`) with in-app HTTP streaming playback (`media_kit`).

Targets **Android**, **iOS**, **macOS**, **Linux**, and **Windows**.

[![Latest Release](https://img.shields.io/github/v/release/f71uday/torrentx?sort=semver)](https://github.com/f71uday/torrentx/releases/latest)
[![Desktop Release Build](https://github.com/f71uday/torrentx/actions/workflows/desktop-release.yml/badge.svg)](https://github.com/f71uday/torrentx/actions/workflows/desktop-release.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20iOS%20%7C%20macOS%20%7C%20Linux%20%7C%20Windows-informational)](#install)

---

## Install

Download prebuilt binaries and `SHA256SUMS.txt` from [GitHub Releases](https://github.com/f71uday/torrentx/releases/latest), or install via package manager:

### macOS (Homebrew)
```bash
brew install --cask f71uday/tap/torrentx
```
> Builds are currently unsigned and not notarized. If macOS Gatekeeper blocks the app on first launch, run `xattr -cr /Applications/torrentx.app` (or allow it under **System Settings → Privacy & Security → Open Anyway**).

### Linux (x64)
- **Debian / Ubuntu (`.deb`):** Download `torrentx_<version>_amd64.deb` from Releases and install:
  ```bash
  sudo apt install ./torrentx_<version>_amd64.deb
  ```
- **Portable archive:** Download `TorrentX-<version>-linux-x64.tar.gz` (includes `torrentx.desktop` and `torrentx.png`).
- An APT repository pipeline (`f71uday/apt-repo`) is wired in CI — see [DESKTOP_RELEASE.md](DESKTOP_RELEASE.md#3-one-time-linux-deb--apt-repository-setup-f71udayapt-repo).

### Windows (x64)
- **Installer:** Download and run `TorrentX-<version>-windows-x64-setup.exe` (Inno Setup, per-user default with optional `magnet:` and `.torrent` associations).
  > Builds are currently unsigned; Windows SmartScreen may show **More info → Run anyway**.
- **Winget:** Initial package submission for `f71uday.TorrentX` is pending review in [microsoft/winget-pkgs#515385](https://github.com/microsoft/winget-pkgs/pull/515385). Once merged:
  ```powershell
  winget install f71uday.TorrentX
  ```

### Android & iOS
- **Android:** Distributed via Google Play testing tracks ([PLAY_STORE_RELEASE.md](PLAY_STORE_RELEASE.md)) or built locally from source.
- **iOS:** Build locally via Xcode on macOS.

---

## Features

- **Torrent management:** Add via magnet link, `.torrent` file, or incoming `magnet:` / `.torrent` deep links (`app_links`); pause, resume, recheck integrity, remove (with optional file deletion), filter chips, inline search, and sorting.
- **Persistence:** Added magnet links and copied `.torrent` files persist across app restarts.
- **In-app video streaming:** Dedicated full-screen `media_kit` player with live buffer %, read-ahead seconds, active peer count, and stream download rate overlay. Streams are automatically stopped and disposed on exit.
- **Per-file selection:** Toggle individual files on/off via `setFilePriorities`.
- **Configurable search indexers:** Search your local library and/or user-configured Torznab XML / JSON indexer endpoints (e.g., Jackett, Prowlarr). No third-party indexes are hardcoded.
- **RSS & Atom feeds:** Subscribe to RSS/Atom feeds with keyword or regex include/exclude rules, seen-item deduplication, and optional auto-download.
- **Settings & engine tuning:** System/Light/Dark theme, custom download folder picker, download/upload speed limits, connections limit, Wi-Fi-only mode, seed ratio auto-stop, and protocol toggles (Force Encryption, DHT, uTP, UPnP/NAT-PMP).
- **Notifications & background service:** Completion and RSS notifications on Android, iOS, macOS, and Linux (`flutter_local_notifications` / `flutter_local_notifications_linux`; safely disabled as a no-op on Windows under `17.x`) plus throttled Android foreground service (`flutter_foreground_task`).

---

## Build from Source

Prerequisites: Flutter SDK (`>=3.5.0` Dart constraint; CI uses `3.50.1`).

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
```

### Platform Notes

- **Android:** First build downloads prebuilt `libtorrent_flutter` native libraries from GitHub Releases. Uses app-accessible storage by default (`path_provider`) and does not request `MANAGE_EXTERNAL_STORAGE` or `REQUEST_INSTALL_PACKAGES`.
- **iOS:** Scaffolded in `ios/` with `magnet:` URL scheme, `.torrent` document types, `UIFileSharingEnabled`, and `NSAllowsLocalNetworking` for localhost HTTP streaming. Run `pod install` and build via Xcode on macOS.
- **macOS:** Configured with App Sandbox entitlements for outgoing/incoming networking and Downloads/user-selected folder access, plus `magnet:` URL scheme and `.torrent` document types. Build via Xcode on macOS. Because the upstream `ayman708-UX/libtorrent_flutter` `v2.0.0` macOS prebuilt zip returns 404, desktop builds stage prebuilt binaries from `SX-Code/libtorrent_flutter` `v2.0.1` (`macos-native-lib.zip`).
- **Linux:** Uses `media_kit_libs_linux`, `xdg-open`, and D-Bus notifications (`flutter_local_notifications_linux`). Install system dependencies before building (Ubuntu/Debian):
  ```bash
  sudo apt-get install -y clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libmpv-dev mpv libepoxy-dev libasound2-dev libnotify-dev
  ```
  Prebuilt binaries come from `SX-Code/libtorrent_flutter` `v2.0.1` (`linux-native-lib-x64.zip`, x64 only; arm64 prebuilt returns 404). To build the `.deb` locally:
  ```bash
  flutter build linux --release
  ./linux/packaging/build-deb.sh 1.0.1
  ```
- **Windows:** Uses `media_kit_libs_windows_video` (bundles `libmpv` and ANGLE) and `explorer.exe` (including `/select,` file reveal). Prebuilt binaries come from `SX-Code/libtorrent_flutter` `v2.0.1` (`windows-native-lib-x64.zip`, x64 only; arm64 prebuilt returns 404). Local notifications are safely disabled (no-op) under `flutter_local_notifications` `17.x`.

### Note on `libtorrent_flutter` 2.0.0 API Limits

The Peers and Trackers tabs display live aggregate peer/seed metrics, discovery/protocol settings, and active stream stats. Per-peer IP tables and individual tracker scrape rows are not exposed by `libtorrent_flutter 2.0.0`.

---

## Project Layout & Docs

```text
lib/
  core/        # TorrentEngine, StoragePaths, Android foreground service, constants
  models/      # AppSettings, TorrentItem, RSS, Search models
  providers/   # ChangeNotifier state (torrents, settings, search, RSS)
  screens/     # Home (NavigationRail / bottom nav), torrents, detail, player, search, RSS, settings
  services/    # Persistence, RSS/Atom, Torznab search services
  utils/       # FileActions, magnet parsing, formatters
  widgets/     # Reusable UI components
linux/         # Linux GTK runner, .desktop entry, icon, build-deb.sh
macos/         # macOS runner, entitlements, Homebrew Cask template
windows/       # Windows runner, Inno Setup script, Winget manifests
android/ ios/  # Mobile runners
test/          # Unit & widget tests
```

- [CONTRIBUTING.md](CONTRIBUTING.md) — contribution rules, Conventional Commits, and PR checklist
- [AGENTS.md](AGENTS.md) — architecture & platform gotchas for AI coding agents
- [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md) — community guidelines
- [DESKTOP_RELEASE.md](DESKTOP_RELEASE.md) — GitHub Releases, Homebrew, Winget, and Linux `.deb`/APT setup
- [PLAY_STORE_RELEASE.md](PLAY_STORE_RELEASE.md) — Google Play release pipeline
- [PRIVACY_POLICY.md](PRIVACY_POLICY.md) — privacy policy

---

## Contributing

Contributions are welcome! Please open an issue before starting non-trivial changes and read [CONTRIBUTING.md](CONTRIBUTING.md) (and [CODE_OF_CONDUCT.md](CODE_OF_CONDUCT.md)) before opening a pull request. AI-assisted contributors should also review [AGENTS.md](AGENTS.md).

---

## Support

If TorrentX saves you time or you’d like to help cover code-signing certificates and ongoing development:

[![Buy Me a Coffee](https://img.shields.io/badge/Buy%20Me%20a%20Coffee-f71uday-FFDD00?style=for-the-badge&logo=buy-me-a-coffee&logoColor=black)](https://buymeacoffee.com/f71uday)

---

## Licensing Notice

- TorrentX application code is licensed under the **MIT License** (see [LICENSE](LICENSE)).
- The [`libtorrent_flutter`](https://pub.dev/packages/libtorrent_flutter) dependency is licensed under **GPL-3.0**. Review GPL-3.0 compliance requirements before distributing compiled binaries.
