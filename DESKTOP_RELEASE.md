# Desktop Release & Publishing Guide

TorrentX releases (Android, macOS, Linux, and Windows) are built and published by the unified [release.yml](.github/workflows/release.yml) workflow.

Pushing a version tag (`v*`, e.g. `v1.0.2`) automatically:
1. Runs `flutter analyze --no-fatal-infos` and `flutter test`.
2. Builds all three desktop release artifacts:
   - **macOS:** `TorrentX-<version>-macos.zip` (universal `liblibtorrent_flutter.dylib`, unsigned)
   - **Linux x64:** `torrentx_<version>_amd64.deb` (Debian/Ubuntu package, installs to `/opt/torrentx` with `/usr/bin/torrentx`, `.desktop` entry, and icon) and `TorrentX-<version>-linux-x64.tar.gz` (portable bundle)
   - **Windows x64:** `TorrentX-<version>-windows-x64-setup.exe` (Inno Setup per-user installer, unsigned)
3. Publishes all assets plus `SHA256SUMS.txt` to a **GitHub Release** on `f71uday/torrentx`.
4. Publishes to **Homebrew** (`f71uday/homebrew-tap`) if `HOMEBREW_TAP_TOKEN` is configured.
5. Opens a PR to **Winget** (`microsoft/winget-pkgs` for `f71uday.TorrentX`) if `WINGET_TOKEN` is configured.
6. Updates the **APT repository** (`f71uday/apt-repo`) if `APT_REPO_TOKEN` is configured.

---

## 1. One-Time Homebrew Setup (`f71uday/homebrew-tap`)

1. Create a public GitHub repository named **`f71uday/homebrew-tap`** (with a `README.md` or empty `Casks/` folder).
   *(To use a different tap repo name, set repository variable `HOMEBREW_TAP_REPO`.)*
2. Create a **fine-grained Personal Access Token** scoped to `f71uday/homebrew-tap` with **Contents: Read and write**.
3. Add it to `f71uday/torrentx` → **Settings → Secrets and variables → Actions → New repository secret**:
   - Name: `HOMEBREW_TAP_TOKEN`
4. After the first `v*` release runs, users can install and update with:
   ```bash
   brew install --cask f71uday/tap/torrentx
   ```

*(Template reference: [macos/packaging/homebrew/torrentx.rb](macos/packaging/homebrew/torrentx.rb).)*

---

## 2. One-Time Winget Setup (`f71uday.TorrentX`)

`microsoft/winget-pkgs` requires the **first version** to be submitted once via PR; after that, CI automates every tag via `vedantmgoyal9/winget-releaser`.

1. Wait for your first `v*` tag to create the GitHub Release containing `TorrentX-<version>-windows-x64-setup.exe` and `SHA256SUMS.txt`.
2. Copy the uppercase SHA-256 of `TorrentX-<version>-windows-x64-setup.exe` into the starter manifests under [windows/packaging/winget/f71uday.TorrentX/](windows/packaging/winget/f71uday.TorrentX/), updating version strings if needed, and submit them to `microsoft/winget-pkgs` under `manifests/f/f71uday/TorrentX/<version>/` (or use `wingetcreate new` / `komac`).
3. Wait until that initial PR merges.
4. Create a **classic Personal Access Token** with `public_repo` scope (required by `winget-releaser` to fork/branch/PR `microsoft/winget-pkgs`).
5. Add it to `f71uday/torrentx` → **Settings → Secrets and variables → Actions → New repository secret**:
   - Name: `WINGET_TOKEN`
6. After that, every `v*` tag opens a Winget update PR automatically, and users install with:
   ```powershell
   winget install f71uday.TorrentX
   ```

---

## 3. One-Time Linux `.deb` & APT Repository Setup (`f71uday/apt-repo`)

Every release publishes a standalone `.deb` that Debian/Ubuntu users can install directly:

```bash
sudo apt install ./torrentx_<version>_amd64.deb
```

To also serve `sudo apt update && sudo apt install torrentx` via GitHub Pages:

1. Create a public GitHub repository named **`f71uday/apt-repo`** (or override via repository variable `APT_REPO`) and enable **Settings → Pages → Deploy from a branch → `main` / `/ (root)`**.
2. Create a **fine-grained Personal Access Token** scoped to `f71uday/apt-repo` with **Contents: Read and write**, and save it on `f71uday/torrentx` as secret **`APT_REPO_TOKEN`**.
3. *(Recommended)* Generate a dedicated GPG signing key (`gpg --full-generate-key`) and add:
   - **`APT_GPG_PRIVATE_KEY`** (`gpg --armor --export-secret-keys <KEY_ID>`)
   - **`APT_GPG_PASSPHRASE`** *(if the key has a passphrase)*
   CI will automatically sign `Release.gpg` / `InRelease` and publish `torrentx-archive-keyring.gpg`.
4. Users then add your APT repo once:
   ```bash
   # Signed (when APT_GPG_PRIVATE_KEY is configured):
   curl -fsSL https://f71uday.github.io/apt-repo/torrentx-archive-keyring.gpg | sudo tee /usr/share/keyrings/torrentx.gpg > /dev/null
   echo "deb [arch=amd64 signed-by=/usr/share/keyrings/torrentx.gpg] https://f71uday.github.io/apt-repo stable main" | sudo tee /etc/apt/sources.list.d/torrentx.list > /dev/null
   sudo apt update && sudo apt install torrentx
   ```
   *(If unsigned, omit `signed-by=...` and use `[arch=amd64 trusted=yes]`.)*

To build the `.deb` locally on Linux:
```bash
flutter build linux --release
./linux/packaging/build-deb.sh 1.0.1
```

---

## 4. Cutting a Release

```bash
# 1. Bump version in pubspec.yaml (e.g. 1.0.2+2) and commit.
# 2. Tag and push:
git tag v1.0.2
git push origin main v1.0.2
```

For dry-run builds without creating a GitHub Release or updating Homebrew/Winget, trigger **Desktop Release Build** manually via **Actions → Run workflow** (`workflow_dispatch`).

---

## Notes & Licensing

- **Unsigned builds:** Both the macOS cask and Windows installer are currently unsigned. macOS users may need `xattr -cr /Applications/torrentx.app` (or Privacy & Security → Open Anyway); Windows users may see a SmartScreen prompt ("More info → Run anyway"). Code signing can be added later without changing the Homebrew cask or Winget ID.
- **Licensing:** TorrentX application code is MIT-licensed; the bundled `libtorrent_flutter` dependency is **GPL-3.0**. Review GPL-3.0 compliance requirements when distributing binaries.
