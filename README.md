# Racelore

Racelore is a 3D arcade kart racer built with Godot 4.7 (Forward Mobile renderer, with GL Compatibility fallback) from a single codebase for Android, iOS, Linux, and Windows.

## Downloads

Pre-built packages for Linux (`.deb`), Windows (`setup.exe`), Android (`.apk`), iOS (unsigned `.ipa`), and optional macOS (`.dmg`) are published on the [latest GitHub Release](https://github.com/builtbyhand/racelore/releases/latest). See [docs/RELEASING.md](docs/RELEASING.md) for release instructions.

## Supported Platforms & Minimum Requirements

- **Android**: API 24+ (`arm64-v8a`), Vulkan 1.1+ (or OpenGL ES 3.0 Compatibility fallback), Android TV supported
- **iOS**: iOS 15.0+ (`arm64`), Metal / MoltenVK, landscape orientation
- **Linux**: `x86_64`, Vulkan 1.1+ (or OpenGL 3.3 / Compatibility fallback)
- **Windows**: Windows 10/11 `x86_64`, Vulkan 1.1+ (or OpenGL 3.3 / Compatibility fallback)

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

- **Touch (Phones & Tablets)**: Virtual stick, tilt steering, or Gas/Brake pedals, plus DRIFT, ABILITY, and ITEM buttons (auto-accelerates on mobile by default; scale, swap sides, and toggle haptics in Settings).
- **Keyboard & Mouse**: `W`/`Up` accelerate, `S`/`Down` brake/reverse, `A`/`D` or `Left`/`Right` steer, `Space` drift/hop, `Q` ability, `E` item, `Esc`/`P` pause (rebindable in `Settings -> Controls & Keybinds`; cursor auto-hides while driving).
- **Gamepad (Hot-Plug)**: Left Stick or D-pad steer, `A`/`RT` accelerate, `X`/`LT` brake, `RB` drift/hop, `Y` ability, `B` item, `Start` pause.
- **TV Remote**: D-Pad navigate and steer, `OK` accept / use item, `Up` ability, `Back` pause / back.

## Building

### Prerequisites

1. Install **Godot 4.7.2** export templates to `~/.local/share/godot/export_templates/4.7.2.stable/` (or `~/Library/Application Support/Godot/export_templates/4.7.2.stable/` on macOS).
2. **Linux / Windows**: No extra SDK required once Godot export templates are installed.
3. **Android**: Install **Java 17** (`openjdk-17-jdk`) and **Android SDK** (`platform-tools`, `build-tools`, `platforms;android-34`, `ndk`), and set `export/android/java_sdk_path` and `export/android/android_sdk_path` in Godot Editor Settings. Keep release keystores (`*.keystore`, `*.jks`) and `export_credentials.cfg` outside git.
4. **iOS**: Requires **macOS + Xcode** (`xcodebuild`) and an Apple Developer Team/Provisioning Profile in Xcode. Cannot be built on Linux.

### Build Commands

```bash
# Check installed SDKs, Java 17, adb, and export templates
./tools/doctor.sh

# Build every target supported on the current machine (skips unavailable ones cleanly)
./tools/build_all.sh

# Individual targets
./tools/build_linux.sh
./tools/build_windows.sh
./tools/build_android.sh
./tools/build_ios.sh
```

Note: `icon.png` is a plain neutral placeholder icon. Replace `icon.png` before store submission.

## Quality Presets

Four presets in `quality/` (`Low`, `Medium`, `High`, `Ultra`):
- **Android** defaults to `Medium` (or `Low` on low-end GPUs); **iOS** defaults to `High` (or `Medium` on A11–A13); **Desktop** picks `Low`/`Medium` on integrated GPUs and `High` on discrete GPUs.
- Settings also include **30 FPS Battery Saver**, **Auto Quality**, **Camera Distance**, **Window Mode** (desktop), and **Haptics** (mobile).

## Project Layout

- `platform/`: `PlatformInfo` (platform/form-factor detection, safe areas, refresh rate, input-scheme switching, haptics, cursor)
- `abilities/`, `items/`: driver abilities and track pickups
- `audio/`: procedural PCM synthesizer and music mixer
- `cars/`, `drivers/`: 6 playable vehicles and 6 drivers with toon shaders
- `effects/`: pooled particles, decals, and Effekseer wrappers
- `models/trees/`: procedural fractal tree LOD0/LOD1/LOD2 meshes
- `quality/`: preset resources and runtime `QualityManager`
- `race/`: `RaceManager`, `AiDriver` (Easy/Normal/Hard), `RaceHud` (1/3/5 laps, Time Trial)
- `shaders/`, `textures/`: toon, terrain splat, flow-mapped water/lava, sky, foliage wind, and procedural textures
- `tracks/`: Meadow Loop, Frostbite Pass, Ember Docks, and shared track/terrain builders
- `ui/`: menus, settings, keybinds, touch controls, minimap, and safe-area layout
- `tools/`: procedural generators, profiler, release checker, and build scripts
- `tests/`: headless integration and soak tests
