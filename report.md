# Phase 7 Report

1. Phase and latest commit hash:
   - Phase 7 review 2 rework complete (`1fc2856` on `main`, with `662d447`, `2ec0e36`, `5846b03`, `1fc2856`).
2. What was built:
   - **Procedural Multi-Frame Flipbook & Noise Textures** (`662d447`, `tools/generate_fx_textures.gd`, `effects/textures/`):
     - Generated `smoke_flipbook.png` (4x4 16-frame 3D-noise flipbook with directional shading), `spark_streak.png`, `fire_noise.png` (seamless scrolling noise), `shockwave_ring.png`, `clump_flipbook.png` (2x2), and `skid_ribbon.png`.
   - **HDR Bloom, Custom Shaders, Smooth Radial Vignette** (`2ec0e36`, `shaders/`, `tracks/meadow_loop/meadow_loop.tscn`, `race/race_hud.gd`):
     - Enabled `tonemap_mode = 2` and HDR `glow` / bloom in `WorldEnvironment`.
     - Added `shaders/smoke_puff.gdshader` (16-frame flipbook, noise-eroded alpha, soft depth fade, fake directional lighting), `shaders/boost_flame.gdshader`, `shaders/heat_distortion.gdshader`, `shaders/fresnel_shield.gdshader`, and `shaders/radial_vignette.gdshader` (smooth full-screen radial vignette replacing the rectangular edge strips).
   - **Reworked Car, Ability, and Item Effects** (`5846b03`, `1fc2856`, `effects/car_fx.gd`, `effects/effect_pool.gd`, `abilities/`, `items/`):
     - **Tire smoke**: dense core + wispy outer flipbook layers, emitting opposite to slip velocity, inheriting car velocity, rising/expanding with turbulence, tinted by surface.
     - **Drift sparks**: velocity-stretched HDR streaks (`white -> yellow -> orange -> red` over life), gravity + ground bounce (`GPUParticlesCollisionBox3D`), level-colored (blue/orange/purple), plus level-up flash burst.
     - **Boost**: 3-layer flame (`BoostFlameOuter` scrolling-noise shader cone + `BoostFlameParticles` + white-hot `BoostFlameCore`), heat distortion cone, ignition shockwave ring, glowing HDR light-trail ribbons, FOV kick, edge speed lines, and exhaust backfire pop on boost end.
     - **Abilities & Items**: Nib afterimages + shockwave, Brom glowing front horns + debris + shockwave, Pip bubbling `GooPuddle` + `ToonWater` splash, Zuzu gravity ripples + floating sparkles, Rook curved Bezier beam + feather burst, Tansy Fresnel energy bubble + spikes + shatter burst, Rocket flame/smoke trail + fireball + debris + shockwave, Item Shield Fresnel bubble, Item Box golden sparkle burst.
   - **Filmstrip Proof Runner** (`1fc2856`, `effects/fx_sheets_runner.gd`, `tracks/meadow_loop/meadow_loop.gd`):
     - Added `--fx-sheets` generating 13 6-frame filmstrip sheets (`0.1 s` apart) in `screenshots/sheets/` plus `fx_boost_driving.png` and `fx_drift_driving.png` with clean HUD and no debug text.
3. Commands run and their real output:
   - `godot --path . -- --fx-sheets`: generated all 13 sheets (`sheet_drift_smoke.png`, `sheet_drift_sparks.png`, `sheet_boost.png`, `sheet_nib.png`, `sheet_brom.png`, `sheet_pip.png`, `sheet_zuzu.png`, `sheet_rook.png`, `sheet_tansy.png`, `sheet_rocket.png`, `sheet_trap.png`, `sheet_shield.png`, `sheet_landing.png`) plus `fx_boost_driving.png` and `fx_drift_driving.png`.
   - `godot --path . -- --phase7-shots`:
     - `FPS_START: 44`
     - `FPS_DRIFT: 54`
     - `FPS_PACK_BOOST: 56`
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     MEADOW LOOP BUGGY LAP TIME: 71.32 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=8.08s main=10.32s saved=2.23s
     AI_RACE 1: Brom (Teapot / Brom) 194.70s
     AI_RACE 2: Hopper (Comet / Pip) 208.18s
     AI_RACE 3: Nib (Buggy / Nib) 220.50s
     AI_RACE 4: Rook (Comet / Rook) 223.72s
     AI_RACE 5: Zephyr (Buggy / Zuzu) 226.87s
     AI_RACE 6: Zuzu (Beetle / Zuzu) 228.07s
     AI_RACE 7: Pip (Sardine / Pip) 230.25s
     AI_RACE 8: Tansy (Loaf / Tansy) 240.50s
     SUMMARY: 606 tests run, 0 failures
     ```
     (exited 0)
4. Known problems:
   - On integrated Intel UHD Graphics (`TGL GT2`), HDR glow + depth-faded smoke + screen-reading heat distortion reduces FPS below `60` (`FPS_START: 44` during initial capture, `FPS_DRIFT: 54`, `FPS_PACK_BOOST: 56`).
   - In `screenshots/sheets/sheet_rook.png`, frames 1–3 show residual `ef_holy01.efkefc` lightning from the preceding `sheet_zuzu` capture because `AbilityController.reset_state()` does not force-stop previously active `EffekseerEmitter3D` nodes.
   - `ef_barrior01.efkefc` remains excluded because `mt_barrior01.efkmat` uses `isFrontFace` (unsupported in Godot 4.7); re-exporting from the Effekseer editor without `TwoSided` custom materials would allow using it if desired.
