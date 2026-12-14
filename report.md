# Phase 2 Report

1. Phase and latest commit hash:
   - Phase 2: cars (on `main`, following `c09bd39`).
2. What was built:
   - Toon & outline shaders: `shaders/toon.gdshader` (stepped cel diffuse + rim light + emission) and `shaders/outline.gdshader` (inverted-hull outline), applied per imported surface material in `cars/car.gd`.
   - Six Sculta car models (`.sculta` + `--strict --critique --scene` `.glb`) with shaped lofted/revolved bodies, open cockpits, seats, pivoting steering wheels (`steer_ring`), curved fenders, suspension arms, chunky tires with 5-lug hubs, bumpers, headlights, tail lights, and exhausts (4+ colors each):
     - `cars/buggy/` (`buggy.sculta`, `buggy.glb`, `buggy_tuning.tres`): balanced + landing jump boost.
     - `cars/teapot/` (`teapot.sculta`, `teapot.glb`, `teapot_tuning.tres`): slow start, high top speed + straight-line steam jet boost.
     - `cars/sardine/` (`sardine.sculta`, `sardine.glb`, `sardine_tuning.tres`): very light, sharp turning.
     - `cars/loaf/` (`loaf.sculta`, `loaf.glb`, `loaf_tuning.tres`): heavy, planted.
     - `cars/comet/` (`comet.sculta`, `comet.glb`, `comet_tuning.tres`): fast, slippery + faster drift charge.
     - `cars/beetle/` (`beetle.sculta`, `beetle.glb`, `beetle_tuning.tres`): strong acceleration + higher hop.
   - Car visual animations (`cars/car.gd`): wheel spin & front steering, steering wheel rotation, body roll/pitch lean, and volume-preserving landing squash.
   - Rebuild & switching: `tools/build_models.sh` rebuilds all `.sculta` -> `.glb`; `tracks/test_area/test_area.gd` switches cars via `1`-`6`, `Tab`, or `-- --car=<id_or_index>`.
   - Tests (`tests/run_tests.gd`): added `_test_all_cars_load_and_drive` (all 6 models, wheel/steering-wheel binding, forward drive, body lean) and `_test_car_quirks` (landing squash, Buggy landing boost, Teapot steam jet, Comet drift charge rate).
3. Commands run and their real output:
   - `./tools/build_models.sh`: rebuilt all 6 `.glb` models with `sculta eval --strict --critique --scene`, exited 0.
   - `godot --headless --import --quit`: exited 0, all 6 `.glb` scenes imported cleanly.
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     SUMMARY: 92 tests run, 0 failures
     ```
     (exited 0)
   - Real-window Vulkan Forward+ screenshots captured for all 6 cars (`screenshots/ingame_01_buggy.png` .. `screenshots/ingame_06_beetle.png`) plus 4-view Sculta studio previews in `tools/previews/<car>_{front,side,rear,iso}.png` (untracked per `.gitignore`).
4. Known problems:
   - Car quirks that require rival cars, off-road terrain, or track hazards (Sardine contact, Loaf off-road, Beetle hazard hop) are deferred to Phases 4-6 per the build guide.
   - Drivers are not seated in the cockpits yet (Phase 3).
