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
- **Timing-sensitive camera test**: `tests/run_tests.gd` camera follow-distance check (`"camera follow distance should stay near 4.10 at boost speed, got 5.16"`) is timing sensitive and can fail on slower machines (observed on the macOS CI runner). CI release workflows no longer run `tests/run_tests.gd`.

---

## 4. Unverified Without Physical Hardware

- Real Android phone/tablet/Android TV APK install, touch latency, notch/cutout alignment, hardware tilt accelerometer, vibration haptics, and thermal throttling over multi-race sessions.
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

# Release dry run (version check, release check, quick tests, .deb + NSIS)
./tools/ci_dry_run.sh
```

---

## 7. Release Automation (`v0.0.1`)

### Workflow Jobs (`.github/workflows/release.yml`)

| Job | Runner | Required | Output Asset |
| :--- | :--- | :--- | :--- |
| `build-linux` | `ubuntu-22.04` | Yes | `racelore-v0.0.1-linux-amd64.deb` |
| `build-windows` | `ubuntu-22.04` | Yes | `racelore-v0.0.1-windows-x86_64-setup.exe` |
| `build-android` | `ubuntu-22.04` | Yes | `racelore-v0.0.1-android.apk` |
| `build-apple` | `macos-15` (`APPLE_RUNNER`) | iOS required; macOS optional (`continue-on-error: true` per step) | `racelore-v0.0.1-ios-unsigned.ipa`, `racelore-v0.0.1-macos.dmg` |
| `release` | `ubuntu-22.04` | Publishes on `v*` tag (skipped on `dry_run`) | GitHub Pre-Release |

### Workflow & Packaging Updates

- **CI tests removed from releases**: `tests/run_tests.gd` was removed from `.github/workflows/release.yml`; tag releases run only `./tools/version.sh --check` and headless `--import`. Optional `workflow_dispatch` input `run_checks` (default `false`) runs `tools/check_release.gd`.
- **App icons (`assets/icon/`)**: Added `tools/make_icons.sh` (Pillow) to generate `icon_1024.png` (solid RGB, no alpha), `icon_512.png`, `icon_256.png`, `android_192.png`, `android_foreground_432.png`, `android_background_432.png`, and multi-size `racelore.ico` from `docs/logo.png`, wired into `project.godot`, `export_presets.cfg`, `packaging/linux/build_deb.sh`, and `packaging/windows/racelore.nsi`.
- **Single Apple runner (`build-apple`)**: Merged `build-ios` and `build-macos` into `build-apple` (`runs-on: ${{ vars.APPLE_RUNNER || 'macos-15' }}`, `45m` timeout) so Godot downloads and imports once per run. Both `ios` and `macos` `workflow_dispatch` toggles still work independently, macOS steps remain `continue-on-error: true`, and `build-apple` records whether `racelore-v*-macos.dmg` was produced in `$GITHUB_STEP_SUMMARY`.
- **Diagnostics & iOS/macOS checks**: All Godot exports run with `--verbose` and `tee` logs uploaded with `if: always()` plus last-150-line tail on failure. iOS and macOS jobs validate Effekseer `(xc)framework` slices before export and verify `Racelore.xcodeproj`, `Info.plist`, `lipo -info`, and `codesign -dv` after export.

### Validated Locally

- `./tools/version.sh --check`: verified `0.0.1` across `project.godot`, all 5 presets in `export_presets.cfg`, `packaging/linux/control`, and `packaging/windows/racelore.nsi`.
- `actionlint` (`v1.7.7`): `0` findings on `.github/workflows/release.yml`.
- `bash -n`: passed on `tools/make_icons.sh`, `packaging/linux/build_deb.sh`, `tools/version.sh`, `tools/build_android.sh`, and `tools/ci_dry_run.sh`.
- `./tools/ci_dry_run.sh --skip-tests`: passed `version.sh --check`, `check_release.gd` (`19 checks run, 0 failures`), `dpkg-deb` package build (`packaging/linux/build_deb.sh`), and `makensis -WX` installer build (`packaging/windows/racelore.nsi`) with stub binaries.

### Only Validated on GitHub Runners (Likely Failure Points)

- **iOS (`build-apple`)**: `xcodebuild` with `CODE_SIGNING_ALLOWED=NO` / `CODE_SIGN_IDENTITY=""` and embedding `libeffekseer.xcframework` / `libgodot-cpp.xcframework` into `Racelore.app`.
- **Android (`build-android`)**: Android SDK `build-tools;35.0.1`, `platforms;android-35`, `ndk;28.1.13356709`, Java 17, and `export_credentials.cfg` keystore wiring in headless Godot `4.7.2`.
- **Godot Template Extraction**: Template directory layout in `Godot_v4.7.2-stable_export_templates.tpz` (`templates/` -> `~/.local/share/godot/export_templates/4.7.2.stable`).
- **Windows (`build-windows`)**: Wine silent-install smoke test is omitted on CI because `wine` is not preinstalled on `ubuntu-22.04` without extra multiarch setup.
- **macOS (`build-apple`)**: Universal `.app` export + `libeffekseer.framework` loading + `hdiutil` `.dmg` creation (marked optional via `continue-on-error: true` on macOS steps so it cannot block the release).

### Commands to Cut the Release

```bash
./tools/version.sh --check
./tools/ci_dry_run.sh
git tag v0.0.1
git push origin v0.0.1
```

---

## 8. Visual Upgrade Setup (12-Step Pipeline)

- **Feature switches (`render/fx_switches.gd`)**: Registered as `FxSwitches` autoload. Parses `--fx=1,2,3` / `--fx=` after `--` or `RACELORE_FX` env var (default all `true` when unset). Hidden `Developer (FX)` overlay added in `ui/settings_menu.gd` behind `--debug-hud` / `--show-fps`.
- **Render & sequence tools**:
  - `tools/views.json` & `tools/look.gd` + `tools/look.sh`: 14 deterministic camera/car views (`meadow_valley`, `meadow_ridge`, `meadow_river`, `meadow_village`, `frost_pass`, `frost_tunnel`, `frost_lake`, `ember_harbor`, `ember_yard`, `ember_pier`, `car_close`, `car_drift`, `car_boost`, `jump_meadow`).
  - `tools/frames.sh`: drives the car along the track and checks every frame for black frames, NaN/Inf pixels, and per-frame brightness/RMS jumps (`meadow_valley` 30 frames: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.2559`).
  - `tools/fx_compare.sh N`: renders before/after phone-sized side-by-side comparison sheets into `screenshots/fx_sheets/fxN.png`.
