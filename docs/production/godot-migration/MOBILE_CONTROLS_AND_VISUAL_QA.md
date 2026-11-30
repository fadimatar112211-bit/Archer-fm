# MATAR mobile controls and visual QA pass

Branch: `migration/godot4`  
Project: `godot/` (the legacy Flutter project at the repository root remains untouched)

## Changes implemented

### Touch and movement
- Reworked the virtual joystick to receive viewport-level touch events and convert screen coordinates through the inverse canvas transform.
- Tracks the active Android touch index through press, drag and release, including drags outside the visible joystick.
- Expanded the joystick hit rectangle by 34 logical pixels on every side.
- Increased the visible joystick from 148×148 to 228×228 logical pixels, with a larger knob and clearer ring.
- Added a real physics movement regression check: holding the joystick right must move the Ranger CharacterBody3D, not merely update a stored input vector.
- Added synthetic screen-touch press, drag and release checks.

### Mobile HUD and display
- Rebuilt combat controls with responsive viewport positioning and a 42-pixel safe margin.
- Increased attack and dodge touch targets and made all four Ultimate buttons larger.
- Added regression checks that combat buttons remain inside the safe area.
- Configured canvas-item stretching with expanded aspect handling for landscape mobile displays.

### Visual pass
- Added a procedural sky, ACES tonemapping, atmospheric fog and stronger ambient/key lighting.
- Replaced the flat bridge presentation with individually spaced timber planks, cross-beams, wood-grain shading and visible iron fasteners.
- Rebuilt forest trees with layered canopy clusters, branch structure and cast shadows.
- Reworked the objective crystal into a multi-shard structure with a rotating halo and local blue light.
- Increased terrain shader detail and roughness variation.

## Validation status

- The existing Godot validation workflow previously passed on commit `293fda5538da64485e84739e6740a58866c12faf`.
- The new movement, real-touch, safe-area, bridge and crystal regression checks have been added to `godot/scripts/tests/ranger_combat_smoke.gd`.
- The current changes have **not yet been verified by a new Godot workflow run or a physical Android device**. Do not treat this pass as device-accepted until the updated Godot import, smoke test, Android export and on-phone touch/render checks pass.
- The latest available rendered preview predates this pass and showed the older small joystick, edge-hugging controls, plain bridge and basic environment. A fresh render is required to judge the updated visuals.

## Acceptance gates

1. Godot 4.4.1 imports the updated project without script/resource errors.
2. Ranger moves in all four directions from actual screen-touch input and stops on release.
3. Attack, dodge and Ultimate controls remain tappable with the device's screen-edge gesture areas.
4. The new bridge, crystal, lighting and forest geometry appear in a fresh 1280×720 render.
5. The exported Android APK is installed and tested on a real landscape phone.
6. Final visual review confirms that the Ranger and four-biome arena meet the approved gameplay direction.
