# MATAR — Godot 4 Project Setup

## Repository and branch

- Repository: `fadimatar112211-bit/Archer-fm`
- Migration branch: `migration/godot4`
- Draft review PR: [#35](https://github.com/fadimatar112211-bit/Archer-fm/pull/35) (open, not merged)
- Source project: existing Flutter project at repository root (preserved)
- New project directory: `godot/`

## Project identity

- Display/project name: MATAR
- Engine target: Godot 4.x
- Gameplay language: GDScript
- Target orientation: landscape
- Initial viewport: 1280×720 (16:9)
- Handheld orientation: landscape (corrected to Godot's landscape enum value)
- Initial renderer: Compatibility (mobile-oriented baseline)

## Files created

- `godot/project.godot`
- `godot/scenes/main/main.tscn`
- `godot/README.md`
- `godot/.gitignore`
- `.gitkeep` placeholders for maps, weapons, effects, UI, audio, resources, combat, arena, and UI scene folders
- `.github/workflows/matar-godot-validation.yml` (downloads Godot 4.4.1 and runs headless import/startup validation in GitHub Actions)

## Verification status

| Check | Status | Evidence |
|---|---|---|
| Migration branch created | PASS | GitHub branch `migration/godot4` |
| Godot project configuration committed | PASS | `godot/project.godot` |
| Startup scene committed | PASS | `godot/scenes/main/main.tscn` |
| Godot editor opens project | PENDING CI | Workflow added; await GitHub Actions result |
| Startup scene runs in Godot | PENDING CI | Workflow added; await GitHub Actions result |
| Android export | NOT RUN | Android export templates/SDK not verified |
| Ranger import and animation playback | NOT STARTED | Next migration phase |

## Important technical note

This repository-level setup creates a valid-looking Godot 4 project structure and configuration, but it is not a claim that the Godot editor has opened or executed it. Runtime validation must be performed with an installed Godot 4.x editor/headless executable. Do not mark setup complete until that validation passes.

## Migration rules

1. Preserve all existing Flutter files during the migration.
2. Reuse audited GLB/BLEND, textures, audio, and other source assets where compatible.
3. Reimplement Dart/Flutter gameplay systems in GDScript; do not attempt to copy Dart source as if it were Godot code.
4. Validate Ranger as the first real character import before migrating all heroes.
5. Keep multiplayer, persistence, UI, and combat migration as separately testable workstreams.
6. Do not merge this branch into `main` until the user reviews and approves the migration.


## Ranger-first migration update

A direct GitHub file check on `main` confirmed these four animated GLB paths exist:

- `assets/heroes/ranger/model/ranger_animated.glb`
- `assets/heroes/flame/model/flame_animated.glb`
- `assets/heroes/shadow/model/shadow_animated.glb`
- `assets/heroes/storm/model/storm_animated.glb`

The Ranger GLB is the first asset selected for Godot import. To avoid duplicating a large binary in Git history, `tools/godot/prepare_assets.sh` stages the existing source file into `godot/assets/heroes/ranger/ranger_animated.glb` before Godot import. The new `godot/scenes/heroes/ranger_preview.tscn` instantiates that GLB, and `godot/scripts/heroes/ranger_preview.gd` searches for an imported AnimationPlayer and attempts to play an animation whose name contains `idle`.

The GitHub Actions workflow now stages Ranger, imports the Godot project, runs the starter scene, and attempts to run the Ranger preview scene headlessly.

### Visual reference blocker

The expected official reference image path `assets/heroes/reference/heroes_reference_sheet.jpg` returned 404 on both `main` and `production/phase-1-renderer-acceptance` during this audit. Therefore, face/identity matching cannot yet be accepted from repository evidence. Restore the authoritative reference image before visual sign-off; do not substitute a newly generated design.

### Current status

- Ranger source GLB found on `main`: PASS
- Four animated GLB source paths found on `main`: PASS
- Ranger staging script and preview scene committed: PASS
- Godot import/runtime CI: PENDING
- Ranger rig/animation automated structural check: added, pending Godot CI execution
- Ranger face/material/visual review: NOT YET VERIFIED
- Android device test: NOT RUN


## Latest implementation changes

- Corrected `display/window/handheld/orientation` to the Godot landscape value (`0`); the initial value was portrait.
- Strengthened `ranger_preview.gd`: it now requires an imported `Skeleton3D` with at least one bone, an `AnimationPlayer`, at least one imported animation, and an animation whose name contains `idle`. It prints bone count and animation names for audit and exits with a non-zero code when required structures are absent.
- Added tracked placeholder files so the intended Godot folder structure is preserved in Git.

These checks are source-level additions only until a Godot 4 runtime/CI run confirms they execute successfully.


## Review tracking

- Draft PR #35 is open against `main` to expose the migration diff for review.
- PR is intentionally draft and has not been merged.
- Latest commit combined status currently shows the existing `Devin Review` status only; a successful Godot Actions run has not yet been confirmed through the available GitHub status response.
