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

- The visual-capture workflow passed on an earlier terrain commit, including a Flutter test of the production battlefield widget at 960×540.
- The earlier height-map integration passed the visual capture and match-rules/monster checks. A follow-up terrain sampling and lighting refinement is committed; its fresh visual capture, tests and Android validation are queued/running and must pass before it is called validated.
- The latest Android emulator install/launch result has not yet been confirmed.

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

## Still required before calling the map fully 3D

This is an initial mesh-based terrain pass, not completion of the final map art. Remaining work includes:
- Improve terrain chunking and depth ordering where raised ground intersects bridges, castles and moving actors; the live painter now consumes the packaged 96×96 height map.
- Move the terrain from this Canvas-based mesh/2.5D pass to a true GPU 3D scene with camera, depth buffer, perspective, materials and real mesh geometry; current renderer still paints projected triangles.
- Replace remaining flat castle cores, towers and resource structures with full 3D meshes; wall, bridge and crystal elements only have partial extrusion so far.
- Upgrade river rendering to a true 3D water surface with waterfalls/ripples, reflections and material response; the current banks are extruded but the water itself remains a projected painter surface.
- More detailed biome-specific trees, rocks, snow, dunes, lava and vegetation.
- Camera perspective, occlusion/depth sorting, lighting/shadows and mobile performance profiling.
- Visual review of the final 16:9 capture and Android device/emulator launch.

No source map assets should be regenerated or replaced unless inspection proves they are missing or unusable. Existing gameplay systems and map coordinates must remain intact.
