#!/usr/bin/env bash
set -u

chmod +x tools/build_*.sh

BUILT=0
SKIPPED=0
FAILED=0

run_target() {
  local label="$1"
  local script="$2"
  echo "=== ${label} ==="
  set +e
  "$script"
  local rc=$?
  set -e
  if [ $rc -eq 0 ]; then
    BUILT=$((BUILT + 1))
  elif [ $rc -eq 2 ]; then
    SKIPPED=$((SKIPPED + 1))
  else
    echo "FAIL ${label} (exit ${rc})"
    FAILED=$((FAILED + 1))
  fi
}

run_target "Linux x86_64" ./tools/build_linux.sh
run_target "Windows x86_64" ./tools/build_windows.sh
run_target "Android arm64" ./tools/build_android.sh
run_target "iOS arm64" ./tools/build_ios.sh

echo "SUMMARY: built=${BUILT} skipped=${SKIPPED} failed=${FAILED}"
[ $FAILED -eq 0 ]
