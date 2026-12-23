#!/usr/bin/env bash
set -euo pipefail

TPL_DIR="${HOME}/.local/share/godot/export_templates/4.7.2.stable"
if [ ! -f "${TPL_DIR}/windows_release_x86_64.exe" ]; then
  echo "SKIP Windows: missing Godot 4.7.2 Windows export template in ${TPL_DIR}"
  exit 2
fi

mkdir -p build
echo "Exporting Windows x86_64 release build..."
godot --headless --path . --export-release "Windows Desktop" build/racelore.exe
echo "Done: build/racelore.exe"
