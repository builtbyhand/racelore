# Racelore — Current Status Report

Single-codebase cartoon kart racer built on Godot 4.7.2 (`mobile` renderer, Jolt Physics, EffekseerForGodot4 1.80.5.1), targeting **Android**, **iOS**, **Linux**, and **Windows**.

> Historical phase-by-phase build logs have been archived in [docs/history/phases_1_to_10.md](docs/history/phases_1_to_10.md).

---

## 1. Per-Platform & Export Readiness Table

Dry validation run on Linux host (`x86_64`, Godot `4.7.2.stable.official.ed1daf0bf`):

| Target | Preset Valid | Effekseer Libs Present | Host Build Tools Present | Status / Missing |
| :--- | :--- | :--- | :--- | :--- |
| **Linux (`x86_64`)** | Yes (`Linux`) | Yes (`libeffekseer.x86_64.so`) | Godot CLI present | **Skipped** — missing Godot 4.7.2 export templates (`~/.local/share/godot/export_templates/4.7.2.stable`) |
| **Windows (`x86_64`)** | Yes (`Windows Desktop`) | Yes (`libeffekseer.x86_64.dll`) | Godot CLI present | **Skipped** — missing Godot 4.7.2 export templates |
| **Android APK (`arm64-v8a`)** | Yes (`Android`, `com.builtbyhand.racelore`) | Yes (`libeffekseer.arm64.so`) | Android SDK + `adb` present | **Skipped** — missing export templates; JDK is `25.0.5` (Android export requires **Java 17**) |
| **Android AAB (`arm64-v8a`)** | Yes (`Android AAB`, `com.builtbyhand.racelore`) | Yes (`libeffekseer.arm64.so`) | Android SDK + `adb` present | **Skipped** — missing export templates; requires **Java 17** |
| **iOS (`arm64`)** | Yes (`iOS`, `com.builtbyhand.racelore`, min iOS 15) | Yes (`libeffekseer.xcframework`, `libgodot-cpp.xcframework`) | N/A on Linux | **Skipped** — requires macOS + Xcode |

- `./tools/build_all.sh` result: `built=0 skipped=4 failed=0` (never faked).
- Upstream `EffekseerForGodot4` 1.80.5.1 omits `linux.arm64` and `windows.arm64` binaries; `x86_64` desktop, `arm64` Android, and `arm64` iOS binaries are all present and verified.

---

## 2. Quality Presets & Mobile Budgets

Platform defaults: **Medium** on Android/iOS, **Low/Medium/High** auto-selected on desktop by GPU probe. On `gl_compatibility` (OpenGL ES 3 fallback), `High`/`Ultra` automatically cap to `Medium` (no screen-reading shaders, planar reflections, or depth-fade particles on Low/Medium).

| Preset | Resolution Scale | MSAA | Shadows | Glow / Bloom | Planar Refl | Particle Scale | Triangle Budget | Draw Call Budget | Texture Budget |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Low** | `0.67` | Off | 512 Hard | Off | Off (faked) | `0.35` | `<= 180k` | `<= 900` | `<= 48 MB` |
| **Medium** | `0.85` | 2x | 1024 Hard | Off | Off (faked) | `0.65` | `<= 320k` | `<= 1500` | `<= 96 MB` |
| **High** | `1.00` | 4x | 2048 Soft | On | Half-res | `1.00` | `<= 500k` | `<= 2200` | `<= 160 MB` |
| **Ultra** | `1.00` | 4x | 4096 Soft | On | Half-res | `1.35` | `<= 800k` | `<= 3000` | `<= 256 MB` |

Current measured project texture footprint (`--check-release`): `0.54 MB` on disk.

---

## 3. 60-Second Log Soak & Known Issues

Each scene (`MainMenu`, `MeadowLoop`, `FrostbitePass`, `EmberDocks`) was soaked for `60.0 s` of simulated game time on both **Forward Mobile** and **gl_compatibility** (`opengl3`):

