#!/usr/bin/env python3
"""Procedural tileable 512px ground + bump textures (5 per track) for Effect 3."""

import pathlib
import time
import numpy as np
from PIL import Image

SIZE = 512


def tileable_noise(freq: int, seed: int) -> np.ndarray:
    """Periodic bilinear value noise on [0, SIZE) that tiles seamlessly."""
    rng = np.random.default_rng(seed)
    grid = rng.random((freq, freq), dtype=np.float32)
    coords = np.linspace(0.0, float(freq), SIZE, endpoint=False, dtype=np.float32)
    x0 = np.floor(coords).astype(np.int32) % freq
    x1 = (x0 + 1) % freq
    tx = coords - np.floor(coords)
    tx = tx * tx * (3.0 - 2.0 * tx)
    tx2 = tx[None, :]
    tz2 = tx[:, None]
    g00 = grid[x0[:, None], x0[None, :]]
    g10 = grid[x0[:, None], x1[None, :]]
    g01 = grid[x1[:, None], x0[None, :]]
    g11 = grid[x1[:, None], x1[None, :]]
    return (g00 * (1.0 - tx2) + g10 * tx2) * (1.0 - tz2) + (g01 * (1.0 - tx2) + g11 * tx2) * tz2


def fbm(base_freq: int, octaves: int, seed: int) -> np.ndarray:
    out = np.zeros((SIZE, SIZE), dtype=np.float32)
    amp = 0.5
    norm = 0.0
    for i in range(octaves):
        out += tileable_noise(base_freq * (1 << i), seed + i * 31) * amp
        norm += amp
        amp *= 0.5
    return out / max(norm, 1e-5)


def ridged(base_freq: int, octaves: int, seed: int) -> np.ndarray:
    out = np.zeros((SIZE, SIZE), dtype=np.float32)
    amp = 0.5
    norm = 0.0
    for i in range(octaves):
        n = tileable_noise(base_freq * (1 << i), seed + i * 47)
        r = 1.0 - np.abs(n * 2.0 - 1.0)
        out += (r * r) * amp
        norm += amp
        amp *= 0.5
    return out / max(norm, 1e-5)


def save_rgba(path: pathlib.Path, rgb: np.ndarray, bump: np.ndarray) -> None:
    r = np.clip(rgb[..., 0] * 255.0, 0, 255).astype(np.uint8)
    g = np.clip(rgb[..., 1] * 255.0, 0, 255).astype(np.uint8)
    b = np.clip(rgb[..., 2] * 255.0, 0, 255).astype(np.uint8)
    a = np.clip(bump * 255.0, 0, 255).astype(np.uint8)
    Image.fromarray(np.stack([r, g, b, a], axis=-1), mode="RGBA").save(path, format="PNG", optimize=True)