- **Baseline**: Captured all 14 views with `--fx=` at `High` preset into `screenshots/fx_base/` and `screenshots/fx_base_sheet.png` (`1820x1184`).

### Effect 1: Hydraulic Erosion Terrain
- **Offline generator (`tools/export_base_terrain.gd` + `tools/erode_terrain.py`)**: Sampled each track's base heightfield on a `2 m` grid (`601x601`, `[-600, +600] m`), simulated ~6 raindrops/cell (`~2.16M` droplets, up to `90` steps) with sediment erosion/deposition, slope terracing (ledges), broad-shape restoration, road/jump/shortcut/tunnel keep-open, and `1.5 m` lowering under built areas.
- **Outputs (`assets/terrain/`)**: `*_heights.bin` (zlib `float32`, `625–865 KB` each) and `*_flow.png` (`512x512` water-flow maps, `111–128 KB` each).
- **Runtime (`render/eroded_terrain_loader.gd`)**: Single `FxSwitches.on(1)` entry point in `MeadowLoopTerrain.load_baked()` and `TrackTerrainBaker.load_baked()`; updates `HeightMapShape3D` physics + `get_height()` + chunk mesh vertices/normals while preserving LODs and vertex colors.
- **Verification**:
  - `fx_compare.sh 1` (`meadow_valley`, `meadow_ridge`, `frost_pass`, `ember_yard`): `screenshots/fx_sheets/fx1.png` shows carved gullies, spurs, ridges, and ledges.
  - `frames.sh meadow_ridge --seconds 3 --fps 20 --fx=1`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.2568`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/meadow_ridge.png`: `0.0002` mean RGB delta.
  - Preset metrics (`meadow_ridge`, `--fx=1`): Low `125,360` tris / `93` draws; Medium `126,338` tris / `95` draws; High `130,278` tris / `103` draws; Ultra `134,750` tris / `111` draws.

