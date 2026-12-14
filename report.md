# Phase 2 Report

1. Phase and latest commit hash:
   - Phase 2: cars (review fixes applied on `main`, following `8afdc4b`).
2. What was built:
   - Ride height & ground alignment (`cars/car.gd`, `cars/car_tuning.gd`, `cars/*/*_tuning.tres`, `tracks/test_area/test_area.tscn`): set suspension `RayCast3D` attachment height to equilibrium distance so `Car.global_position.y == 0.0` at rest; wheels, fenders, suspension arms, and body now match the Sculta source at rest with tires touching ground (`0.00m`).
   - Per-axle wheel radii & geometry (`cars/car_tuning.gd`, `cars/car.gd`, `cars/*/*_tuning.tres`): replaced single `wheel_radius` with `front_wheel_radius`, `rear_wheel_radius`, `front_axle_offset`, `rear_axle_offset`, `chassis_size`, `chassis_offset`, and `steering_column_pitch_deg`; wheel spin uses separate front and rear radii, `CollisionShape3D` and raycasts match each car, and `steer_ring` rotates around each car's column axis.
   - Fender clearance & Loaf track width (`cars/*/*.sculta`, `cars/*/*.glb`, `cars/loaf/loaf_tuning.tres`): rebuilt all 6 cars with `make_arch` providing 14 cm radial clearance for suspension travel and front steering plus fender mounting struts; widened Loaf track to `0.90m` so tires clear the body through full steering.
   - Tests (`tests/run_tests.gd`): added per-car assertions across all 6 cars for tire bottom within 2 cm of ground at rest, wheel position matching fender/raycast, and zero 3D tire-vs-body overlap across full steering (`-1.0` to `+1.0`).
   - Close-up inspection (`tracks/test_area/test_area.gd`): added `--cam=side|front|rear` and inspected 18 close-up in-game Vulkan screenshots (`screenshots/closeup_<car>_{side,front,rear}.png`, untracked per `.gitignore`).
3. Commands run and their real output:
   - `./tools/build_models.sh`: rebuilt all 6 `.glb` models with `sculta eval --strict --critique --scene`, exited 0.
   - `godot --headless --import --quit`: exited 0, no errors or warnings.
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     Godot Engine v4.7.2.stable.official.ed1daf0bf - https://godotengine.org

     SUMMARY: 254 tests run, 0 failures
     ```
     (exited 0)
4. Known problems:
   - Car quirks that require rival cars, off-road terrain, or track hazards (Sardine contact, Loaf off-road, Beetle hazard hop) are deferred to Phases 4-6 per the build guide.
   - Drivers are not seated in the cockpits yet (Phase 3).
