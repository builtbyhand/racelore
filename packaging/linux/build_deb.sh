#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
cd "$ROOT_DIR"

VERSION="${1:-$(grep -E '^config/version=' project.godot | cut -d'"' -f2)}"
BIN_PATH="${2:-build/linux/racelore.x86_64}"
OUT_DEB="${3:-build/racelore-v${VERSION}-linux-amd64.deb}"

if [[ ! -f "$BIN_PATH" ]]; then
  echo "ERROR: Linux binary not found at $BIN_PATH" >&2
  exit 1
fi

STAGE_DIR="build/deb_stage"
rm -rf "$STAGE_DIR"
mkdir -p \
  "$STAGE_DIR/DEBIAN" \
  "$STAGE_DIR/opt/racelore" \
  "$STAGE_DIR/usr/bin" \
  "$STAGE_DIR/usr/share/applications"

ICON_SRC="assets/icon/icon_256.png"
if [[ ! -f "$ICON_SRC" ]]; then
  echo "ERROR: Linux icon not found at $ICON_SRC (run ./tools/make_icons.sh)" >&2
  exit 1
fi
mkdir -p "$STAGE_DIR/usr/share/icons/hicolor/256x256/apps"
cp "$ICON_SRC" "$STAGE_DIR/usr/share/icons/hicolor/256x256/apps/racelore.png"
chmod 0644 "$STAGE_DIR/usr/share/icons/hicolor/256x256/apps/racelore.png"

cp "$BIN_PATH" "$STAGE_DIR/opt/racelore/racelore.x86_64"
chmod 0755 "$STAGE_DIR/opt/racelore/racelore.x86_64"

BIN_DIR="$(dirname "$BIN_PATH")"
if [[ -f "$BIN_DIR/racelore.pck" ]]; then
  cp "$BIN_DIR/racelore.pck" "$STAGE_DIR/opt/racelore/racelore.pck"
  chmod 0644 "$STAGE_DIR/opt/racelore/racelore.pck"
fi

EFFEKSEER_SO=""
for cand in "$BIN_DIR/libeffekseer.x86_64.so" "addons/effekseer/bin/linux/libeffekseer.x86_64.so"; do
  if [[ -f "$cand" ]]; then
    EFFEKSEER_SO="$cand"
    break
  fi
done
if [[ -z "$EFFEKSEER_SO" ]]; then
  echo "ERROR: libeffekseer.x86_64.so not found" >&2
  exit 1
fi
cp "$EFFEKSEER_SO" "$STAGE_DIR/opt/racelore/libeffekseer.x86_64.so"
chmod 0755 "$STAGE_DIR/opt/racelore/libeffekseer.x86_64.so"

cat > "$STAGE_DIR/usr/bin/racelore" <<'EOF'
#!/bin/sh
exec /opt/racelore/racelore.x86_64 "$@"
EOF
chmod 0755 "$STAGE_DIR/usr/bin/racelore"

cat > "$STAGE_DIR/usr/share/applications/racelore.desktop" <<'EOF'
[Desktop Entry]
Name=Racelore
Comment=Cartoon 3D kart racer
Exec=racelore
Icon=racelore
Terminal=false
Type=Application
Categories=Game;ArcadeGame;
EOF
chmod 0644 "$STAGE_DIR/usr/share/applications/racelore.desktop"

sed "s/^Version: .*/Version: ${VERSION}/" packaging/linux/control > "$STAGE_DIR/DEBIAN/control"
INSTALLED_KB="$(du -sk "$STAGE_DIR/opt" "$STAGE_DIR/usr" | awk '{sum+=$1} END {print sum}')"
echo "Installed-Size: ${INSTALLED_KB}" >> "$STAGE_DIR/DEBIAN/control"
chmod 0644 "$STAGE_DIR/DEBIAN/control"

cat > "$STAGE_DIR/DEBIAN/postinst" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi
EOF
chmod 0755 "$STAGE_DIR/DEBIAN/postinst"

cat > "$STAGE_DIR/DEBIAN/postrm" <<'EOF'
#!/bin/sh
set -e
if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database /usr/share/applications >/dev/null 2>&1 || true
fi
if command -v gtk-update-icon-cache >/dev/null 2>&1; then
  gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
fi
EOF
chmod 0755 "$STAGE_DIR/DEBIAN/postrm"

mkdir -p "$(dirname "$OUT_DEB")"
dpkg-deb --root-owner-group --build "$STAGE_DIR" "$OUT_DEB"
dpkg-deb --info "$OUT_DEB"
dpkg-deb --contents "$OUT_DEB"
if command -v lintian >/dev/null 2>&1; then
  lintian --no-tag-display-limit "$OUT_DEB" || true
fi
echo "BUILT_DEB: $OUT_DEB"
