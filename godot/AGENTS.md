# MATAR Godot Project Guide

## Project root and baseline
- Godot project root: `godot/` (this file).
- Project: MATAR, Godot 4.4.1, GDScript, Mobile renderer.
- Repository: `fadimatar112211-bit/Archer-fm`, working branch: `migration/godot4`.
- Baseline inspected before implementation: `b24902677ff5b3d2af089873dcebd5850e2e1656`.

## Fixed engineering rules
1. Godot 4.x only.
2. GDScript only for gameplay and editor automation.
3. Never use Godot 3 commands, APIs, node types, or project settings.
4. Do not rename files or change resource paths without explicit permission.
5. Make the smallest targeted edits; do not rewrite whole files without a clear technical reason.
6. Before each task, create a Git commit or a recoverable backup of every file that will be changed.
7. After each task, run a Godot headless validation (or an equivalent automated check), inspect the output, fix issues, and repeat validation. If the local Godot executable is unavailable, state that clearly and perform a manual Godot 4/API/path review; use CI when available.
8. Do not claim a visual or runtime task passed without a real engine run or rendered evidence.

## Project structure
- `project.godot`: application, landscape viewport, Mobile renderer, MSAA/shadow defaults, physics settings.
- `scenes/main/main.tscn`: main playable arena scene.
- `scenes/heroes/ranger_player.tscn`: Ranger CharacterBody3D, collision shape, imported Ranger GLB.
- `scenes/heroes/ranger_preview.tscn`: isolated Ranger studio/portrait scene.
- `scenes/heroes/flame_preview.tscn`, `shadow_preview.tscn`, `storm_preview.tscn`: other hero preview scenes.
- `scenes/combat/ranger_arrow.tscn`: Ranger projectile scene.
- `scripts/arena/matar_game.gd`: main game startup and target registration.
- `scripts/arena/ranger_arena.gd`: procedural arena, four-biome terrain, river/bridge, landmarks, crystal, monster spawns.
- `scripts/arena/follow_camera.gd`: smooth elevated gameplay camera.
- `scripts/arena/follow_directional_light.gd`: keeps the directional light aligned with the Ranger for stable local shadow coverage.
- `scripts/heroes/ranger_player.gd`: Ranger movement, combat, combo, dodge, progression and ultimates.
- `scripts/heroes/ranger_preview.gd`: Ranger import/animation audit and preview capture.
- `scripts/combat/training_enemy.gd`: monster model loading, movement, attacks, health bars and death.
- `scripts/combat/ranger_arrow.gd`: projectile behavior.
- `scripts/ui/ranger_hud.gd`: Arabic HUD, health/progression, joystick and combat/ultimate controls.
- `scripts/ui/virtual_joystick.gd`: touch/mouse analogue joystick.
- `scripts/tests/render_preview.gd`: rendered arena screenshot smoke test.
- `scripts/tests/ranger_combat_smoke.gd`: arena, biome, hero, combat and progression smoke checks.
- `scripts/tests/ranger_studio_capture.gd`: Ranger studio views, face close-up and animation-pose captures.
- `shaders/terrain/four_biome_blend.gdshader`: four-channel volcanic/snow/forest/desert terrain shader.
- `assets/heroes/`: imported hero GLBs and reference assets.
- `assets/monsters/`: imported monster GLBs.
- `reports/`: generated audit and visual test reports (not source assets).

## Main scene node tree
```
MATAR (Node3D, matar_game.gd)
├── WorldEnvironment
├── DirectionalLight3D
├── Arena (Node3D, ranger_arena.gd)
├── RangerPlayer (instance: ranger_player.tscn)
│   ├── BodyCollision
│   └── RangerModel (imported ranger_animated.glb)
├── Camera3D (follow_camera.gd; target ../RangerPlayer)
└── RangerHUD (CanvasLayer, ranger_hud.gd; player ../RangerPlayer)
```

## Hero scene node tree
```
RangerPlayer (CharacterBody3D, ranger_player.gd)
├── BodyCollision (CollisionShape3D)
└── RangerModel (instance: ranger_animated.glb)
```

## Runtime constraints and conventions
- Main display is landscape 1280x720 with canvas-items stretch.
- Renderer is Mobile; do not add unsupported Forward+/SSAO-only features to the Mobile renderer. If a requested effect is unsupported, document the limitation and use a mobile-safe alternative.
- Preserve the four distinct biomes: volcano, snow, forest, desert.
- Keep the existing GLB paths, scene paths, node names, signals, and public gameplay APIs stable unless the task explicitly requires otherwise.
- Arabic HUD labels should retain RTL text direction and avoid overlapping safe areas.