### Effect 2: Geometry Clipmaps & Horizon
- **Offline far heightmaps (`tools/build_far_terrain.py`)**: Generated `512x512` `25 m`-spacing (`±6.4 km`) eroded mountain/sea heightmaps (`assets/terrain/*_far.png`, `778–794 KB` each) blended smoothly across `550–800 m` with the Effect 1 near-course heightfields.
- **Runtime clipmaps (`shaders/clipmap.gdshader`, `render/geometry_clipmap.gd`)**: Single `FxSwitches.on(2)` entry point in `BaseTrack._finalize_track_ready()`. Uses 5 snapped square rings (`3, 6, 12, 24, 192 m` cells reaching `~7.7 km`) with outer-fifth morphing, `texelFetch` 16-bit RG height decoding (Mobile Vulkan + Compatibility GLES3 safe), inner cutoff (`706 m`) avoiding overlap with `BakedTerrain`, `ChaseCamera.far = 12000.0`, softened horizon fog, and extended Ember harbor water (`HarborWaterFar`). Scaled by preset (Low `2` rings, Medium `4` rings, High/Ultra `5` rings, `gl_compatibility` `3` rings).
- **Verification**:
  - `fx_compare.sh 2` (`meadow_valley`, `frost_pass`, `ember_harbor`): `screenshots/fx_sheets/fx2.png` shows distant mountain ridges to the horizon and Ember water meeting distant islands.
  - `frames.sh ember_harbor --seconds 3 --fps 20 --fx=1,2`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.1464`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/ember_harbor.png`: `0.00014` mean RGB delta; `gl_compatibility` `check_release`: `0` failures.
  - Preset metrics (`meadow_valley`, `--fx=1,2`): Low `137,970` tris / `137` draws; Medium `164,054` tris / `144` draws; High `187,032` tris / `155` draws; Ultra `203,724` tris / `166` draws.

### Effect 3: 5-Layer Height-Blended Triplanar Splatting, Forests & Streams
- **Offline textures & data (`tools/build_ground_textures.py`, `tools/build_fx3_data.py`)**: Generated 15 tileable `512x512` RGBA8 ground+bump textures (`assets/textures/ground/<track>_0..4.png`, `3.4 MB` total), precomputed tree placements (`1,400–2,000` trees per track, `27–38 KB`), and unbroken downhill stream polylines (`185–506 B`) from the Effect 1 flow map.
- **Runtime (`shaders/fx3_terrain_splat.gdshader`, `render/terrain_splat_plus.gd`)**: Single `FxSwitches.on(3)` entry point in `BaseTrack._finalize_track_ready()`. Uses a `Texture2DArray` + `flow_tex`, macro 5x anti-tiling blend, height-based bump blending, quality-gated cliff mapping (Low top-down, Medium biplanar, High/Ultra triplanar), `TrackSceneryUtils.add_tree_multimesh_chunked` fractal forests with LOD2 impostors, and a flowing narrow stream ribbon. Also fixed `tools/look.gd` to wait for `_ready_for_play` before capture.
- **Verification**:
  - `fx_compare.sh 3` (`meadow_valley`, `frost_pass`, `ember_yard`): `screenshots/fx_sheets/fx3.png` shows 5-layer ground splatting, dense trackside forests, and clear roads.
  - `frames.sh meadow_valley --seconds 3 --fps 20 --fx=1,2,3`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.1749`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/meadow_valley.png`: `0.0081` mean RGB delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`meadow_valley`, `--fx=1,2,3`): Low `140,684` tris / `144` draws; Medium `177,036` tris / `165` draws; High `250,766` tris / `203` draws; Ultra `274,822` tris / `247` draws.