- **`MainMenu`, `MeadowLoop`, `FrostbitePass` & `EmberDocks`**: **0 errors, 0 warnings** at load and during gameplay on Forward Mobile and `gl_compatibility`.
- **Physics interpolation warnings fixed**: `animated_birds` / `animated_critters` in `tracks/shared/base_track.gd` and `PlanarReflCam` in `tracks/shared/planar_reflection_helper.gd` set `physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF`.
- **Frame-0 `Parameter "material" is null` fixed**: `effects/car_fx.gd` now primes `GPUParticles3D` material storage before `SmokeL` and lazily creates `TeapotSteam` only when needed. Verified with a Forward Mobile 3-track load check (`0` errors).
- **Runtime texture / render-target cleanup**: `PlanarReflectionHelper._exit_tree()`, `DecalPool._exit_tree()`, `BaseTrack._exit_tree()`, `PromptIcons.clear_cache()`, `FxTextures.clear_cache()`, and `tools/platform_shots.gd` free viewports and runtime texture caches on scene exit. Single-track runs and `--settings-shots` exit with `0` leaked Texture RIDs, and 10 sequential track loads report `0` leaked nodes (`OBJECT_NODE_COUNT` delta `= 0`). When loading all 3 tracks sequentially in one Forward Mobile process, 7 `Texture` RIDs from cached shader/resource textures still outlive `RenderingDevice::finalize()`.
- **Settings screen**: `ui/settings_menu.gd` now displays a styled always-on vertical scrollbar, bottom edge fade, dynamic `"v More settings below v"` hint, bottom scroll padding so the last row clears `Save & Back`, `follow_focus = true`, and a complete `focus_neighbor_top/bottom` chain across all buttons and sliders for touch, gamepad, TV remote, and keyboard.

---

## 4. Unverified Without Physical Hardware

- Real Android phone/tablet/Android TV APK/AAB install, touch latency, notch/cutout alignment, hardware tilt accelerometer, vibration haptics, and thermal throttling over multi-race sessions.
- Real iOS device build (requires macOS + Xcode), Core Haptics, and Dynamic Island physical cutout testing.
- Real Windows `x86_64` binary smoke test (requires Godot 4.7.2 export templates).
- Physical Xbox / PlayStation / generic USB & Bluetooth gamepad hot-plug and TV remote D-pad hardware testing (family detection tested with simulated device names).

---

## 5. True-Aspect Visual Proof (`--platform-shots`)

`--platform-shots` renders `title`, `track_select`, `settings`, `hud_touch`, `hud_keyboard`, and `results` at all 10 true resolutions (`1024x768`, `1280x720`, `1920x1080`, `2560x1080`, `3840x2160`, `2732x2048`, `2400x1080`, `2796x1290`, `2340x1080`, `3440x1440`) into `screenshots/platform_shots/` and assembles 4 aspect-preserving `1920x1080` letterboxed contact sheets:

- `screenshots/sheet_aspect_menus.png`
- `screenshots/sheet_aspect_hud.png`
- `screenshots/sheet_aspect_wide.png`
- `screenshots/sheet_aspect_phones.png`
- `screenshots/sheet_final_settings.png` (`--settings-shots`: `1024x768`, `1920x1080`, `2400x1080`, `2796x1290`)

---

## 6. Commands to Run Checks, Tests & Exports

```bash
# Release & cross-platform consistency check
godot --headless --path . --script tools/check_release.gd

# Quick test suite (includes cross-platform, prompt icons, layout bounds)
godot --headless --path . --script tests/run_tests.gd -- --quick

# Full test suite (all tracks, all cars, all drivers, 3-lap AI race)
godot --headless --path . --script tests/run_tests.gd

# True-aspect screenshots + letterboxed contact sheets
godot --path . -- --platform-shots

# Audio peak/loudness report
godot --headless --path . -- --audio-report

# Environment & export tool readiness
./tools/doctor.sh

# Build all available targets
./tools/build_all.sh
```
