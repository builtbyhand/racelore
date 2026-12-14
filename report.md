# Phase 2 Report

1. Phase and latest commit hash:
   - Phase 2: cars — visual review pass 1 (shaders, code fixes, Loaf & Sardine complete on `main`, following `b2423e4`).
2. What was built:
   - Shaders & lighting (`shaders/toon.gdshader`, `shaders/outline.gdshader`, `tracks/test_area/test_area.tscn`): replaced muddy olive shadow falloff with warm saturated toon shadow tinting; reduced outline width to `0.011` and applied `smooth(55)` normals to eliminate jagged/doubled outlines.
   - Code fixes (`cars/car.gd`, `cars/car_tuning.gd`, `cars/*/*_tuning.tres`):
     - Duplicated `CollisionShape3D.shape` per `Car` instance so two cars in one scene do not share a `BoxShape3D`.
     - Added per-car `drift_glow_offset` in `CarTuning` and applied it in `Car._apply_tuning_and_model()`.
     - Added `fender_fl/fr/rl/rr` suspension-following support (moves vertically with wheel travel without spinning or steering).
   - **Loaf** (`cars/loaf/loaf.sculta`, `cars/loaf/loaf.glb`, `cars/loaf/loaf_tuning.tres`): redesigned with domed split toasted-crust crown, scored slashes, toaster pop-up lever/dial/chrome rails, side butter-pat panels & seams, rounded treaded tires, 6-rivet cream steelie hubs, and 5 cm hugging fenders without stick struts.
   - **Sardine** (`cars/sardine/sardine.sculta`, `cars/sardine/sardine.glb`, `cars/sardine/sardine_tuning.tres`): redesigned with side fish silhouette, big cartoon fish eyes, 3 gill louvers, smiling mouth with lip rim, one solid forked tail fin, open-wheel stance, rounded treaded tires, and 3-spoke turbine hubs.
   - Tests (`tests/run_tests.gd`): added `_test_two_cars_unique_collision` (two different cars in one scene) and updated fender checks to support both fendered and open-wheel cars.
3. Commands run and their real output:
   - `godot --headless --import --quit`: exited 0, no errors or warnings.
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     SUMMARY: 252 tests run, 0 failures
     ```
     (exited 0)
   - In-game Vulkan screenshots captured for Loaf & Sardine (`screenshots/review_loaf_side.png`, `screenshots/review_loaf_iso.png`, `screenshots/review_sardine_side.png`, `screenshots/review_sardine_iso.png`, untracked per `.gitignore`).
4. Known problems:
   - Buggy, Teapot, Comet, and Beetle are still on their pre-review models and await approval of Loaf & Sardine before being redone.
