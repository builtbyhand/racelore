#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <view> [--seconds 4] [--fps 30] [--fx=1,2] [--preset=high]" >&2
  exit 2
fi

VIEW_NAME="$1"
shift

SECONDS_VAL="4"
FPS_VAL="30"
EXTRA_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --seconds)
      SECONDS_VAL="$2"
      shift 2
      ;;
    --seconds=*)
      SECONDS_VAL="${1#*=}"
      shift
      ;;
    --fps)
      FPS_VAL="$2"
      shift 2
      ;;
    --fps=*)
      FPS_VAL="${1#*=}"
      shift
      ;;
    *)
      EXTRA_ARGS+=("$1")
      shift
      ;;
  esac
done

godot --path . --script tools/look.gd -- "--frames-view=${VIEW_NAME}" "--seconds=${SECONDS_VAL}" "--fps=${FPS_VAL}" "${EXTRA_ARGS[@]}"
