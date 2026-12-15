# Phase 4 Report

1. Phase and latest commit hash:
   - Phase 4: Meadow Loop review 3 fixes complete (`e98909a`..latest on `main`, with `57ba818`, `e0b3735`, `e98909a`).
2. What was built:
   - **64 m Spatial Chunking & Draw-Call Merging** (`e98909a`, `tracks/meadow_loop/meadow_loop_scenery.gd`, `shaders/toon.gdshader`):
     - Merged each prop's child meshes into one indexed vertex-colored `ArrayMesh` and split instances into `64 m x 64 m` spatial chunks with `mmi.position = chunk_center` so `visibility_range_end` never hides props near the car.
   - **Shader Warmup & 60 FPS** (`e98909a`, `tracks/meadow_loop/meadow_loop.gd`, `tracks/meadow_loop/meadow_loop.tscn`, `tracks/meadow_loop/meadow_loop_terrain.gd`):
     - Added a 12-frame startup warmup cover before revealing the track so shaders compile without an initial gameplay stall.
     - Reached steady ~60 FPS across all 5 profiled points with all nearby scenery visible.
   - **Clean River Water & Smooth Terrain-Following Banks** (`57ba818`, `e98909a`, `shaders/water.gdshader`, `tracks/meadow_loop/meadow_loop_terrain.gd`):
     - Removed specular glare smears from `shaders/water.gdshader`, keeping deep blue water with thin crisp foam.
     - Replaced the sand ribbon mesh with `Terrain3D` `color_img` blending so sandy river and pond banks follow the terrain smoothly with zero spikes.
   - **Modular Split & Helper Reuse** (`e0b3735`, `e98909a`):
     - Split `meadow_loop.gd` into `meadow_loop_road.gd`, `meadow_loop_river.gd`, `meadow_loop_terrain.gd`, `meadow_loop_scenery.gd`, and `meadow_loop.gd`.
     - Removed dead code and reused `ToonShaderHelper.make_toon_material()` / `make_vertex_color_toon_material()`.
   - **Tests** (`tests/run_tests.gd`):
     - Added spatial chunking bounds and near-car visibility tests across prop groups.
3. Commands run and their real output:
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     MEADOW LOOP BUGGY LAP TIME: 71.25 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=7.78s main=10.32s saved=2.53s
     SUMMARY: 502 tests run, 0 failures
     ```
     (exited 0)
   - 5-point Vulkan FPS profile (`godot --path . -- --profile-fps`) with all nearby scenery visible:
     - `PROFILE_FPS Start: 59`
     - `PROFILE_FPS NorthRidge: 60`
     - `PROFILE_FPS Jump: 60`
     - `PROFILE_FPS Shortcut: 59`
     - `PROFILE_FPS Village: 60`
   - In-game Vulkan HUD (`screenshots/track_driving.png` at `114 km/h`, `2.0s`): `FPS: 59`.
   - In-game Vulkan screenshots captured and visually inspected: `screenshots/track_driving.png`, `screenshots/track_start.png`, `screenshots/track_river.png` (untracked per `.gitignore`).
4. Known problems:
   - `Start` (`59` FPS) and `Shortcut` (`59` FPS) occasionally dip 1 frame below `60` on integrated Intel UHD Graphics.
