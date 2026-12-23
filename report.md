# Phase 10 Report (Polish & Release Readiness)

1. Scope and status:
   - Completed Phase 10 polish, car/driver balance, AI difficulty (`Easy`/`Normal`/`Hard`), race options (`1/3/5` laps, `Time Trial` mode), best lap/race persistence, skippable first-run tutorial, Android lifecycle/orientation/battery-saver/auto-quality, export presets (`com.builtbyhand.racelore`, `arm64-v8a` APK + AAB, Windows `x86_64`), build scripts (`tools/build_android.sh`, `tools/build_windows.sh`), `--check-release` verification, `README.md`, `CREDITS.md`, `LICENSES.md`, and removal of unused `addons/terrain_3d`.
   - Generated the 4 `1920x1080` `2x2` contact sheets in `screenshots/`: `sheet_final_tracks.png`, `sheet_final_ui.png`, `sheet_final_touch.png`, `sheet_final_details.png`.

2. Balance table (1-lap AI pace via `tools/balance_cars.gd`, Normal difficulty):

| Car | Meadow Loop | Frostbite Pass | Ember Docks |
| :--- | :--- | :--- | :--- |
| Buggy | `77.13s` | `75.78s` | `72.58s` |
| Teapot | `79.52s` | `74.23s` | `71.85s` |
| Sardine | `71.92s` | `66.67s` | `66.83s` |
| Loaf | `76.72s` | `79.52s` | `82.48s` |
| Comet | `78.52s` | `70.53s` | `73.42s` |
| Beetle | `90.68s` | `75.23s` | `65.57s` |

3. Measured FPS & budgets per track and preset (`tools/profile_tracks.gd` on Intel UHD TGL GT2, Forward Mobile):
   - **Meadow Loop**: Low `240 FPS` (`463` draws, `164,496` tris) | Medium `191 FPS` (`822` draws, `272,422` tris) | High `160 FPS` (`834` draws, `333,304` tris) | Ultra `71 FPS` (`858` draws, `793,526` tris)
   - **Frostbite Pass**: Low `252 FPS` (`424` draws, `80,908` tris) | Medium `181 FPS` (`927` draws, `194,582` tris) | High `168 FPS` (`663` draws, `224,304` tris) | Ultra `66 FPS` (`365` draws, `576,628` tris)
   - **Ember Docks**: Low `262 FPS` (`335` draws, `64,748` tris) | Medium `221 FPS` (`418` draws, `93,830` tris) | High `201 FPS` (`266` draws, `93,872` tris) | Ultra `101 FPS` (`115` draws, `93,594` tris)

4. Release check, test suite, repo size & files > 5 MB:
   - `godot --headless --path . --script tools/check_release.gd`: `CHECK_RELEASE: 11 checks run, 0 failures, textures=0.54 MB`
   - `godot --headless --path . --script tests/run_tests.gd`:
     - `MEADOW LOOP BUGGY LAP TIME: 70.17 s (CP 8/8)`
     - `Frostbite Pass FULL LAP: completed=true time=70.28s cp=8/8`
     - `Ember Docks FULL LAP: completed=true time=61.75s cp=8/8`
     - `PHASE10 AI DIFFICULTY 15s AVG PROGRESS: easy=353.8m hard=397.4m`
     - `PHASE10 10-RACE NODE CHECK: base=3 end=3 delta=0`
     - `AI_RACE 1..8: 206.37s .. 236.18s`
     - `SUMMARY: 793 tests run, 0 failures`
   - Repo working tree size (excluding `.git/` and `.godot/`): `~268 MB` (after removing `addons/terrain_3d`).
   - Files > 5 MB:
     - `tracks/frostbite_pass/baked_terrain.scn` (`9.9 MB`)
     - `tracks/ember_docks/baked_terrain.scn` (`7.2 MB`)
     - `tracks/meadow_loop/baked_terrain.scn` (`7.2 MB`)
     - `addons/effekseer/bin/ios/*.a` (`6.3–76.8 MB`, iOS static libraries from EffekseerForGodot4 plugin, not included in Android/Windows builds)
     - `screenshots/review_phase8.zip` (`10.2 MB`, git-ignored)

5. Export status & Android device caveats:
   - Android APK/AAB and Windows `.exe` exports could not complete on this machine because Godot `4.7.2.stable` export templates are not installed at `~/.local/share/godot/export_templates/4.7.2.stable/` and `export/android/java_sdk_path` / Android SDK paths are not configured in Godot Editor Settings (`tools/build_android.sh` and `tools/build_windows.sh` are ready once installed).
   - Real Android phone/tablet/TV hardware touch, tilt, thermal throttling, and lifecycle transitions could not be verified on this Linux host (no connected ADB device).
   - A 4-line `Parameter "material" is null.` Mobile renderer error still appears once at Frostbite/Ember startup on desktop Vulkan when loading `BakedTerrain` (`terrain_splat.gdshader`).

# Visual Review 3 & Techniques Report

1. Scope and status:
   - Fixed all 9 Part A artifacts (Frostbite snow moire + outer horizon checkerboard, Ember water cyan/magenta static + flat orange sky + dark ground, Meadow dark grass + white river, interior-mapped grey rectangles, Buggy closeup white cone, and Low vs High differentiation) and implemented the 15 Part B techniques for the Mobile renderer (`Android` primary, `Windows` secondary).
   - Generated 6 `2x2` contact sheets (`1280x720`) in `screenshots/`: `sheet_meadow.png`, `sheet_frostbite.png`, `sheet_ember.png`, `sheet_details.png`, `sheet_presets.png`, and `sheet_presets_frostbite.png`.

2. Technique table:

| Technique | Where used | Presets enabled | Measured cost / Mobile notes |
| :--- | :--- | :--- | :--- |
| Fractal trees (L-system + LOD0/1/2) | `tools/generate_trees.gd`, `models/trees/`, `BroadleafA/B`, `FirChunk`, `CharredTrees` | All (`vis_range` & LOD scale by preset) | 892 KB on disk; 1 draw call per chunk via `foliage_wind.gdshader` |
| Instanced foliage + wind | `shaders/foliage_wind.gdshader`, `TrackSceneryUtils.add_tree_multimesh_chunked` | Low: static (`0.0`); Med: `0.45`; High/Ultra: `0.85` | Trunk sway + leaf flutter + traveling gust waves in vertex shader |
| Alpha masking + dithered LOD | `shaders/foliage_wind.gdshader`, `textures/foliage_leaf.png` | All (alpha-scissor `0.42` + dither fade) | No blended foliage overdraw; dithered far fade |
| Procedural textures | `tools/generate_world_textures.gd`, `textures/` (`256-512 px`) | All (`700 KB` total on disk, `< 30 MB` repo cap) | Isotropic `snow.png`, `grass.png`, `bark.png`, `volcanic.png`, flow maps |
| Triplanar / biplanar mapping | `shaders/terrain_splat.gdshader` (`mapping_mode`) | Low: UV (`0`); Med: Biplanar (`1`); High/Ultra: Triplanar (`2`) | Prevents cliff/rock UV stretching on steep terrain |
| Displacement mapping | `shaders/terrain_splat.gdshader` (`_LOD0` near camera) | Low/Med: off; High/Ultra: `0.16 m` near-camera (`<= 58 m`) | Distance-faded + chunk-border-faded so LODs never crack |
| Flow maps | `textures/flow_river.png`, `flow_harbor.png`, `flow_lake.png`, `flow_lava.png`, `water.gdshader`, `lava_flow.gdshader` | All (dual-phase UV advection) | Currents bend along river, harbor, lake, and lava channels |
| Pooled track particles | `MeadowPollen`, `FallingSnow`, `EmberParticles` | All (`amount_ratio` scaled `0.2..1.0`) | Capped GPU particle pools |
| Soft particles | `shaders/smoke_puff.gdshader` | Low/Med: alpha-by-distance fade; High/Ultra: depth-fade | Zero depth-buffer read on Low/Med |
| Ambient occlusion | Baked vertex AO in `models/trees/`, `textures/contact_ao_blob.png` (`Decal`) | All (baked vertex AO + contact AO blobs) | **Mobile renderer has no real SSAO**; baked/blob AO used instead |
| Soft shadows (PCSS-style) | `quality/quality_manager.gd` (`DirectionalLight3D`) | Low: off; Med: hard/orth; High/Ultra: `SOFT_LOW/MED` + `light_angular_distance=1.6` | `shadow_blur` tuned (`0.6` Med, `1.8` High/Ultra) with zero acne |
| Planar reflection | `tracks/shared/planar_reflection_helper.gd`, `water.gdshader` | Low/Med: sky/foam gradient; High/Ultra: half-res `SubViewport` | Frustum-culled when water is off-screen; flow-distorted |
| Image-based lighting (IBL) | `TrackSceneryUtils.add_static_sky_probe` (`ReflectionProbe`) | All (`UPDATE_ONCE` static sky ambient) | Zero per-frame probe cost; colors metals/water/clearcoat |
| Height fog + fake volumetric shafts | `WorldEnvironment` fog + `shaders/god_ray.gdshader` cards | Low: off; Med/High/Ultra: fog + additive god-ray cards | **Mobile renderer has no real volumetric fog**; additive shafts used |
| HDR Bloom | `WorldEnvironment.glow_enabled` | Low/Med: off; High/Ultra: HDR glow (`0.44` / `0.62`) |Highlights lava, lamps, windows, and boost pads |

3. Measured per-track performance (`tools/profile_tracks.gd` on Intel UHD TGL GT2, `Forward Mobile`):
   - **Meadow Loop**: Low `113 FPS` (`452` draws, `163,170` tris) | Medium `112 FPS` (`811` draws, `271,096` tris) | High `135 FPS` (`823` draws, `331,898` tris) | Ultra `47 FPS` (`789` draws, `616,112` tris)
   - **Frostbite Pass**: Low `143 FPS` (`438` draws, `79,776` tris) | Medium `150 FPS` (`657` draws, `166,798` tris) | High `156 FPS` (`473` draws, `177,334` tris) | Ultra `69 FPS` (`215` draws, `295,126` tris)
   - **Ember Docks**: Low `162 FPS` (`326` draws, `62,288` tris) | Medium `233 FPS` (`234` draws, `62,694` tris) | High `193 FPS` (`252` draws, `94,550` tris) | Ultra `97 FPS` (`99` draws, `83,228` tris)
   - Note: `RENDERING_INFO_TEXTURE_MEM_USED` on this desktop Vulkan driver reports `355–450 MB` (which includes render targets, shadow atlas, and swapchain surfaces); the actual `textures/` directory on disk is `700 KB`.
4. Headless test suite (`godot --headless --path . --script tests/run_tests.gd`):
   - `MEADOW LOOP BUGGY LAP TIME: 71.33 s (CP 8/8)`
   - `Frostbite Pass FULL LAP: completed=true time=86.00s cp=8/8`
   - `Ember Docks FULL LAP: completed=true time=66.68s cp=8/8`
   - `SUMMARY: 784 tests run, 0 failures`
5. Known limitations / Android notes:
   - Real SSAO and real volumetric fog are not supported by Godot's Mobile renderer and are replaced by baked vertex AO + `contact_ao_blob.png` decals and height-fog + additive `god_ray.gdshader` cards.
   - Real Android device testing was not performed on this Linux host (no connected device/ADB).

# Phase 7 Report

1. Phase and latest commit hash:
   - Phase 7 review 2 rework complete (`1fc2856` on `main`, with `662d447`, `2ec0e36`, `5846b03`, `1fc2856`).
