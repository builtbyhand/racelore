#!/usr/bin/env python3
"""Offline terrain shadow-height map baker for Effect 6 (Crepuscular Rays)."""

import math
import pathlib
import zlib
import numpy as np
from PIL import Image

TOTAL_SIZE = 512
SPACING = 2.8
ORIGIN_XZ = -TOTAL_SIZE * 0.5 * SPACING


def bake_shadow_map(track_id: str, sun_azim_deg: float, sun_elev_deg: float) -> None:
    raw = zlib.decompress(pathlib.Path(f"assets/terrain/{track_id}_heights.bin").read_bytes())
    h = np.frombuffer(raw, dtype=np.float32).reshape((TOTAL_SIZE, TOTAL_SIZE))

    az = math.radians(sun_azim_deg)
    el = math.radians(sun_elev_deg)
    sx = math.sin(az)
    sz = math.cos(az)
    tan_el = math.tan(el)

    coords = ORIGIN_XZ + np.arange(TOTAL_SIZE, dtype=np.float32) * SPACING
    wx, wz = np.meshgrid(coords, coords)

    shadow_above = np.zeros((TOTAL_SIZE, TOTAL_SIZE), dtype=np.float32)
    step_m = 4.2
    for step in range(1, 95):
        dist_m = step * step_m
        ox = np.clip(np.round((wx + sx * dist_m - ORIGIN_XZ) / SPACING).astype(np.int32), 0, TOTAL_SIZE - 1)
        oz = np.clip(np.round((wz + sz * dist_m - ORIGIN_XZ) / SPACING).astype(np.int32), 0, TOTAL_SIZE - 1)
        blocker_h = h[oz, ox] - dist_m * tan_el
        shadow_above = np.maximum(shadow_above, blocker_h - h)

    settlements = []
    if track_id == "meadow":
        settlements = [(46.0, 194.0, 36.0), (14.0, 210.0, 28.0)]
    elif track_id == "frostbite":
        settlements = [(-235.0, 200.0, 36.0)]
    elif track_id == "ember":
        settlements = [(155.0, -135.0, 46.0), (-25.0, -162.0, 36.0)]
    for bx, bz, br in settlements:
        bd = np.sqrt((wx - bx) ** 2 + (wz - bz) ** 2)
        bt = np.clip((bd - br * 0.6) / (br * 0.4), 0.0, 1.0)
        shadow_above *= bt

    ds = (shadow_above[0::2, 0::2] + shadow_above[0::2, 1::2] + shadow_above[1::2, 0::2] + shadow_above[1::2, 1::2]) * 0.25
    u8 = np.clip((ds / 48.0) * 255.0, 0, 255).astype(np.uint8)
    out_path = pathlib.Path(f"assets/terrain/{track_id}_shadow.png")
    Image.fromarray(u8, mode="L").save(out_path, format="PNG", optimize=True)
    print(f"Baked {out_path} ({out_path.stat().st_size // 1024} KB, max_shadow={float(ds.max()):.1f}m)")


if __name__ == "__main__":
    bake_shadow_map("meadow", sun_azim_deg=-48.0, sun_elev_deg=10.5)
    bake_shadow_map("frostbite", sun_azim_deg=-156.0, sun_elev_deg=9.5)
    bake_shadow_map("ember", sun_azim_deg=41.0, sun_elev_deg=6.5)
