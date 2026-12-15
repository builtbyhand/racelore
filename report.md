# Phase 5 Report

1. Phase and latest commit hash:
   - Phase 5 review fixes complete (`a07b4bb` on `main`, with `15634bc`, `12ed67d`, `8e6714b`, `bc32a8e`, `a07b4bb`).
2. What was built:
   - **Data & Config Architecture** (`15634bc`, `12ed67d`, `race/race_config.gd`, `race/default_race_config.tres`, `race/racer_state.gd`, `race/track_race_data.gd`, `tracks/meadow_loop/meadow_loop_road.gd`, `tracks/meadow_loop/meadow_loop.gd`):
     - Moved race tuning constants (`42.0 m` lookahead, `18.0 m` shortcut blend, rubber-band thresholds, stuck recovery, wrong-way thresholds, grid spacing) into `RaceConfig` / `default_race_config.tres`.
     - Replaced racer dictionaries with `RacerState`.
     - Added `TrackRaceData` provided by the track (`get_track_race_data()` / `get_race_data()`), removing track-specific x/z start-line special cases from `race_manager.gd`.
   - **Race Manager Fixes** (`8e6714b`, `race/race_manager.gd`):
     - `restart_race()` restores `use_player_input = true` on the player car, resets post-finish cruise AI, and restarts cleanly.
     - Standings project each car onto the nearest road sample (with shortcut progress mapping) and break ties using `grid_slot`, so the player at the back shows `8th / 8` on the grid.
     - After finishing, the player car switches to cruise AI so it drives on past the finish line instead of blocking rivals.
     - Results panel displays finish times, updates live as remaining racers finish, and exposes a working `Restart Race` button.
   - **Tests & Screenshot Helper** (`bc32a8e`, `a07b4bb`, `tracks/meadow_loop/meadow_loop.gd`, `tests/run_tests.gd`):
     - Added `_test_phase5_restart_and_standings()` and `_test_phase5_player_mode_full_race()` verifying `8th / 8` grid standings, road-projected ordering, `restart_race()` restoring player driving input, and a full 3-lap scripted player race where all 8 racers finish without getting blocked at the line.
     - Updated `--race-shot=results` to place all 8 racers on Lap 3 right behind the finish line and run 90 physics frames at `time_scale = 1.0` so `screenshots/race_results.png` captures real finish times and post-finish player driving.
3. Commands run and their real output:
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     MEADOW LOOP BUGGY LAP TIME: 71.25 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=7.78s main=10.32s saved=2.53s
     AI_RACE_PROGRESS t=30s finished=0/8
     AI_RACE_PROGRESS t=60s finished=0/8
     AI_RACE_PROGRESS t=90s finished=0/8
     AI_RACE_PROGRESS t=120s finished=0/8
     AI_RACE_PROGRESS t=150s finished=0/8
     AI_RACE_PROGRESS t=180s finished=0/8
     AI_RACE_PROGRESS t=210s finished=3/8
     AI_RACE 1: Brom (Teapot / Brom) 196.60s
     AI_RACE 2: Rook (Comet / Rook) 203.73s
     AI_RACE 3: Hopper (Comet / Pip) 207.32s
     AI_RACE 4: Zephyr (Buggy / Zuzu) 219.02s
     AI_RACE 5: Pip (Sardine / Pip) 221.57s
     AI_RACE 6: Zuzu (Beetle / Zuzu) 221.58s
     AI_RACE 7: Tansy (Loaf / Tansy) 229.78s
     AI_RACE 8: Nib (Buggy / Nib) 234.17s
     SUMMARY: 558 tests run, 0 failures
     ```
     (exited 0)
   - In-game Vulkan screenshots captured and visually inspected:
     - `screenshots/race_grid.png`: HUD shows `8th / 8` at the start grid.
     - `screenshots/race_pack.png`: HUD shows `6th / 8`, `00:11.87`, `118 km/h` in the pack.
     - `screenshots/race_results.png`: `RACE RESULTS` overlay with real finish times (`03:34.57` through `03:35.43`), `Restart Race` button, and player car continuing forward past the finish line (`108 km/h`).
4. Known problems:
   - In `screenshots/race_pack.png`, the scripted straight-throttle capture drives the player Buggy wide onto the grass on the first turn (`6th / 8` at `118 km/h`) because `--race-shot=pack` holds throttle without steering.
   - Initial ~1 s startup/first-frame shader warmup occurs on integrated Intel UHD Graphics before steady `60 FPS`.
   - `--race-shot=results` places cars near the Lap 3 finish line and runs 90 real-physics frames rather than simulating 3 full laps in Vulkan (`_test_phase5_player_mode_full_race` and `_test_phase5_eight_ai_three_lap_race` cover the full 3-lap races headlessly).
