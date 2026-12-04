# Ranger completion status — MATAR (Unreal Engine 5.6)

## Verified source baseline
- Original source: `Matar-Unity/Assets/Art/Heroes/Ranger/ranger_merged_animated.glb`
- File size: 27,972,204 bytes.
- GLB 2.0, 1 mesh, 1 skin, 21 joints, 1 material, 3 textures/images.
- Eight source clips: idle, walk, run, attack, dodge, hit, death, skill.
- Source preflight evidence: GitHub Actions run 46749554439.
- This is structural validation, not visual Unreal validation.

## Work added in this branch
- `Config/RangerCombatSpec.json`: five independently named combo clips and four original ultimate designs, with event timings, projectile socket cues, and VFX asset requirements.
- `Tools/validate_ranger_combat_spec.py`: checks counts, unique clip names, event ordering, event timing, and required VFX cues.
- `Tools/audit_ranger_editor.py`: runs inside Unreal Editor after import and checks SkeletalMesh/Skeleton/AnimSequence presence, all eight base clips, skeleton links, and clip durations.
- `.github/workflows/matar-ranger-combat.yml`: runs the source GLB preflight, combat-spec validator, and Python syntax check.

## Still not complete (do not mark as done)
1. Unreal Editor import and viewport inspection.
2. Review all eight source animations on the actual imported skeleton.
3. Author and export five new combo animation clips.
4. Author and export four new ultimate animation clips.
5. Create Niagara VFX assets named in the combat specification.
6. Connect animation events, projectile spawning, damage windows, hit reactions, and cooldown/input logic.
7. Test on Android hardware for scale, readability, frame pacing, and memory.

## Required next Editor pass
1. Open `Matar-Unreal/Matar.uproject` in Unreal Engine 5.6.
2. Run `Tools/import_ranger.py` from the Editor Python console.
3. Run `Tools/audit_ranger_editor.py`.
4. Resolve every import/audit failure before creating the gameplay character Blueprint.
5. Use `Config/RangerCombatSpec.json` as the contract for the nine custom combat clips and their Niagara event cues.

The original GLB is never overwritten by this pipeline. Custom clips must target its existing 21-joint Skeleton.
