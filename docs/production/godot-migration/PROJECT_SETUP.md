# MATAR — Godot 4 Project Setup

## Repository and branch

- Repository: `fadimatar112211-bit/Archer-fm`
- Migration branch: `migration/godot4`
- Source project: existing Flutter project at repository root (preserved)
- New project directory: `godot/`

## Project identity

- Display/project name: MATAR
- Engine target: Godot 4.x
- Gameplay language: GDScript
- Target orientation: landscape
- Initial viewport: 1280×720 (16:9)
- Initial renderer: Compatibility (mobile-oriented baseline)

## Files created

- `godot/project.godot`
- `godot/scenes/main/main.tscn`
- `godot/README.md`
- `godot/.gitignore`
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