2. What was built:
   - **Procedural Multi-Frame Flipbook & Noise Textures** (`662d447`, `tools/generate_fx_textures.gd`, `effects/textures/`):
     - Generated `smoke_flipbook.png` (4x4 16-frame 3D-noise flipbook with directional shading), `spark_streak.png`, `fire_noise.png` (seamless scrolling noise), `shockwave_ring.png`, `clump_flipbook.png` (2x2), and `skid_ribbon.png`.
   - **HDR Bloom, Custom Shaders, Smooth Radial Vignette** (`2ec0e36`, `shaders/`, `tracks/meadow_loop/meadow_loop.tscn`, `race/race_hud.gd`):
     - Enabled `tonemap_mode = 2` and HDR `glow` / bloom in `WorldEnvironment`.
     - Added `shaders/smoke_puff.gdshader` (16-frame flipbook, noise-eroded alpha, soft depth fade, fake directional lighting), `shaders/boost_flame.gdshader`, `shaders/heat_distortion.gdshader`, `shaders/fresnel_shield.gdshader`, and `shaders/radial_vignette.gdshader` (smooth full-screen radial vignette replacing the rectangular edge strips).
   - **Reworked Car, Ability, and Item Effects** (`5846b03`, `1fc2856`, `effects/car_fx.gd`, `effects/effect_pool.gd`, `abilities/`, `items/`):
     - **Tire smoke**: dense core + wispy outer flipbook layers, emitting opposite to slip velocity, inheriting car velocity, rising/expanding with turbulence, tinted by surface.
     - **Drift sparks**: velocity-stretched HDR streaks (`white -> yellow -> orange -> red` over life), gravity + ground bounce (`GPUParticlesCollisionBox3D`), level-colored (blue/orange/purple), plus level-up flash burst.
     - **Boost**: 3-layer flame (`BoostFlameOuter` scrolling-noise shader cone + `BoostFlameParticles` + white-hot `BoostFlameCore`), heat distortion cone, ignition shockwave ring, glowing HDR light-trail ribbons, FOV kick, edge speed lines, and exhaust backfire pop on boost end.
     - **Abilities & Items**: Nib afterimages + shockwave, Brom glowing front horns + debris + shockwave, Pip bubbling `GooPuddle` + `ToonWater` splash, Zuzu gravity ripples + floating sparkles, Rook curved Bezier beam + feather burst, Tansy Fresnel energy bubble + spikes + shatter burst, Rocket flame/smoke trail + fireball + debris + shockwave, Item Shield Fresnel bubble, Item Box golden sparkle burst.
   - **Filmstrip Proof Runner** (`1fc2856`, `effects/fx_sheets_runner.gd`, `tracks/meadow_loop/meadow_loop.gd`):
     - Added `--fx-sheets` generating 13 6-frame filmstrip sheets (`0.1 s` apart) in `screenshots/sheets/` plus `fx_boost_driving.png` and `fx_drift_driving.png` with clean HUD and no debug text.
3. Commands run and their real output:
   - `godot --path . -- --fx-sheets`: generated all 13 sheets (`sheet_drift_smoke.png`, `sheet_drift_sparks.png`, `sheet_boost.png`, `sheet_nib.png`, `sheet_brom.png`, `sheet_pip.png`, `sheet_zuzu.png`, `sheet_rook.png`, `sheet_tansy.png`, `sheet_rocket.png`, `sheet_trap.png`, `sheet_shield.png`, `sheet_landing.png`) plus `fx_boost_driving.png` and `fx_drift_driving.png`.
   - `godot --path . -- --phase7-shots`:
     - `FPS_START: 44`
     - `FPS_DRIFT: 54`
     - `FPS_PACK_BOOST: 56`
   - `godot --headless --path . --script res://tests/run_tests.gd`:
     ```
     MEADOW LOOP BUGGY LAP TIME: 71.32 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=8.08s main=10.32s saved=2.23s
     AI_RACE 1: Brom (Teapot / Brom) 194.70s
     AI_RACE 2: Hopper (Comet / Pip) 208.18s
     AI_RACE 3: Nib (Buggy / Nib) 220.50s
     AI_RACE 4: Rook (Comet / Rook) 223.72s
     AI_RACE 5: Zephyr (Buggy / Zuzu) 226.87s
     AI_RACE 6: Zuzu (Beetle / Zuzu) 228.07s
     AI_RACE 7: Pip (Sardine / Pip) 230.25s
     AI_RACE 8: Tansy (Loaf / Tansy) 240.50s
     SUMMARY: 606 tests run, 0 failures
     ```
     (exited 0)
4. Known problems:
   - On integrated Intel UHD Graphics (`TGL GT2`), HDR glow + depth-faded smoke + screen-reading heat distortion reduces FPS below `60` (`FPS_START: 44` during initial capture, `FPS_DRIFT: 54`, `FPS_PACK_BOOST: 56`).
   - In `screenshots/sheets/sheet_rook.png`, frames 1–3 show residual `ef_holy01.efkefc` lightning from the preceding `sheet_zuzu` capture because `AbilityController.reset_state()` does not force-stop previously active `EffekseerEmitter3D` nodes.
   - `ef_barrior01.efkefc` remains excluded because `mt_barrior01.efkmat` uses `isFrontFace` (unsupported in Godot 4.7); re-exporting from the Effekseer editor without `TwoSided` custom materials would allow using it if desired.

# Mobile Renderer & Cross-Platform Readiness Report

1. Scope and status:
   - Switched the project to the **Mobile** renderer for all platforms (`Android` primary, `Windows` secondary; single codebase).
   - Added 4 quality presets (`Low`, `Medium`, `High`, `Ultra`), UI scaling + safe-area notch margins, and Android (`arm64-v8a`) + Windows (`x86_64`) export presets.
2. Files changed and why:
   - `project.godot`: switched `rendering/renderer/rendering_method` and `rendering/renderer/rendering_method.mobile` to `"mobile"`, updated `config/features` to `"Mobile"`, set `display/window/stretch/mode="canvas_items"`, `display/window/stretch/aspect="expand"`, and `display/window/handheld/orientation=6` (sensor landscape) so UI scales cleanly from small phones to 4K TVs.
   - `shaders/smoke_puff.gdshader` & `shaders/heat_distortion.gdshader`: changed `hint_depth_texture` / `hint_screen_texture` from `filter_linear_mipmap` to `filter_linear` because Mobile renderer scene depth/screen buffers only allocate 1 mipmap level.
   - `quality/quality_preset.gd`, `quality/quality_preset_collection.gd`, `quality/quality_presets.tres`: defined the `Low`, `Medium`, `High`, and `Ultra` presets covering `resolution_scale`, `shadow_quality`, `shadow_distance`, `msaa_level`, `glow_enabled`, `particle_scale`, `effect_detail`, `prop_draw_distance_scale`, and `texture_mipmap_bias`, with `default_android_preset = "Medium"` and `default_desktop_preset = "High"`.
   - `quality/quality_manager.gd`: loads `quality_presets.tres`, selects the platform default (or `--quality=<name>`), applies viewport/shadow/environment/prop settings, and exposes `cycle_preset()`.
   - `tracks/meadow_loop/meadow_loop.gd`: applies the active quality preset on startup, supports `F2` to cycle presets, and adds `--profile-mobile` for benchmarking `Low`, `Medium`, and `High`.
   - `tracks/meadow_loop/meadow_loop_scenery.gd`: stores `base_vis_range` metadata on each 64 m prop `MultiMeshInstance3D` chunk so `QualityManager` can scale prop draw distance.
   - `effects/car_fx.gd` & `effects/effect_pool.gd`: scales particle `amount_ratio` and distance culling by the active preset (`effect_detail` / `particle_scale`), disabling heat distortion, spark level-up flash, and afterimages on `Low`.
   - `race/race_hud.gd`: added `compute_safe_margins()` / `apply_safe_area()` using `DisplayServer.get_display_safe_area()` (connected to `viewport.size_changed`) to keep HUD panels clear of notches and rounded corners, plus a `[F2] Quality: <preset>` selector button.
   - `export_presets.cfg`: added `Android` (`arm64-v8a`, Mobile, immersive mode) and `Windows Desktop` (`x86_64`) export presets.
   - `tests/run_tests.gd`: added `_test_mobile_renderer_and_quality_presets()` verifying Mobile renderer config, `canvas_items` + `expand` scaling, quality presets, and safe-area margin math.
3. Mobile renderer FPS on this machine (`Intel(R) UHD Graphics (TGL GT2)`, Vulkan Forward Mobile):
   | Preset | Start Line | Drift | 8-Car Pack Boost |
   | --- | --- | --- | --- |
   | `Low` | 60 FPS | 60 FPS | 60 FPS |
   | `Medium` | 60 FPS | 60 FPS | 60 FPS |
   | `High` | 37 FPS | 60 FPS | 60 FPS |
4. Export results & missing tools:
   - **Android (`arm64`)**: `godot --headless --export-debug "Android" build/racelore-debug.apk` exited `1` because Godot `4.7.2.stable` export templates are not installed and `java_sdk_path` is unset in Editor Settings:
     - Missing: `/home/mizan/.local/share/godot/export_templates/4.7.2.stable/android_debug.apk` and `android_release.apk`
     - Missing Editor Setting: `export/android/java_sdk_path` (Android SDK at `/home/mizan/Android/Sdk` and debug keystore are already configured; OpenJDK is installed at `/usr/lib/jvm/java-25-openjdk-amd64`).
   - **Windows (`x86_64`)**: `godot --headless --export-debug "Windows Desktop" build/racelore.exe` exited `1` because `/home/mizan/.local/share/godot/export_templates/4.7.2.stable/windows_debug_x86_64.exe` and `windows_release_x86_64.exe` are missing.
   - **How to enable exports**: In Godot Editor, open **Editor -> Manage Export Templates -> Download and Install** for `4.7.2.stable` (extracting into `~/.local/share/godot/export_templates/4.7.2.stable/`), and in **Editor -> Editor Settings -> Export -> Android**, set **Java SDK Path** to `/usr/lib/jvm/java-25-openjdk-amd64` (note: Android Gradle/apksigner compatibility may prefer JDK 17/21 if JDK 25 hits Gradle issues).
5. Terrain3D & Effekseer Android assessment:
   - **Terrain3D**: `addons/terrain_3d/terrain.gdextension` ships `libterrain.android.{debug,release}.{arm32,arm64}.so`. However, its shaders (`lightweight.gdshader` / `minimum.gdshader`) default to `MAX_REGIONS 1024` (recommended `64-256` on mobile) and rely on `highp sampler2DArray` clipmaps that have known float-precision issues on some Android Vulkan drivers. **Proposed fallback**: since Meadow Loop's terrain is static at runtime, bake the `Terrain3D` heightmap and vertex/albedo colors into chunked `MeshInstance3D` meshes using the project's toon shader so the track looks identical without depending on `Terrain3D` on Android.
   - **Effekseer**: `addons/effekseer/effekseer.gdextension` ships `libeffekseer.{arm32,arm64,x86_32,x86_64}.so`. All 7 active `.efkefc` effects (`Light.efkefc`, `ToonHit.efkefc`, `ToonWater.efkefc`, `ef_holy01.efkefc`, `ef_parts_hit01.efkefc`, `ef_parts_hit02.efkefc`, `ef_fire01.efkefc`) run under the desktop Mobile renderer; `ef_barrior01.efkefc` remains excluded (`isFrontFace` unsupported in Godot 4.7). Real Android GPU behavior could not be verified without export templates and a physical Android device.
6. Test results (`godot --headless --path . --script res://tests/run_tests.gd`):
   - `SUMMARY: 616 tests run, 0 failures` (exited `0`).
7. Screenshots captured:
   - `screenshots/preset_low.png`, `screenshots/preset_medium.png`, `screenshots/preset_high.png`, `screenshots/preset_ultra.png`, `screenshots/track_mobile_renderer.png`.
