#!/usr/bin/env bash
set -euo pipefail

if [ "$(uname -s)" != "Darwin" ]; then
  echo "SKIP iOS: Xcode on macOS is required to build iOS targets (current host: $(uname -s))"
  exit 2
fi

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "SKIP iOS: xcodebuild not found (install Xcode and Command Line Tools)"
  exit 2
fi

TPL_DIR="${HOME}/Library/Application Support/Godot/export_templates/4.7.2.stable"
if [ ! -f "${TPL_DIR}/ios.zip" ]; then
  echo "SKIP iOS: missing Godot 4.7.2 iOS export template in ${TPL_DIR}"
  exit 2
fi

mkdir -p build
echo "Exporting iOS Xcode project (arm64)..."
godot --headless --path . --export-release "iOS" build/racelore-ios.ipa
echo "Done: build/racelore-ios"
