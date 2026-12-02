# MATAR — Unreal Engine 5

Standalone Unreal project scaffold in the legacy Archer-fm repository. This project is isolated from the existing Flutter/Godot and Unity folders.

## Engine and target

- Unreal Engine 5.6 project descriptor
- Android landscape mobile action arena
- Mobile renderer baseline with scalable settings
- First milestone: import and verify Ranger, then build one playable arena

## Ranger source

The original 27,972,204-byte animated model is present at:

`Matar-Unity/Assets/Art/Heroes/Ranger/ranger_merged_animated.glb`

It is retained as source art and is not modified. Unreal import script:

`Matar-Unreal/Tools/import_ranger.py`

Open `Matar-Unreal/Matar.uproject` in Unreal Engine 5.6, then run the script through the Editor Python console. It uses Unreal's Interchange asset import pipeline and targets `/Game/MATAR/Heroes/Ranger/Source`.

## Latest verified Ranger preflight

GitHub Actions run **46749554439** on commit `08e3ba997e01bc668da8c730654277799c758bc4` completed successfully:

- Both Python scripts passed `py_compile`.
- GLB 2.0 container, JSON/BIN chunks, buffer bounds, and structural references passed validation.
- 1 mesh, 1 skin, 21 joints, 1 material, 3 textures/images.
- 8 named animation clips: attack, death, dodge, hit, idle, run, skill, walk.
- 504 animation channels; 530 buffer views and 527 accessors.
- The validator explicitly reports Unreal import and visual checks as NOT verified.

Detailed evidence: [GitHub Actions run 46749554439](https://github.com/fadimatar112211-bit/Archer-fm/actions/runs/46749554439) and its `matar-unreal-ranger-preflight` artifact.

## Current verification boundary

- Repository source asset presence and GLB structure are verified by automated inspection.
- A structural GLB pass does **not** prove Unreal import success, correct materials, rig deformation, animation playback, character scale/orientation, visual polish, Android performance, or device compatibility.
- This environment does not currently have Unreal Editor installed, so no Editor import, viewport inspection, animation playback, cook, APK, or device test is claimed.
- Android packaging requires Unreal's Android SDK/NDK/JDK toolchain. Do not start a paid cloud build without explicit approval.

## Next Ranger acceptance checks

1. Import the GLB as a Skeletal Mesh and confirm a Skeleton is created.
2. Confirm all 8 expected AnimSequence assets exist.
3. Inspect materials and textures in the viewport.
4. Preview every clip and inspect deformation, root motion, facing direction, and foot contact.
5. Normalize the character scale and forward axis only after inspecting the imported asset.
6. Create the Ranger gameplay Blueprint only after the asset passes the checks above.