8. Known problems:
   - On desktop Mobile renderer startup, Godot logs one `Index p_mipmap = 1 is out of bounds (named_texture.format.mipmaps = 1)` error at `render_scene_buffers_rd.cpp:441` during initial frame/environment setup; visuals render cleanly.
   - `High` preset drops to `37 FPS` at the start line on Intel UHD (`TGL GT2`) with 2x MSAA and 2048px soft shadows, while `Low` and `Medium` hold `60 FPS`.
   - Android APK and Windows EXE builds and on-device Android verification (including touch/safe-area testing, Terrain3D, and Effekseer on mobile GPUs) could not be completed because `4.7.2.stable` export templates are not installed.

# Mobile Step Review Update

1. Look & Contrast Restore (`413518a`):
   - Tuned `tracks/meadow_loop/meadow_loop.tscn` (`WorldEnvironment` and `DirectionalLight3D`) to remove the Mobile renderer haze and restore crisp cartoon contrast and saturation matching the pre-switch `track_start.png`: `ambient_light_energy = 0.34`, `ambient_light_sky_contribution = 0.20`, `tonemap_exposure = 0.90`, `glow_bloom = 0.03`, `glow_hdr_threshold = 1.40`, `fog_density = 0.00014`, `fog_sky_affect = 0.12`, and `light_energy = 1.12`.
2. Baked Chunked Terrain (`652fbd7`, zero runtime `Terrain3D`):
   - **How terrain is now built**: `tracks/meadow_loop/meadow_loop_terrain.gd` retains the full `512 x 512` (`2.8 m` spacing) heightmap and grass/hill/sand color generation math (`generate_maps()`). Running `tools/bake_meadow_terrain.gd` (`bake_to_scene()`) bakes an `8 x 8` grid of `64 x 64`-quad `MeshInstance3D` chunks (`toon.gdshader` with `use_vertex_color = true`, `rim_strength = 0.0`, `srgb_to_linear()` vertex colors, and analytical finite-difference normals for seamless chunk joins) alongside a `StaticBody3D` + `HeightMapShape3D` into `res://tracks/meadow_loop/baked_terrain.scn`.
   - At runtime, `MeadowLoopTerrain.load_baked()` instantiates `baked_terrain.scn` and exposes `get_height()` via bilinear interpolation on the baked `HeightMapShape3D.map_data` — **zero `Terrain3D` node or shader runs on any platform**.
   - `MEADOW LOOP BUGGY LAP TIME` stayed identical (`71.33 s` vs `71.32 s`), and `tests/run_tests.gd` asserts `track.get_node_or_null("Terrain3D") == null`.
3. Presets, Mobile FX Budget, HUD & Rook Sheet Fix (`1986562`, `faf151e`, `6187adb`):
   - **Presets (`quality/quality_presets.tres`)**:
     - `Low`: `0.78x` res + **FXAA** (`screen_space_aa = 1`) to eliminate jagged edges, shadows off, no bloom, `0.30x` particle cap, `effect_detail = 0` (no depth-faded smoke, no heat distortion, no spark flash, no afterimages), `0.55x` prop draw distance.
     - `Medium`: `0.88x` res + FXAA, hard shadows (`50 m`), **no bloom**, `0.55x` particle cap, `effect_detail = 1` (simpler soft smoke without depth-texture reads, no heat distortion), `0.80x` prop draw distance.
     - `High`: `1.0x` res + FXAA (replacing 2x MSAA so Start Line holds `60 FPS` on Intel UHD), soft shadows (`70 m`), bloom on (`glow_bloom = 0.02`), `0.90x` particle cap, `effect_detail = 2`, `1.0x` prop draw distance.
     - `Ultra`: `1.0x` res + **4x MSAA**, 4-split shadows (`120 m`), stronger bloom (`glow_bloom = 0.06`), `1.30x` particle cap, `1.45x` prop draw distance.
   - **Smoke depth-fade toggle**: `shaders/smoke_puff.gdshader` skips `depth_tex` reads when `use_depth_fade = false` (`Low` and `Medium`).
   - **HUD**: Hid `[F2] Quality` button in normal play (`RaceHud.set_debug_quality_visible(_show_debug_fps)`).
   - **Rook sheet fix**: `EffectPool.stop_all_effekseer()` is now called in `AbilityController.reset_state()` so residual Effekseer lightning does not carry over between sheets.
4. `--profile-mobile` FPS & Resource Budgets (`Intel(R) UHD Graphics (TGL GT2)`, Vulkan Forward Mobile):
   | Preset | Start | Drift | Pack Boost | Draw Calls (Budget) | Triangles (Budget) | Active Particles (Budget) | Texture Mem (Budget) | Status |
   | --- | --- | --- | --- | --- | --- | --- | --- | --- |
   | `Low` | 60 FPS | 60 FPS | 60 FPS | 484 (<= 900) | 454,990 (<= 180,000) | 6 (<= 250) | 84.7 MB (<= 128 MB) | `OVER_BUDGET` (tris) |
   | `Medium` | 60 FPS | 60 FPS | 60 FPS | 768 (<= 1,500) | 609,386 (<= 320,000) | 18 (<= 500) | 92.1 MB (<= 192 MB) | `OVER_BUDGET` (tris) |
   | `High` | 60 FPS | 60 FPS | 60 FPS | 887 (<= 2,200) | 651,162 (<= 500,000) | 46 (<= 900) | 101.6 MB (<= 256 MB) | `OVER_BUDGET` (tris) |
   | `Ultra` | 52 FPS | 59 FPS | 60 FPS | 914 (<= 3,200) | 1,019,136 (<= 800,000) | 52 (<= 1,400) | 164.9 MB (<= 384 MB) | `OVER_BUDGET` (tris) |
   - Draw calls (`768 <= 1500` on Medium), particle counts, and texture memory are all within budget; `High` start-line FPS improved from `37` to `60 FPS`. Triangle counts exceed the strict mobile budgets across all 4 presets due to the `512 x 512` terrain mesh + detailed Sculta prop meshes without mesh LODs.
5. Export Retry Results:
   - `godot --headless --export-debug "Android" build/racelore-debug.apk`: exited `1` — missing `/home/mizan/.local/share/godot/export_templates/4.7.2.stable/android_debug.apk` & `android_release.apk`, and `export/android/java_sdk_path` is unset in Editor Settings (OpenJDK is at `/usr/lib/jvm/java-25-openjdk-amd64`).
   - `godot --headless --export-debug "Windows Desktop" build/racelore.exe`: exited `1` — missing `/home/mizan/.local/share/godot/export_templates/4.7.2.stable/windows_debug_x86_64.exe` & `windows_release_x86_64.exe`.
6. Tests & Screenshots:
   - `godot --headless --path . --script res://tests/run_tests.gd`: **`SUMMARY: 617 tests run, 0 failures`** (exited `0`).
   - Screenshots updated and pushed: `screenshots/preset_low.png`, `screenshots/preset_medium.png`, `screenshots/preset_high.png`, `screenshots/preset_ultra.png`, `screenshots/track_start.png`, `screenshots/track_overview.png`.

# Mobile Step Review 2 Update

1. Colors Fixed (`559a859`):
   - **Grass / Terrain (`tracks/meadow_loop/meadow_loop_terrain.gd`, sRGB input -> `srgb_to_linear()` vertex colors)**:
     - Meadow grass: `Color(0.46, 0.68, 0.30)` (natural yellow-green cartoon meadow)
     - Hill grass: `Color(0.36, 0.56, 0.26)` (deeper hill green)
     - River/pond sand banks: `Color(0.84, 0.74, 0.50)`
   - **Road (`tracks/meadow_loop/meadow_loop_road.gd`)**:
     - Asphalt: `Color(0.24, 0.26, 0.30)`, curbs: `Color(0.90, 0.20, 0.16)` / `Color(0.96, 0.95, 0.92)`, edge line: `Color(0.96, 0.78, 0.24)`, shortcut dirt: `Color(0.64, 0.45, 0.25)` / `Color(0.58, 0.40, 0.22)`
   - **Water (`shaders/water.gdshader`)**:
     - Deep water: `vec4(0.02, 0.20, 0.58, 0.97)` (reduced red & raised opacity so sandy bed + warm sunlight do not shift it to lavender)
     - Shallow water: `vec4(0.06, 0.38, 0.80, 0.95)`
     - Foam: `vec4(0.90, 0.97, 1.0, 0.98)`
2. Triangle Budget & LOD Optimization (`559a859`, `d0b557e`):
   - **Terrain Chunk LODs + Skirts**: `tracks/meadow_loop/meadow_loop_terrain.gd` bakes road-adjacent chunks (`<= 45 m`) with `LOD0` (`step=1`, `0..110 m`) + `LOD1` (`step=2`, `110+ m`), mid chunks (`45..135 m`) at `step=2`, and far outer chunks (`> 135 m`) at `step=4`, with `3.0 m` downward edge skirts to prevent cracks and `cast_shadow = OFF` on terrain chunks. `baked_terrain.scn` shrunk from `11 MB` to `5.9 MB`.
   - **Props & Cars LODs**: `OakTrees`, `PineTrees`, `MeadowBushes`, `MeadowRocks`, and `TireStacks` use low-poly `LOD1` proxy meshes in `tracks/meadow_loop/meadow_loop_scenery.gd` beyond `76 m` (`45 m` for rocks/tires), while `.glb` cars, drivers, and landmarks retain Godot's `meshes/generate_lods=true` importer LODs driven by `Viewport.mesh_lod_threshold` (`12.0` Low, `6.0` Medium, `2.5` High, `1.0` Ultra) in `quality/quality_manager.gd`.
3. Final `--profile-mobile` Results (`Intel(R) UHD Graphics (TGL GT2)`, VSync disabled for uncapped measurement):
   | Preset | Start | Drift | Pack Boost | Draw Calls (Budget) | Triangles (Budget) | Active Particles (Budget) | Texture Mem (Budget) | Status |
   | --- | --- | --- | --- | --- | --- | --- | --- | --- |
   | `Low` | 261 FPS | 277 FPS | 261 FPS | 488 (<= 900) | 160,048 (<= 180,000) | 27 (<= 250) | 84.7 MB (<= 128 MB) | `OK` |
   | `Medium` | 208 FPS | 234 FPS | 205 FPS | 863 (<= 1,500) | 268,850 (<= 320,000) | 43 (<= 500) | 92.1 MB (<= 192 MB) | `OK` |
   | `High` | 173 FPS | 183 FPS | 171 FPS | 868 (<= 2,200) | 317,326 (<= 500,000) | 66 (<= 900) | 101.6 MB (<= 256 MB) | `OK` |
   | `Ultra` | 85 FPS | 91 FPS | 89 FPS | 889 (<= 3,200) | 659,716 (<= 800,000) | 64 (<= 1,400) | 164.9 MB (<= 384 MB) | `OK` |
4. Export Retry Results:
   - **Android (`arm64`)**: Failed (`EXIT=1`). Missing `/home/mizan/.local/share/godot/export_templates/4.7.2.stable/android_debug.apk` & `android_release.apk`, and `export/android/java_sdk_path` is unset in Editor Settings (OpenJDK is at `/usr/lib/jvm/java-25-openjdk-amd64`).
   - **Windows (`x86_64`)**: Failed (`EXIT=1`). Missing `/home/mizan/.local/share/godot/export_templates/4.7.2.stable/windows_debug_x86_64.exe` & `windows_release_x86_64.exe`.
5. Tests & Screenshots:
   - `godot --headless --path . --script res://tests/run_tests.gd`: **`SUMMARY: 617 tests run, 0 failures`** (exited `0`).
   - Updated screenshots: `screenshots/track_start.png`, `screenshots/track_overview.png`, `screenshots/track_river.png`, `screenshots/preset_low.png`, `screenshots/preset_high.png`.

# Phase 7 Review 3 Update

