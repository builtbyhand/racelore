# Phase 7 Report

1. Phase and latest commit hash:
   - Phase 7 effects rework complete (`926009e` on `main`, with `3476ae3`, `c1c923b`, `2b13958`, `231a133`, `1e3b847`, `926009e`).
2. What was built:
   - **Effekseer Shader Fix** (`3476ae3`, `effects/effect_pool.gd`):
     - Dropped `ef_barrior01.efkefc` / `mt_barrior01.efkmat` (`isFrontFace` unsupported in Godot 4.7) and replaced shield pop with `Light.efkefc`, eliminating all shader compile errors.
   - **Procedural Soft Cartoon Textures & Continuous Skid Ribbons** (`c1c923b`, `effects/fx_textures.gd`, `effects/effect_pool.gd`):
     - Generated procedural `ImageTexture`s (`get_smoke_puff` radial-gradient + FastNoiseLite + top-lit shading, `get_spark_streak` with white core, `get_flame_puff`, `get_shockwave_ring`, `get_clump`, `get_skid_ribbon`).
     - Replaced dashed skid quads with one continuous surface-aware `ImmediateMesh` ribbon per tire (`add_skid_ribbon_point`, `break_skid_ribbon` on grass) and added pooled boost ignition shockwaves (`play_shockwave`).
   - **Reworked Car FX** (`2b13958`, `effects/car_fx.gd`):
     - Soft rotating, growing, thinning, fading billboard tire smoke tinted by surface (heavy during drift, lighter during braking/wheelspin).
     - Additive stretched drift spark streaks with white-hot core, gravity, thickening by boost level (blue/orange/purple), plus level-upgrade flash (`SparkLevelFlash`).
     - Layered boost flame cones (`BoostFlameOuter` + white-hot `BoostFlameCore`) with flicker, ignition shockwave, and exhaust backfire pop on boost end.
     - Textured off-road/landing clumps with gravity and distance-based LOD (`lod_ratio` beyond `38 m`, skip beyond `78 m`).
   - **Camera, HUD, Car & Driver Polish** (`231a133`, `1e3b847`, `cars/chase_camera.gd`, `race/race_hud.gd`, `cars/car.gd`, `drivers/driver.gd`, `tracks/meadow_loop/meadow_loop.gd`):
     - Added short boost FOV kick (`add_fov_kick`), smooth multi-step edge boost vignette, and edge-only speed lines.
     - Added wheel wobble (`cars/car.gd`) and secondary motion on ears/scarves/antennae/tails (`drivers/driver.gd`).
     - Kept debug FPS/controls overlay strictly behind `--show-fps` / `--debug-hud`.
3. Commands run and their real output:
   - `godot --path . -- --phase7-shots`:
     - `FPS_START: 55`
     - `FPS_DRIFT: 53`
     - `FPS_PACK_BOOST: 60` (all 8 cars boosting together in-frame)
     - Captured and inspected: `screenshots/fx_drift_smoke.png`, `screenshots/fx_drift_sparks.png`, `screenshots/fx_drift_rear.png`, `screenshots/fx_boost.png`, `screenshots/fx_skidmarks.png`, `screenshots/fx_offroad.png`, `screenshots/fx_landing.png`, `screenshots/fx_pack_boost.png`.
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     MEADOW LOOP BUGGY LAP TIME: 71.32 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=8.08s main=10.32s saved=2.23s
     AI_RACE 1: Brom (Teapot / Brom) 191.93s
     AI_RACE 2: Hopper (Comet / Pip) 210.00s
     AI_RACE 3: Rook (Comet / Rook) 214.92s
     AI_RACE 4: Zuzu (Beetle / Zuzu) 228.10s
     AI_RACE 5: Tansy (Loaf / Tansy) 236.97s
     AI_RACE 6: Nib (Buggy / Nib) 239.08s
     AI_RACE 7: Zephyr (Buggy / Zuzu) 240.93s
     AI_RACE 8: Pip (Sardine / Pip) 241.15s
     SUMMARY: 606 tests run, 0 failures
     ```
     (exited 0)
4. Known problems:
   - On integrated Intel UHD Graphics (`TGL GT2`), `FPS_START: 55` and `FPS_DRIFT: 53` were recorded during the early capture sequence while `FPS_PACK_BOOST: 60` reached `60 FPS` after steady-state warmup.
   - `ef_barrior01.efkefc` was dropped from `effects/effekseer/` because `mt_barrior01.efkmat` uses `isFrontFace` which fails shader compilation in Godot 4.7; `Light.efkefc` is used for shield pop instead.
