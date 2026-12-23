#!/usr/bin/env bash
set -euo pipefail

# Build a Debian/Ubuntu .deb package from a Flutter Linux x64 release bundle.
#
# Usage:
#   linux/packaging/build-deb.sh <version> [bundle_dir] [output_dir]
#
# Defaults:
#   bundle_dir: build/linux/x64/release/bundle
#   output_dir: build/linux/installer

VERSION="${1:-}"
if [ -z "$VERSION" ]; then
  echo "Usage: $0 <version> [bundle_dir] [output_dir]" >&2
  exit 1
fi

# Strip optional leading "v" and any Flutter "+build" metadata for Debian version rules.
VERSION="${VERSION#v}"
VERSION="${VERSION%%+*}"

BUNDLE_DIR="${2:-build/linux/x64/release/bundle}"
OUTPUT_DIR="${3:-build/linux/installer}"
ARCH="amd64"
PKG_NAME="torrentx"
DEB_NAME="${PKG_NAME}_${VERSION}_${ARCH}.deb"
STAGE_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "$STAGE_DIR"
}
trap cleanup EXIT

if [ ! -x "$BUNDLE_DIR/torrentx" ]; then
  echo "Error: executable not found at $BUNDLE_DIR/torrentx" >&2
  exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DESKTOP_FILE="$SCRIPT_DIR/torrentx.desktop"
ICON_FILE="$SCRIPT_DIR/torrentx.png"

if [ ! -f "$DESKTOP_FILE" ]; then
  echo "Error: missing desktop entry at $DESKTOP_FILE" >&2
  exit 1
fi
if [ ! -f "$ICON_FILE" ]; then
  echo "Error: missing icon at $ICON_FILE" >&2
  exit 1
fi

# Layout:
#   /opt/torrentx/                      Flutter Linux bundle (keeps $ORIGIN/lib RPATH intact)
#   /usr/bin/torrentx                   symlink -> /opt/torrentx/torrentx
#   /usr/share/applications/torrentx.desktop
#   /usr/share/icons/hicolor/512x512/apps/torrentx.png
PKG_ROOT="$STAGE_DIR/${PKG_NAME}_${VERSION}_${ARCH}"
mkdir -p \
  "$PKG_ROOT/DEBIAN" \
  "$PKG_ROOT/opt/$PKG_NAME" \
  "$PKG_ROOT/usr/bin" \
  "$PKG_ROOT/usr/share/applications" \
  "$PKG_ROOT/usr/share/icons/hicolor/512x512/apps"

cp -a "$BUNDLE_DIR/." "$PKG_ROOT/opt/$PKG_NAME/"
# Avoid duplicating packaging metadata inside /opt/torrentx if already copied into bundle/.
rm -f "$PKG_ROOT/opt/$PKG_NAME/torrentx.desktop" "$PKG_ROOT/opt/$PKG_NAME/torrentx.png"
chmod 0755 "$PKG_ROOT/opt/$PKG_NAME/torrentx"

ln -s "/opt/$PKG_NAME/torrentx" "$PKG_ROOT/usr/bin/torrentx"
install -m 0644 "$DESKTOP_FILE" "$PKG_ROOT/usr/share/applications/torrentx.desktop"
install -m 0644 "$ICON_FILE" "$PKG_ROOT/usr/share/icons/hicolor/512x512/apps/torrentx.png"

INSTALLED_SIZE="$(du -sk "$PKG_ROOT/opt" "$PKG_ROOT/usr" | awk '{sum += $1} END {print sum}')"

cat > "$PKG_ROOT/DEBIAN/control" <<EOF
Package: ${PKG_NAME}
Version: ${VERSION}
Section: net
Priority: optional
Architecture: ${ARCH}
Installed-Size: ${INSTALLED_SIZE}
Maintainer: f71uday <https://github.com/f71uday/torrentx>
Homepage: https://github.com/f71uday/torrentx
Depends: libgtk-3-0t64 | libgtk-3-0, libmpv2 | libmpv1, libepoxy0, libasound2t64 | libasound2, libnotify4, liblzma5, libstdc++6, desktop-file-utils, xdg-utils
Description: Cross-platform BitTorrent client powered by libtorrent 2.1.1
 TorrentX is a Flutter BitTorrent client powered by libtorrent 2.1.1 with
 in-app HTTP video streaming via media_kit, magnet and .torrent handlers,
 per-file selection, configurable Torznab search indexers, and RSS/Atom feeds.
 .
 TorrentX application code is MIT-licensed; the bundled libtorrent_flutter
 native library is licensed under GPL-3.0.
EOF

cat > "$PKG_ROOT/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi
exit 0
EOF

cat > "$PKG_ROOT/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database -q /usr/share/applications || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -f -t /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi
exit 0
EOF

chmod 0755 "$PKG_ROOT/DEBIAN/postinst" "$PKG_ROOT/DEBIAN/postrm"

mkdir -p "$OUTPUT_DIR"
dpkg-deb --root-owner-group --build "$PKG_ROOT" "$OUTPUT_DIR/$DEB_NAME"
echo "Built $OUTPUT_DIR/$DEB_NAME"
