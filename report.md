# Phase 3 Report

1. Phase and latest commit hash:
   - Phase 3: drivers complete (`ec22e14` on `main`, with `13de237`..`ec22e14`).
2. What was built:
   - **Shared toon shader & driver profile refactor** (`13de237`, `shaders/toon_shader_helper.gd`, `drivers/driver_profile.gd`, `drivers/driver.gd`, `cars/car.gd`, `tracks/test_area/test_area.gd`):
     - Moved toon + outline shader override logic into `ToonShaderHelper.apply_toon_shaders()`.
     - Created `DriverProfile` resource with per-driver `model_scene`, `display_name`, pivot coordinates, and `seat_offset_adjust`; removed all Nib-specific logic from `Driver`.
     - Relaxed Nib's eyebrows and added a confident smirk; raised driver seating in `loaf_tuning.tres`, `teapot_tuning.tres`, and `beetle_tuning.tres` so shoulders and hands show clearly.
     - Added `D` key and `--driver=<id|idx>` to `TestArea` to cycle through all six drivers.
   - **Brom** (`bab375d`, `drivers/brom/brom.sculta`, `drivers/brom/brom.glb`, `drivers/brom/brom_profile.tres`): larger burly yak mechanic with wide curved ivory horns, brass nose ring, cyan forehead goggles, red bandana, denim overalls, and silver wrench.
   - **Pip** (`2f1fb40`, `drivers/pip/pip.sculta`, `drivers/pip/pip.glb`, `drivers/pip/pip_profile.tres`): smaller squat frog chemist with top-mounted bulging eyes, brass spectacles, white lab coat, cream-yellow belly, and glowing purple flask.
   - **Zuzu** (`b875c52`, `drivers/zuzu/zuzu.sculta`, `drivers/zuzu/zuzu.glb`, `drivers/zuzu/zuzu_profile.tres`): moth astronomer with feathered antennae, glowing amber compound eyes, cream neck fluff, indigo cloak with gold star pin, brass spyglass, and folded lavender wings.
   - **Rook** (`ba9f655`, `drivers/rook/rook.sculta`, `drivers/rook/rook.glb`, `drivers/rook/rook_profile.tres`): crow thief with sharp curved beak, swept crest feathers, plum bandit mask, crimson collar/scarf, tail feathers, and loot sack with gold coin.
   - **Tansy** (`d16e357`, `drivers/tansy/tansy.sculta`, `drivers/tansy/tansy.glb`, `drivers/tansy/tansy_profile.tres`): hedgehog medic with radiating chestnut quill crown, warm tan snout, white medic cap with red cross emblem, mint scrubs, and first-aid kit.
   - **Tests** (`ec22e14`, `tests/run_tests.gd`): tested all 6 drivers across all 6 cars (36 driver-car combinations) plus steering, cheer, and hit animations.
3. Commands run and their real output:
   - `godot --headless --import --quit`: exited 0.
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     SUMMARY: 444 tests run, 0 failures
     ```
     (exited 0)
   - In-game Vulkan screenshots captured and visually inspected: `screenshots/nib_front.png`, and `screenshots/{brom,pip,zuzu,rook,tansy}_{front,buggy,loaf}.png` (untracked per `.gitignore`).
4. Known problems:
   - None.
