#!/usr/bin/env python3
"""Offline 25m-spacing far-horizon heightmap + erosion for Geometry Clipmaps (Effect 2)."""

import pathlib
import time
import zlib
import numpy as np
from PIL import Image

NEAR_N = 512
NEAR_SPACING = 2.8
NEAR_ORIGIN = -NEAR_N * 0.5 * NEAR_SPACING

FAR_N = 512
FAR_SPACING = 25.0  # 512 * 25m = 12.8 km (covers [-6400, +6375] m)
FAR_ORIGIN = -FAR_N * 0.5 * FAR_SPACING


def bilinear_sample_rect(grid: np.ndarray, fx: np.ndarray, fz: np.ndarray) -> np.ndarray:
    h, w = grid.shape
    x0 = np.clip(np.floor(fx).astype(np.int32), 0, w - 2)
    z0 = np.clip(np.floor(fz).astype(np.int32), 0, h - 2)
    tx = np.clip(fx - x0, 0.0, 1.0)
    tz = np.clip(fz - z0, 0.0, 1.0)
    return (
        (grid[z0, x0] * (1.0 - tx) + grid[z0, x0 + 1] * tx) * (1.0 - tz)
        + (grid[z0 + 1, x0] * (1.0 - tx) + grid[z0 + 1, x0 + 1] * tx) * tz
    )


def fbm_ridges(wx: np.ndarray, wz: np.ndarray, seed_off: float) -> np.ndarray:
    h = np.zeros_like(wx, dtype=np.float32)
    freq = 0.00055
    amp = 62.0
    for i in range(4):
        ang = 0.6 * i + seed_off
        ca, sa = np.cos(ang), np.sin(ang)
        rx = wx * ca - wz * sa
        rz = wx * sa + wz * ca
        wave = np.sin(rx * freq + np.cos(rz * freq * 0.8) * 1.4)
        ridge = 1.0 - np.abs(wave)
        h += (ridge * ridge) * amp
        freq *= 2.15
        amp *= 0.48
    return h


def erode_far_grid(h: np.ndarray, seed: int) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = h.shape[0]
    total_drops = 4 * n * n
    batch_size = 24_000
    n_batches = (total_drops + batch_size - 1) // batch_size

    inertia = 0.15
    gravity = 4.0
    capacity_factor = 5.0
    min_slope = 0.02
    erode_speed = 0.25
    deposit_speed = 0.25
    evaporate = 0.025
    max_steps = 55

    for b in range(n_batches):
        cur = min(batch_size, total_drops - b * batch_size)
        px = rng.uniform(2.0, n - 3.0, size=cur).astype(np.float32)
        pz = rng.uniform(2.0, n - 3.0, size=cur).astype(np.float32)
        dx = np.zeros(cur, dtype=np.float32)
        dz = np.zeros(cur, dtype=np.float32)
        speed = np.ones(cur, dtype=np.float32)
        water = np.ones(cur, dtype=np.float32)
        sediment = np.zeros(cur, dtype=np.float32)
        alive = np.ones(cur, dtype=bool)

        for _ in range(max_steps):
            ix = np.clip(np.floor(px).astype(np.int32), 1, n - 3)
            iz = np.clip(np.floor(pz).astype(np.int32), 1, n - 3)
            tx = px - ix
            tz = pz - iz

            h00 = h[iz, ix]
            h10 = h[iz, ix + 1]
            h01 = h[iz + 1, ix]
            h11 = h[iz + 1, ix + 1]
            h_old = (h00 * (1.0 - tx) + h10 * tx) * (1.0 - tz) + (h01 * (1.0 - tx) + h11 * tx) * tz
            gx = (h10 - h00) * (1.0 - tz) + (h11 - h01) * tz
            gz = (h01 - h00) * (1.0 - tx) + (h11 - h10) * tx

            dx = dx * inertia - gx * (1.0 - inertia)
            dz = dz * inertia - gz * (1.0 - inertia)
            dlen = np.sqrt(dx * dx + dz * dz)
            valid = dlen > 1e-5
            dx = np.where(valid, dx / np.maximum(dlen, 1e-5), 0.0)
            dz = np.where(valid, dz / np.maximum(dlen, 1e-5), 0.0)
            alive &= valid

            nx = px + dx
            nz = pz + dz
            alive &= (nx >= 2.0) & (nx <= n - 3.0) & (nz >= 2.0) & (nz <= n - 3.0)
            if not np.any(alive):
                break

            nx_c = np.clip(nx, 2.0, n - 3.0)
            nz_c = np.clip(nz, 2.0, n - 3.0)
            h_new = bilinear_sample_rect(h, nx_c, nz_c)
            dh = h_new - h_old
            cap = np.maximum(-dh, min_slope) * speed * water * capacity_factor

            do_dep = alive & ((sediment > cap) | (dh > 0.0))
            do_ero = alive & (~do_dep)

            if np.any(do_dep):
                dep = np.clip(np.where(dh > 0.0, np.minimum(dh, sediment), (sediment - cap) * deposit_speed), 0.0, 0.35)
                sediment = np.clip(np.where(do_dep, sediment - dep, sediment), 0.0, 6.0)
                np.add.at(h, (iz[do_dep], ix[do_dep]), dep[do_dep])

            if np.any(do_ero):
                ero = np.clip(np.minimum((cap - sediment) * erode_speed, np.maximum(0.0, -dh) + 0.15), 0.0, 0.35)
                sediment = np.clip(np.where(do_ero, sediment + ero, sediment), 0.0, 6.0)
                ea = ero[do_ero]
                e_ix = ix[do_ero]
                e_iz = iz[do_ero]
                np.add.at(h, (e_iz, e_ix), -ea * 0.5)
                np.add.at(h, (e_iz, e_ix + 1), -ea * 0.125)
                np.add.at(h, (e_iz, e_ix - 1), -ea * 0.125)
                np.add.at(h, (e_iz + 1, e_ix), -ea * 0.125)
                np.add.at(h, (e_iz - 1, e_ix), -ea * 0.125)

            h = np.clip(h, -20.0, 210.0)
            px = nx_c
            pz = nz_c
            speed = np.sqrt(np.clip(speed * speed - dh * gravity, 0.05, 50.0))
            water *= 1.0 - evaporate
    return h


