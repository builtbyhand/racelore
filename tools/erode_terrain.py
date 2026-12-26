#!/usr/bin/env python3
"""Offline hydraulic erosion + terracing for Racelore (Effect 1)."""

import pathlib
import time
import zlib
import numpy as np
from PIL import Image

TOTAL_SIZE = 512
SPACING = 2.8
ORIGIN_XZ = -TOTAL_SIZE * 0.5 * SPACING

# 2m simulation grid covering [-600, +600] m around the track
GRID_HALF_M = 600.0
SIM_STEP = 2.0
SIM_N = int(round((GRID_HALF_M * 2.0) / SIM_STEP)) + 1  # 601x601


def box_blur(arr: np.ndarray, radius: int, passes: int = 2) -> np.ndarray:
    out = arr.astype(np.float32, copy=True)
    k = 2 * radius + 1
    for _ in range(passes):
        p = np.pad(out, ((0, 0), (radius, radius)), mode="edge")
        c = np.cumsum(np.pad(p, ((0, 0), (1, 0)), mode="constant"), axis=1)
        out = (c[:, k:] - c[:, :-k]) / float(k)
        p = np.pad(out, ((radius, radius), (0, 0)), mode="edge")
        c = np.cumsum(np.pad(p, ((1, 0), (0, 0)), mode="constant"), axis=0)
        out = (c[k:, :] - c[:-k, :]) / float(k)
    return out


def bilinear_sample(grid: np.ndarray, x: np.ndarray, z: np.ndarray) -> np.ndarray:
    n = grid.shape[0]
    x0 = np.clip(np.floor(x).astype(np.int32), 0, n - 2)
    z0 = np.clip(np.floor(z).astype(np.int32), 0, n - 2)
    tx = np.clip(x - x0, 0.0, 1.0)
    tz = np.clip(z - z0, 0.0, 1.0)
    h00 = grid[z0, x0]
    h10 = grid[z0, x0 + 1]
    h01 = grid[z0 + 1, x0]
    h11 = grid[z0 + 1, x0 + 1]
    return (h00 * (1.0 - tx) + h10 * tx) * (1.0 - tz) + (h01 * (1.0 - tx) + h11 * tx) * tz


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


