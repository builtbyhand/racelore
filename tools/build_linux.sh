#!/usr/bin/env bash
set -euo pipefail

TPL_DIR="${HOME}/.local/share/godot/export_templates/4.7.2.stable"
if [ ! -f "${TPL_DIR}/linux_release.x86_64" ]; then
  echo "SKIP Linux: missing Godot 4.7.2 Linux export template in ${TPL_DIR}"
  exit 2
fi

mkdir -p build
echo "Exporting Linux x86_64 release build..."
godot --headless --path . --export-release "Linux" build/racelore.x86_64
echo "Done: build/racelore.x86_64"
