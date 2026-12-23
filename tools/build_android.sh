#!/usr/bin/env bash
set -euo pipefail

TPL_DIR="${HOME}/.local/share/godot/export_templates/4.7.2.stable"
if [ ! -f "${TPL_DIR}/android_debug.apk" ]; then
  echo "SKIP Android: missing Godot 4.7.2 Android export templates in ${TPL_DIR}"
  exit 2
fi

if ! command -v java >/dev/null 2>&1; then
  echo "SKIP Android: Java 17 (openjdk-17-jdk) not found in PATH"
  exit 2
fi

mkdir -p build
echo "[1/2] Exporting Android debug APK (arm64-v8a)..."
godot --headless --path . --export-debug "Android" build/racelore-debug.apk

echo "[2/2] Exporting Android release AAB (arm64-v8a)..."
godot --headless --path . --export-release "Android AAB" build/racelore-release.aab

echo "Done: build/racelore-debug.apk and build/racelore-release.aab"
