# Racelore

Racelore is a 3D arcade kart racer built with Godot 4.7 (Forward Mobile renderer) targeting Android phones, tablets, and Android TV first, and Windows desktop second.

## Running the Game

```bash
godot --path .
```

To run the automated test suite or release verification:

```bash
godot --headless --path . --script tests/run_tests.gd
godot --headless --path . --script tools/check_release.gd
```

## Controls

- **Touch (Phones & Tablets)**: Virtual stick or tilt steering, Drift, Ability, and Item buttons (scale and swap sides in Settings; auto-accelerate enabled by default on Android).
- **Controller / Android TV Remote**: Left Stick or D-pad to steer and navigate menus, A / RT accelerate, B / X / LB / RB drift, Y ability, X / B item, Start / Back pause.
- **Keyboard**: `W`/`Up` accelerate, `S`/`Down` brake/reverse, `A`/`D` or `Left`/`Right` steer, `Space` drift, `Q` ability, `E` item, `Esc`/`P` pause.

## Building for Android and Windows

### Prerequisites

1. Install **Godot 4.7.2** export templates to `~/.local/share/godot/export_templates/4.7.2.stable/` (via Godot Editor: `Editor -> Manage Export Templates`).
2. For Android: install **Java 17** (`openjdk-17-jdk`) and **Android SDK** (`platform-tools`, `build-tools`, `platforms;android-34`, `ndk`), and set `export/android/java_sdk_path` and `export/android/android_sdk_path` in Godot Editor Settings.
3. Keep release keystores (`*.keystore`, `*.jks`) and `export_credentials.cfg` outside git (already listed in `.gitignore`).

### Build Commands

```bash
# Android debug APK and release AAB (arm64-v8a)
./tools/build_android.sh

# Windows x86_64 release build
./tools/build_windows.sh
```

Note: `icon.png` is a plain neutral placeholder icon. Replace `icon.png` before store submission.

## Quality Presets

Four presets in `quality/` (`Low`, `Medium`, `High`, `Ultra`):
- Android defaults to `Medium` (or `Low` on first launch for low-end GPUs); desktop defaults to `High`.
- Settings also include **30 FPS Battery Saver** and **Auto Quality** (steps down one preset if FPS stays below target).

## Project Layout

- `abilities/`, `items/`: driver abilities and track pickups
- `audio/`: procedural PCM synthesizer and music mixer
- `cars/`, `drivers/`: 6 playable vehicles and 6 drivers with toon shaders
- `effects/`: pooled particles, decals, and Effekseer wrappers
- `models/trees/`: procedural fractal tree LOD0/LOD1/LOD2 meshes
- `quality/`: preset resources and runtime `QualityManager`
- `race/`: `RaceManager`, `AiDriver` (Easy/Normal/Hard), `RaceHud` (1/3/5 laps, Time Trial)
- `shaders/`, `textures/`: toon, terrain splat, flow-mapped water/lava, sky, foliage wind, and procedural textures
- `tracks/`: Meadow Loop, Frostbite Pass, Ember Docks, and shared track/terrain builders
- `ui/`: menus, settings, touch controls, minimap, and safe-area layout
- `tools/`: procedural generators, profiler, release checker, and build scripts
- `tests/`: headless integration and soak tests
