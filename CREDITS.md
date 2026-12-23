# Credits

## Engine & Physics
- **Godot Engine** v4.7.2 (MIT License)
- **Jolt Physics** via Godot Physics integration (MIT License)

## EffekseerForGodot4 & Official Sample Effects
- **Plugin**: [EffekseerForGodot4](https://github.com/effekseer/EffekseerForGodot4) v1.80.5.1 (MIT License)
- **Sample Effects**: Official demo effects from `EffekseerForGodot4` (`Demo/effects/effect-materials` and `Demo/effects/sample-material2`, MIT License), copyright (c) 2020 Effekseer.

## Removed Addons
- **Terrain3D** (`addons/terrain_3d`): Used in Phase 4 authoring and removed in Phase 10 after all tracks were baked into static chunked `ArrayMesh` + `HeightMapShape3D` scenes (`baked_terrain.scn`).

## Audio, Textures & Models
- **Audio** (`audio/audio_manager.gd`): Procedurally synthesized at runtime using 16-bit PCM `AudioStreamWAV` waveforms (original).
- **Textures & Trees** (`tools/generate_world_textures.gd`, `tools/generate_fx_textures.gd`, `tools/generate_trees.gd`): Procedurally generated in-repo (original).