def erode_track(track_id: str, seed: int) -> None:
    t0 = time.time()
    raw = pathlib.Path(f"/tmp/terrain_base_{track_id}.bin").read_bytes()
    n_cells = TOTAL_SIZE * TOTAL_SIZE
    base_h = np.frombuffer(raw[: n_cells * 4], dtype=np.float32).reshape((TOTAL_SIZE, TOTAL_SIZE)).copy()
    road_dist = np.frombuffer(raw[n_cells * 4 :], dtype=np.float32).reshape((TOTAL_SIZE, TOTAL_SIZE)).copy()

    # Sample base heights & road distance onto 2m grid [-600, +600]
    coords_m = np.linspace(-GRID_HALF_M, GRID_HALF_M, SIM_N, dtype=np.float32)
    gx_m, gz_m = np.meshgrid(coords_m, coords_m)
    fx_base = (gx_m - ORIGIN_XZ) / SPACING
    fz_base = (gz_m - ORIGIN_XZ) / SPACING

    h_sim = bilinear_sample_rect(base_h, fx_base, fz_base).astype(np.float32)
    rdist_sim = bilinear_sample_rect(road_dist, fx_base, fz_base).astype(np.float32)
    h_orig = h_sim.copy()

    # Pre-seed crisp tectonic ridgelines outside road/water so erosion carves dramatic spurs & gullies
    valid_land = (rdist_sim > 34.0) & (h_orig > 0.2)
    amp_a = 9.0 if track_id in ("frostbite", "ember") else 6.0
    amp_b = 4.8 if track_id in ("frostbite", "ember") else 3.2
    ridge_wave = (
        np.abs(np.sin(gx_m * 0.011 + gz_m * 0.008)) * amp_a
        + np.abs(np.cos(gx_m * 0.019 - gz_m * 0.015)) * amp_b
    )
    h_sim = np.where(valid_land, h_sim + ridge_wave * np.clip((rdist_sim - 34.0) / 38.0, 0.0, 1.0), h_sim)

    # Hydraulic erosion: ~6 raindrops per cell (6 * 601*601 ~= 2.16M droplets)
    rng = np.random.default_rng(seed)
    total_drops = 6 * SIM_N * SIM_N
    batch_size = 24_000
    n_batches = (total_drops + batch_size - 1) // batch_size

    inertia = 0.15
    gravity = 4.0
    capacity_factor = 4.5
    min_slope = 0.015
    erode_speed = 0.24
    deposit_speed = 0.24
    evaporate = 0.02
    max_steps = 90

    flow_map = np.zeros((SIM_N, SIM_N), dtype=np.float32)

    for _b in range(n_batches):
        cur_batch = min(batch_size, total_drops - _b * batch_size)
        px = rng.uniform(2.0, SIM_N - 3.0, size=cur_batch).astype(np.float32)
        pz = rng.uniform(2.0, SIM_N - 3.0, size=cur_batch).astype(np.float32)
        dx = np.zeros(cur_batch, dtype=np.float32)
        dz = np.zeros(cur_batch, dtype=np.float32)
        speed = np.ones(cur_batch, dtype=np.float32)
        water = np.ones(cur_batch, dtype=np.float32)
        sediment = np.zeros(cur_batch, dtype=np.float32)
        alive = np.ones(cur_batch, dtype=bool)

        for _s in range(max_steps):
            ix = np.clip(np.floor(px).astype(np.int32), 1, SIM_N - 3)
            iz = np.clip(np.floor(pz).astype(np.int32), 1, SIM_N - 3)
            tx = px - ix
            tz = pz - iz

            h00 = h_sim[iz, ix]
            h10 = h_sim[iz, ix + 1]
            h01 = h_sim[iz + 1, ix]
            h11 = h_sim[iz + 1, ix + 1]

            h_old = (h00 * (1.0 - tx) + h10 * tx) * (1.0 - tz) + (h01 * (1.0 - tx) + h11 * tx) * tz
            gx = (h10 - h00) * (1.0 - tz) + (h11 - h01) * tz
            gz = (h01 - h00) * (1.0 - tx) + (h11 - h10) * tx

            dx = dx * inertia - gx * (1.0 - inertia)
            dz = dz * inertia - gz * (1.0 - inertia)
            dlen = np.sqrt(dx * dx + dz * dz)
            valid_dir = dlen > 1e-5
            dx = np.where(valid_dir, dx / np.maximum(dlen, 1e-5), 0.0)
            dz = np.where(valid_dir, dz / np.maximum(dlen, 1e-5), 0.0)
            alive &= valid_dir

            nx = px + dx
            nz = pz + dz
            in_bounds = (nx >= 2.0) & (nx <= SIM_N - 3.0) & (nz >= 2.0) & (nz <= SIM_N - 3.0)
            alive &= in_bounds
            if not np.any(alive):
                break

            nx_c = np.clip(nx, 2.0, SIM_N - 3.0)
            nz_c = np.clip(nz, 2.0, SIM_N - 3.0)
            h_new = bilinear_sample(h_sim, nx_c, nz_c)
            dh = h_new - h_old

            cap = np.maximum(-dh, min_slope) * speed * water * capacity_factor
            np.add.at(flow_map, (iz[alive], ix[alive]), water[alive])

            do_deposit = alive & ((sediment > cap) | (dh > 0.0))
            do_erode = alive & (~do_deposit)

            if np.any(do_deposit):
                dep_amt = np.where(dh > 0.0, np.minimum(dh, sediment), (sediment - cap) * deposit_speed)
                dep_amt = np.clip(dep_amt, 0.0, 0.08)
                sediment = np.clip(np.where(do_deposit, sediment - dep_amt, sediment), 0.0, 2.5)
                da = dep_amt[do_deposit]
                d_ix = ix[do_deposit]
                d_iz = iz[do_deposit]
                d_tx = tx[do_deposit]
                d_tz = tz[do_deposit]
                np.add.at(h_sim, (d_iz, d_ix), da * (1.0 - d_tx) * (1.0 - d_tz))
                np.add.at(h_sim, (d_iz, d_ix + 1), da * d_tx * (1.0 - d_tz))
                np.add.at(h_sim, (d_iz + 1, d_ix), da * (1.0 - d_tx) * d_tz)
                np.add.at(h_sim, (d_iz + 1, d_ix + 1), da * d_tx * d_tz)

            if np.any(do_erode):
                ero_amt = np.minimum((cap - sediment) * erode_speed * 1.45, np.maximum(0.0, -dh) + 0.07)
                ero_amt = np.clip(ero_amt, 0.0, 0.14)
                sediment = np.clip(np.where(do_erode, sediment + ero_amt, sediment), 0.0, 2.5)
                ea = ero_amt[do_erode]
                e_ix = ix[do_erode]
                e_iz = iz[do_erode]
                np.add.at(h_sim, (e_iz, e_ix), -ea * 0.44)
                np.add.at(h_sim, (e_iz, e_ix + 1), -ea * 0.14)
                np.add.at(h_sim, (e_iz, e_ix - 1), -ea * 0.14)
                np.add.at(h_sim, (e_iz + 1, e_ix), -ea * 0.14)
                np.add.at(h_sim, (e_iz - 1, e_ix), -ea * 0.14)

            h_sim = np.clip(h_sim, -15.0, 120.0)
            px = nx_c
            pz = nz_c
            speed = np.sqrt(np.clip(speed * speed - dh * gravity, 0.02, 40.0))
            water *= 1.0 - evaporate

    # Break steepest faces into ledges
    gy_s, gx_s = np.gradient(h_sim, SIM_STEP)
    slope_mag = np.sqrt(gx_s * gx_s + gy_s * gy_s)
    steep_t = np.clip((slope_mag - 0.36) / 0.44, 0.0, 1.0)
    ledge_step = 3.0
    phase = (h_sim / ledge_step) - np.floor(h_sim / ledge_step)
    smooth_step = np.where(phase < 0.70, 0.0, (phase - 0.70) / 0.30)
    terraced = (np.floor(h_sim / ledge_step) + smooth_step) * ledge_step
    h_sim = h_sim * (1.0 - steep_t * 0.56) + terraced * (steep_t * 0.56)

    # Restore broad shape (keep lakes/rivers underwater, ridges & tunnel hill high)
    broad_orig = box_blur(h_orig, radius=16, passes=2)
    broad_eroded = box_blur(h_sim, radius=16, passes=2)
    h_sim = h_sim + (broad_orig - broad_eroded) * 0.42

    # Keep lakes and river beds underwater
    water_mask = h_orig < -0.15
    h_sim = np.where(water_mask, np.minimum(h_sim, h_orig), h_sim)

    # Lower land 1.5 m under flat built areas (settlement/village/lodge/warehouses) outside road
    built_zones = []
    if track_id == "meadow":
        built_zones = [(46.0, 194.0, 22.0), (14.0, 210.0, 18.0)]
    elif track_id == "frostbite":
        built_zones = [(-235.0, 200.0, 22.0)]
    elif track_id == "ember":
        built_zones = [(155.0, -135.0, 28.0), (-25.0, -162.0, 22.0)]
    for bx, bz, br in built_zones:
        bd = np.sqrt((gx_m - bx) ** 2 + (gz_m - bz) ** 2)
        bt = np.clip(1.0 - bd / br, 0.0, 1.0)
        bt = bt * bt * (3.0 - 2.0 * bt)
        h_sim = np.where(rdist_sim > 16.0, h_sim - 1.5 * bt, h_sim)

    # Resample back onto 512x512 baked terrain grid (2.8m spacing)
    wx_base = ORIGIN_XZ + np.arange(TOTAL_SIZE, dtype=np.float32) * SPACING
    wz_base = ORIGIN_XZ + np.arange(TOTAL_SIZE, dtype=np.float32) * SPACING
    bx_grid, bz_grid = np.meshgrid(wx_base, wz_base)
    sx = (bx_grid + GRID_HALF_M) / SIM_STEP
    sz = (bz_grid + GRID_HALF_M) / SIM_STEP

    inside_sim = (np.abs(bx_grid) <= GRID_HALF_M - 2.0) & (np.abs(bz_grid) <= GRID_HALF_M - 2.0)
    eroded_512 = bilinear_sample_rect(h_sim, np.clip(sx, 0, SIM_N - 2), np.clip(sz, 0, SIM_N - 2))
    flow_512 = bilinear_sample_rect(flow_map, np.clip(sx, 0, SIM_N - 2), np.clip(sz, 0, SIM_N - 2))

    # Edge blend beyond 550m back to base_h
    edge_d = np.maximum(np.abs(bx_grid), np.abs(bz_grid))
    edge_t = np.clip((edge_d - 550.0) / 48.0, 0.0, 1.0)
    final_512 = np.where(inside_sim, eroded_512 * (1.0 - edge_t) + base_h * edge_t, base_h)

    # Road / jump / shortcut / tunnel / start keep-open
    road_t = np.clip((road_dist - 13.5) / 10.5, 0.0, 1.0)
    road_t = road_t * road_t * (3.0 - 2.0 * road_t)
    final_512 = (base_h * (1.0 - road_t) + final_512 * road_t).astype(np.float32)

    out_dir = pathlib.Path("assets/terrain")
    out_dir.mkdir(parents=True, exist_ok=True)
    comp = zlib.compress(final_512.tobytes(), level=9)
    bin_path = out_dir / f"{track_id}_heights.bin"
    bin_path.write_bytes(comp)

    flow_norm = np.log1p(np.maximum(0.0, flow_512))
    fmax = float(np.percentile(flow_norm, 99.5)) if np.any(flow_norm > 0) else 1.0
    flow_u8 = np.clip((flow_norm / max(fmax, 1e-4)) * 255.0, 0, 255).astype(np.uint8)
    flow_path = out_dir / f"{track_id}_flow.png"
    Image.fromarray(flow_u8, mode="L").save(flow_path, format="PNG", optimize=True)

    dt = time.time() - t0
    print(f"Eroded {track_id} in {dt:.1f}s -> {bin_path} ({len(comp)//1024} KB), {flow_path} ({flow_path.stat().st_size//1024} KB)")


if __name__ == "__main__":
    erode_track("meadow", 101)
    erode_track("frostbite", 202)
    erode_track("ember", 303)
