<p align="center">
  <img src="./docs/logo.png" alt="Racelore Logo" width="110" height="110" />
</p>

<div align="center">

# Racelore

### Stylized 3D Kart Racing Built for Android, Desktop, and Beyond

<br/>

<a href="https://github.com/builtbyhand/racelore/releases/latest">
  <img src="https://img.shields.io/badge/Download_Latest-Release-EA580C?style=for-the-badge&logo=github&logoColor=white" alt="Download Latest Release" />
</a>
<a href="https://github.com/builtbyhand/racelore/issues">
  <img src="https://img.shields.io/badge/Report_Bug-Issues-2563EB?style=for-the-badge&logo=github&logoColor=white" alt="Report Bug" />
</a>

<br/>

![Godot](https://img.shields.io/badge/Godot-4.7.2-478CBF?style=flat-square&logo=godotengine&logoColor=white)
![Renderer](https://img.shields.io/badge/Renderer-Forward_Mobile-16A34A?style=flat-square)
![Platforms](https://img.shields.io/badge/Platforms-Android%20%7C%20Windows%20%7C%20Linux%20%7C%20iOS-0EA5E9?style=flat-square)
![Version](https://img.shields.io/badge/Version-0.0.1-F59E0B?style=flat-square)

</div>

> [!TIP]
> **Looking for pre-built binaries?** Grab the Android APK, Windows installer, Linux `.deb`, macOS `.dmg`, or unsigned iOS `.ipa` directly from the [GitHub Releases](https://github.com/builtbyhand/racelore/releases/latest) page.

---

## Racelore Overview

**Racelore** is a stylized 3D kart racer engineered from a single Godot 4 codebase with an **Android-first** performance and responsive-UI architecture. It pairs arcade drift-boost physics, driver abilities, and trackside pickups with custom cel-shaded toon rendering on the **Forward Mobile** renderer.

### Key Capabilities

- **6 Unique Vehicles**: *Buggy*, *Teapot*, *Sardine*, *Loaf*, *Comet*, and *Beetle* — each with distinct silhouettes, suspension physics, and per-car gameplay quirks.
- **6 Distinct Drivers**: *Nib* (Slipstream Dash), *Brom* (Bulldoze), *Pip* (Goo Drop), *Zuzu* (Low Gravity), *Rook* (Snatch), and *Tansy* (Spike Shield).
- **3 Multi-Path Tracks**:
  - **Meadow Loop** — sunny countryside circuit with a river jump, village, and dirt shortcut.
  - **Frostbite Pass** — snowy mountain switchbacks, low-grip ice patches, rock tunnel, and frozen lake.
  - **Ember Docks** — night harbor with glowing lava channels, moving cargo crates, cranes, and a pier jump.
- **8-Racer Grid & Modes**: Full 8-car AI races with Easy/Normal/Hard difficulty, 1/3/5 lap options, Time Trial mode, and local best-lap/race tracking.
- **Cross-Platform Input & Safe Areas**: Seamless switching across touch (virtual stick, tilt, or pedal controls with customizable layout), gamepad (Xbox/PlayStation/generic glyphs), keyboard, and Android TV D-pad remote, respecting notches and Dynamic Island safe areas from 4:3 up to 21:9.
- **Quality Presets & Auto-Scaling**: Low, Medium, High, and Ultra presets with triangle, draw-call, particle, and texture-memory budgets plus optional automatic quality scaling.

---

## Screenshots

<table>
  <tr>
    <td align="center" width="50%">
      <img src="./docs/Screenshots/meadow_loop.png" alt="Meadow Loop" width="100%" /><br/>
      <b>Meadow Loop</b> — Sunny countryside circuit &amp; river jump
    </td>
    <td align="center" width="50%">
      <img src="./docs/Screenshots/frostbite_pass.png" alt="Frostbite Pass" width="100%" /><br/>
      <b>Frostbite Pass</b> — Snowy switchbacks, ice &amp; mountain tunnel
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="./docs/Screenshots/ember_docks.png" alt="Ember Docks" width="100%" /><br/>
      <b>Ember Docks</b> — Night harbor, lava channels &amp; pier jump
    </td>
    <td align="center" width="50%">
      <img src="./docs/Screenshots/mobile_hud.png" alt="Mobile Touch HUD" width="100%" /><br/>
      <b>Mobile Touch HUD</b> — Safe-area layout on notch phones
    </td>
  </tr>
</table>

---

## Controls & Quality Presets

| Input Method | Steer | Gas / Brake | Drift | Ability / Item | Pause |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Touch** | Virtual Stick / Tilt | Auto-Gas or Pedals | `DRIFT` button | `ABILITY` / `ITEM` buttons | Top-right Pause |
| **Keyboard** | `A` / `D` or `Left` / `Right` | `W` / `S` or `Up` / `Down` | `Space` / `Shift` | `Q` (Ability) / `E` (Item) | `Esc` |
| **Gamepad** | Left Stick / D-Pad | `RT` / `LT` (or `A` / `B`) | `RB` / `LB` | `Y` (Ability) / `X` (Item) | `Start` |
| **TV Remote** | D-Pad Left / Right | Auto-Gas + D-Pad | `OK` / Select | Focus &amp; Select | `Back` |

### Quality Presets

- **Low**: Targets 30+ FPS on entry-level phones (`<= 180k` tris, simplified particles, no bloom or screen-reading shaders).
- **Medium** *(Android Default)*: Balanced mobile visuals (`<= 320k` tris, soft particles, medium draw distances).
- **High** *(Desktop Default)*: Full toon lighting, bloom, layered boost/drift effects, and interior-mapped windows (`<= 500k` tris).
- **Ultra**: Maximum draw distance, shadow resolution, and full decal/reflection detail (`<= 800k` tris).

---

## Quick Start & Building

### Prerequisites

- **Godot 4.7.2** (matching the project version)
- **Android Builds**: JDK 17, Android SDK (API 34+), and Godot Android export templates
- **Windows / Linux Builds**: Godot export templates (`nsis` for Windows installer packaging, `dpkg-deb` for Linux `.deb`)

Run the environment doctor script first to check installed tools and templates:

```bash
./tools/doctor.sh
```

### Running & Building

```bash
# Run directly in Godot
godot --path .

# Verify version consistency across project and export presets
./tools/version.sh --check

# Run release integrity checks and quick test suite
godot --headless --path . --script tools/check_release.gd
godot --headless --path . --script tests/run_tests.gd -- --quick

# Build Android APK/AAB or Windows executable (requires export templates)
./tools/build_android.sh
./tools/build_windows.sh
```

For full tag-and-publish release automation details, see [`docs/RELEASING.md`](./docs/RELEASING.md) and [`docs/release/v0.0.1.md`](./docs/release/v0.0.1.md).

---

## Project Layout

```text
Racelore/
├── abilities/          # Driver ability resources and runtime behaviors
├── addons/             # Third-party GDExtensions (EffekseerForGodot4)
├── audio/              # Procedural audio synthesizer & bus mixing
├── cars/               # Car physics, tuning resources, chase camera, 6 vehicles
├── drivers/            # Driver definitions, animations, 6 character models
├── fx/                 # Pooled particles, skid marks, speed lines, vignettes
├── items/              # Item box pickups (rocket, trap, shield, boost can)
├── packaging/          # Linux .deb and Windows NSIS installer scripts
├── platform/           # Cross-platform detection, safe areas, input family prompts
├── race/               # Race manager, AI controller, standings, checkpoints
├── shaders/            # Toon, terrain splat, water/lava flow, G2 logo shaders
├── tests/              # Headless unit, physics, AI race, and release tests
├── tools/              # Doctor, version sync, release check, and build scripts
├── tracks/             # Shared track builder + Meadow, Frostbite, Ember tracks
└── ui/                 # Responsive menus, HUD, touch controls, procedural logo
```

---

## Verification & Quality Bar

- **Release Check**: `tools/check_release.gd` validates export presets, GDExtension libraries, texture memory budgets, and doc/version consistency.
- **Automated Test Suite**: `tests/run_tests.gd` covers vehicle physics, no-tunneling collisions, 6-car jump clearances, 8-AI 3-lap races on all 3 tracks, ability/item isolation, audio clipping, and safe-area UI layout bounds.
- **Third-Party Credits**: See [`CREDITS.md`](./CREDITS.md) and [`LICENSES.md`](./LICENSES.md) for Godot, Jolt Physics, and EffekseerForGodot4 attributions.

---

## Contributing

Contributions, bug reports, and performance profiling feedback are welcome:

1. Fork the repository and create a feature branch.
2. Run `./tools/version.sh --check`, `tools/check_release.gd`, and `tests/run_tests.gd -- --quick` before opening a pull request.
3. Keep commit messages short, lowercase, and descriptive.

---

## Support the Project

If you enjoy **Racelore** or learn from its Godot 4 mobile architecture, consider starring the repository on GitHub and sharing feedback via [Issues](https://github.com/builtbyhand/racelore/issues).

---

## Acknowledgements

Built with [Godot Engine](https://godotengine.org/) and [EffekseerForGodot4](https://github.com/effekseer/EffekseerForGodot4).

<div align="center">

> [!NOTE]
> *Racelore is an original open-source kart racing project targeting Android, Windows, Linux, and iOS from a single codebase.*

</div>
