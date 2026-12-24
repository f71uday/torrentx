# Contributing to TorrentX

Thanks for contributing to TorrentX! To keep reviews fast and releases reliable across **Android**, **iOS**, **macOS**, **Linux**, and **Windows**, please follow the workflow and requirements below.

By participating, you agree to abide by our [Code of Conduct](CODE_OF_CONDUCT.md). If you are using an AI coding agent, please also share [AGENTS.md](AGENTS.md) with it.

---

## 1. Issue First

Before writing code for any non-trivial change (features, refactors, dependency upgrades, packaging, or CI changes):

1. Search existing [issues](https://github.com/f71uday/torrentx/issues) and pull requests to avoid duplicate work.
2. Open a new issue using the appropriate template (bug report or feature request) describing the problem, expected behavior, and affected platforms.
3. Wait for maintainer alignment on scope/design before starting large changes.

*(Small typo/documentation fixes may open a PR directly.)*

---

## 2. Branching & Fork Workflow

1. Fork `f71uday/torrentx` and clone your fork.
2. Create a focused branch from `main`:
   - `feat/<short-name>` — new features
   - `fix/<short-name>` — bug fixes
   - `docs/<short-name>` — documentation
   - `ci/<short-name>` — GitHub Actions / packaging
   - `refactor/<short-name>` — internal cleanup
   - `chore/<short-name>` — maintenance / tooling
3. Keep pull requests focused on **one** logical change.

---

## 3. Conventional Commits (Required)

All commit messages and PR titles **must** follow [Conventional Commits](https://www.conventionalcommits.org/):

```text
<type>(<optional scope>): <concise imperative summary>
```

Allowed types:
- `feat:` — user-facing feature
- `fix:` — bug fix
- `docs:` — documentation only
- `style:` — formatting / lint without behavior changes
- `refactor:` — code restructuring without behavior changes
- `perf:` — performance improvement
- `test:` — adding or updating tests
- `build:` — build system or dependency changes
- `ci:` — workflow or release automation changes
- `chore:` — miscellaneous maintenance

Examples:
- `fix(windows): quote path with spaces in explorer reveal`
- `feat(linux): add tray icon menu for pause and resume`
- `ci(desktop): pin SHA-256 for linux prebuilt library`

---

## 4. Development Setup & Required Checks

Prerequisites: Flutter SDK (`>=3.5.0` Dart constraint; CI runs `3.50.1`).

Before opening or updating a PR, **all** applicable checks must pass:

```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
```

If you modify CI workflows, packaging scripts, or manifests:
- Validate every modified YAML file parses cleanly (e.g., `ruby -ryaml -e 'YAML.load_file("path/to/file.yml")'`).
- Run `bash -n` on any modified shell script (e.g., `linux/packaging/build-deb.sh`).
- Run `ruby -c` on `macos/packaging/homebrew/torrentx.rb` if touched.

---

## 5. Cross-Platform Checklist

Every PR must explicitly account for all five platforms in the PR template:

- **Android** — keep `flutter_foreground_task` and `Permission.notification.request()` guarded to `Platform.isAndroid`; do not add `MANAGE_EXTERNAL_STORAGE` or `REQUEST_INSTALL_PACKAGES`.
- **iOS** — preserve `magnet:` URL scheme, `.torrent` document types, and `NSAllowsLocalNetworking`.
- **macOS** — preserve App Sandbox entitlements in `macos/Runner/*.entitlements` and verify `media_kit_libs_macos_video` stays intact.
- **Linux** — verify `xdg-open`, `flutter_local_notifications_linux`, `media_kit_libs_linux`, and `linux/packaging/build-deb.sh` compatibility.
- **Windows** — keep local notifications guarded safely (no Windows plugin in `flutter_local_notifications 17.x`), use `Platform.pathSeparator`, and preserve `media_kit_libs_windows_video`.

If you cannot compile a platform locally (e.g., building Windows/Linux from macOS), state that clearly in your PR description and rely on GitHub Actions verification.

---

## 6. Hard Rules

- **No hardcoded third-party indexers:** Search remains local-library + user-configured Torznab/JSON endpoints only.
- **No secrets in git:** Never commit keystores (`.jks`, `.keystore`), `android/key.properties`, service-account JSONs, or PATs.
- **No unsolicited dependency major bumps:** Discuss major upgrades (especially `libtorrent_flutter`, `media_kit`, or `flutter_local_notifications`) in an issue first.
- **Licensing:** TorrentX app code is MIT-licensed, while `libtorrent_flutter` is **GPL-3.0**. By submitting a contribution, you agree to license your original code under the project's [MIT License](LICENSE).
- **Do not modify release workflows casually:** Pushing `v*` tags triggers the unified `.github/workflows/release.yml` pipeline (Android Play Store + APK, macOS/Homebrew, Linux `.deb`/APT, and Windows/Winget).

---

## 7. Pull Request Review Process

1. Fill out the entire [PR template](.github/pull_request_template.md) and link the related issue (`Closes #<number>`).
2. Ensure CI checks pass.
3. Address review feedback with clean follow-up commits.
4. Maintainers squash/merge once all checks and reviews pass.
