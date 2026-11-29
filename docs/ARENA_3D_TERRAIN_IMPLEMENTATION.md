# Arena 3D Terrain Implementation

## Scope and honest status

The battlefield used to draw its ground, trees and rocks as flat Canvas shapes while rendering heroes and monsters from 3D assets. The first 3D terrain pass replaces that flat presentation incrementally without changing authoritative world coordinates, collision, pathfinding, combat, or network snapshots.

## Implemented on the current feature branch

- Connected the existing packaged `assets/maps/arena/height_map.csv` (96×96, authored elevations 0–1.5) to the live battlefield painter through an asynchronous asset load; the renderer now builds a continuous camera-culled triangular heightfield from that source. Height sampling is bilinear (smoother transitions between source cells), and terrain facets use directional slope lighting. No height-map data was regenerated.
- Added shallow raised river-bank faces, shoreline stones and pale foam seams along the water channels to improve depth and scale.
- Added a software-rendered, height-bearing triangular mesh pass for biome landforms. The mesh has concentric elevation rings, exposed cliff faces, per-face directional shading, and biome palettes for forest, desert, snow and volcanic regions.
- Replaced flat circular tree canopies with layered faceted conifer crowns and a tapered trunk.
- Replaced circular rock icons with multi-face angular rock geometry and directional highlights.
- Extruded castle ramparts into segmented vertical stone faces with top-edge lighting, keeping the existing castle and crystal gameplay data intact.
- Extruded timber bridge decks with side faces, raised top edges and plank detail.
- Added lower-body depth and side facets to crystals while preserving their existing health bars and glow state.
- Kept all gameplay overlays (rivers, bridges, obstacles, pickups, mines, castles, fog, projectiles, minimap) in the existing world-coordinate pipeline and rendered after the terrain pass.
- Preserved the 16:9 battlefield camera and all server-owned positions.

## Validation

- Geometry/data tests cover four biome chunks, river cut-outs and water surfaces, bank faces, bridges, castles, walls, towers, rocks, all crystals, biome props, finite vertex data and source-map preservation.
- The dedicated terrain-data workflow and isolated Stage 3D spike analysis passed on the feature branch.
- An Android debug APK previously built successfully, installed on the API 30 emulator and started the app process. The first capture exposed a System UI ANR prompt and a black app surface; a live arena visual pass was therefore **not** accepted.
- The app bootstrap was changed to render the first Flutter frame before optional preferences and Supabase setup. The updated Android smoke workflow now captures the home screen and accessibility tree, attempts to enter a practice match, and captures the arena plus logcat. Its result is still pending.
- No screenshot is being described as a successful 3D scene until the actual match view is visible and the four biome regions, water, bridges, structures and actors can be inspected.

## Renderer-neutral true-3D geometry preparation — 29 November 2026

Added `lib/arena/arena_3d_terrain_data.dart` as a renderer-neutral geometry source for the isolated Filament spike. It reads the production `ArenaMap` and creates:

- Four indexed 48x48 biome terrain meshes with shared seam heights and per-vertex elevation.
- Real water quads for every authored `~` cell; those cells are omitted from the land mesh so the lowered water surface is not hidden under terrain.
- Vertical river-bank faces along the water/land boundary.
- Eight oriented bridge-deck prisms, preserving each source bridge center and width.
- Four castle meshes plus corner battlements, all authored walls, towers, rocks and all 28 crystal meshes.
- Deterministic lightweight forest, desert, snow and volcanic props seeded only from existing `:` map cells.

The geometry is visual-only. It does not modify the source map JSON, navigation grid, height map, gameplay coordinates, health, ownership, pathfinding or collision rules. The isolated `tools/arena_3d_spike` now reads the same three map assets and converts the geometry into Stage 3D procedural mesh prototypes. The viewport is created only after those meshes are ready, with a full-map fallback plane if source loading fails.

A dedicated test-only workflow `.github/workflows/arena-3d-data-checks.yml` runs dependency resolution, static analysis and the terrain/feature geometry unit tests. It does not build an APK and does not start an emulator.

**Validation boundary:** source changes are committed, but automated analysis/tests are still pending. The Filament scene has not been built or launched; visual depth, lighting, mobile performance and runtime lifecycle remain unverified. The production renderer remains Canvas/2.5D until the user authorizes the separate APK/emulator validation gate.

## Live Filament renderer integration — 29 November 2026

The production `ArenaScreen` now mounts `Arena3DRenderer` beneath the interaction/HUD painter. The renderer uses the root app's `stage_3d` dependency and a `FilamentViewport` to render the four production terrain chunks and the feature meshes as world-space geometry. It also registers the four hero GLBs and four monster GLBs, creates instances for live match actors, mirrors their positions and yaw, and maps the existing animation states to GLB clips.

This is the production match path, not only the isolated spike. The Canvas painter remains for fog, minimap, health bars, input and other overlays, and as a fallback during renderer initialization. Match simulation, pathfinding, collision, ownership, combat and network state are unchanged.

**Acceptance status:** source integration and static/unit checks are in place. The first Android emulator run installed and started the app but produced a black screenshot after a System UI ANR, so runtime rendering is not accepted yet. A startup refactor and expanded smoke workflow are committed; the next run must prove that the home screen appears and the bot-match arena displays the 3D scene before this phase is declared complete.

## Still required before calling the map fully 3D

This is an initial mesh-based terrain pass, not completion of the final map art. Remaining work includes:
- Improve terrain chunking and depth ordering where raised ground intersects bridges, castles and moving actors; the live painter now consumes the packaged 96×96 height map.
- Complete runtime visual validation of the integrated GPU 3D scene: verify depth-buffer occlusion, perspective, materials, lighting, and the correct rendering of the full map on Android; the production match path now includes the Filament renderer alongside its Canvas overlay/fallback.
- Replace remaining flat castle cores, towers and resource structures with full 3D meshes; wall, bridge and crystal elements only have partial extrusion so far.
- Upgrade river rendering to a true 3D water surface with waterfalls/ripples, reflections and material response; the current banks are extruded but the water itself remains a projected painter surface.
- More detailed biome-specific trees, rocks, snow, dunes, lava and vegetation.
- Camera perspective, occlusion/depth sorting, lighting/shadows and mobile performance profiling.
- Visual review of the final 16:9 capture and Android device/emulator launch.

No source map assets should be regenerated or replaced unless inspection proves they are missing or unusable. Existing gameplay systems and map coordinates must remain intact.
