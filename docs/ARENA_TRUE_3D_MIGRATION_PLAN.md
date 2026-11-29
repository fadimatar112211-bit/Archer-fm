# True 3D Arena Migration Plan

## Verified current renderer state

- `ArenaBattlefield` is a Flutter `CustomPainter` projection. Ground height is sampled from the packaged 96×96 `assets/maps/arena/height_map.csv`, bilinearly interpolated, and painted as camera-culled triangles.
- Rivers, bridges, walls, crystals, biome landforms and other map features are currently drawn with Canvas paths/vertices and screen-space offsets. Their visual extrusion is not a scene-space mesh.
- Heroes and monsters are not currently rendered by a scene graph or depth buffer. `Hero3D` and `Monster3D` decode packed `.bin` vertex/triangle/animation data, CPU-skin/project it, then draw it through Flutter's canvas.
- Runtime hero assets currently include `assets/heroes3d/{ranger,flame,shadow,storm}.bin`; monster models are also packed `.bin` assets. The arena source package contains `archer_fm_map.json`, `height_map.csv`, and `nav_grid.txt`.
- `pubspec.yaml` currently has no dedicated 3D scene/rendering dependency. Adding a renderer is therefore an architectural migration, not a small terrain-painter change.

## Required target

A true 3D arena means world-space meshes and camera transforms, GPU depth testing, perspective projection, material/light response, real occlusion between terrain/structures/actors, and a mobile-tested frame budget. A painter that extrudes polygons in screen space must not be described as a true 3D scene.

## Safe migration sequence

1. **Renderer spike in isolation**: compare maintained Flutter-compatible GPU scene options against the current Android/iOS target, GLB/skinning support, texture/material support, licensing, maintenance, and Android device support. Do not add a dependency until the spike proves it can render a test mesh with a depth buffer on the project's CI emulator.
2. **Scene adapter**: define a renderer-neutral adapter that consumes the existing authoritative match snapshot and map JSON. Server positions, collision, pathfinding, combat, fog-of-war and networking remain unchanged.
3. **Terrain prototype**: convert the existing height map to a world-space indexed mesh with normals, UVs and biome material regions. Add a test scene containing a hill, river bank and bridge crossing to verify depth ordering.
4. **Structures and water**: replace castle, wall, bridge, crystal and river painter shapes with world-space meshes/materials. Keep the same gameplay IDs, health and interaction coordinates.
5. **Actor bridge**: import or convert the existing source hero/monster models and animations to the selected renderer. Preserve the current `.bin` Canvas renderer as a temporary fallback while matching scale, orientation, animation names and hit positions.
6. **Parity and performance**: capture the same 16:9 match scene in both renderers; verify four heroes, monster groups, seven crystals per player, minimap, health bars, projectiles and fog. Profile on Android at target resolution and enforce a stable frame-time/memory budget.
7. **Switch only after proof**: enable the new renderer behind a feature flag, test on Android, then make it default. Remove the old painter path only after parity and regression tests pass.

## Non-negotiable compatibility constraints

- Do not change authoritative world coordinates or server-owned match state as part of rendering.
- Do not regenerate or replace the existing height map, nav grid, map JSON, hero or monster source assets without evidence they are defective.
- Keep a functional fallback until the new renderer has passed the same visual and gameplay test suite.
- Never mark the map "true 3D complete" based only on Canvas triangle captures. Require depth-buffer occlusion and a successful Android runtime test.

## Four-biome terrain data bridge — 29 November 2026

A renderer-neutral terrain data layer now converts the authoritative 96x96 arena height map into four indexed world-space mesh chunks:

- Forest: columns 0–47, rows 0–47.
- Snow: columns 48–95, rows 0–47.
- Desert: columns 0–47, rows 48–95.
- Volcanic: columns 48–95, rows 48–95.

Each chunk contains a 49x49 vertex grid and 48x48 indexed quads, with its own ground-low, ground-high and accent palette. Vertex heights are averaged from adjacent authored cells at grid corners. All chunks sample the same global height map, so their shared borders have identical coordinates and heights. X/Z positions map directly to the existing arena world; no navigation, collision, castle, crystal, river or server coordinate is changed.

Implementation: `lib/arena/arena_3d_terrain_data.dart`.
Regression coverage: `test/arena_3d_terrain_data_test.dart` checks all four chunks, index bounds, palette separation, source-grid preservation and seam continuity.

**Status boundary:** this is the data/geometry preparation layer only. It is not yet attached to the live production renderer and does not make the map true 3D. The production app remains on its current Canvas/CPU-projected renderer until the isolated Filament spike is validated and a safe scene adapter is implemented. No APK build or emulator run is authorized yet.

## Current status

The production project is still in the Canvas/CPU-projected 2.5D stage. A renderer-neutral geometry layer now produces the four terrain chunks and the water, river-bank, bridge, castle, wall, tower, rock, crystal and biome-prop meshes from the authoritative ArenaMap. The isolated Stage 3D spike now consumes those meshes, but it has not been built or launched because APK/emulator work remains explicitly paused. No Stage 3D dependency has been added to the production app and no production engine migration is claimed.

