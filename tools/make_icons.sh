#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

SRC="docs/logo.png"
OUT_DIR="assets/icon"

if [[ ! -f "$SRC" ]]; then
  echo "ERROR: source logo not found at $SRC" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"

python3 - "$SRC" "$OUT_DIR" <<'PY'
import pathlib
import sys
from PIL import Image

src_path = pathlib.Path(sys.argv[1])
out_dir = pathlib.Path(sys.argv[2])

logo = Image.open(src_path).convert("RGBA")
bg_color = (26, 29, 50)  # deep twilight navy matching top of sunset sky

def make_flat_square(size: int) -> Image.Image:
    canvas = Image.new("RGB", (size, size), bg_color)
    pad = int(round(size * 0.06))
    inner = size - 2 * pad
    fg = logo.resize((inner, inner), Image.Resampling.LANCZOS)
    canvas.paste(fg, (pad, pad), fg)
    return canvas

# Flat square icons (no alpha channel for App Store / desktop icon compliance)
for sz in (1024, 512, 256):
    img = make_flat_square(sz)
    assert img.mode == "RGB", f"Expected RGB mode for {sz}"
    img.save(out_dir / f"icon_{sz}.png", format="PNG", optimize=True)

# Android legacy 192x192 icon
android_192 = logo.resize((192, 192), Image.Resampling.LANCZOS)
android_192.save(out_dir / "android_192.png", format="PNG", optimize=True)

# Android adaptive foreground (66% safe zone centered on 432x432 transparent canvas)
fg_canvas = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
safe_sz = 288
fg_scaled = logo.resize((safe_sz, safe_sz), Image.Resampling.LANCZOS)
offset = (432 - safe_sz) // 2
fg_canvas.paste(fg_scaled, (offset, offset), fg_scaled)
fg_canvas.save(out_dir / "android_foreground_432.png", format="PNG", optimize=True)

# Android adaptive background (solid twilight navy, RGB)
bg_432 = Image.new("RGB", (432, 432), bg_color)
bg_432.save(out_dir / "android_background_432.png", format="PNG", optimize=True)

# Windows multi-size .ico
ico_base = logo.resize((256, 256), Image.Resampling.LANCZOS)
ico_base.save(
    out_dir / "racelore.ico",
    format="ICO",
    sizes=[(256, 256), (128, 128), (64, 64), (48, 48), (32, 32), (16, 16)],
)

print(f"Generated icon set in {out_dir}")
PY

ls -lh "$OUT_DIR"
