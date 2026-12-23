# TorrentX

A cross-platform Flutter BitTorrent client powered by `libtorrent` 2.1.1 (via `libtorrent_flutter`) with in-app HTTP streaming playback (`media_kit`).

Targets **Android**, **iOS**, **macOS**, **Linux**, and **Windows**.

## Features

- **Torrent management:** Add via magnet link, `.torrent` file, or incoming `magnet:` / `.torrent` deep links (`app_links`); pause, resume, recheck integrity, remove (with optional file deletion), filter chips, inline search, and sorting.
- **Persistence:** Added magnet links and copied `.torrent` files persist across app restarts.
- **In-app video streaming:** Dedicated full-screen `media_kit` player with live buffer %, read-ahead seconds, active peer count, and stream download rate overlay. Streams are automatically stopped and disposed on exit.
- **Per-file selection:** Toggle individual files on/off via `setFilePriorities`.
- **Configurable search indexers:** Search your local library and/or user-configured Torznab XML / JSON indexer endpoints (e.g., Jackett, Prowlarr). No third-party indexes are hardcoded.
- **RSS & Atom feeds:** Subscribe to RSS/Atom feeds with keyword or regex include/exclude rules, seen-item deduplication, and optional auto-download.
- **Settings & engine tuning:** System/Light/Dark theme, custom download folder picker, download/upload speed limits, connections limit, Wi-Fi-only mode, seed ratio auto-stop, and protocol toggles (Force Encryption, DHT, uTP, UPnP/NAT-PMP).
- **Notifications & background service:** Completion and RSS notifications on Android, iOS, macOS, and Linux (`flutter_local_notifications` / `flutter_local_notifications_linux`; safely disabled as a no-op on Windows with `17.x`) plus throttled Android foreground service (`flutter_foreground_task`).

## Getting Started

Prerequisites: Flutter SDK (`>=3.5.0` Dart constraint).

```bash
flutter pub get
flutter analyze
flutter test
```

### Platform Notes

- **Android:** First build downloads prebuilt `libtorrent_flutter` native libraries from GitHub Releases. Uses app-accessible storage by default (`path_provider`) and does not request `MANAGE_EXTERNAL_STORAGE` or `REQUEST_INSTALL_PACKAGES`.
- **iOS:** Scaffolded in `ios/` with `magnet:` URL scheme, `.torrent` document types, `UIFileSharingEnabled`, and `NSAllowsLocalNetworking` for localhost HTTP streaming. Run `pod install` and build via Xcode on macOS.
- **macOS:** Configured with App Sandbox entitlements for outgoing/incoming networking and Downloads/user-selected folder access, plus `magnet:` URL scheme and `.torrent` document types. Build via Xcode on macOS. Because the upstream `ayman708-UX/libtorrent_flutter` `v2.0.0` macOS prebuilt zip returns 404, desktop builds stage prebuilt binaries from `SX-Code/libtorrent_flutter` `v2.0.1` (`macos-native-lib.zip`).
- **Linux:** Uses `media_kit_libs_linux` and `xdg-open` for opening files/folders, with D-Bus desktop notifications via `flutter_local_notifications_linux`. Install system build/runtime dependencies before building (e.g., on Ubuntu/Debian: `clang cmake ninja-build pkg-config libgtk-3-dev liblzma-dev libmpv-dev mpv libepoxy-dev libasound2-dev libnotify-dev`). Prebuilt `libtorrent_flutter` native binaries come from `SX-Code/libtorrent_flutter` `v2.0.1` (`linux-native-lib-x64.zip`, x64 only; arm64 prebuilt returns 404).
- **Windows:** Uses `media_kit_libs_windows_video` (bundles `libmpv` and ANGLE) and `explorer.exe` (including `/select,` file reveal) for opening files/folders. Prebuilt `libtorrent_flutter` native binaries come from `SX-Code/libtorrent_flutter` `v2.0.1` (`windows-native-lib-x64.zip`, x64 only; arm64 prebuilt returns 404). Local notifications are safely disabled (no-op) under `flutter_local_notifications` `17.x`, which does not include a Windows implementation.

### Note on `libtorrent_flutter` 2.0.0 API Limits

The Peers and Trackers tabs display live aggregate peer/seed metrics, discovery/protocol settings, and active stream stats. Per-peer IP tables and individual tracker scrape rows are not exposed by `libtorrent_flutter 2.0.0`.

## Licensing Notice

- TorrentX application code is licensed under the **MIT License** (see [LICENSE](LICENSE)).
- The [`libtorrent_flutter`](https://pub.dev/packages/libtorrent_flutter) dependency is licensed under **GPL-3.0**. Review GPL-3.0 compliance requirements before distributing compiled binaries.