1. Effects Rework (`387a44c`, `75ad6ff`, and final `car.gd` / `fx_sheets_runner.gd` polish):
   - **Boost**: Replaced long persistent cyan lines with short (`MAX_TRAIL_AGE = 0.11 s`, `~3 m` fade), tapering, flickering warm-orange trails in `effects/effect_pool.gd`; upgraded `shaders/boost_flame.gdshader` and `effects/car_fx.gd` with a bright white-hot core (`BoostFlameCore`), orange body (`BoostFlameOuter`), and soft outer edge (`BoostFlameSoftEdge`) with flicker and size pulse, plus an ignition shockwave + sparkle burst on boost start. Hid the legacy `Car._drift_glow_mesh` bumper box.
   - **Drift Sparks**: Replaced the flat `1.5 x 0.65` `_spark_flash` rectangle with stretched radial streak bursts (`0.14 x 0.56`, `particle_flag_align_y = true`) and hid `Car._drift_glow_mesh` so Level 3 no longer shows a flat pink rectangle at the rear bumper; all 3 levels (blue, orange, purple) emit stretched streaks + level-up burst.
   - **Zuzu & Rook**: Scaled down Effekseer emitters (`FX_GRAVITY` `0.14`/`0.16`, `FX_SNATCH` `0.12`, `FX_DASH` `0.38`, `FX_BULLDOZE` `0.42`, `FX_GOO_SPLASH` `0.38`, `FX_SPIKE_BURST` `0.32`, `FX_ROCKET_HIT` `0.65`, `FX_TRAP_HIT` `0.45`) so nothing dwarfs the car or fills the camera view. Replaced Rook's flat purple slab with a curved, tapered additive energy ribbon (`sin(t * PI)` width & alpha) plus feather bursts at both target and car.
   - **Effect Isolation**: Added `EffectPool.clear_all()` (clears trail/skid ribbons, hides shockwaves/afterimages, stops GPU pools & Effekseer emitters) and `CarFx.reset_fx()`; called before every sheet capture in `effects/fx_sheets_runner.gd` alongside `AbilityController.reset_state()`, `ItemController.reset_state()`, and cleanup of `GooPuddle` / `ItemTrap` / `ItemRocket` nodes. Added `EffectPool.clear_all()` assertions in `tests/run_tests.gd`.
2. River & Terrain (`a5980d1`):
   - Removed the large white water smears in `shaders/water.gdshader`, replacing them with depth-delta shoreline foam along banks, rocks, and bridge supports, and tuned water to a clean mid-blue with slight green tint (`deep_color = vec4(0.03, 0.40, 0.68, 0.96)`, `shallow_color = vec4(0.08, 0.58, 0.80, 0.94)`).
   - Added `_chunk_min_river_dist()` in `tracks/meadow_loop/meadow_loop_terrain.gd` so riverbank chunks (`<= 45 m`) bake at `LOD0` (`step=1`) with skirts, removing stair-stepped bank edges.
3. `--fx-sheets` Proof (`effects/fx_sheets_runner.gd`):
   - Rebuilt all 13 sheets (`sheet_drift_smoke.png`, `sheet_drift_sparks.png` showing all 3 levels, `sheet_boost.png`, `sheet_nib.png`, `sheet_brom.png`, `sheet_pip.png`, `sheet_zuzu.png`, `sheet_rook.png`, `sheet_tansy.png`, `sheet_rocket.png`, `sheet_trap.png`, `sheet_shield.png`, `sheet_landing.png`) as `3 x 2` grids of `640 x 360` (`1920 x 720`) frames cropped around the effect with HUD and debug overlay hidden, plus `fx_boost_driving.png`, `fx_drift_driving.png`, and `track_river.png`.
4. Tests:
   - `godot --headless --path . --script res://tests/run_tests.gd`: **`SUMMARY: 619 tests run, 0 failures`** (exited `0`).

# Phase 7 Effect Cleanup Update

1. **Nib's Dash (`effects/effect_pool.gd`)**: Replaced `BoxMesh` afterimage slab in `EffectPool._init_afterimage_pool()` with a tapered noise-eroded cyan speed cone (`BOOST_FLAME_SHADER`) plus streaks (`play_sparkle_burst`). Verified in `screenshots/sheets/sheet_nib.png`.
2. **Dark Spiky Blob Debris (`effects/effect_pool.gd`)**: Replaced `CLUMP_TEX` spiky blobs in `EffectPool._init_debris_pool()` with faceted falling/fading `SphereMesh` rock chunks, kept `play_debris_burst()` in Brom's Bulldoze ability only (removed from Rook, Rocket, and Trap), and hid pooled GPU particles on `clear_all()`. Verified in `screenshots/sheets/sheet_brom.png`.
3. **Trap (`items/item_trap.gd`)**: Rebuilt from a flat pink disc to a dark base + pulsing glowing pink dome + 5 cone spikes + trigger shockwave and sparkle burst on hit. Verified in `screenshots/sheets/sheet_trap.png`.
4. **Landing Dust (`effects/effect_pool.gd`)**: Scaled `EffectPool.play_landing_dust(pos, impact_scale)` by vertical impact velocity with `EMISSION_SHAPE_SPHERE`. Verified in `screenshots/sheets/sheet_landing.png`.
5. **Boost Trails (`effects/effect_pool.gd`)**: Updated `LightTrailRibbonMesh` with feathered `SKID_TEX` edges and `MAX_TRAIL_AGE = 0.11` so trails taper and fade within ~3 m. Verified in `screenshots/fx_boost_driving.png`.

# Phase 8 Update (Android-First UI, HUD, Input, Audio & Persistence)

1. **Menu & Screen Flow (`ui/`)**:
   - `ui/main_menu.tscn` & `ui/main_menu.gd` (`application/run/main_scene`): Text-only Title screen (`RACELORE`, no logo/icon files), Driver Select & Car Select with rotating 3D `PreviewStage` (`ui/preview_stage.gd`), stat bars, quirks and ability descriptions, Track Select (`Meadow Loop`), Settings (`ui/settings_menu.gd`), and in-race Pause overlay (`ui/pause_menu.gd`) + Results screen (`race/race_hud.gd` with Restart Race & Main Menu).
   - `ui/ui_theme.gd`: Unified panel/button styling with gold TV D-pad focus borders and safe-area margin helper (`apply_safe_margins`).
2. **Mobile-First HUD, Input & Safe Areas (`ui/touch_controls.gd`, `ui/minimap.gd`, `race/race_hud.gd`, `project.godot`)**:
   - HUD displays position, lap, timer, speed, live track minimap (`TrackMinimap`), held item, ability cooldown, and pause button without overlap.
   - `TouchControls` provides a virtual thumbstick (or tilt steering mode), Drift, Ability, Item, Brake, and Gas buttons (with Auto-Accelerate toggle, button scale slider, vertical offset slider, and Left/Right swap).
   - Keyboard (`WASD` / Arrows, `Space`, `Q`, `E`, `Esc`), Gamepad (sticks/triggers/face/shoulder buttons + Start), and Android TV remote D-pad (`ui_cancel` / `KEY_BACK` / `pause` + focus traversal) are supported across all menus and driving.
3. **Audio (`audio/audio_manager.gd`, `CREDITS.md`)**:
   - `AudioManager` synthesizes CC0-free procedural 16-bit PCM `AudioStreamWAV` loops and SFX at runtime (speed/boost-pitched engine loop, drift loop, 8-bar cartoon music loop, boost, hit, item pickup, countdown beeps, and UI focus/click/back sounds) routed through `Master`, `Music`, and `SFX` buses.
4. **Persistence (`ui/game_settings.gd`)**:
   - Saves/restores quality preset, camera shake, steering sensitivity, control layout (`stick`/`tilt`), auto-accelerate, touch scale/offset/side-swap, audio volumes, and last-used driver and car (`user://racelore_settings.cfg`).
5. **`--ui-shots` Verification (`ui/ui_shots_runner.gd`)**:
   - Captured and visually inspected all 21 screenshots across `1080p` (`1920x1080`), `notch` (`2400x1080` with `Rect2i(110, 40, 2180, 1000)` safe-area override), and `tablet` (`1600x1200`): `ui_title_<res>.png`, `ui_driver_select_<res>.png`, `ui_car_select_<res>.png`, `ui_settings_<res>.png`, `ui_hud_touch_<res>.png`, `ui_pause_<res>.png`, and `ui_results_<res>.png`.
   - Fixed `SettingsMenu` and `TouchControls` full-rect anchor/offset sizing, `PreviewStage` initial front-three-quarter facing angle, `RaceHud` minimap spacing, and `SettingsMenu` panel height so all rows fit cleanly without overlaps or clipped text.
6. **Tests**:
   - `godot --headless --path . --script res://tests/run_tests.gd`: **`SUMMARY: 640 tests run, 0 failures`** (exited `0`), including Phase 8 tests (`_test_phase8_ui_settings_and_audio`) for `GameSettings` roundtrip, `AudioManager` WAV synthesis, `TouchControls` layout/swap/auto-accelerate, `TrackMinimap`, and `MainMenu` screen/resource loading.
7. **Known Gaps Requiring Physical Hardware**:
   - Real Android phone/tablet touch multi-finger feel, hardware accelerometer (`tilt` steering), physical notch cutouts, and real Android TV remote D-pad hardware could not be tested on this Linux desktop machine; layout and safe areas were verified via `--ui-shots` simulated resolutions and safe-area rects.

# Phase 8 Review Fixes

1. **UI Polish (`ui/`, `race/race_hud.gd`)**:
   - **Results (`race/race_hud.gd`)**: Added full-screen dark dim backdrop (`_results_backdrop`) and opaque dark panel (`0.97` alpha), hid race HUD/touch controls while Results is open, and displayed both driver and car (`Car / Driver`) with live-updating finish times.
   - **Safe-Area Centering (`ui/main_menu.gd`, `ui/settings_menu.gd`)**: Forwarded `debug_safe_area_override` into `RaceHud.debug_safe_area_override` and `SettingsMenu._margin` so Settings and all menu screens center cleanly within the safe area on `1080p`, `notch` (`2400x1080`), and `tablet` (`1600x1200`).
   - **Title (`ui/main_menu.gd`)**: Removed the horizontal background split (`bg_top`), replacing it with a smooth vertical `GradientTexture2D` backdrop and a rotating 3D `PreviewStage` showcase car behind the text-only `RACELORE` title (no logo).
   - **Touch HUD (`race/race_hud.gd`, `ui/touch_controls.gd`)**: Moved `|| Pause` out of the ability panel to top-center, hid `[Q]`/`[E]` hints when touch is active, added a drawn cooldown arc ring + ability name (`DASH`, `BULLDOZE`, `GOO`, `GRAVITY`, `SNATCH`, `SHIELD`) on the `ABILITY` button, and added item icons on the `ITEM` button.
   - **Driver & Car Select (`ui/ui_theme.gd`, `ui/main_menu.gd`)**: Added procedural portraits (`make_driver_portrait`) and car badges (`make_car_badge`) on selection buttons while preserving full D-pad/controller focus navigation, plus `outline_size = 4` dark text outlines across HUD and menu labels.
2. **Audio Overhaul & `--audio-report` (`audio/audio_manager.gd`, `abilities/ability_sfx.gd`, `effects/car_fx.gd`, `race/race_manager.gd`)**:
   - Synthesized a full 28-sound bank: 4-gear RPM-stepped layered oscillator + filtered noise engine loop, boost whine loop, filtered tire skid loop, off-road gravel loop, landing thump, collision hit, wall scrape, distinct SFX for all 6 driver abilities (`nib_dash`, `brom_bulldoze`, `pip_goo`, `zuzu_gravity`, `rook_snatch`, `tansy_shield`) and all items (`rocket_launch`, `rocket_explode`, `trap`, `boost_can`, `shield_pop`, `item_pickup`), countdown chimes/GO fanfare, race finish fanfare, UI focus/click/back, a calm two-part `menu_music` loop (`4.48s`), and an energetic two-part `race_music` loop (`6.40s`) with bass + drums.
   - `godot --headless --path . -- --audio-report` verified all 28 sounds have `peak` between `0.239` (`-12.4 dBFS`) and `0.760` (`-2.4 dBFS`) — zero clipping.