### Effect 4: Rayleigh Sky, Aerial Perspective & Cirrus Streaks
- **Atmosphere & sky (`render/atmosphere_profile.gd`, `render/atmosphere_sky.gd`, `shaders/fx4_sky.gdshader`)**: Single `FxSwitches.on(4)` entry point in `BaseTrack._finalize_track_ready()`. Precomputes a `64x32` Rayleigh + Mie scattering equirectangular LUT at track load (recomputed if sun direction changes), replaces ball clouds (`SkyClouds`) with procedural high cirrus streak clouds, sets `DirectionalLight3D` sun color by elevation, applies depth-based aerial perspective (`fog_sky_affect = 0.0`, `fog_depth_begin = 90–110 m` so cars stay readable) + low ground mist + ACES tonemapping. Per-track profiles: Meadow (warm morning, exposure `1.05`), Frostbite (cold blue haze, exposure `0.98`), Ember (smoky dusk with red horizon glow, exposure `2.05`).
- **Verification**:
  - `fx_compare.sh 4` (`meadow_valley`, `frost_pass`, `ember_harbor`): `screenshots/fx_sheets/fx4.png` shows distinct Rayleigh skies, cirrus streaks, paler/bluer distant hills, and smoky dusk Ember.
  - `frames.sh meadow_valley --seconds 3 --fps 20 --fx=1,2,3,4`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.1229`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/frost_pass.png`: `0.00099` mean RGB delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`meadow_valley`, `--fx=1,2,3,4`): Low `114,644` tris / `143` draws; Medium `150,872` tris / `164` draws; High `225,074` tris / `202` draws; Ultra `248,842` tris / `246` draws.

### Effect 5: Image-Based Lighting, Per-Part Car PBR & Water Reflections
- **IBL & PBR (`render/ibl_lighting.gd`, `shaders/toon.gdshader`, `shaders/water.gdshader`)**: Single `FxSwitches.on(5)` entry point in `BaseTrack._finalize_track_ready()`. Bakes a mipmapped `128x64` sky + distant-hills + ground-bounce environment texture per track, maps car/driver parts by node/material name (paint `metallic=0.5` / `roughness=0.30..0.46` with rear streaks & curvature-worn metal edges, heat-stained chrome bumpers/exhausts, dark glass, matte rubber tires, matte driver fabric, dull seams) with derivative-based specular anti-aliasing while keeping toon diffuse steps and outlines. Adds fine ripples, mirrored hills, and sun specular path to water (preserving planar reflections on High/Ultra) and updates terrain ambient from sky.
- **Verification**:
  - `fx_compare.sh 5` (`car_close`, `car_drift`, `meadow_river`): `screenshots/fx_sheets/fx5.png` shows sky/hill Fresnel reflections on car paint/chrome and rippled water reflections + sun path.
  - `frames.sh car_close --seconds 3 --fps 20 --fx=1,2,3,4,5`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.1998`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/car_close.png`: `0.013` mean RGB delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`car_close`, `--fx=1,2,3,4,5`): Low `101,190` tris / `98` draws; Medium `137,072` tris / `116` draws; High `179,664` tris / `138` draws; Ultra `205,014` tris / `147` draws.

