#!/usr/bin/env bash
set -euo pipefail

# Build Raff Linux release bundle and install/update ~/.local/share/raff/
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "==> Building Raff Linux release..."
flutter build linux --release

INSTALL_DIR="$HOME/.local/share/raff"
mkdir -p "$INSTALL_DIR"
rm -rf "$INSTALL_DIR/data" "$INSTALL_DIR/lib" "$INSTALL_DIR/raff"
cp -r build/linux/x64/release/bundle/* "$INSTALL_DIR/"
chmod +x "$INSTALL_DIR/raff"

ICON_DEST="$HOME/.local/share/icons/hicolor/512x512/apps/raff.png"
mkdir -p "$(dirname "$ICON_DEST")"
if [[ -f "$ROOT_DIR/assets/brand/raff_icon_linux_rounded.png" ]]; then
  cp "$ROOT_DIR/assets/brand/raff_icon_linux_rounded.png" "$ICON_DEST"
fi

if command -v update-desktop-database >/dev/null 2>&1; then
  update-desktop-database "$HOME/.local/share/applications" >/dev/null 2>&1 || true
fi

echo "==> Installed latest Raff release to $INSTALL_DIR"
