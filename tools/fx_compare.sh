#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [[ $# -lt 1 ]]; then
  echo "Usage: $0 <effect_number_1_to_12> [preset]" >&2
  exit 2
fi

FX_NUM="$1"
PRESET="${2:-high}"

if ! [[ "$FX_NUM" =~ ^[0-9]+$ ]] || [[ "$FX_NUM" -lt 1 ]] || [[ "$FX_NUM" -gt 12 ]]; then
  echo "ERROR: effect number must be 1..12, got '$FX_NUM'" >&2
  exit 2
fi

# Representative views per effect (override as needed per step)
case "$FX_NUM" in
  1)
    VIEWS=(meadow_valley meadow_ridge frost_pass ember_yard)
    ;;
  2)
    VIEWS=(meadow_valley frost_pass ember_harbor)
    ;;
  3)
    VIEWS=(meadow_valley frost_pass ember_yard)
    ;;
  4)
    VIEWS=(meadow_valley frost_pass ember_harbor)
    ;;
  5)
    VIEWS=(car_close car_drift meadow_river)
    ;;
  6)
    VIEWS=(meadow_ridge frost_tunnel ember_yard)
    ;;
  7)
    VIEWS=(car_drift jump_meadow)
    ;;
  8)
    VIEWS=(car_boost ember_harbor meadow_valley)
    ;;
  9)
    VIEWS=(meadow_river ember_harbor car_boost)
    ;;
  10)
    VIEWS=(meadow_village frost_pass ember_yard)
    ;;
  11)
    VIEWS=(meadow_village ember_yard)
    ;;
  12)
    VIEWS=(jump_meadow ember_pier frost_jump)
    ;;
  *)
    VIEWS=(meadow_village frost_tunnel ember_yard car_boost)
    ;;
esac

TMP_DIR="screenshots/fx_sheets/.tmp_fx${FX_NUM}"
OUT_SHEET="screenshots/fx_sheets/fx${FX_NUM}.png"
mkdir -p "$TMP_DIR" "screenshots/fx_sheets"

DEPS_OFF=""
DEPS_ON=""
for i in $(seq 1 "$FX_NUM"); do
  if [[ -z "$DEPS_ON" ]]; then DEPS_ON="$i"; else DEPS_ON="${DEPS_ON},${i}"; fi
  if [[ "$i" -lt "$FX_NUM" ]]; then
    if [[ -z "$DEPS_OFF" ]]; then DEPS_OFF="$i"; else DEPS_OFF="${DEPS_OFF},${i}"; fi
  fi
done

for v in "${VIEWS[@]}"; do
  ./tools/look.sh "${TMP_DIR}/${v}_off.png" "$v" "--fx=${DEPS_OFF}" --preset="$PRESET"
  ./tools/look.sh "${TMP_DIR}/${v}_on.png" "$v" "--fx=${DEPS_ON}" --preset="$PRESET"
done

python3 - "$FX_NUM" "$TMP_DIR" "$OUT_SHEET" "${VIEWS[@]}" <<'PY'
import pathlib
import sys
from PIL import Image, ImageDraw

fx_num = sys.argv[1]
tmp_dir = pathlib.Path(sys.argv[2])
out_path = pathlib.Path(sys.argv[3])
views = sys.argv[4:]

# Phone-sized side-by-side comparison tiles (420x240 per half -> 860x260 per row)
tile_w, tile_h = 420, 240
pad = 12
header_h = 34
rows = len(views)
sheet_w = pad * 3 + tile_w * 2
sheet_h = header_h + pad + rows * (tile_h + 26 + pad)

sheet = Image.new("RGB", (sheet_w, sheet_h), (18, 22, 32))
draw = ImageDraw.Draw(sheet)
draw.text((pad, 10), f"FX {fx_num} Comparison (Left: OFF | Right: ON)", fill=(245, 220, 110))

for idx, v in enumerate(views):
    y0 = header_h + pad + idx * (tile_h + 26 + pad)
    off_img = Image.open(tmp_dir / f"{v}_off.png").convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
    on_img = Image.open(tmp_dir / f"{v}_on.png").convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
    sheet.paste(off_img, (pad, y0))
    sheet.paste(on_img, (pad * 2 + tile_w, y0))
    draw.text((pad, y0 + tile_h + 4), f"{v} (OFF)", fill=(200, 210, 225))
    draw.text((pad * 2 + tile_w, y0 + tile_h + 4), f"{v} (FX {fx_num} ON)", fill=(130, 235, 165))

sheet.save(out_path, format="PNG", optimize=True)
print(f"Wrote {out_path} ({sheet_w}x{sheet_h})")
PY

rm -rf "$TMP_DIR"
