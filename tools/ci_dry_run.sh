#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

SKIP_TESTS=0
for arg in "$@"; do
  case "$arg" in
    --skip-tests) SKIP_TESTS=1 ;;
  esac
done

echo "=== 1. Version consistency ==="
./tools/version.sh --check

echo "=== 2. Release check ==="
godot --headless --path . --script tools/check_release.gd

if [[ "$SKIP_TESTS" -eq 0 ]]; then
  echo "=== 3. Quick test suite ==="
  godot --headless --path . --script tests/run_tests.gd -- --quick
else
  echo "=== 3. Quick test suite (SKIPPED via --skip-tests) ==="
fi

VER="$(grep -E '^config/version=' project.godot | cut -d'"' -f2)"
TPL_DIR="$HOME/.local/share/godot/export_templates/4.7.2.stable"

echo "=== 4. Linux .deb packaging ==="
if [[ -f "$TPL_DIR/linux_release.x86_64" ]]; then
  mkdir -p build/linux
  godot --headless --path . --export-release "Linux" "build/linux/racelore.x86_64"
  ./packaging/linux/build_deb.sh "${VER}" "build/linux/racelore.x86_64" "build/racelore-v${VER}-linux-amd64.deb"
else
  echo "Godot Linux export template missing at $TPL_DIR; validating .deb packaging with stub binary..."
  mkdir -p build/linux_dry
  printf '#!/bin/sh\necho "Racelore dry-run stub"\n' > build/linux_dry/racelore.x86_64
  chmod +x build/linux_dry/racelore.x86_64
  ./packaging/linux/build_deb.sh "${VER}" "build/linux_dry/racelore.x86_64" "build/racelore-v${VER}-linux-amd64-dryrun.deb"
  rm -rf build/linux_dry
fi

echo "=== 5. Windows NSIS installer ==="
if command -v makensis >/dev/null 2>&1; then
  if [[ -f "$TPL_DIR/windows_release_x86_64.exe" ]]; then
    mkdir -p build/windows
    godot --headless --path . --export-release "Windows Desktop" "build/windows/racelore.exe"
    cp addons/effekseer/bin/windows/libeffekseer.x86_64.dll build/windows/
    makensis -WX -DINPUT_DIR=../../build/windows -DOUTPUT_FILE="../../build/racelore-v${VER}-windows-x86_64-setup.exe" packaging/windows/racelore.nsi
  else
    echo "Godot Windows export template missing at $TPL_DIR; validating racelore.nsi with stub exe..."
    mkdir -p build/windows_dry
    printf 'MZ_DRY_RUN' > build/windows_dry/racelore.exe
    cp addons/effekseer/bin/windows/libeffekseer.x86_64.dll build/windows_dry/
    makensis -WX -DINPUT_DIR=../../build/windows_dry -DOUTPUT_FILE="../../build/racelore-v${VER}-windows-x86_64-setup-dryrun.exe" packaging/windows/racelore.nsi
    rm -rf build/windows_dry
  fi
else
  echo "SKIP NSIS: makensis not installed"
fi

echo "CI_DRY_RUN_COMPLETE"
