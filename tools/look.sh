#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 <out.png> <view> [--fx=1,2] [--t=SECONDS] [--preset=high]" >&2
  exit 2
fi

OUT_PNG="$1"
VIEW_NAME="$2"
shift 2

EXTRA_ARGS=()
for arg in "$@"; do
  EXTRA_ARGS+=("$arg")
done

godot --path . --script tools/look.gd -- "--out=${OUT_PNG}" "--view=${VIEW_NAME}" "${EXTRA_ARGS[@]}"
