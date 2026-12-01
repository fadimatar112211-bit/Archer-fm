# MATAR — Unity 6

Standalone Unity project stored inside the legacy Archer-fm repository. This folder is isolated from the existing Flutter/Godot project.

## Target
- Unity 6 (6000.0.0f1)
- 3D mobile action game, Archero-style arena
- First production milestone: Ranger hero + one playable 3D arena

## Ranger source asset
- Imported source: `Assets/Art/Heroes/Ranger/ranger_merged_animated.glb`
- Original repository branch: `ranger-reference-work`
- Source file: `assets/heroes/ranger_new/ranger_merged_animated.glb`
- Git blob size: 27,972,204 bytes (~26.68 MiB)

## Import dependency
- `com.unity.cloud.gltfast` 6.20.0 is declared in `Packages/manifest.json`.
- The GLB is validated by a license-free structural preflight in `Tools/validate_ranger_glb.py`.
- Unity Editor import still requires a valid Unity Personal or Professional license in CI.

## CI checks
- Workflow: `.github/workflows/matar-unity-ranger-audit.yml`
- The license-free job checks project settings, required source files, GLB 2.0 structure, mesh/node data, and animation metadata.
- The Unity Editor audit runs only when repository Actions secrets `UNITY_LICENSE`, `UNITY_EMAIL`, and `UNITY_PASSWORD` are configured.
- The structural preflight is not a substitute for Unity import, visual inspection, or animation playback.

## Honest test status
The files and workflow are prepared in GitHub. A workflow run must complete before any CI result is claimed. Unity import, prefab creation, C# compilation, play-mode testing, and Android APK building are not considered passed until their corresponding jobs actually succeed.