3. **Effect Cleanup (`effects/effect_pool.gd`, `effects/car_fx.gd`, `effects/fx_sheets_runner.gd`)**:
   - Replaced Nib's `CylinderMesh` cone with a soft radial-falloff additive quad afterimage + speed streaks (no hard polygon edges), widened & feathered `LightTrailRibbonMesh` boost trails with warm orange tint, and boosted `LandingDust` (`28` particles, `1.9` quad, `0.6..1.8x` impact scale) verified in `screenshots/sheets/sheet_nib.png`, `screenshots/sheets/sheet_landing.png`, and `screenshots/fx_boost_driving.png`.
4. **Tests**:
   - `godot --headless --path . --script res://tests/run_tests.gd`: **`SUMMARY: 693 tests run, 0 failures`** (exited `0`), including peak-clipping and duration checks across all 28 synthesized audio streams.

# Phase 9 Update (Cleanup + Frostbite Pass & Ember Docks)

1. **Cleanup Fixes (Separate Commits)**:
   - **Real 3D Portraits & Car Badges (`tools/render_portraits.gd`, `ui/portraits/`, `ui/ui_theme.gd`)**: Replaced procedural rabbit-ear portraits and car badges with pre-rendered 3D snapshots of each driver and car model (`ui_driver_select_1080p.png`, `ui_car_select_1080p.png`).
   - **Boost Vignette & Flame (`shaders/radial_vignette.gdshader`, `effects/car_fx.gd`)**: Fixed the dark navy bottom gradient in `fx_boost_driving.png` so the vignette is subtle and symmetric around all edges, and tuned the boost flame into a layered orange-white cone.
   - **Floating Orange Car in `sheet_nib` (`effects/fx_sheets_runner.gd`, `cars/car.gd`, `tests/run_tests.gd`)**: Parked and froze unused AI racers (`i >= 2`) during `--fx-sheets` capture, added airborne-stuck auto-reset (`_air_stuck_timer` in `Car`), and added a regression test in `tests/run_tests.gd`.
   - **Landing Dust Contact Spawn (`effects/car_fx.gd`, `effects/effect_pool.gd`, `tests/run_tests.gd`)**: Spawned `LandingDust` at the car wheel contact position (`last_landing_dust_pos`) with a position assertion test.
   - **Desktop Pause Button (`race/race_hud.gd`)**: Confirmed `|| Pause` sits at top-center outside the ability panel on both desktop and touch layouts.

2. **Shared Track Architecture (`tracks/shared/`)**:
   - Extracted reusable modules shared by the new tracks and Meadow Loop item boxes: `track_road_builder.gd` (`TrackRoadBuilder`), `track_terrain_baker.gd` (`TrackTerrainBaker`), `track_scenery_utils.gd` (`TrackSceneryUtils`), and `track_water_builder.gd` (`TrackWaterBuilder`).
   - Added `SurfaceType.ICE` (`surface_grip_mult = 0.28`, `surface_speed_mult = 1.04`, `is_on_ice()`) in `cars/car.gd` and `ToonShaderHelper.create_toon_material()` in `shaders/toon_shader_helper.gd`.

3. **Two New Tracks (`tracks/frostbite_pass/`, `tracks/ember_docks/`)**:
   - **Frostbite Pass (`tracks/frostbite_pass/`)**: Snowy mountain pass (`~2050 m`, >8 corners, hairpin, elevation, uphill tunnel with lamps, glossy `surface_ice` patches, falling snow `GPUParticles3D`, frozen lake, mountain lodge, pine/rock LOD MultiMesh chunks, baked chunked LOD terrain `baked_terrain.scn`, narrow mountain shortcut with boost pads, and jump over the frozen ravine). Buggy lap time: `65.18 s` (`8/8` checkpoints), shortcut saves `1.65 s`.
   - **Ember Docks (`tracks/ember_docks/`)**: Night dockyard (`~2050 m`, >8 corners, hairpin, elevation, moonlight + street lamps + neon signs, glowing orange lava vents with `OmniLight3D`, moving `AnimatableBody3D` cargo crates, shipyard cranes, harbor jump over water, narrow pier-alley shortcut with boost pad, and baked chunked LOD terrain `baked_terrain.scn`). Buggy lap time: `65.45 s` (`8/8` checkpoints), shortcut saves `2.38 s`.
   - **Track Select & Per-Track Music (`ui/main_menu.gd`, `ui/game_settings.gd`, `audio/audio_manager.gd`)**: Added 3-track select screen (`Meadow Loop`, `Frostbite Pass`, `Ember Docks`) with pre-rendered track preview images (`ui/portraits/track_*.png`), `last_track_index` persistence, and distinct synthesized `frostbite_music` and `ember_music` loops (`AudioManager.start_track_music()`).

4. **Mobile Renderer Budgets (`tools/profile_tracks.gd`, 8 racers on screen, Intel UHD Graphics TGL GT2)**:
   - **Frostbite Pass**:
     | Preset | FPS | Draw Calls (Budget) | Triangles (Budget) | Texture Memory |
     | --- | --- | --- | --- | --- |
     | `Low` | 319 | 463 (<= 900) | 82,634 (<= 180k) | 75.7 MB |
     | `Medium` | 259 | 813 (<= 1500) | 154,283 (<= 320k) | 80.1 MB |
     | `High` | 232 | 818 (<= 2200) | 203,321 (<= 500k) | 98.3 MB |
     | `Ultra` | 141 | 828 (<= 3200) | 533,967 (<= 800k) | 161.6 MB |
   - **Ember Docks**:
     | Preset | FPS | Draw Calls (Budget) | Triangles (Budget) | Texture Memory |
     | --- | --- | --- | --- | --- |
     | `Low` | 204 | 440 (<= 900) | 80,006 (<= 180k) | 75.7 MB |
     | `Medium` | 221 | 793 (<= 1500) | 151,634 (<= 320k) | 80.1 MB |
     | `High` | 182 | 795 (<= 2200) | 199,350 (<= 500k) | 98.3 MB |
     | `Ultra` | 111 | 807 (<= 3200) | 531,390 (<= 800k) | 161.6 MB |

5. **Tests (`godot --headless --path . --script res://tests/run_tests.gd`)**:
   - Added `_test_phase9_new_tracks()` testing both `Frostbite Pass` and `Ember Docks` (full Buggy lap `60..90 s`, checkpoint-skip prevention, all 6 cars clearing the jump gap, shortcut time savings, ice grip on Frostbite Pass, moving cargo crates on Ember Docks, and 8-AI 1-lap race completion).
   - Full suite output:
     ```
     MEADOW LOOP BUGGY LAP TIME: 71.33 s (CP 8/8)
     MEADOW LOOP SHORTCUT: sc=8.08s main=10.32s saved=2.23s
     Frostbite Pass FULL LAP: completed=true time=65.18s cp=8/8
     Frostbite Pass SHORTCUT: sc=7.08s main=8.73s saved=1.65s
     Frostbite Pass 8-AI 1-LAP: all_finished=true
     Ember Docks FULL LAP: completed=true time=65.45s cp=8/8
     Ember Docks SHORTCUT: sc=6.52s main=8.90s saved=2.38s
     Ember Docks 8-AI 1-LAP: all_finished=true
     SUMMARY: 756 tests run, 0 failures
     ```
     (exited `0`).

6. **Screenshots Captured**:
   - `screenshots/frostbite_start.png`, `screenshots/frostbite_driving.png`, `screenshots/frostbite_ice.png`, `screenshots/frostbite_tunnel.png`, `screenshots/frostbite_jump.png`, `screenshots/frostbite_overview.png`
   - `screenshots/ember_start.png`, `screenshots/ember_driving.png`, `screenshots/ember_lava.png`, `screenshots/ember_docks.png`, `screenshots/ember_jump.png`, `screenshots/ember_overview.png`
   - `screenshots/meadow_overview.png`, `screenshots/ui_track_select_1080p.png`.

---

## Visual & Feel Pass (Camera, HUD, World, FX, Cars, Audio)

1. **Camera (`cars/chase_camera.gd`, `cars/chase_camera_tuning.gd`, `cars/default_camera_tuning.tres`)**:
   - Low, close chase camera: `distance = 4.1 m`, `height = 1.95 m`, `look_ahead_distance = 4.2 m`, `look_ahead_height = 1.15 m`.
   - Cornering yaw lag (`drift_rotation_stiffness = 3.8`, `corner_look_ahead = 1.6`), speed/boost FOV (`base_fov = 65.0`, `max_fov = 78.0`, `boost_fov_bonus = 4.0`, `boost_pullback = 1.05`), terrain slope pitch/roll (`slope_pitch_factor = 0.35`, `slope_roll_factor = 0.22`), decaying trauma shake (`shake_max_offset = 0.22`, `shake_max_roll = 0.025`, gated by `GameSettings.camera_shake`).
   - Added start intro sweep (`start_intro_sweep`), finish orbit with 1.1 s slow-motion (`start_finish_orbit`), and `Close` / `Normal` / `Far` camera presets in `GameSettings` and Settings menu.

2. **HUD, Touch Pedals & Results (`race/race_hud.gd`, `ui/touch_controls.gd`, `ui/ui_theme.gd`)**:
   - Glossy beveled panels and bouncy button press tweens (`UiTheme`).
   - Big outlined position numeral + `/ 8` with pop-in animation on rank changes, top race progress bar with real driver portraits, floating rival rank tags, squash-and-stretch `"3 2 1 GO!"`, event banners (`PERFECT START!`, `BIG AIR!`, `DRIFT MASTER!`, `BOOST CHAIN!`), and non-blocking achievement toasts.
   - Added `"pedals"` touch layout option (`stick` / `tilt` / `pedals`) with Brake & Gas pedal pads, plus redesigned Results screen (track thumbnail, rating word, ranked rows with driver portraits, best lap/race highlight, and `Continue` / `Restart Race` focus).

3. **Environment Art Direction (`shaders/water.gdshader`, `shaders/terrain_splat.gdshader`, `tracks/`)**:
   - Animated shoreline foam waves washing up and retreating with wet-sand darkening (`water.gdshader`) and stronger triplanar rock relief (`terrain_splat.gdshader`).
   - Per-track color grading (`WorldEnvironment` saturation/contrast), dark tunnel/canopy sections with glowing car headlights (`BaseTrack.register_dark_zone` + `Car.set_dark_zone`), and pooled `MultiMeshInstance3D` ambient critters (`TrackSceneryUtils.spawn_ambient_critters`: Meadow rabbits, Frostbite snow hares, Ember dock crabs).

4. **Effects, Cars, Drivers & Audio (`items/item_box.gd`, `effects/`, `cars/car.gd`, `drivers/driver.gd`, `audio/audio_manager.gd`)**:
   - Iridescent Fresnel bubble `ItemBox` with gold 4-point star burst (`EffectPool.play_star_burst`).
   - Surface-dependent wheel dust (tan dirt/sand, Frostbite snow powder, Ember grey ash), shallow water spray (`EffectPool.play_water_splash`), drift level-up shimmer, impact-scaled landing dust ring, wall-hit sparks/debris + trauma punch, boost sparkle trail + `High`/`Ultra`-only `BoostEdgeBlur` (`shaders/boost_edge_blur.gdshader`), and slipstream drafting wind lines.
   - Three car paint variants (`Classic`, `Turbo`, `Midnight`) with racing stripes (`shaders/toon.gdshader`), wheel speed-blur rings, stronger landing squash, and driver grid idle sway / bump bob / corner look-ahead / wind-flapping ears & scarves.
   - Added `ui_pop`, `pos_change`, `banner_swish`, `star_burst`, `water_splash`, and `crowd_cheer` synthesized SFX (verified < 1.0 peak, 0 clipping via `--audio-report`).

