# Phase 7 Report

1. Phase and latest commit hash:
   - Phase 6 fixes (`9c50dd7`, `0083e7d`, `c1519ed`, `da25b79`) and Phase 7 effects (`6e91d32`, `2c3a54c`, `46214dd`, `3e6e1f2`, `98d2bf7`, `0c893d3`) complete on `main`.
2. What was built:
   - **Phase 6 Review Fixes**:
     - `9c50dd7`: Tightened AI off-road recovery (`best_d2 > 360.0`) and prevented `Pip`/`Zuzu` from firing hazards/Low Gravity in `on_jump_zone`, bringing all 8 AI 3-lap times into a tight pack and asserting `ft <= 1.3 * median`.
     - `0083e7d`: Restricted Rook's `Snatch` to rivals ahead and within `45.0 m` (removed track-wide fallback).
     - `c1519ed`: Resized `ItemBox`es (`1.15 m` visual, `1.85 m` pickup box) with spinning `"?"` `Label3D`, full-width 4-box rows (`[-5.2, -1.75, 1.75, 5.2]`), and high-speed (`36 m/s`) pickup test.
     - `da25b79`: Updated `--profile-fps` to run all 8 cars with abilities and item boxes active.
   - **Phase 7 Effects**:
     - `6e91d32`: Installed **EffekseerForGodot4 1.80.5.1** (`addons/effekseer/`) and official MIT-licensed demo effects (`effects/effekseer/`), credited in `CREDITS.md`.
     - `2c3a54c`, `0c893d3`: Built `EffectPool` (`effects/effect_pool.gd`) pooling `EffekseerEmitter3D` instances, `GPUParticles3D` landing dust, and a `180`-quad `MultiMeshInstance3D` skid-mark ring buffer; built `CarFx` (`effects/car_fx.gd`) with opaque chunky cartoon `GPUParticles3D` for slipping-only tire smoke, level-colored drift sparks (blue/orange/purple), exhaust, boost flames, surface-colored off-road dust/grass/sand spray, and Teapot steam.
     - `46214dd`: Wired Effekseer bursts for all 6 abilities, rocket explosions, trap hits, shield pops, and item box pickups; added `shake_enabled` camera shake (`cars/chase_camera.gd`) and hit flash + radial speed lines (`race/race_hud.gd`).
     - `3e6e1f2`, `98d2bf7`: Added `_test_phase7_effects_and_pooling()` and `--phase7-shots` capture mode.
3. Commands run and their real output:
   - `godot --path . -- --profile-fps` (8 cars, abilities, and item boxes):
     - `PROFILE_FPS Start: 60`
     - `PROFILE_FPS NorthRidge: 59`
     - `PROFILE_FPS Jump: 60`
     - `PROFILE_FPS Shortcut: 60`
     - `PROFILE_FPS Village: 59`
   - `godot --path . -- --phase7-shots`:
     - `PACK_BOOST_FPS: 56` (all 8 cars boosting simultaneously in-frame on Intel UHD Graphics TGL GT2).
     - Captured and inspected: `screenshots/fx_drift_smoke.png`, `screenshots/fx_drift_sparks.png`, `screenshots/fx_boost.png`, `screenshots/fx_offroad.png`, `screenshots/fx_landing.png`, `screenshots/fx_teapot_steam.png`, `screenshots/fx_rocket_hit.png`, `screenshots/fx_goo.png`, `screenshots/fx_bulldoze.png`, `screenshots/fx_pack_boost.png`.
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     MEADOW LOOP BUGGY LAP TIME: 71.32 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=8.08s main=10.32s saved=2.23s
     AI_RACE 1: Brom (Teapot / Brom) 194.03s
     AI_RACE 2: Hopper (Comet / Pip) 207.90s
     AI_RACE 3: Rook (Comet / Rook) 214.57s
     AI_RACE 4: Nib (Buggy / Nib) 217.43s
     AI_RACE 5: Zephyr (Buggy / Zuzu) 230.38s
     AI_RACE 6: Pip (Sardine / Pip) 232.67s
     AI_RACE 7: Zuzu (Beetle / Zuzu) 243.62s
     AI_RACE 8: Tansy (Loaf / Tansy) 246.42s
     SUMMARY: 606 tests run, 0 failures
     ```
     (exited 0)
4. Known problems:
   - `PACK_BOOST_FPS: 56` when all 8 cars boost together in-frame on integrated Intel UHD Graphics (below `60` by 4 FPS).
   - EffekseerForGodot4 `1.80.5.1` logs `SHADER ERROR: Unknown identifier in expression: 'isFrontFace'` on Godot 4.7 for custom `.efkmat` materials (`ef_holy01.efkefc` / `ef_lightning01.efkefc` double-sided node); needs re-exporting from the Effekseer editor without `TwoSided` custom material or upgrading `EffekseerForGodot4` if a 4.7 shader fix is desired.