def build_track_far(track_id: str, seed: int) -> None:
    t0 = time.time()
    near_bytes = zlib.decompress(pathlib.Path(f"assets/terrain/{track_id}_heights.bin").read_bytes())
    near_h = np.frombuffer(near_bytes, dtype=np.float32).reshape((NEAR_N, NEAR_N))

    coords = FAR_ORIGIN + np.arange(FAR_N, dtype=np.float32) * FAR_SPACING
    wx, wz = np.meshgrid(coords, coords)
    radial = np.sqrt(wx * wx + wz * wz)

    if track_id == "meadow":
        far_base = 14.0 + fbm_ridges(wx, wz, 0.2) * 1.35 + np.clip((radial - 550.0) * 0.042, 0.0, 125.0)
    elif track_id == "frostbite":
        far_base = np.clip(22.0 + fbm_ridges(wx, wz, 1.1) * 2.35 + np.clip((radial - 460.0) * 0.068, 0.0, 165.0), -20.0, 218.0)
    else:
        land_h = 6.0 + fbm_ridges(wx, wz, 2.4) * 1.25 + np.clip((-wz - 220.0) * 0.04, 0.0, 90.0)
        sea_t = np.clip((wz - 220.0) / 140.0, 0.0, 1.0)
        island_mask = np.clip((radial - 1800.0) / 900.0, 0.0, 1.0)
        island_h = -4.5 + np.maximum(0.0, fbm_ridges(wx, wz, 3.7) - 38.0) * 1.8 * island_mask
        far_base = land_h * (1.0 - sea_t) + island_h * sea_t

    far_eroded = erode_far_grid(far_base.astype(np.float32), seed)

    fx_near = (wx - NEAR_ORIGIN) / NEAR_SPACING
    fz_near = (wz - NEAR_ORIGIN) / NEAR_SPACING
    near_sampled = bilinear_sample_rect(near_h, fx_near, fz_near)

    blend_d = np.maximum(np.abs(wx), np.abs(wz))
    blend_t = np.clip((blend_d - 550.0) / 250.0, 0.0, 1.0)
    blend_t = blend_t * blend_t * (3.0 - 2.0 * blend_t)
    final_h = near_sampled * (1.0 - blend_t) + far_eroded * blend_t

    gy, gx = np.gradient(final_h, FAR_SPACING)
    slope = np.clip(np.sqrt(gx * gx + gy * gy) * 1.6, 0.0, 1.0)
    norm_h = np.clip((final_h + 32.0) / 255.0, 0.0, 1.0)
    v16 = np.round(norm_h * 65535.0).astype(np.uint16)
    r_u8 = (v16 >> 8).astype(np.uint8)
    g_u8 = (v16 & 0xFF).astype(np.uint8)
    b_u8 = np.clip(slope * 255.0, 0, 255).astype(np.uint8)
    a_u8 = np.full_like(r_u8, 255, dtype=np.uint8)

    rgba = np.stack([r_u8, g_u8, b_u8, a_u8], axis=-1)
    out_path = pathlib.Path(f"assets/terrain/{track_id}_far.png")
    Image.fromarray(rgba, mode="RGBA").save(out_path, format="PNG", optimize=True)
    print(f"Built {out_path} in {time.time() - t0:.1f}s ({out_path.stat().st_size // 1024} KB)")


if __name__ == "__main__":
    build_track_far("meadow", 401)
    build_track_far("frostbite", 502)
    build_track_far("ember", 603)
