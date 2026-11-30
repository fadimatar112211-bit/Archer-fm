# MATAR — Godot 4 Project Setup

## Repository and branch

- Repository: `fadimatar112211-bit/Archer-fm`
- Migration branch: `migration/godot4`
- Draft review PR: [#35](https://github.com/fadimatar112211-bit/Archer-fm/pull/35) (open, not merged)
- Source project: existing Flutter project at repository root (preserved)
- New project directory: `godot/`

## Project identity

- Display/project name: MATAR
- Engine target: Godot 4.4.1 (CI validation target)
- Gameplay language: GDScript
- Target orientation: landscape
- Initial viewport: 1280×720 (16:9)
- Initial renderer: Compatibility renderer

## Ranger-first migration

- Source GLB: `assets/heroes/ranger/model/ranger_animated.glb`
- Godot staging destination: `godot/assets/heroes/ranger/ranger_animated.glb` (copied during CI; large binary is not duplicated in Git)
- Preview scene: `godot/scenes/heroes/ranger_preview.tscn`
- Structural/runtime audit: `godot/scripts/heroes/ranger_preview.gd`
- Staging script: `tools/godot/prepare_assets.sh`

The Ranger audit checks that the imported GLB contains a `Skeleton3D` with bones, an `AnimationPlayer`, at least one imported animation, and an animation with `idle` in its name. It starts that animation, confirms playback is active, prints the discovered bone/animation data, and writes `godot/reports/ranger_audit.txt` for download as a CI artifact.

### Four-hero migration gate (new)

- `tools/godot/prepare_assets.sh` now stages Ranger, Flame, Shadow, and Storm GLBs from their preserved source paths.
- Ranger retains its dedicated preview/audit scene. Flame, Shadow, and Storm each have a Godot preview scene using `godot/scripts/heroes/hero_preview_audit.gd`.
- The reusable audit requires a skinned `Skeleton3D`, a non-empty `AnimationPlayer`, an Idle-named clip, and successful playback; it writes one report per hero under `godot/reports/`.
- GitHub Actions now imports and runs all four hero preview scenes and uploads the four audit reports.
- Expanded four-hero gate passed in GitHub Actions run **46411942376** on commit `238c078453c97f81b7482c8f86be6b6e3e022aee`.

## Verified CI result

GitHub Actions run **46411353798** completed successfully on commit `7c192c6f1cd5f1c7d07193a6ab04cbd753ff23ff`.

Successful steps:
1. Download Godot 4.4.1
2. Stage the source Ranger GLB
3. Import the Godot project and validate resources
4. Run the startup scene headlessly
5. Run the Ranger GLB preview headlessly, including the structural audit

This is a real Godot 4.4.1 headless import/runtime pass. It does not yet prove visual quality, face/reference similarity, Android export, or device performance. A subsequent workflow update adds a downloadable Ranger audit report artifact so the exact imported bone and animation counts can be reviewed.

## Remaining verification

| Area | Status |
|---|---|
| Godot 4.4.1 project import | PASS — Actions run 46411353798 |
| Startup scene headless run | PASS — Actions run 46411353798 |
| Ranger GLB preview headless run | PASS — Actions run 46411353798 |
| Ranger visual/face match | NOT VERIFIED — authoritative reference image is currently missing from the repository |
| Flame, Shadow, Storm Godot imports | NOT STARTED |
| Ranger 3D arena/combat vertical slice | IMPLEMENTED — latest strict validation pending |
| Android export and phone testing | NOT RUN |

## Visual reference blocker

The expected reference path `assets/heroes/reference/heroes_reference_sheet.jpg` returned 404 during the repository audit. Face/identity matching therefore cannot be approved from repository evidence. Restore the authoritative reference before visual sign-off; do not substitute a generated design.

## Migration safety

- Existing Flutter files remain untouched as the legacy source.
- Godot work stays on `migration/godot4`.
- PR #35 remains a draft and is not merged.
- Do not merge to `main` without the user's explicit approval.


## Next production milestones

1. Get the expanded four-hero Godot CI green and inspect each audit artifact (bone counts, animation names, Idle playback).
2. Build a single hero selection/preview scene that can load each approved hero from a shared character definition.
3. Restore the authoritative hero reference sheet and perform visual/face/material review; headless import is not visual acceptance.
4. Only after all four heroes pass, start the actual 3D arena foundation: modular terrain, navigation/collision, arena camera, and lighting.
5. Port combat as deterministic Godot systems: manual attack input, five-hit combo, four separate Ultimates at levels 1/10/20/30, and hero-specific weapons.
6. Add mobile UI and multiplayer/persistence only after the single-player 3D match loop is stable.


## Ranger vertical slice — implementation in progress

The main Godot startup scene is now being replaced with a playable Ranger test arena rather than the original flat placeholder. Current committed components:

- `godot/scenes/main/main.tscn` — MATAR game scene with a close elevated follow camera, lighting/environment, arena, Ranger player, and Arabic HUD.
- `godot/scripts/arena/ranger_arena.gd` — generated 3D grass field, stone lane and side slabs, river crossing with bridge, perimeter walls, cover rocks, and a glowing crystal objective.
- `godot/scenes/heroes/ranger_player.tscn` and `godot/scripts/heroes/ranger_player.gd` — Ranger GLB player, movement, acceleration, facing, five-tap combo, dodge with brief invulnerability, level/XP progression capped at 40, and four separate Ultimate unlock thresholds at levels 1/10/20/30.
- `godot/scenes/combat/ranger_arrow.tscn` and `godot/scripts/combat/ranger_arrow.gd` — 3D arrow projectile and enemy hit handling. Each manual attack tap fires one arrow; combo stage scales damage.
- `godot/scripts/combat/training_enemy.gd` — basic chase/attack target with floating health value.
- `godot/scripts/arena/follow_camera.gd` — smoothed close elevated camera.
- `godot/scripts/ui/ranger_hud.gd` and `godot/scripts/ui/virtual_joystick.gd` — Arabic health/level/combo display, touch joystick, attack/dodge buttons, and four level-gated Ultimate buttons.

Desktop test inputs: WASD/arrow keys to move, left mouse to fire one arrow, Space to dodge, Q for Ultimate 1. Mobile movement uses the on-screen joystick and the on-screen action buttons.

### Current acceptance state

These files are committed implementation, not yet a visually accepted production build. The first Ranger startup CI run exposed two GDScript parse issues (a Vector3 supplied where a Color was required, and inferred numeric types in Ultimate calculations); both have been corrected. The workflow has been hardened to fail on script parse/load errors and to require the Ranger arena-ready and three-enemy markers. The hardened workflow has not yet produced a result for the latest commit, so the current combat/terrain revision remains awaiting strict CI validation. Next: fix any remaining runtime issues, inspect the actual Ranger model orientation/scale and animation transitions, and improve the arena art assets, enemy model, attack hit timing/VFX, and mobile control layout. Android export and real-device performance remain untested.


## Verified hero import audit — 30 Nov 2026

GitHub Actions run [46413706734](https://github.com/fadimatar112211-bit/Archer-fm/actions/runs/46413706734) completed successfully. Its uploaded audit artifact confirmed for each imported GLB:

| Hero | Bones | Animations | Idle playback |
|---|---:|---:|---|
| Ranger | 30 | 8 | Playing |
| Flame | 30 | 8 | Playing |
| Shadow | 30 | 8 | Playing |
| Storm | 30 | 8 | Playing |

The eight imported animation categories for each hero are Attack, Death, Dodge, Hit, Idle, Run, Skill, and Walk. This verifies skeleton/animation import and Idle playback in Godot; it does not yet verify face fidelity, rig deformation quality, or all animation transitions in an actual rendered mobile session.

## Ranger combat iteration

- The four Ranger Ultimates are now distinct gameplay actions: empowered aimed arrow, multi-target chain lightning, long-range shadow execution, and wide-radius arrow storm. The HUD displays each ability's unlock level and shared cooldown state.
- Training enemies now show floating damage numbers, health labels, a hit flash, and a defeat burst.
- Added `godot/scripts/tests/ranger_combat_smoke.gd` and wired it into CI to test the five-hit combo, Ultimate unlock thresholds at levels 1/10/20/30, and all four Ultimate casts. This stricter combat smoke test is awaiting its first completed CI result.


## Ranger combat smoke test — passed

GitHub Actions run [46415450531](https://github.com/fadimatar112211-bit/Archer-fm/actions/runs/46415450531) completed successfully on commit `d730f9a1c206557c3c2f6a6f896fb86ff9219137`.

Verified by the automated Godot 4.4.1 headless run:
- Project resource import completed.
- Ranger arena started and reported exactly three training enemies.
- Five manual attack calls advanced the combo through all five stages.
- Ultimate unlock counts matched the thresholds at levels 1, 10, 20, and 30.
- All four Ultimate actions executed without script errors.
- Ranger, Flame, Shadow, and Storm GLB audit steps all passed.

The combo input window was tuned to 1.6 seconds so five taps can be chained reliably. The virtual joystick bottom-left anchor order was also corrected.

This is a technical/headless validation pass, not a visual sign-off. Face likeness, camera framing, animation deformation, touch feel, device performance, and Android export still require rendered/mobile testing.


## Arena and camera refinement — validated

The latest validation [run 46416256744](https://github.com/fadimatar112211-bit/Archer-fm/actions/runs/46416256744) passed on commit `99b2230a9ff9604ad41c1d3704092e0d73fad68b`.

- The river is now carved into the procedural terrain profile rather than being a flat water sheet laid over unmodified ground.
- River water is lowered into the channel, bank slabs follow local terrain height, and the bridge deck has individual plank details.
- The follow camera was brought closer and its field of view tightened for better Ranger/combat readability.
- Training enemies now have a more readable low-poly creature silhouette with a head, glowing eyes, horns, and shoulder forms. These remain temporary procedural training enemies, not final animated enemy assets.
- Combat smoke validation now also checks that the terrain, river, bridge, and enemy visual structure exist.
- Godot import, Ranger arena startup, combat/progression smoke test, and all four hero GLB audits passed in the latest run.

Still not visually signed off: rendered face likeness, detailed model/material quality, deformation, actual mobile touch ergonomics, Android export, and device performance require a rendered build/device review.
