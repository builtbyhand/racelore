#!/usr/bin/env bash
set -euo pipefail

SCULTA_BIN="${SCULTA_BIN:-sculta}"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

find "$ROOT_DIR/cars" -name '*.sculta' | sort | while read -r src; do
	out="${src%.sculta}.glb"
	echo "Building $out"
	"$SCULTA_BIN" eval --strict --critique --scene --out "$out" "$src" >/dev/null
done