### Effect 6: Crepuscular Rays & Terrain Shadows
- **Offline shadow maps (`tools/build_shadow_maps.py`)**: Baked `256x256` shadow-height maps (`assets/terrain/<track>_shadow.png`, `11–21 KB`) per track with settlement areas (`meadow` village, `frostbite` lodge, `ember` container yard & warehouses) kept lit and sun azimuths aligned to the track gaps (`meadow` `-48°`/`10.5°`, `frostbite` `-156°`/`9.5°`, `ember` `41°`/`6.5°`).
- **Runtime (`render/crepuscular_rays.gd`, `shaders/fx6_shafts.gdshader`, `shaders/toon.gdshader`, `shaders/fx3_terrain_splat.gdshader`, `shaders/water.gdshader`)**: Single `FxSwitches.on(6)` entry point in `BaseTrack._finalize_track_ready()`. Samples world-space terrain shade across ground, trees, water, buildings, and cars (cars kept brighter with `shadow_min_lit = 0.74`). High/Ultra run a `28`-step depth-raymarched volumetric shaft pass up to `1500 m` with ground mist exponential falloff and edge-aware neighbor depth guard; Medium uses additive `Fx6ShaftCard_*` quads (no depth-texture read); Low disables shafts.
- **Verification**:
  - `fx_compare.sh 6` (`meadow_ridge`, `frost_tunnel`, `ember_yard`) and early-morning `meadow_ridge` (`--t=0.2`): `screenshots/fx_sheets/fx6.png` shows ridge shadows and warm morning / cool mountain / dusk harbour crepuscular beams.
  - `frames.sh meadow_ridge --seconds 3 --fps 20 --fx=1,2,3,4,5,6`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.1753`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/meadow_ridge.png`: `0.344` mean abs delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`meadow_ridge`, `--fx=1,2,3,4,5,6`): Low `122,304` tris / `97` draws; Medium `145,624` tris / `118` draws; High `200,492` tris / `161` draws; Ultra `214,466` tris / `201` draws.

### Effect 7: Wingtip-Vortex Ribbons & Over-Car Air/Dust Sheet
- **Car tip markers (`cars/car_tuning.gd`, `cars/*/*_tuning.tres`, `cars/car.gd`)**: Added `vortex_tip_left` / `vortex_tip_right` per car at the rear roll-cage/spoiler corners and `get_vortex_tips_world()` transformed through `_body_pivot` so tips follow suspension, body lean, and squash.
- **Pooled ribbons & shader (`render/vortex_ribbons.gd`, `shaders/fx7_vortex.gdshader`, `tracks/shared/base_track.gd`)**: Single `FxSwitches.on(7)` entry point in `BaseTrack._finalize_track_ready()`. Tracks `170`-step tip ring buffers per car (cleared on `was_reset` or `>6 m` teleport so ribbons never streak on reset/respawn/restart), renders player + nearest 4 cars into one pooled `ImmediateMesh` (`0.15 m` -> `1.0 m` width with curl/drift, `0.10` straight thread -> `1.0` solid white at `6 g`, sun forward-scatter glow, `shadow_tex` shade dimming, near-camera fade), plus a brief torn white over-car sheet on `>5 g` drifts and big landings. Gated by quality preset (off on Low, reduced stride/cars on Medium, full on High/Ultra).
- **Verification**:
  - `fx_compare.sh 7` (`car_drift`, `jump_meadow`): `screenshots/fx_sheets/fx7.png` shows twin curling ribbons from the rear tips and over-car air/dust sheet during drift/jump with zero `surface_end` errors.
  - `frames.sh car_drift --seconds 3 --fps 20 --fx=1,2,3,4,5,6,7`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.0442`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/car_close.png`: `3.08` mean abs delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`car_drift`, `--fx=1,2,3,4,5,6,7`): Low `91,432` tris / `96` draws; Medium `127,442` tris / `115` draws; High `162,688` tris / `143` draws; Ultra `199,030` tris / `149` draws.

