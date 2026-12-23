#!/usr/bin/env bash
set -euo pipefail

mkdir -p build
echo "[1/2] Exporting Android debug APK..."
godot --headless --path . --export-debug "Android" build/racelore-debug.apk

echo "[2/2] Exporting Android release AAB..."
godot --headless --path . --export-release "Android AAB" build/racelore-release.aab

echo "Done: build/racelore-debug.apk and build/racelore-release.aab"
