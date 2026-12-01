# Ranger Unity setup

1. Open this folder as a Unity 6 project and let Package Manager resolve `com.unity.cloud.gltfast`.
2. Wait for `ranger_merged_animated.glb` to finish importing. glTFast imports GLB files as native Unity assets and exposes animation clips in the Project window.
3. Select the GLB and confirm its import Inspector has animation import enabled (Mecanim is preferred).
4. Run **MATAR > Ranger > Audit Imported Model**. Confirm renderers, Animator and clips are reported.
5. Run **MATAR > Ranger > Build Ranger Prefab and Animator**. This creates:
   - `Assets/Art/Heroes/Ranger/Ranger.controller`
   - `Assets/Prefabs/Heroes/Ranger.prefab`
6. Open the prefab in Prefab Mode. Check that the capsule fits the feet/body, the character faces the expected forward axis, and all clips play without deformation. Adjust the CharacterController dimensions only after viewing the model.

The setup tool selects clips by names containing idle, walk, run, attack, dodge, hit, death and skill. Missing clips are skipped and must be reviewed. It creates a starter controller, not a final combat animation system.

No Unity Editor import, prefab creation, compile, or play-mode test has been run in this environment. Do not treat the prefab as generated until the menu command has run successfully in Unity.