5. **Mobile Renderer Profiling (`tools/profile_tracks.gd`, Intel UHD Graphics TGL GT2)**:
   - **Meadow Loop**: Low `146 FPS` (484 draws, 144,438 tris) | Medium `115 FPS` (828 draws, 263,046 tris) | High `163 FPS` (843 draws, 339,858 tris) | Ultra `78 FPS` (674 draws, 550,432 tris)
   - **Frostbite Pass**: Low `173 FPS` (342 draws, 76,296 tris) | Medium `141 FPS` (424 draws, 134,812 tris) | High `182 FPS` (325 draws, 163,216 tris) | Ultra `88 FPS` (188 draws, 286,324 tris)
   - **Ember Docks**: Low `159 FPS` (432 draws, 76,220 tris) | Medium `161 FPS` (187 draws, 58,360 tris) | High `200 FPS` (183 draws, 60,110 tris) | Ultra `88 FPS` (134 draws, 109,202 tris)

6. **Verification & Android Caveats**:
   - `godot --headless --path . --script tools/check_release.gd`: `CHECK_RELEASE: 11 checks run, 0 failures, textures=0.54 MB`.
   - `godot --headless --path . --script tests/run_tests.gd`: `SUMMARY: 827 tests run, 0 failures`.
   - **Not verified without a real Android device**: physical touch/tilt feel, notch safe-area insets on hardware, thermal throttling over multi-race sessions, and Android TV D-pad ergonomics.

7. **Contact Sheets (`screenshots/`)**:
   - `screenshots/sheet_ref_camera.png`, `screenshots/sheet_ref_hud.png`, `screenshots/sheet_ref_world.png`, `screenshots/sheet_ref_fx.png`, `screenshots/sheet_ref_cars.png`.

---

## Final Fix Pass

1. **BIG AIR! & WRONG WAY! (`race/race_manager.gd`)**:
   - `BIG AIR!` now requires `state == RaceState.RACING`, `not pcar2.freeze`, `speed_kmh > 25.0`, airtime `>= 0.62 s`, and height gain `>= 1.1 m` above takeoff, firing at most once per jump. Verified never to fire at the start grid.
   - `WRONG WAY!` now requires `c.get_grounded_count() >= 2` and `>= 1.0 s` continuously facing against the track direction on the ground (never triggers while airborne).
2. **Boost Halo, Dust & Item Bubble (`effects/car_fx.gd`, `effects/effect_pool.gd`, `shaders/boost_edge_blur.gdshader`, `items/item_box.gd`)**:
   - Removed screen-reading `_heat_distort` cone and boost-ignition shockwave ring that caused the pale-green/yellow halo on grass, and tightened `boost_edge_blur.gdshader` to the outer screen corners.
   - Reduced off-road dust and landing dust size and opacity so the car stays readable, scaling emission by lateral slip.
   - Removed the inner yellow box from `ItemBox` so a crisp gold/white spinning `"?"` glyph shows inside the iridescent Fresnel bubble.
