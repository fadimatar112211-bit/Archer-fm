# MATAR — Ranger completion pass

Scope for this pass: Ranger only. Do not start further arena/map work until the user accepts the finished Ranger.

## Reference identity to preserve

Use `assets/heroes/ranger/ranger_reference_crop.png` as the Ranger appearance reference:
- chibi male archer with short, thick brown hair and blue eyes;
- green knee-length cloak and shoulder mantle;
- layered leather/bronze/gold armour over the green tunic;
- green energy recurve bow and back quiver;
- readable face and hand/weapon silhouette.

The production source is `assets/heroes/ranger/source/ranger_source.blend`; the exported runtime GLB is `assets/heroes/ranger/model/ranger_animated.glb`, staged by `tools/godot/prepare_assets.sh` into `godot/assets/heroes/ranger/ranger_animated.glb`.

## Runtime issues addressed

- Dedicated Idle, Walk and Run clips are explicitly set to loop. This prevents a one-shot imported locomotion clip from stopping after its first playback.
- Locomotion state checks the actual AnimationPlayer state and restores the correct clip after action animations.
- Analogue joystick magnitude is preserved: partial deflection selects Walk and full deflection selects Run, rather than normalizing every input to full speed.
- Attack, Dodge, Hit and Skill use controlled playback speeds and recovery windows derived from their imported clip lengths.
- Ranger's arrow is released after a short bow-draw animation delay instead of appearing immediately on the tap.
- The active GLB is logged at runtime with skeleton bone count, mesh-part count and imported animation names.
- Replaced unsupported Blender Shader-to-RGB toon material dependence with explicit Godot StandardMaterial3D colors based on the source material/part names. This corrects the nearly-black Ranger appearance seen in the earlier arena capture and restores readable skin, blue eyes, brown hair, green cloak, bronze armour and emissive green bow materials.
- Reframed the dedicated Ranger studio preview from the front with a tighter camera, dark neutral background, face fill and green cloak rim lighting.

## Regression coverage added

- Physical CharacterBody3D movement from joystick input.
- Analogue walk versus full-speed run and return to idle.
- Continuous Run loop after more than one source animation cycle.
- Attack and Dodge animation start and return to locomotion.
- Imported eight-clip animation catalogue.
- Ranger face, blue irises, hair, cloak, chest/shoulder armour, bracers, energy bow and quiver presence.
- Minimum rig-bone and mesh-part checks, plus face/eye/bow material checks.

## Not yet accepted

A passing Godot 4.4.1 validation run is still required for the latest commit, followed by review of a fresh rendered Ranger preview. The final acceptance also requires real Android testing for movement, facing, animation timing, bow release, and performance.

Do not mark Ranger complete, build a release APK, or resume map development until those checks and the user's visual approval are complete.
