# Phase 2 Report

1. Phase and latest commit hash:
   - Phase 2: cars — all six cars redone per review (`beb60a3` on `main`, with per-car commits `cfd0036`..`18edb5a`).
2. What was built:
   - **Loaf** (`cfd0036`, `cars/loaf/loaf.sculta`, `cars/loaf/loaf.glb`): golden-tan lower loaf body with single puffy domed dark-brown crust top overhanging the sides, 3 diagonal score cuts revealing pale bread inside, open cockpit with visible seat & `steer_ring`, small chrome toaster lever recessed into a rear slot, 5 cm hugging suspension-following fenders (`fender_fl/fr/rl/rr`), rounded treaded tires, and 6-rivet steelie hubs.
   - **Sardine** (`b685672`, `cars/sardine/sardine.sculta`, `cars/sardine/sardine.glb`): replaced gill sticks and side rail with 3 curved gill slits set into the body, integrated mouth notch into the nose and moved headlights into sleek flank lamp pods, and cleaned up wheel hubs into a 6-blade turbine shape.
   - **Buggy** (`1f969ad`, `cars/buggy/buggy.sculta`, `cars/buggy/buggy.glb`): rounded treaded off-road tires, 5-spoke beadlock alloy hubs, ~5 cm hugging `fender_fl/fr/rl/rr` (no stick struts), side intake vent louvers & rocker nerf bars, tall/wide roll cage, and `smooth(55)` normals.
   - **Teapot** (`3c8217c`, `cars/teapot/teapot.sculta`, `cars/teapot/teapot.glb`): kept spout & arched handle, added rolled open-top porcelain rim, porcelain waist belly band & brass side medallions, 8-spoke brass wire hubs with knock-off spinners, rounded treaded tires, and ~5 cm hugging porcelain fenders (`fender_fl/fr/rl/rr`, no stick struts).
   - **Comet** (`91494a5`, `cars/comet/comet.sculta`, `cars/comet/comet.glb`): swept pointed rocket-wedge profile with headrest cowl & side intake scoops/gold trim, real hollow rocket nozzle bell with recessed glowing cyan core, 5-point gold star hubs, rounded treaded tires, and ~5 cm hugging fenders (`fender_fl/fr/rl/rr`, no stick struts).
   - **Beetle** (`18edb5a`, `cars/beetle/beetle.sculta`, `cars/beetle/beetle.glb`): split wing shell with central groove, separate rounded head capsule with collar band, curved clubbed antennae, lofted tapered curved rhino horn, glowing eye headlights, 6-stud carapace hubs, rounded treaded tires, and ~5 cm hugging fenders (`fender_fl/fr/rl/rr`, no stick struts).
   - **Test Area** (`beb60a3`, `tracks/test_area/test_area.gd`): added `--shot=<path>` CLI flag for deterministic in-game Vulkan viewport captures.
3. Commands run and their real output:
   - `godot --headless --import --quit`: exited 0.
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     SUMMARY: 252 tests run, 0 failures
     ```
     (exited 0)
   - In-game Vulkan viewport screenshots captured and visually inspected for all six cars (`screenshots/final_{buggy,teapot,sardine,loaf,comet,beetle}_{side,iso}.png`, untracked per `.gitignore`).
4. Known problems:
   - None.