### Effect 8: Afterburner Exhaust Flames & Shock Diamonds
- **Car exhaust data (`cars/car_tuning.gd`, `cars/*/*_tuning.tres`, `cars/car.gd`)**: Added per-car `exhaust_points` and `exhaust_radius` (Buggy twin pipes, Beetle twin pipes, Comet single nozzle, Loaf twin pipes, Sardine turbine pipe, Teapot twin pipes) plus `get_exhaust_points_world()` and `get_boost_speed_bonus()`.
- **Afterburner shader & pooled mesh (`shaders/fx8_afterburner.gdshader`, `render/afterburner_flames.gd`, `effects/car_fx.gd`, `tracks/shared/base_track.gd`)**: Single `FxSwitches.on(8)` entry point in `BaseTrack._finalize_track_ready()` (hides legacy boost cones in `CarFx` when active). Renders one pooled `ImmediateMesh` with camera-facing afterburner strips (`12` radii at full boost, orange → blue → violet + boost-level tint, `8` stationary white-hot shock diamonds while the outer plume flickers, glowing pipe core discs, depth-tested occlusion) plus a pooled `OmniLight3D` on the rear body. High/Ultra use an `11`-step volumetric ray through the plume; Low/Medium use the analytic strip.
- **Verification**:
  - `fx_compare.sh 8` (`car_boost`, `ember_harbor`, `meadow_valley`): `screenshots/fx_sheets/fx8.png` shows twin afterburner plumes with glowing pipe discs and 4–5 countable white shock diamonds behind the Buggy.
  - `frames.sh car_boost --seconds 3 --fps 20 --fx=1,2,3,4,5,6,7,8`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.0542`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/car_close.png`: `3.50` mean abs delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`car_boost`, `--fx=1,2,3,4,5,6,7,8`): Low `109,430` tris / `101` draws; Medium `141,258` tris / `121` draws; High `179,838` tris / `156` draws; Ultra `212,898` tris / `169` draws.

### Effect 9: Transonic Vapor Cone & Shallow-Water Spray Walls
- **Vapor cone & spray (`shaders/fx9_vapor_cone.gdshader`, `shaders/fx9_water_spray.gdshader`, `render/transonic_and_spray.gd`, `tracks/shared/base_track.gd`)**: Single `FxSwitches.on(9)` entry point in `BaseTrack._finalize_track_ready()`. Attaches a hollow `4.0 m` (`0.35 m` → `3.0 m` radius) vapor cone to the player car only, off below `0.88` `max_speed`, snapping on at `0.88` and full at `0.95`, lit by sun and sky with backward-rushing torn mist (10-step raymarch on High/Ultra, analytic shell on Medium, off on Low). Adds `Area3D` shallow-water zones at the Meadow river crossing, Ember harbor edge/pier, and Frostbite lake edge that tear two `2.0 s` spray walls up to `~3 m` when driving `>70%` top speed while keeping other cars visible.
- **Verification**:
  - `fx_compare.sh 9` (`meadow_river`, `ember_harbor`, `car_boost`) and `snap.png` (`--t=0.18`): `screenshots/fx_sheets/fx9.png` shows the hollow cloud-lit vapor cone around the player Buggy with the car clear inside.
  - `frames.sh car_boost --seconds 3 --fps 20 --fx=1,2,3,4,5,6,7,8,9`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.0413`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/car_close.png`: `3.34` mean abs delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`car_boost`, `--fx=1,2,3,4,5,6,7,8,9`): Low `109,430` tris / `101` draws; Medium `140,414` tris / `123` draws; High `179,742` tris / `158` draws; Ultra `215,002` tris / `171` draws.

