# Google Play Test Release Pipeline

This repository uses the unified [`.github/workflows/release.yml`](.github/workflows/release.yml) workflow to analyze, test, build, sign, upload `TorrentX-<version>-android-arm64.apk` to GitHub Releases, and upload `app-release.aab` (`arm64-v8a`) to Google Play's testing track (**Internal** by default; **Alpha** / **Beta** selectable on manual runs).

---

## One-Time Setup

### 1. First Play Console Upload (Manual)
Google Play's API requires the **very first** AAB for a new app to be uploaded manually in Play Console (`Internal testing → Create new release`) before CI uploads can work.
1. Create the app in [Google Play Console](https://play.google.com/console) with package name `com.torrentx.torrentx` (or your final renamed `applicationId`).
2. Upload `build/app/outputs/bundle/release/app-release.aab`, plus assets from `assets/store/` (`play_store_icon_512.png`, `feature_graphic_1024x500.png`) and your hosted `PRIVACY_POLICY.md` URL.

### 2. Create a Google Play Service Account
1. In **Google Play Console → Users and permissions → Invite new users** *(or Google Cloud IAM linked to Play Console)*:
   - Create a service account in Google Cloud Console (`IAM & Admin → Service Accounts`).
   - Create & download a **JSON key** for it.
   - Invite that service account email in Play Console and grant **Releases → Release to testing tracks** *(and View app information)*.

### 3. Add GitHub Repository Secrets
Go to **GitHub → Settings → Secrets and variables → Actions → New repository secret** and add:

| Secret | Value |
| --- | --- |
| `ANDROID_KEYSTORE_BASE64` | Output of `base64 -i ~/torrentx-release/upload-keystore.jks \| tr -d '\n'` |
| `ANDROID_KEYSTORE_PASSWORD` | `storePassword` from `android/key.properties` |
| `ANDROID_KEY_PASSWORD` | `keyPassword` from `android/key.properties` |
| `ANDROID_KEY_ALIAS` | `upload` |
| `PLAY_STORE_SERVICE_ACCOUNT_JSON` | Full raw contents of the Play service account `.json` key |

*(Optional repository **Variables** — not secrets — if you switch to your own self-built `liblibtorrent_flutter.so`:)*
- `LIBTORRENT_PREBUILT_URL` — direct HTTPS URL to `android-native-lib-arm64-v8a.zip`
- `LIBTORRENT_SO_SHA256` — expected SHA-256 of `liblibtorrent_flutter.so`

> Never commit `android/key.properties`, `.jks` keystores, or service-account JSON files.

---

## Cutting a Test Release

1. Bump `version:` in `pubspec.yaml` (Play Store requires a **strictly increasing** build number after `+`, e.g., `1.0.0+1` → `1.0.1+2`).
2. Commit & push to `main`.
3. Tag and push to trigger automatic upload to the **internal** test track:
   ```bash
   git tag v1.0.1+2
   git push origin v1.0.1+2
   ```
   Or trigger manually from **Actions → Play Store Test Release → Run workflow**, choosing `internal` / `alpha` / `beta` (or `dry_run: true` to only build and download the `.aab` artifact).
