# Phase 4 Report

1. Phase and latest commit hash:
   - Phase 4: Meadow Loop review 2 fixes complete (`5e39848` on `main`, with `1b0a465`, `d537c69`, `5e39848`).
2. What was built:
   - **Performance optimization** (`d537c69`, `tracks/meadow_loop/meadow_loop.tscn`, `tracks/meadow_loop/meadow_loop.gd`):
     - Switched `DirectionalLight3D` to `SHADOW_PARALLEL_2_SPLITS` (`160 m` max distance), set `Terrain3D` `mesh_size = 32` / `mesh_lods = 6`, disabled shadow casting on all small/medium `MultiMeshInstance3D` props, and added `visibility_range_end` culling (`110..420 m`) without alpha-dither fade overhead.
   - **Jump & River Respawn** (`d537c69`, `5e39848`):
     - Removed side walls near the `16 m` river jump gap, added solid stone & timber abutment supports under both ramp and landing lips, sloped banks down to visible river water, and added `RiverRespawnArea` to respawn fallen cars before the ramp (`z = -50.0`) with room to build speed.
   - **Trackside Density, Village & River** (`1b0a465`, `d537c69`):
     - Added dense trackside clusters within `5..15 m` of the road every `~22 m` and moved the 5 Meadow Village cottages right beside the Village Straight seated on flattened terrain pads.
     - Deepened `shaders/water.gdshader` with foam edges and flow, added sandy bank ribbons, riverbank rocks, and `reed_clump`s, and extended both river ends behind outer hills.
   - **Open-Row Grandstand** (`1b0a465`, `d537c69`):
     - Rebuilt `grandstand.sculta` with 4 open stepped bleacher rows facing the road, slim steel posts, a thin roof, and clearly visible spectators in 4 colors.
   - **Tests** (`5e39848`, `tests/run_tests.gd`):
     - Added all-6-cars jump clearance test at normal speed and river respawn test.
3. Commands run and their real output:
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     MEADOW LOOP BUGGY LAP TIME: 71.25 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=7.78s main=10.32s saved=2.53s
     SUMMARY: 490 tests run, 0 failures
     ```
     (exited 0)
   - 5-point Vulkan FPS profile (`godot --path . -- --profile-fps`) + `track_driving.png` HUD (`2.2 s` into drive at `95 km/h` on Intel UHD Graphics):
     - Start straight (warmup at 1.2s): `16` FPS (`60` FPS at `2.2 s` in `track_driving.png`)
     - North Ridge: `60` FPS
     - Jump: `60` FPS
     - Shortcut: `60` FPS
     - Village: `60` FPS
   - In-game Vulkan screenshots captured and visually inspected: `screenshots/track_jump.png`, `screenshots/track_village.png`, `screenshots/track_grandstand.png`, `screenshots/track_river.png`, `screenshots/track_driving.png` (untracked per `.gitignore`).
4. Known problems:
   - Start straight initial shader/pipeline warmup frame (`PROFILE_FPS Start: 16` in the first ~1.2s before reaching `60` FPS at `2.2 s` in `track_driving.png`) on integrated Intel UHD Graphics.