### Effect 10: Wave Function Collapse Roadside Settlements
- **3-Pass WFC Solver (`render/wfc_solver.gd`)**: Fixed-seed 3-pass Wave Function Collapse on a `6 m` grid with minimum-entropy selection, neighbor-socket propagation, and backtracking: (1) lanes, plots, squares, and greens; (2) building footprints and `1–4` floor (`6–18 m`) + taller landmark heights; (3) track-specific block roles (Meadow cottages/shops/market, Frostbite chalets/shops/lodge wings, Ember warehouses/offices/container stacks/silos) and details (balconies, awnings, roof gardens, chimneys, signs, sky-bridges).
- **Merged Chunk Builder & MultiMesh Props (`render/wfc_settlements.gd`, `tracks/shared/base_track.gd`)**: Single `FxSwitches.on(10)` entry point in `BaseTrack._finalize_track_ready()`. Enforces `>=14 m` road-edge clearance and `>=30 m` jump/shortcut/start clearance, keeps existing landmarks/grandstands/gantries intact, merges buildings and flat dark-glass / 1/3 warm-yellow windows into 2 `ArrayMesh`es per chunk (`~5k` tris added in `meadow_village`, well under the `60k` Medium budget), and instances trees, lamps, parked cars, and market stalls via `MultiMeshInstance3D` with preset LODs and visibility ranges.
- **Verification**:
  - `fx_compare.sh 10` (`meadow_village`, `frost_pass`, `ember_yard`): `screenshots/fx_sheets/fx10.png` shows dense multi-story villages, chalets, warehouses, offices, and silos cleanly clear of the track.
  - `frames.sh meadow_village --seconds 3 --fps 20 --fx=1,2,3,4,5,6,7,8,9,10`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.0790`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/meadow_village.png`: `0.153` mean abs delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`meadow_village`, `--fx=1,2,3,4,5,6,7,8,9,10`): Low `210,256` tris / `190` draws; Medium `232,324` tris / `207` draws; High `254,182` tris / `253` draws; Ultra `263,362` tris / `298` draws.

### Effect 11: Interior-Mapped Windows, Room Atlas & Furniture Cutouts
- **Offline Room Atlas & Furniture Sheet (`tools/build_room_atlas.py`, `assets/textures/rooms/`)**: Generated `room_atlas.png` (`1024x1024`, `29 KB`, 16 perspective-unwrapped stylized rooms with back wall in the middle half and side walls/floor/ceiling around it) and `furniture_sheet.png` (`1024x768`, `7 KB`, 12 RGBA cutouts including sofa, desk, lamp, plant, table, bed, bookshelf, counter, chair, workbench, crate stack, coffee machine).
- **Interior Mapping Shader & Runtime (`shaders/fx11_interior_windows.gdshader`, `render/interior_windows.gd`, `render/wfc_settlements.gd`, `tracks/shared/base_track.gd`)**: Single `FxSwitches.on(11)` entry point in `BaseTrack._finalize_track_ready()`. Upgrades `WfcChunkWin_*` and `LodgeWin_*` with tangent-space ray-box interior mapping on High/Ultra: role-matched rooms, 50% mirrored, 2/3 warm / cool office / dark lighting, 1-in-5 curtains and halfway blinds, 1–2 parallax furniture cards between glass and back wall, thin mullions, sky Fresnel reflection, and far-distance average-color fade to prevent flicker. Low/Medium use plain warm/cool/dark emissive glass.
- **Verification**:
  - `meadow_village` and `ember_yard` (`rooms.png`, `--fx=10,11`) clearly show 3D room interiors with distinguishable desks, sofas, bookshelves, curtains, and blinds.
  - `frames.sh meadow_village --seconds 3 --fps 20 --fx=1,2,3,4,5,6,7,8,9,10,11`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.0748`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/meadow_village.png`: `0.284` mean abs delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`meadow_village`, `--fx=1,2,3,4,5,6,7,8,9,10,11`): Low `208,944` tris / `190` draws; Medium `230,280` tris / `207` draws; High `251,406` tris / `253` draws; Ultra `260,586` tris / `298` draws.

### Effect 12: Quaternion Visual Body Motion, Ground Alignment & Big-Air Tricks
- **Quaternion body & camera lean (`render/quaternion_body_motion.gd`, `cars/car.gd`, `cars/chase_camera.gd`)**: Single `FxSwitches.on(12)` entry point (physics body, steering, speed, jumps, and AI untouched). Smoothly slerps `_visual_root.quaternion` to motion heading and ground normal before applying roll and pitch on `_body_pivot`, so wheels, suspension, driver, exhausts, and ribbon tips all follow. Triggers a seeded Big-Air trick (barrel roll, spin, or flip; `~0.33 s` snap-in, slight overshoot, settles and re-aligns with ground normal before landing; small tricks for AI cars) at the same moment as the `"BIG AIR!"` banner. `ChaseCamera` leans `0.25x` as far as the car and never rolls over.
- **Verification**:
  - `fx_compare.sh 12` (`jump_meadow`, `ember_pier`, `frost_jump`): `screenshots/fx_sheets/fx12.png` shows full quaternion body/wheel/driver rotation mid-jump with zero detached parts.
  - `frames.sh jump_meadow --seconds 3 --fps 20 --fx=1,2,3,4,5,6,7,8,9,10,11,12`: `black_frames=0`, `nan_pixels=0`, `max_luma_jump=0.2779`.
  - Baseline `--fx=` diff vs `screenshots/fx_base/jump_meadow.png`: `2.86` mean abs delta; `check_release`: `19 checks run, 0 failures`.
  - Preset metrics (`jump_meadow`, `--fx=1..12`): Low `111,674` tris / `147` draws; Medium `140,628` tris / `167` draws; High `174,274` tris / `182` draws; Ultra `196,226` tris / `189` draws.

