# Phase 6 Report

1. Phase and latest commit hash:
   - Phase 6: abilities and pickups complete (`9e65012` on `main`, with `30da853`, `1255748`, `664f30d`, `38e31ab`, `2a969ba`, `435aae0`, `ff53501`, `9e65012`).
2. What was built:
   - **Small Fixes** (`30da853`, `cars/car.gd`, `cars/car_tuning.gd`, `race/race_manager.gd`):
     - Added surface classification (`ROAD`, `DIRT`, `GRASS`, `SAND`) and real off-road slowdown in `Car`.
     - Froze the HUD race timer on `pr.finish_time` when the player finishes.
   - **Driver Abilities** (`1255748`, `abilities/`):
     - Stored ability parameters in `AbilityData` resources linked from `DriverProfile`, with runtime logic in `AbilityController` (`abilities/ability_controller.gd`), `GooPuddle` (`abilities/goo_puddle.gd`), and procedural synth audio in `AbilitySfx` (`abilities/ability_sfx.gd`).
   - **Car Quirks** (`1255748`, `cars/`):
     - Added remaining quirks (`Loaf` off-road immunity, `Sardine` contact speed retention, `Beetle` auto-hop over hazards) alongside `Buggy` landing boost, `Teapot` steam jet, and `Comet` faster drift charge.
   - **Pickups, HUD, and AI Usage** (`664f30d`, `38e31ab`, `2a969ba`, `ff53501`, `items/`, `race/`):
     - Added `ItemBox` rows on Meadow Loop, `ItemOddsTable` position-weighted odds (`rocket`, `shield`, `boost_can`, `trap`), `ItemController`, `ItemRocket`, and `ItemTrap`.
     - Added `[Q]` ability cooldown + `[E]` held-item HUD panel in `race/race_hud.gd` (no WASD conflicts) and sensible AI ability/item usage in `race/ai_driver.gd` with a `5.0 s` start-grid grace cooldown.
   - **Tests & Screenshots** (`435aae0`, `9e65012`, `tests/run_tests.gd`, `tracks/meadow_loop/meadow_loop.gd`):
     - Added `_test_phase6_abilities_quirks_items()` covering every ability, quirk, item, position-weighted odds, off-road slowdown, and effect timeouts.

### Abilities and Quirks Code Map

| Type | Name | Effect / Cooldown | Resource / Tuning | Logic Location |
|---|---|---|---|---|
| Driver Ability | Nib — Slipstream Dash | Burst dash, stronger behind rival (`14 s`) | `abilities/nib_slipstream_dash.tres` | `abilities/ability_controller.gd` (`_activate_nib_dash`) |
| Driver Ability | Brom — Bulldoze | `4 s` unstoppable, knocks rivals aside (`20 s`) | `abilities/brom_bulldoze.tres` | `abilities/ability_controller.gd` (`_activate_brom_bulldoze`, `_apply_bulldoze_push`) |
| Driver Ability | Pip — Goo Drop | Drops timed slick puddle behind (`12 s`) | `abilities/pip_goo_drop.tres` | `abilities/ability_controller.gd` (`_activate_pip_goo`), `abilities/goo_puddle.gd` |
| Driver Ability | Zuzu — Low Gravity | Nearby rivals float & lose steering (`22 s`) | `abilities/zuzu_low_gravity.tres` | `abilities/ability_controller.gd` (`_activate_zuzu_gravity`), `cars/car.gd` (`apply_low_gravity`) |
| Driver Ability | Rook — Snatch | Steals held item from rival ahead (`16 s`) | `abilities/rook_snatch.tres` | `abilities/ability_controller.gd` (`_activate_rook_snatch`) |
| Driver Ability | Tansy — Spike Shield | Blocks 1 hit & spins attacker (`18 s`) | `abilities/tansy_spike_shield.tres` | `abilities/ability_controller.gd` (`_activate_tansy_shield`, `try_block_hit`) |
| Car Quirk | Buggy | Lands jumps with a small boost | `cars/buggy/buggy_tuning.tres` | `cars/car.gd` (`_handle_landing`) |
| Car Quirk | Teapot | Steam jet builds up on long straights | `cars/teapot/teapot_tuning.tres` | `cars/car.gd` (`_update_steam_quirk`) |
| Car Quirk | Sardine | Reduced speed loss on car contact | `cars/sardine/sardine_tuning.tres` | `cars/car.gd` (`_on_body_entered`) |
| Car Quirk | Loaf | Ignores off-road slowdown | `cars/loaf/loaf_tuning.tres` | `cars/car.gd` (`_apply_drive_and_grip`) |
| Car Quirk | Comet | Faster drift charge (`1.4x`) | `cars/comet/comet_tuning.tres` | `cars/car.gd` (`_update_drift`) |
| Car Quirk | Beetle | Auto-hops over nearby hazards | `cars/beetle/beetle_tuning.tres` | `cars/car.gd` (`_check_auto_hop_hazards`) |

3. Commands run and their real output:
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     MEADOW LOOP BUGGY LAP TIME: 71.32 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=8.08s main=10.32s saved=2.23s
     AI_RACE_PROGRESS t=30s finished=0/8
     AI_RACE_PROGRESS t=60s finished=0/8
     AI_RACE_PROGRESS t=90s finished=0/8
     AI_RACE_PROGRESS t=120s finished=0/8
     AI_RACE_PROGRESS t=150s finished=0/8
     AI_RACE_PROGRESS t=180s finished=0/8
     AI_RACE_PROGRESS t=210s finished=1/8
     AI_RACE_PROGRESS t=240s finished=5/8
     AI_RACE_PROGRESS t=270s finished=7/8
     AI_RACE 1: Brom (Teapot / Brom) 196.07s
     AI_RACE 2: Hopper (Comet / Pip) 210.48s
     AI_RACE 3: Rook (Comet / Rook) 216.87s
     AI_RACE 4: Nib (Buggy / Nib) 226.28s
     AI_RACE 5: Pip (Sardine / Pip) 235.12s
     AI_RACE 6: Tansy (Loaf / Tansy) 240.52s
     AI_RACE 7: Zuzu (Beetle / Zuzu) 242.78s
     AI_RACE 8: Zephyr (Buggy / Zuzu) 298.50s
     SUMMARY: 585 tests run, 0 failures
     ```
     (exited 0)
   - In-game Vulkan screenshots captured and visually inspected:
     - `screenshots/ability_nib.png`, `screenshots/ability_brom.png`, `screenshots/ability_pip.png`, `screenshots/ability_zuzu.png`, `screenshots/ability_rook.png`, `screenshots/ability_tansy.png`, `screenshots/item_rocket.png`, `screenshots/item_trap.png`, `screenshots/hud_items.png`.
4. Known problems:
   - In `tests/run_tests.gd`, the isolated `--only=phase6` run logs `WARNING: 8 ObjectDB instances were leaked at exit` when quitting early after spawning temporary `Car` / `AudioStreamPlayer3D` nodes.
   - `8-car` Vulkan FPS was not separately re-profiled after adding `ItemBox` pickups and ability rings (Phase 5 8-car pack was `60.0 FPS`; Phase 6 ability/item visuals are simple single meshes/rings).
   - Ability and item visual/audio effects are intentionally simple placeholder rings, cones, and synth tones pending Phase 7/8 polish.