def make_layer(c_lo: tuple, c_hi: tuple, pattern: np.ndarray, bump: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    t = np.clip(pattern, 0.0, 1.0)[..., None]
    lo = np.array(c_lo, dtype=np.float32)[None, None, :]
    hi = np.array(c_hi, dtype=np.float32)[None, None, :]
    return lo * (1.0 - t) + hi * t, np.clip(bump, 0.0, 1.0)


def build_all() -> None:
    t0 = time.time()
    out_dir = pathlib.Path("assets/textures/ground")
    out_dir.mkdir(parents=True, exist_ok=True)

    u = np.linspace(0.0, 2.0 * np.pi, SIZE, endpoint=False, dtype=np.float32)
    uu, vv = np.meshgrid(u, u)

    # --- MEADOW (grass, rock, loose stone, forest floor, sand) ---
    n_blades = fbm(16, 4, 10) * 0.65 + fbm(64, 2, 11) * 0.35
    save_rgba(out_dir / "meadow_0.png", *make_layer((0.36, 0.76, 0.16), (0.54, 0.92, 0.24), n_blades, n_blades * 0.7 + 0.15))

    n_rock = ridged(8, 4, 20) * 0.7 + fbm(32, 2, 21) * 0.3
    save_rgba(out_dir / "meadow_1.png", *make_layer((0.46, 0.48, 0.50), (0.70, 0.68, 0.64), n_rock, n_rock))

    n_scree = ridged(24, 3, 30) * 0.55 + fbm(48, 2, 31) * 0.45
    save_rgba(out_dir / "meadow_2.png", *make_layer((0.50, 0.48, 0.40), (0.74, 0.70, 0.60), n_scree, n_scree * 0.85))

    n_forest = fbm(12, 4, 40) * 0.6 + ridged(32, 2, 41) * 0.4
    save_rgba(out_dir / "meadow_3.png", *make_layer((0.28, 0.56, 0.16), (0.44, 0.74, 0.24), n_forest, n_forest * 0.75 + 0.1))

    rip = 0.5 + 0.5 * np.sin(uu * 10.0 + fbm(8, 3, 50) * 4.5)
    n_sand = rip * 0.55 + fbm(24, 3, 51) * 0.45
    save_rgba(out_dir / "meadow_4.png", *make_layer((0.76, 0.66, 0.44), (0.90, 0.82, 0.58), n_sand, n_sand * 0.6 + 0.15))

    # --- FROSTBITE (fresh snow, packed snow, ice, dark rock, gravel) ---
    s_rip = 0.5 + 0.5 * np.sin(uu * 6.0 + vv * 2.0 + fbm(8, 2, 60) * 3.0)
    n_fsnow = s_rip * 0.35 + fbm(16, 3, 61) * 0.65
    save_rgba(out_dir / "frostbite_0.png", *make_layer((0.80, 0.88, 0.96), (0.95, 0.98, 1.00), n_fsnow, n_fsnow * 0.55 + 0.30))

    n_psnow = fbm(12, 4, 70)
    save_rgba(out_dir / "frostbite_1.png", *make_layer((0.54, 0.70, 0.88), (0.76, 0.86, 0.96), n_psnow, n_psnow * 0.65 + 0.20))

    n_ice = ridged(10, 4, 80) * 0.75 + fbm(32, 2, 81) * 0.25
    save_rgba(out_dir / "frostbite_2.png", *make_layer((0.24, 0.62, 0.88), (0.68, 0.90, 1.00), n_ice, 0.25 + n_ice * 0.45))

    n_drock = ridged(8, 4, 90) * 0.75 + fbm(32, 2, 91) * 0.25
    save_rgba(out_dir / "frostbite_3.png", *make_layer((0.16, 0.19, 0.25), (0.38, 0.42, 0.48), n_drock, n_drock))

    n_fgravel = ridged(24, 3, 100) * 0.5 + fbm(48, 2, 101) * 0.5
    save_rgba(out_dir / "frostbite_4.png", *make_layer((0.32, 0.36, 0.42), (0.54, 0.58, 0.64), n_fgravel, n_fgravel * 0.8))

    # --- EMBER (dark basalt, gravel, concrete, ash, lava crack) ---
    n_basalt = ridged(8, 4, 110) * 0.7 + fbm(32, 2, 111) * 0.3
    save_rgba(out_dir / "ember_0.png", *make_layer((0.10, 0.10, 0.12), (0.24, 0.23, 0.26), n_basalt, n_basalt))

    n_egravel = ridged(24, 3, 120) * 0.55 + fbm(48, 2, 121) * 0.45
    save_rgba(out_dir / "ember_1.png", *make_layer((0.16, 0.15, 0.17), (0.32, 0.30, 0.32), n_egravel, n_egravel * 0.85))

    seam_u = np.abs(np.sin(uu * 4.0))
    seam_v = np.abs(np.sin(vv * 4.0))
    seam = np.clip(np.minimum(seam_u, seam_v) * 14.0, 0.0, 1.0)
    n_conc = fbm(16, 3, 130) * 0.7 + seam * 0.3
    save_rgba(out_dir / "ember_2.png", *make_layer((0.20, 0.22, 0.25), (0.36, 0.38, 0.42), n_conc, seam * 0.5 + n_conc * 0.4))

    n_ash = fbm(10, 4, 140)
    save_rgba(out_dir / "ember_3.png", *make_layer((0.18, 0.17, 0.19), (0.34, 0.33, 0.35), n_ash, n_ash * 0.5 + 0.2))

    crack = ridged(10, 4, 150)
    glow_mask = np.clip((crack - 0.62) / 0.38, 0.0, 1.0)
    lava_rgb = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
    crust = fbm(24, 2, 151) * 0.14 + 0.08
    lava_rgb[..., 0] = crust * (1.0 - glow_mask) + 1.00 * glow_mask
    lava_rgb[..., 1] = crust * (1.0 - glow_mask) + 0.42 * glow_mask
    lava_rgb[..., 2] = crust * (1.0 - glow_mask) + 0.06 * glow_mask
    save_rgba(out_dir / "ember_4.png", lava_rgb, (1.0 - glow_mask) * 0.75)

    total_kb = sum(p.stat().st_size for p in out_dir.glob("*.png")) // 1024
    print(f"Built 15 ground textures in {time.time() - t0:.1f}s (total {total_kb} KB)")


if __name__ == "__main__":
    build_all()