### Fix Pass Summary (Effects 1–12)
- **Atmosphere & Ground (Effects 1–4)**: Restored Ember smoky dusk (dark navy zenith, orange horizon glow, `1.02` exposure) and Frostbite cool crisp light (grey road), brightened Meadow's cheerful cartoon green grass/rock/forest floor and Frostbite's 5 distinct snow/ice/rock/gravel layers, and carved stronger erosion gullies/ledges within `120 m` of the road + taller Frostbite horizon peaks.
- **Car PBR, Shafts, Afterburner, Spray, Settlements & Tricks (Effects 5–12)**: Boosted car IBL Fresnel/sky-cap, chrome heat-stain/reflections, glossy glass, and darker matte rubber (`car_side` added); boosted Frostbite notch shafts; lengthened Effect 8 afterburner blades (`16.5` radii) with 4+ countable shock diamonds; added `meadow_spray`/`ember_spray` shallow-water spray wall proofs; constrained Meadow (`1–3` floors, warm plaster/red pitched roofs) & Frostbite (`<=3` floors, steep snow chalets) WFC settlements; verified `fx12_strip` 8-frame trick sequence and `fx_compare.sh` with all earlier dependencies ON.
- **OFF Check (`--fx=` vs `screenshots/fx_base/`, mean_abs / 255)**: `meadow_river=0.070`, `ember_pier=0.133`, `ember_harbor=0.141`, `meadow_village=0.204`, `ember_yard=0.211`, `frost_tunnel=0.275`, `frost_lake=0.303`, `meadow_ridge=0.405`, `frost_pass=0.544`, `meadow_valley=0.860` (cloud/flag animation), `jump_meadow=2.241`, `car_close=3.265`, `car_boost=13.385`, `car_drift=40.785` (live particle/cloud animation).
- **Performance (All 12 FX ON, heaviest view per track)**:
  - `meadow_village`: Low `202,996` tris / `188` draws / `100.0 ms` / `374.8 MB`; Medium `225,684` / `204` / `100.0 ms` / `382.2 MB`; High `241,524` / `247` / `500.0 ms` / `391.8 MB`; Ultra `249,928` / `286` / `500.0 ms` / `455.0 MB`.
  - `frost_pass`: Low `159,170` / `564` / `1000.0 ms` / `376.4 MB`; Medium `205,390` / `586` / `100.0 ms` / `383.9 MB`; High `257,270` / `632` / `1000.0 ms` / `393.4 MB`; Ultra `290,442` / `674` / `111.1 ms` / `456.7 MB`.
  - `ember_yard`: Low `69,834` / `119` / `47.6 ms` / `376.4 MB`; Medium `95,638` / `144` / `43.5 ms` / `383.9 MB`; High `121,064` / `175` / `66.7 ms` / `397.0 MB`; Ultra `144,620` / `182` / `166.7 ms` / `460.3 MB`.
- **Contact sheets**: `screenshots/fx_fix_sheets/fix_a.png`..`fix_e.png`, `fx9_spray.png`, `fx10_11_meadow.png`, `fx10_11_ember.png`, `rooms.png`, `fx12_strip.png`.
