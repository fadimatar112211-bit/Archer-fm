# Ranger source model

Primary imported source: `ranger_merged_animated.glb`.

This is the larger merged animated Ranger model from branch `ranger-reference-work`, not the smaller 2.69 MB `ranger_animated.glb`.

Before production use in Unity:
1. Import and inspect the model hierarchy and renderers.
2. Verify material and texture references.
3. Verify rig/avatar and all animation clips.
4. Check model bounds and normalize in-scene height to the target character scale.
5. Create and test the Animator Controller for idle, run, attack, dodge, hit, death, and skill.

Do not overwrite the source model during optimization; create derived assets separately.