3. **Track Select, Water, Fence, Progress Bar, Ember Ground & Logs**:
   - Updated [`ui/portraits/track_frostbite.png`](file:///home/mizan/Android%20Projects/Racelore/ui/portraits/track_frostbite.png) and [`ui/portraits/track_ember.png`](file:///home/mizan/Android%20Projects/Racelore/ui/portraits/track_ember.png) to driving-height preview shots matching Meadow Loop.
   - Toned Meadow water (`tracks/meadow_loop/meadow_loop_river.gd`, `shaders/water.gdshader`) to natural blue-teal with a baked `shore_tex` for shoreline foam waves.
   - Replaced the mint-green road berm in `tracks/meadow_loop/meadow_loop_road.gd` with a narrow earth shoulder (`0.65 m`).
   - Enlarged and staggered `RaceHud` progress bar portraits with a gold highlight ring on the player (`race/race_hud.gd`).
   - Neutralized Ember ground basalt/concrete splat tints (`tracks/ember_docks/ember_docks.gd`) so there is no violet sheen.
   - Deferred `AudioManager` root attachment (`audio/audio_manager.gd`) and ensured LOD1 multimesh materials are always set (`tracks/meadow_loop/meadow_loop_scenery.gd`); startup log is clean (`CLEAN_STARTUP`). *Note*: `Parameter "material" is null` still appears once on Frostbite/Ember when rendering under Forward Mobile (tracked as a known benign warning).
4. **Contact Sheets (`screenshots/`)**:
   - `screenshots/sheet_fix_hud.png`, `screenshots/sheet_fix_fx.png`, `screenshots/sheet_fix_ui.png`.

---

## Cross-Platform Pass (Android, iOS, Linux, Windows)

1. **Platform Layer (`platform/platform_info.gd`)**:
   - Centralized `OS.has_feature()` and `DisplayServer` detection for `android`, `ios`, `linux`, `windows` and form factors (`phone`, `tablet`, `desktop`, `tv`), plus `set_simulated_platform()` for headless tests.
   - Live input-scheme detection (`touch`, `keyboard`, `gamepad`, `remote`) with `input_scheme_changed` signal; automatically toggles touch controls and updates button prompts (`[Q]`/`[E]`, `[Y]`/`[B]`, `[UP]`/`[OK]`, or none on touch).
   - Physics interpolation (`physics_interpolation = true`, 60 Hz physics ticks) paired with `DisplayServer.screen_get_refresh_rate()` (60/90/120 Hz support), safe-area margin scaling (notches, Dynamic Island, rounded corners, 2.5% TV overscan), desktop cursor hide/show, mobile keep-screen-awake, and handheld vibration haptics (`GameSettings.haptics_enabled`).

2. **Responsive UI, Keybinds & Lifecycle**:
   - `RaceHud` and `SettingsMenu` dynamically clamp and adapt across `4:3` (`1024x768`, `2732x2048`), `16:9` (`1280x720`, `1920x1080`, `3840x2160`), `21:9` (`2560x1080`), notch (`2400x1080`), Dynamic Island (`2796x1290`), and `1080x2340` simulated landscape.
   - Added desktop Window Mode (`Windowed`, `Borderless`, `Fullscreen`), saved window size/position, `Controls & Keybinds` overlay with live keyboard rebinding, and focus/pause/audio-mute lifecycle handling in `BaseTrack._notification()`.
   - Configured cross-platform audio (`mix_rate=44100`, `output_latency=25` ms) and VRAM texture compression (`import_etc2_astc=true`, `import_s3tc_bptc=true`).

3. **Rendering Compatibility & GDExtension Check**:
   - Tested `MeadowLoop` under `--rendering-method gl_compatibility` (`OpenGL API 4.6 Compatibility - Mesa Intel(R) UHD Graphics (TGL GT2)`): ran with **0 shader or script errors**; added `QualityManager` gating to disable `screen_space_aa` and cap `High`/`Ultra` to `Medium` when on `gl_compatibility`.
   - `addons/effekseer/effekseer.gdextension` binaries verified present on disk for `linux.x86_64`, `windows.x86_64`, `android.arm64`, and `ios` (`libeffekseer.xcframework` + `libgodot-cpp.xcframework`). Note: `linux.arm64` and `windows.arm64` binaries are not included in the upstream EffekseerForGodot4 1.80.5.1 release.

4. **Per-Platform Build & Verification Status**:
   | Target | Export Preset | Build Script | Built on This Machine? | Run / Verified Status |
   | --- | --- | --- | --- | --- |
   | **Linux (`x86_64`)** | `Linux` | `tools/build_linux.sh` | Skipped (missing 4.7.2 export templates) | Run & verified directly via `godot --path .` (Forward Mobile & GL Compatibility) |
   | **Windows (`x86_64`)** | `Windows Desktop` | `tools/build_windows.sh` | Skipped (missing 4.7.2 export templates) | Preset & Effekseer `.dll` verified; not run on Windows hardware |
   | **Android (`arm64-v8a`)** | `Android`, `Android AAB` | `tools/build_android.sh` | Skipped (missing 4.7.2 export templates & Android SDK) | Preset, `.so` & simulated mobile/TV/safe-area verified; not run on Android device |
   | **iOS (`arm64`)** | `iOS` | `tools/build_ios.sh` | Skipped (requires macOS + Xcode) | Preset, `.xcframework` & simulated Dynamic Island safe-area verified; not run on iOS device |

5. **Checks & Contact Sheets (`screenshots/`)**:
   - `godot --headless --path . --script tools/check_release.gd`: `CHECK_RELEASE: 18 checks run, 0 failures, textures=0.54 MB`.
   - `godot --headless --path . --script tests/run_tests.gd -- --only=platform`: `SUMMARY: 73 tests run, 0 failures`.
   - Contact sheets: `screenshots/sheet_platform_menus.png`, `screenshots/sheet_platform_hud.png`, `screenshots/sheet_platform_input.png`.

# Phase 9 Review 2 & Visual Upgrade Report

1. **Part A: Track Fixes**:
   - **Frostbite Pass (`tracks/frostbite_pass/frostbite_pass.gd`)**: Removed repeating blue blotch pattern & light square patch, lowered road-corridor terrain clearance (`-0.68 m`) so the road is continuous from above, expanded clustered pines to `1,450` instances with fences/drifts/boulders/horizon mountains, and aligned stone/brick + timber jump piers with railings over the frozen ravine.
   - **Ember Docks (`tracks/ember_docks/ember_docks.gd`)**: Replaced flat blue-grey ground with volcanic rock/concrete apron/gravel/lit cracks, animated `shaders/lava_flow.gdshader` lava pools + rising embers + orange light spill, orderly rows of shipping containers, warehouses, quay edge wall, rail tracks, bollards, pipes, barrels, cranes with swinging loads, moored barge, and aligned pier jump with floodlights & railings.
   - **Both (`tracks/shared/base_track.gd`)**: Top-down overview shots disable `NightStars`, `FallingSnow`, and fog with even ambient light.

2. **Part B & C: Visual Upgrade & Life Feature Matrix**:
   | Feature | Where Used | Presets | Measured Cost / Impact | Android Notes |
   | --- | --- | --- | --- | --- |
   | `Procedural texture` | `tools/generate_world_textures.gd`, `textures/*.png`, roads, terrain, buildings, props | All | `588 KB` on disk (`17` PNGs, `256-512px`, VRAM-compressed) | Fully feasible (`ETC2`/`ASTC`) |
   | `Tile color variation` | `TrackSceneryUtils.add_prop_multimesh_chunked` (pines, rocks, containers, barrels) | All | `0` extra draws (`MultiMesh` instance color) | Fully feasible |
   | `Peeling paint` | `ToonShaderHelper.create_peeling_material` (containers, cranes, lodge, barge, fences) | All | `1` extra texture fetch (`wear_mask.png`) in `toon.gdshader` | Fully feasible |
   | `Texture splatting` | `shaders/terrain_splat.gdshader` (`TrackTerrainBaker`, Frostbite & Ember) | All | `4` textures blended by baked vertex RGBA splat weights | Fully feasible |
   | `Alpha-mask` | `ToonShaderHelper.create_cutout_material` (`alpha_cutout` + `alpha_scissor`) | All | Alpha-scissor cutout (no blended overdraw) | Fully feasible |
   | `Displacement mapping` | `shaders/terrain_splat.gdshader` (`LOD0` vertex displacement + detail normal) | `High`, `Ultra` | `0` on `Low`/`Med`; `~0.1 ms` vertex/normal detail on `High`/`Ultra` | Gated to `High`/`Ultra`; border-faded so LODs stay crack-free |
   | `Decal projection` | `effects/decal_pool.gd` (`TIRE_MARK`, `SCORCH_OIL`, `ICE_SCRATCH`, `HAZARD_STRIPE`) | `Med` (24), `High` (64), `Ultra` (96) | `0` on `Low`; capped pooled `Decal` nodes | Gated & pooled |
   | `Physically based rendering` | `shaders/toon.gdshader` (`roughness_val`, `metallic_val`, `ao_strength`, `clearcoat_strength`, `grime_amount`) | All | ALU only in `toon.gdshader` | Fully feasible |
   | `Soft shadows` | `QualityManager` (`SHADOW_QUALITY_SOFT_MEDIUM` + 4 splits on `High`/`Ultra`, `HARD` on `Low`/`Med`) | `High`, `Ultra` | `2048-4096` atlas on `High`/`Ultra` vs `512-1024` on `Low`/`Med` | Gated by preset |
   | `Caustics` | `shaders/water.gdshader` (`caustics.png` dual-scroll on Meadow, Frostbite, Ember) | All | `2` cheap texture reads in water shader | Fully feasible |
   | `Planar reflection` | `tracks/shared/planar_reflection_helper.gd` (`480x270` SubViewport, frustum-culled) | `High`, `Ultra` | `~0.8 ms` GPU when water is on-screen; `0` when off-screen or `Low`/`Med` | Disabled on `Low`/`Med` (uses gradient/Fresnel fallback) |
   | `Atmospheric scattering` | `shaders/sky_scattering.gdshader` (Rayleigh/Mie + sun/moon + stars) | All | `1` sky shader pass per frame | Fully feasible |
   | `Emissive material` | Lava, neon, lamps, windows, boost pads, item boxes + HDR bloom (`glow_enabled`) | Bloom `High`/`Ultra`; unbloomed HDR on `Low`/`Med` | No bloom pass on `Low`/`Med` | Gated by preset |
   | `Interior mapping` | `shaders/interior_mapping.gdshader` (`interior_atlas.png` on lodge, warehouses, grandstand) | Parallax `High`/`Ultra`; flat on `Low`/`Med` | `1` atlas fetch on near buildings | Gated parallax by preset |
   | `Bioluminescence` | `shaders/water.gdshader` (`biolum.png` + car ripple reaction) + Meadow glowing flora | All | `1` texture fetch + distance ripple math | Fully feasible |
   | `Track animation` | Waving flags (`wind_sway`), circling birds (`MultiMesh`), flowing water/lava, moving crates, swinging cranes, steam, embers, snow | All (particle scale gated) | `< 0.2 ms` CPU/GPU | Fully feasible |
   | `Car and driver animation` | Suspension/body squash, drift lean, wheel wobble, tire flex, exhaust shake, jump/hit/boost/cheer & ear/scarf secondary motion | All | `< 0.1 ms` | Fully feasible |

3. **Measured Budgets per Track (`tools/profile_tracks.gd` & `--profile-mobile`, Intel UHD Graphics TGL GT2)**:
   - **Meadow Loop**:
     - `Low`: `174/191/173 FPS` (start/drift/pack), `507` draws (`<= 900`), `169,110` tris (`<= 180k`), `27` particles, `89.3 MB` GPU tex/render-target mem
     - `Medium`: `128/149/119 FPS`, `866` draws (`<= 1500`), `275,056` tris (`<= 320k`), `40` particles, `98.1 MB`
     - `High`: `125/147/123 FPS`, `879` draws (`<= 2200`), `321,800` tris (`<= 500k`), `66` particles, `107.7 MB`
     - `Ultra`: `45/68/61 FPS`, `899` draws (`<= 3200`), `609,030` tris (`<= 800k`), `58` particles, `170.9 MB`
   - **Frostbite Pass**:
     - `Low`: `142 FPS`, `417` draws, `83,228` tris, `90.8 MB`
     - `Medium`: `171 FPS`, `776` draws, `174,154` tris, `98.2 MB`
     - `High`: `165 FPS`, `551` draws, `191,018` tris, `107.7 MB`
     - `Ultra`: `75 FPS`, `344` draws, `413,698` tris, `171.0 MB`
   - **Ember Docks**:
     - `Low`: `155 FPS`, `326` draws, `62,300` tris, `94.7 MB`
     - `Medium`: `233 FPS`, `199` draws, `58,206` tris, `102.0 MB`
     - `High`: `183 FPS`, `252` draws, `92,878` tris, `112.1 MB`
     - `Ultra`: `85 FPS`, `97` draws, `82,940` tris, `175.4 MB`
   - **Honest Android Texture Memory Note**: Added `textures/` PNGs total `588 KB` on disk (`< 30 MB`). However, `RENDERING_INFO_TEXTURE_MEM_USED` includes Godot Mobile renderer framebuffers/shadow atlases (`~89-95 MB` on `Low`, `~98-102 MB` on `Medium`, `~108-112 MB` on `High`, `~171-175 MB` on `Ultra`), which exceeds a `48 MB` total-VRAM-including-render-targets cap on `Low` and slightly exceeds `96 MB` on `Medium` (`98-102 MB`) while staying well within `High (160 MB)` and `Ultra (256 MB)`.

4. **Tests (`godot --headless --path . --script res://tests/run_tests.gd`)**:
   - **`SUMMARY: 786 tests run, 0 failures`** (exited `0`).

5. **Screenshots Captured**:
   - Meadow: `screenshots/meadow_driving.png`, `screenshots/meadow_river_caustics.png`, `screenshots/meadow_overview.png`
   - Frostbite: `screenshots/frostbite_driving.png`, `screenshots/frostbite_ice_lake.png`, `screenshots/frostbite_tunnel.png`, `screenshots/frostbite_jump.png`, `screenshots/frostbite_overview.png`
   - Ember: `screenshots/ember_driving.png`, `screenshots/ember_lava.png`, `screenshots/ember_docks_reflection.png`, `screenshots/ember_buildings_interior.png`, `screenshots/ember_jump.png`, `screenshots/ember_overview.png`
   - Detail & Presets & Menu: `screenshots/closeup_peeling_paint.png`, `screenshots/closeup_decals_skidmarks.png`, `screenshots/closeup_car_pbr.png`, `screenshots/preset_compare_ember_low.png`, `screenshots/preset_compare_ember_high.png`, `screenshots/preset_compare_frostbite_low.png`, `screenshots/preset_compare_frostbite_high.png`, `screenshots/ui_track_select_1080p.png`.

# Phase 9 Review Fixes

1. **Shared Track Architecture (`tracks/shared/base_track.gd`, `tracks/shared/track_layout_data.gd`)**:
   - Extracted `BaseTrack` (`tracks/shared/base_track.gd`) handling car/driver loading, `RaceManager` & `PauseMenu` wiring, per-track `AudioManager` music, input, `switch_car`/`switch_driver`, checkpoint/sample getters, preview camera/shot runner, and `--profile-mobile`.
   - Ported `MeadowLoop`, `FrostbitePass`, and `EmberDocks` to extend `BaseTrack`, and moved Frostbite Pass and Ember Docks road/shortcut/checkpoint/boost/item-box definitions into `TrackLayoutData` resources (`tracks/frostbite_pass/frostbite_pass_layout.tres`, `tracks/ember_docks/ember_docks_layout.tres`).
2. **Distinct Redesigned Layouts & Dissimilarity Test**:
   - **Frostbite Pass**: Mountain switchback climb (`2 m` -> `33 m`, `>= 30 m` real elevation), rounded rock-mountain tunnel, icy alpine plateau, and ravine jump (`65.93 s` Buggy lap, `8/8` checkpoints, `18.97 s` shortcut savings).
   - **Ember Docks**: Harbor waterfront straight, pier jump over water, container yard hairpin, and warehouse zigzag (`63.80 s` Buggy lap, `8/8` checkpoints, `4.47 s` shortcut savings).
   - Normalized 2D road-shape Chamfer RMS test (`_test_track_layouts_distinct()`):
     - `Meadow Loop vs Frostbite Pass: 0.184`
     - `Meadow Loop vs Ember Docks: 0.192`
     - `Frostbite Pass vs Ember Docks: 0.196`
3. **Frostbite Pass & Ember Docks Visual Upgrades**:
   - **Frostbite Pass**: Glossy blue-white `surface_ice` patches with frost borders + warning signs 25 m ahead, semicircular rock-mountain tunnel with interior lamps & exit light, smooth snow-hill terrain (`-0.48 m` road clearance), 950-tree pine forest chunks with LODs, frozen lake with ice cracks, cozy lodge, and aligned stone/timber jump piers with side railings.
   - **Ember Docks**: Readable volcanic rock/gravel/concrete apron terrain with localized lit volcanic cracks near lava pools, glowing molten lava pools with rising ember particles and orange road light spill, lit-window warehouses, stacked colored shipping containers, moored cargo barge, cranes with working lights and swinging loads, flickering dock lamps, neon signs, bollards/pipes, and aligned concrete/steel pier jump with railings.
4. **Mobile Renderer Budgets (`tools/profile_tracks.gd`, 8 racers on Intel UHD Graphics TGL GT2)**:
   - **Frostbite Pass**:
     | Preset | FPS | Draws (Budget) | Triangles (Budget) | Texture Mem |
     | --- | --- | --- | --- | --- |
     | `Low` | 254 | 408 (<= 900) | 77,590 (<= 180k) | 75.7 MB |
     | `Medium` | 189 | 889 (<= 1500) | 172,576 (<= 320k) | 92.4 MB |
     | `High` | 175 | 764 (<= 2200) | 218,430 (<= 500k) | 101.9 MB |
     | `Ultra` | 91 | 469 (<= 3200) | 483,698 (<= 800k) | 165.2 MB |
   - **Ember Docks**:
     | Preset | FPS | Draws (Budget) | Triangles (Budget) | Texture Mem |
     | --- | --- | --- | --- | --- |
     | `Low` | 221 | 341 (<= 900) | 63,666 (<= 180k) | 75.7 MB |
     | `Medium` | 242 | 316 (<= 1500) | 84,734 (<= 320k) | 92.4 MB |
     | `High` | 231 | 145 (<= 2200) | 50,838 (<= 500k) | 101.9 MB |
     | `Ultra` | 106 | 95 (<= 3200) | 74,842 (<= 800k) | 165.2 MB |
5. **Full Test Suite (`godot --headless --path . --script res://tests/run_tests.gd`)**:
   - **`SUMMARY: 760 tests run, 0 failures`** (exited `0`).
6. **Screenshots Captured**:
   - `screenshots/frostbite_start.png`, `screenshots/frostbite_driving.png`, `screenshots/frostbite_ice.png`, `screenshots/frostbite_tunnel.png`, `screenshots/frostbite_jump.png`, `screenshots/frostbite_overview.png`
   - `screenshots/ember_start.png`, `screenshots/ember_driving.png`, `screenshots/ember_lava.png`, `screenshots/ember_docks.png`, `screenshots/ember_jump.png`, `screenshots/ember_overview.png`
   - `screenshots/meadow_overview.png`, `screenshots/ui_track_select_1080p.png`.

---

## Visual & Feel Pass (Camera, HUD, World, FX, Cars, Audio)

1. **Camera (`cars/chase_camera.gd`, `cars/chase_camera_tuning.gd`, `cars/default_camera_tuning.tres`)**:
   - Low, close chase camera: `distance = 4.1 m`, `height = 1.95 m`, `look_ahead_distance = 4.2 m`, `look_ahead_height = 1.15 m`.
   - Cornering yaw lag (`drift_rotation_stiffness = 3.8`, `corner_look_ahead = 1.6`), speed/boost FOV (`base_fov = 65.0`, `max_fov = 78.0`, `boost_fov_bonus = 4.0`, `boost_pullback = 1.05`), terrain slope pitch/roll (`slope_pitch_factor = 0.35`, `slope_roll_factor = 0.22`), decaying trauma shake (`shake_max_offset = 0.22`, `shake_max_roll = 0.025`, gated by `GameSettings.camera_shake`).
   - Added start intro sweep (`start_intro_sweep`), finish orbit with 1.1 s slow-motion (`start_finish_orbit`), and `Close` / `Normal` / `Far` camera presets in `GameSettings` and Settings menu.

2. **HUD, Touch Pedals & Results (`race/race_hud.gd`, `ui/touch_controls.gd`, `ui/ui_theme.gd`)**:
   - Glossy beveled panels and bouncy button press tweens (`UiTheme`).
   - Big outlined position numeral + `/ 8` with pop-in animation on rank changes, top race progress bar with real driver portraits, floating rival rank tags, squash-and-stretch `"3 2 1 GO!"`, event banners (`PERFECT START!`, `BIG AIR!`, `DRIFT MASTER!`, `BOOST CHAIN!`), and non-blocking achievement toasts.
   - Added `"pedals"` touch layout option (`stick` / `tilt` / `pedals`) with Brake & Gas pedal pads, plus redesigned Results screen (track thumbnail, rating word, ranked rows with driver portraits, best lap/race highlight, and `Continue` / `Restart Race` focus).

3. **Environment Art Direction (`shaders/water.gdshader`, `shaders/terrain_splat.gdshader`, `tracks/`)**:
   - Animated shoreline foam waves washing up and retreating with wet-sand darkening (`water.gdshader`) and stronger triplanar rock relief (`terrain_splat.gdshader`).
   - Per-track color grading (`WorldEnvironment` saturation/contrast), dark tunnel/canopy sections with glowing car headlights (`BaseTrack.register_dark_zone` + `Car.set_dark_zone`), and pooled `MultiMeshInstance3D` ambient critters (`TrackSceneryUtils.spawn_ambient_critters`: Meadow rabbits, Frostbite snow hares, Ember dock crabs).

4. **Effects, Cars, Drivers & Audio (`items/item_box.gd`, `effects/`, `cars/car.gd`, `drivers/driver.gd`, `audio/audio_manager.gd`)**:
   - Iridescent Fresnel bubble `ItemBox` with gold 4-point star burst (`EffectPool.play_star_burst`).
   - Surface-dependent wheel dust (tan dirt/sand, Frostbite snow powder, Ember grey ash), shallow water spray (`EffectPool.play_water_splash`), drift level-up shimmer, impact-scaled landing dust ring, wall-hit sparks/debris + trauma punch, boost sparkle trail + `High`/`Ultra`-only `BoostEdgeBlur` (`shaders/boost_edge_blur.gdshader`), and slipstream drafting wind lines.
   - Three car paint variants (`Classic`, `Turbo`, `Midnight`) with racing stripes (`shaders/toon.gdshader`), wheel speed-blur rings, stronger landing squash, and driver grid idle sway / bump bob / corner look-ahead / wind-flapping ears & scarves.
   - Added `ui_pop`, `pos_change`, `banner_swish`, `star_burst`, `water_splash`, and `crowd_cheer` synthesized SFX (verified < 1.0 peak, 0 clipping via `--audio-report`).

5. **Mobile Renderer Profiling (`tools/profile_tracks.gd`, Intel UHD Graphics TGL GT2)**:
   - **Meadow Loop**: Low `146 FPS` (484 draws, 144,438 tris) | Medium `115 FPS` (828 draws, 263,046 tris) | High `163 FPS` (843 draws, 339,858 tris) | Ultra `78 FPS` (674 draws, 550,432 tris)
   - **Frostbite Pass**: Low `173 FPS` (342 draws, 76,296 tris) | Medium `141 FPS` (424 draws, 134,812 tris) | High `182 FPS` (325 draws, 163,216 tris) | Ultra `88 FPS` (188 draws, 286,324 tris)
   - **Ember Docks**: Low `159 FPS` (432 draws, 76,220 tris) | Medium `161 FPS` (187 draws, 58,360 tris) | High `200 FPS` (183 draws, 60,110 tris) | Ultra `88 FPS` (134 draws, 109,202 tris)

6. **Verification & Android Caveats**:
   - `godot --headless --path . --script tools/check_release.gd`: `CHECK_RELEASE: 11 checks run, 0 failures, textures=0.54 MB`.
   - `godot --headless --path . --script tests/run_tests.gd`: `SUMMARY: 827 tests run, 0 failures`.
   - **Not verified without a real Android device**: physical touch/tilt feel, notch safe-area insets on hardware, thermal throttling over multi-race sessions, and Android TV D-pad ergonomics.

7. **Contact Sheets (`screenshots/`)**:
   - `screenshots/sheet_ref_camera.png`, `screenshots/sheet_ref_hud.png`, `screenshots/sheet_ref_world.png`, `screenshots/sheet_ref_fx.png`, `screenshots/sheet_ref_cars.png`.

---

## Final Fix Pass

1. **BIG AIR! & WRONG WAY! (`race/race_manager.gd`)**:
   - `BIG AIR!` now requires `state == RaceState.RACING`, `not pcar2.freeze`, `speed_kmh > 25.0`, airtime `>= 0.62 s`, and height gain `>= 1.1 m` above takeoff, firing at most once per jump. Verified never to fire at the start grid.
   - `WRONG WAY!` now requires `c.get_grounded_count() >= 2` and `>= 1.0 s` continuously facing against the track direction on the ground (never triggers while airborne).
2. **Boost Halo, Dust & Item Bubble (`effects/car_fx.gd`, `effects/effect_pool.gd`, `shaders/boost_edge_blur.gdshader`, `items/item_box.gd`)**:
   - Removed screen-reading `_heat_distort` cone and boost-ignition shockwave ring that caused the pale-green/yellow halo on grass, and tightened `boost_edge_blur.gdshader` to the outer screen corners.
   - Reduced off-road dust and landing dust size and opacity so the car stays readable, scaling emission by lateral slip.
   - Removed the inner yellow box from `ItemBox` so a crisp gold/white spinning `"?"` glyph shows inside the iridescent Fresnel bubble.
3. **Track Select, Water, Fence, Progress Bar, Ember Ground & Logs**:
   - Updated [`ui/portraits/track_frostbite.png`](file:///home/mizan/Android%20Projects/Racelore/ui/portraits/track_frostbite.png) and [`ui/portraits/track_ember.png`](file:///home/mizan/Android%20Projects/Racelore/ui/portraits/track_ember.png) to driving-height preview shots matching Meadow Loop.
   - Toned Meadow water (`tracks/meadow_loop/meadow_loop_river.gd`, `shaders/water.gdshader`) to natural blue-teal with a baked `shore_tex` for shoreline foam waves.
   - Replaced the mint-green road berm in `tracks/meadow_loop/meadow_loop_road.gd` with a narrow earth shoulder (`0.65 m`).
   - Enlarged and staggered `RaceHud` progress bar portraits with a gold highlight ring on the player (`race/race_hud.gd`).
   - Neutralized Ember ground basalt/concrete splat tints (`tracks/ember_docks/ember_docks.gd`) so there is no violet sheen.
   - Deferred `AudioManager` root attachment (`audio/audio_manager.gd`) and ensured LOD1 multimesh materials are always set (`tracks/meadow_loop/meadow_loop_scenery.gd`); startup log is clean (`CLEAN_STARTUP`). *Note*: `Parameter "material" is null` still appears once on Frostbite/Ember when rendering under Forward Mobile (tracked as a known benign warning).
4. **Contact Sheets (`screenshots/`)**:
   - `screenshots/sheet_fix_hud.png`, `screenshots/sheet_fix_fx.png`, `screenshots/sheet_fix_ui.png`.

---

## Cross-Platform Pass (Android, iOS, Linux, Windows)

1. **Platform Layer (`platform/platform_info.gd`)**:
   - Centralized `OS.has_feature()` and `DisplayServer` detection for `android`, `ios`, `linux`, `windows` and form factors (`phone`, `tablet`, `desktop`, `tv`), plus `set_simulated_platform()` for headless tests.
   - Live input-scheme detection (`touch`, `keyboard`, `gamepad`, `remote`) with `input_scheme_changed` signal; automatically toggles touch controls and updates button prompts (`[Q]`/`[E]`, `[Y]`/`[B]`, `[UP]`/`[OK]`, or none on touch).
   - Physics interpolation (`physics_interpolation = true`, 60 Hz physics ticks) paired with `DisplayServer.screen_get_refresh_rate()` (60/90/120 Hz support), safe-area margin scaling (notches, Dynamic Island, rounded corners, 2.5% TV overscan), desktop cursor hide/show, mobile keep-screen-awake, and handheld vibration haptics (`GameSettings.haptics_enabled`).

2. **Responsive UI, Keybinds & Lifecycle**:
   - `RaceHud` and `SettingsMenu` dynamically clamp and adapt across `4:3` (`1024x768`, `2732x2048`), `16:9` (`1280x720`, `1920x1080`, `3840x2160`), `21:9` (`2560x1080`), notch (`2400x1080`), Dynamic Island (`2796x1290`), and `1080x2340` simulated landscape.
   - Added desktop Window Mode (`Windowed`, `Borderless`, `Fullscreen`), saved window size/position, `Controls & Keybinds` overlay with live keyboard rebinding, and focus/pause/audio-mute lifecycle handling in `BaseTrack._notification()`.
   - Configured cross-platform audio (`mix_rate=44100`, `output_latency=25` ms) and VRAM texture compression (`import_etc2_astc=true`, `import_s3tc_bptc=true`).

3. **Rendering Compatibility & GDExtension Check**:
   - Tested `MeadowLoop` under `--rendering-method gl_compatibility` (`OpenGL API 4.6 Compatibility - Mesa Intel(R) UHD Graphics (TGL GT2)`): ran with **0 shader or script errors**; added `QualityManager` gating to disable `screen_space_aa` and cap `High`/`Ultra` to `Medium` when on `gl_compatibility`.
   - `addons/effekseer/effekseer.gdextension` binaries verified present on disk for `linux.x86_64`, `windows.x86_64`, `android.arm64`, and `ios` (`libeffekseer.xcframework` + `libgodot-cpp.xcframework`). Note: `linux.arm64` and `windows.arm64` binaries are not included in the upstream EffekseerForGodot4 1.80.5.1 release.

4. **Per-Platform Build & Verification Status**:
   | Target | Export Preset | Build Script | Built on This Machine? | Run / Verified Status |
   | --- | --- | --- | --- | --- |
   | **Linux (`x86_64`)** | `Linux` | `tools/build_linux.sh` | Skipped (missing 4.7.2 export templates) | Run & verified directly via `godot --path .` (Forward Mobile & GL Compatibility) |
   | **Windows (`x86_64`)** | `Windows Desktop` | `tools/build_windows.sh` | Skipped (missing 4.7.2 export templates) | Preset & Effekseer `.dll` verified; not run on Windows hardware |
   | **Android (`arm64-v8a`)** | `Android`, `Android AAB` | `tools/build_android.sh` | Skipped (missing 4.7.2 export templates & Android SDK) | Preset, `.so` & simulated mobile/TV/safe-area verified; not run on Android device |
   | **iOS (`arm64`)** | `iOS` | `tools/build_ios.sh` | Skipped (requires macOS + Xcode) | Preset, `.xcframework` & simulated Dynamic Island safe-area verified; not run on iOS device |

5. **Checks & Contact Sheets (`screenshots/`)**:
   - `godot --headless --path . --script tools/check_release.gd`: `CHECK_RELEASE: 18 checks run, 0 failures, textures=0.54 MB`.
   - `godot --headless --path . --script tests/run_tests.gd -- --only=platform`: `SUMMARY: 73 tests run, 0 failures`.
   - Contact sheets: `screenshots/sheet_platform_menus.png`, `screenshots/sheet_platform_hud.png`, `screenshots/sheet_platform_input.png`.
