# Phase 5 Report

1. Phase and latest commit hash:
   - Phase 5: race and opponents complete (`9160977` on `main`, with `05a80f9`, `cba07a6`, `57974fc`, `a9a6b00`, `985b64d`, `cac59e0`, `e993249`, `9160977`).
2. What was built:
   - **Phase 4 fixes** (`05a80f9`, `cba07a6`, `cac59e0`, `tracks/meadow_loop/meadow_loop_scenery.gd`):
     - Converted instanced prop vertex colors from sRGB to linear (`srgb_to_linear()`) so props match their Sculta colors.
     - Raised tree visibility ranges to `440.0 m` (`128 m` chunks for trees, `64 m` chunks for near-road props) to prevent pop-in while holding `60 FPS`.
   - **AI Driver** (`57974fc`, `e993249`, `race/ai_driver.gd`):
     - Built `AiDriver` controlling `Car` via the exact same `set_controls()` API as the player: varied racing lanes, overtaking avoidance, corner drifting, reliable center-lane jump approaches, probabilistic SE shortcut usage, mild rubber banding, stuck reverse recovery, and off-road respawn.
   - **Race Manager & Clean HUD** (`a9a6b00`, `985b64d`, `e993249`, `race/race_manager.gd`, `race/race_hud.gd`, `tracks/meadow_loop/meadow_loop.gd`):
     - Spawned 8 racers (player + 7 AI) with distinct car/driver mixes on a 2x4 staggered start grid.
     - Implemented 3-2-1 countdown with start boost, 3 laps, 7 ordered non-skippable checkpoints, live standings, wrong-way warning, respawn, finish results screen with `Restart Race`, and a clean HUD with debug text hidden during normal play.
   - **Tests** (`9160977`, `tests/run_tests.gd`):
     - Added `_test_phase5_eight_ai_three_lap_race()` verifying checkpoint-skip prevention and that all 8 AI racers finish 3 laps cleanly without getting stuck.
3. Commands run and their real output:
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     MEADOW LOOP BUGGY LAP TIME: 71.25 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=7.78s main=10.32s saved=2.53s
     AI_RACE 1: Zuzu (Beetle / Zuzu) 222.00s
     AI_RACE 2: Brom (Teapot / Brom) 224.30s
     AI_RACE 3: Hopper (Comet / Pip) 227.92s
     AI_RACE 4: Rook (Comet / Rook) 229.27s
     AI_RACE 5: Pip (Sardine / Pip) 235.92s
     AI_RACE 6: Tansy (Loaf / Tansy) 242.77s
     AI_RACE 7: Nib (Buggy / Nib) 249.67s
     AI_RACE 8: Zephyr (Buggy / Zuzu) 259.33s
     SUMMARY: 529 tests run, 0 failures
     ```
     (exited 0)
   - In-game Vulkan 8-car pack (`--race-shot=pack`): `FPS=60.0` at frame 89 (`DC=1529`, `PRIM=452848`).
   - In-game Vulkan screenshots captured and visually inspected: `screenshots/race_grid.png`, `screenshots/race_countdown.png`, `screenshots/race_pack.png`, `screenshots/race_results.png`, `screenshots/track_start.png` (untracked per `.gitignore`).
4. Known problems:
   - None.
