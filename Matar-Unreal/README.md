# MATAR — Unreal Engine 5

Standalone Unreal project scaffold in the legacy Archer-fm repository. This project is isolated from the existing Flutter/Godot and Unity folders.

## Engine and target

- Unreal Engine 5.6 project descriptor
- Android landscape mobile action arena
- Mobile renderer baseline with scalable settings
- First milestone: import and verify Ranger, then build one playable arena

## Ranger source

The original 27,972,204-byte animated model is already present in this branch at:

`Matar-Unity/Assets/Art/Heroes/Ranger/ranger_merged_animated.glb`

It is retained as source art and is not modified. Unreal import script:

`Matar-Unreal/Tools/import_ranger.py`

Open `Matar-Unreal/Matar.uproject` in Unreal Engine 5.6, then run the script through the Editor Python console. It imports the GLB to `/Game/MATAR/Heroes/Ranger/Source` using Unreal's asset import pipeline. Interchange supports glTF/GLB import; actual imported assets and animation tracks must still be inspected in the Editor.

## Current verification boundary

- Repository source asset presence and GLB container can be checked without an Unreal license or Editor.
- A structural GLB pass does **not** prove Unreal import success, correct materials, rig quality, animation playback, character scale, visual polish, or Android performance.
- This environment does not currently have Unreal Editor installed, so no Editor import, viewport inspection, animation playback, cook, APK, or device test is claimed.
- Android packaging requires Unreal's Android SDK/NDK/JDK toolchain. Do not start a paid cloud build without explicit approval.

## Next acceptance checks

1. Confirm imported Skeletal Mesh, Skeleton, Materials, Textures, and Animation Sequences.
2. Check all expected clips: idle, walk/run, attack, dodge, hit, death, skill.
3. Normalize Ranger height and forward axis; verify feet contact the ground.
4. Preview every clip and inspect deformation before creating the gameplay character Blueprint.
5. Only then create mobile controls and the first arena.
