#!/usr/bin/env bash
set -euo pipefail

mkdir -p build
echo "Exporting Windows x86_64 release build..."
godot --headless --path . --export-release "Windows Desktop" build/racelore.exe

echo "Done: build/racelore.exe"
