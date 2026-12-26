#!/usr/bin/env python3
"""Offline forest tree placement & unbroken stream tracing for Effect 3."""

import pathlib
import zlib
import numpy as np
from PIL import Image

TOTAL_SIZE = 512
SPACING = 2.8
ORIGIN_XZ = -TOTAL_SIZE * 0.5 * SPACING


def build_track_fx3(track_id: str, seed: int) -> None:
    rng = np.random.default_rng(seed)
    n_cells = TOTAL_SIZE * TOTAL_SIZE

    base_raw = pathlib.Path(f"/tmp/terrain_base_{track_id}.bin").read_bytes()
    road_dist = np.frombuffer(base_raw[n_cells * 4 :], dtype=np.float32).reshape((TOTAL_SIZE, TOTAL_SIZE))

    eroded_bytes = zlib.decompress(pathlib.Path(f"assets/terrain/{track_id}_heights.bin").read_bytes())
    heights = np.frombuffer(eroded_bytes, dtype=np.float32).reshape((TOTAL_SIZE, TOTAL_SIZE))

    flow_img = np.asarray(Image.open(f"assets/terrain/{track_id}_flow.png").convert("L"), dtype=np.float32) / 255.0
    gy, gx = np.gradient(heights, SPACING)
    slope = np.sqrt(gx * gx + gy * gy)

    coords = ORIGIN_XZ + np.arange(TOTAL_SIZE, dtype=np.float32) * SPACING
    wx, wz = np.meshgrid(coords, coords)

    excl = np.zeros((TOTAL_SIZE, TOTAL_SIZE), dtype=bool)
    if track_id == "meadow":
        excl |= ((wx - 46.0) ** 2 + (wz - 194.0) ** 2) < 34.0 ** 2
        excl |= ((wx - 14.0) ** 2 + (wz - 210.0) ** 2) < 26.0 ** 2
        excl |= (wx > 245.0) & (wx < 330.0) & (wz > -10.0) & (wz < 60.0)
    elif track_id == "frostbite":
        excl |= ((wx + 235.0) ** 2 + (wz - 200.0) ** 2) < 34.0 ** 2
        excl |= (wx > 200.0) & (wx < 265.0) & (wz > 145.0) & (wz < 195.0)
        excl |= ((wx - 25.0) ** 2 + (wz - 95.0) ** 2) < 98.0 ** 2
    else:
        excl |= ((wx - 155.0) ** 2 + (wz + 135.0) ** 2) < 42.0 ** 2
        excl |= ((wx + 25.0) ** 2 + (wz + 162.0) ** 2) < 34.0 ** 2
        excl |= (wx > 115.0) & (wx < 180.0) & (wz > 150.0) & (wz < 235.0)
        excl |= wz > 220.0

    in_bounds = (np.abs(wx) < 480.0) & (np.abs(wz) < 480.0)
    ok = (
        in_bounds
        & (~excl)
        & (road_dist > 19.5)
        & (heights > 0.8)
        & (heights < 44.0)
        & (slope < 0.56)
    )
    cand_z, cand_x = np.where(ok)
    rdist_c = road_dist[cand_z, cand_x]
    flow_c = flow_img[cand_z, cand_x]
    score = np.exp(-((rdist_c - 45.0) / 140.0) ** 2) + flow_c * 0.45 + rng.random(len(cand_z)) * 0.35
    order = np.argsort(-score)

    target_count = 2000 if track_id != "ember" else 1400
    min_spacing_sq = 8.5 ** 2
    grid_cell = 9.0
    spatial: dict[tuple[int, int], list[tuple[float, float]]] = {}
    trees = []

    for idx in order:
        if len(trees) >= target_count:
            break
        iz, ix = int(cand_z[idx]), int(cand_x[idx])
        px = float(wx[iz, ix]) + float(rng.uniform(-1.1, 1.1))
        pz = float(wz[iz, ix]) + float(rng.uniform(-1.1, 1.1))
        cx, cz = int(px // grid_cell), int(pz // grid_cell)
        too_close = False
        for oz in (-1, 0, 1):
            for ox in (-1, 0, 1):
                for tx, tz in spatial.get((cx + ox, cz + oz), ()):
                    if (px - tx) ** 2 + (pz - tz) ** 2 < min_spacing_sq:
                        too_close = True
                        break
                if too_close:
                    break
            if too_close:
                break
        if too_close:
            continue
        spatial.setdefault((cx, cz), []).append((px, pz))
        py = float(heights[iz, ix]) - 0.15
        sc = float(rng.uniform(0.82, 1.38))
        yaw = float(rng.uniform(0.0, 2.0 * np.pi))
        var = float(rng.integers(0, 2))
        trees.append((px, py, pz, sc, yaw, var))

    tree_arr = np.array(trees, dtype=np.float32)
    tree_path = pathlib.Path(f"assets/terrain/{track_id}_trees.bin")
    tree_path.write_bytes(zlib.compress(tree_arr.tobytes(), level=9))

    stream_ok = (np.abs(wx) < 420.0) & (np.abs(wz) < 420.0) & (road_dist > 34.0) & (heights > 4.0)
    sz_c, sx_c = np.where(stream_ok)
    best_i = int(np.argmax(flow_img[sz_c, sx_c]))
    cur_z, cur_x = int(sz_c[best_i]), int(sx_c[best_i])
    pts = []
    visited = set()
    for _ in range(55):
        visited.add((cur_z, cur_x))
        pts.append((float(wx[cur_z, cur_x]), float(heights[cur_z, cur_x]) + 0.12, float(wz[cur_z, cur_x])))
        if heights[cur_z, cur_x] <= 0.15:
            break
        best_next = None
        best_val = 1e9
        cur_h = heights[cur_z, cur_x]
        for dz in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dx == 0 and dz == 0:
                    continue
                nz, nx = cur_z + dz, cur_x + dx
                if nz < 2 or nz >= TOTAL_SIZE - 2 or nx < 2 or nx >= TOTAL_SIZE - 2:
                    continue
                if (nz, nx) in visited or road_dist[nz, nx] < 17.5:
                    continue
                nh = heights[nz, nx]
                score_n = nh - flow_img[nz, nx] * 1.8
                if nh < cur_h + 0.35 and score_n < best_val:
                    best_val = score_n
                    best_next = (nz, nx)
        if best_next is None:
            break
        cur_z, cur_x = best_next

    stream_arr = np.array(pts, dtype=np.float32) if len(pts) >= 4 else np.zeros((0, 3), dtype=np.float32)
    stream_path = pathlib.Path(f"assets/terrain/{track_id}_stream.bin")
    stream_path.write_bytes(zlib.compress(stream_arr.tobytes(), level=9))

    print(f"{track_id}: {len(trees)} trees ({tree_path.stat().st_size//1024} KB), stream {len(pts)} pts ({stream_path.stat().st_size} B)")


if __name__ == "__main__":
    build_track_fx3("meadow", 701)
    build_track_fx3("frostbite", 802)
    build_track_fx3("ember", 903)
