# Archer FM repository merge — preflight

Date: 2026-11-29

## Repositories compared

- Destination: `fadimatar112211-bit/Archer-fm`, branch `main`
- Source: `fad-sl/Archer-fm`, branch `integration/unified-main`
- Working branch: `integration/additive-unified-merge`

## Tree comparison

| Result | Count |
|---|---:|
| Files in destination | 2,093 |
| Files in source | 2,307 |
| Source-only files to add | 214 |
| Same path and same Git blob | 2,065 |
| Same path, different Git blob | 28 |
| Destination-only files | 0 |

Both recursive Git tree responses reported `truncated=false`.

## Safety policy

1. Preserve every file already in the destination.
2. Copy only source-only paths.
3. Never overwrite a destination file automatically.
4. Keep every different-content path as a conflict for deliberate review.
5. Do not merge this working branch into `main` until integration and validation are complete.

## Conflicting paths — destination copy preserved

- `.github/workflows/flutter-android.yml`
- `.github/workflows/match-rules-checks.yml`
- `.github/workflows/monster-army-checks.yml`
- `.github/workflows/ranger-assets.yml`
- `.gitignore`
- `PROJECT_STATUS.md`
- `docs/monsters/MONSTERS_ARMY_AUDIT.md`
- `lib/arena/arena_map.dart`
- `lib/arena/arena_match.dart`
- `lib/arena/arena_screen.dart`
- `lib/game/render3/sprite_actor_clip_resolver.dart`
- `lib/hero/hero3d.dart`
- `lib/hero/hero_viewer_screen.dart`
- `lib/main.dart`
- `lib/monsters/monster_combat_resolver.dart`
- `lib/monsters/monster_match_combat_loop.dart`
- `lib/monsters/monster_navigation.dart`
- `lib/monsters/monster_projectile_manager.dart`
- `lib/monsters/monster_projectiles.dart`
- `pubspec.yaml`
- `test/arena_map_test.dart`
- `test/arena_match_test.dart`
- `test/arena_screen_test.dart`
- `test/monster_battle_layer_test.dart`
- `test/monster_glb_assets_test.dart`
- `test/monster_progression_test.dart`
- `test/sprite_actor_clip_resolver_test.dart`
- `test/widget_test.dart`

## High-priority integration review

The differing files include the app entry point, arena screen/match/map, hero rendering/viewer, monster combat/navigation/projectiles, dependency manifest, CI workflows, and their tests. These are not safe to replace as a batch. Review source and destination behavior, merge compatible changes, then run Flutter analyze, tests, and Android build.

The source-only set includes Android project files, four animated hero GLBs, audio, arena/game/auth/inventory/network code, Supabase assets, configuration examples, documentation, tests, and tooling. Their presence in the source tree is not by itself proof that all runtime wiring or production deployment is complete.

## Previous mirror attempt

The earlier mirror workflow failed during `rsync` because its source checkout was nested inside the destination workspace and the command used `--delete`. The job did not reach its commit/push step. The new workflow uses a source-only copy policy and does not use `rsync --delete`.

## Execution status

Preflight comparison completed. The additive workflow is installed on the working branch and supports manual dispatch. The 214 source-only files have not yet been copied; run the workflow from GitHub Actions on branch `integration/additive-unified-merge`. Do not merge to `main` until the generated import report and tests have been reviewed.