## Renderer candidate review (26 November 2026)

The repository currently declares Dart SDK `>=3.4.0 <4.0.0` and only `flutter_svg` as a runtime package. The Android workflow uses the current stable Flutter channel, so the exact SDK version must be read from CI before choosing a renderer.

| Candidate | Relevant capabilities | Risks / decision |
|---|---|---|
| `flutter_scene` | Flutter GPU renderer; glTF, PBR, shadows, skinned animation and physics | Current package documentation says Flutter 3.47.1+; do not adopt until CI's Flutter version is confirmed and Android GPU support is proven. |
| `stage_3d` | Android Filament backend; GLB, animation, lighting, procedural terrain and spatial queries | Early beta and Android-first; promising prototype candidate, but validate plugin build, device/emulator support, lifecycle and license before adoption. |
| `three_js` | Three.js-style scene graph, Android OpenGL/Vulkan and model viewing | Its package notes say GPU support is under development; not the preferred production candidate for a GPU-heavy arena yet. |
| `flutter_fiber` | Native OpenGL ES scene graph and GLB loading | Documented limitations include no shadows, no directional/spot lights and glTF animation still on the roadmap; unsuitable for the required final visual target without substantial missing features. |

### Current decision

Do not add any of these packages to the production dependency graph yet. The next experiment should be an isolated Android-only prototype using Stage 3D/Filament, because its documented feature set most closely matches the immediate needs (GLB animation, terrain mesh, lights and shadows). In parallel, confirm the CI Flutter SDK before reconsidering Flutter GPU-based `flutter_scene`.

A candidate is accepted only after a standalone CI test proves: Android compilation, emulator/device launch, a depth-tested terrain mesh, one animated skinned GLB, a shadow-casting light, resize/lifecycle recovery, and acceptable frame time. If the beta plugin fails any of these gates, discard the spike without changing the live battlefield renderer.


## Isolated Android Filament spike — 26 November 2026

A standalone experiment now lives under `tools/arena_3d_spike/`; it is not imported by the production app and does not modify the production `pubspec.yaml` or renderer.

- Candidate pinned for the experiment: `stage_3d 0.1.0-beta.2`, MIT licensed. Its documented Android backend is Google Filament and advertises GLB model instances, skinned animation playback, directional/point lights, procedural meshes and shadows. The package is explicitly experimental beta, with an unverified publisher and API stability risk; this is why it is isolated rather than a production dependency.
- The spike scene loads the existing Ranger animated GLB and Stone Golem GLB directly from the repository. CI copies them into the spike app's temporary asset folder at runtime, so no duplicate binary assets are committed.
- The scene now loads the original 96x96 map JSON, navigation grid and height map, then feeds the four 48x48 biome chunks from `Arena3DTerrainData` into four separate Filament procedural meshes/materials. Shared biome borders use identical sampled heights and per-vertex normals are generated for slope lighting. A 96x96 static floor collider, two separated GLB actors, directional light, orbit camera and visible renderer/animation status label remain in the isolated spike. The Ranger animation clip is queried and the first available clip is started.
- If source-map loading fails, the spike retains a simple full-size ground plane as a visible fallback. The production renderer and production dependency graph are still untouched.
- Added workflow `.github/workflows/arena-3d-spike.yml`: creates an Android runner only inside the isolated spike folder, resolves its own dependency graph, analyzes it, builds a debug APK, boots the API 30 emulator, installs/launches the app, checks its process, captures a screenshot, and uploads APK + screenshot as artifacts.
- The spike dependency does not enter the production app dependency graph, and no production rendering path is switched.

### Acceptance gates still pending

The four-biome terrain prototype and static arena feature meshes are now wired into the isolated spike but not yet validated. The spike converts the original height map into four indexed terrain chunks, cuts the water cells out of the land mesh, and adds a lowered water surface, raised river-bank faces, eight oriented bridges, four castle structures, walls, towers, rocks, all 28 crystals, and deterministic biome-specific environmental props. It waits for the map-derived mesh set before creating the Filament viewport so the initial fallback plane cannot be the only mesh submitted. Do not accept Stage 3D until its dedicated workflow proves Android compilation and launch, all four biome meshes and feature groups visible with the correct quadrant layout, a non-empty Ranger animation list with successful playback, visible Filament output/screenshot, depth-tested actor/terrain occlusion, and acceptable frame time. The first screenshot must be reviewed; a process ID alone is not visual proof. If dependency resolution or native compilation fails, record the exact error and discard/replace the spike without changing the production app.

### External package evidence reviewed

- pub.dev package page and feature/platform/status disclosure: https://pub.dev/packages/stage_3d
- Example scene and viewport lifecycle: https://pub.dev/packages/stage_3d/example
- Package license: https://pub.dev/packages/stage_3d/license

