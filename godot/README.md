# MATAR — Godot 4

This is the active Godot 4 game project inside the existing Archer-fm repository. The original Flutter project is preserved at the repository root as legacy source; active game development is in this directory.

## Open and run

1. Install Godot 4.4.1 or a compatible Godot 4.x release.
2. From the repository root, stage the original hero and monster GLBs:

```bash
bash tools/godot/prepare_assets.sh
```

3. Open `godot/project.godot` in Godot.
4. Run the main scene. The current playable prototype starts in the Ranger arena.

## Current vertical slice

- Godot 4.4.1, GDScript, Compatibility renderer, landscape 16:9.
- Ranger as a 3D CharacterBody using the exact original 27,972,204-byte (`27.97 MB`) `ranger_merged_animated.glb`, imported as a 21-bone rig with eight authored animation clips. The smaller 2.69 MB Ranger export is not used by the Godot game.
- 3D arena with a subdivided sculpted terrain mesh, per-triangle vertex-color variation, terrain collision, stone lanes, carved river channel, water, broad wooden bridge, shoreline stones and reeds, rocks, trees, cover, boundaries, and a glowing crystal objective.
- Four rigged monster GLBs with seven imported animation categories each, distinct health/speed/approach slots, health labels, attack warning telegraphs, hit reactions, damage numbers, and attack/death effects.
- Close elevated follow camera, Arabic HUD, virtual joystick, manual one-tap arrow attack, five-hit combo, dodge/invulnerability, XP progression to level 40, and four separate Ultimates unlocked at levels 1/10/20/30.

## Controls

- Desktop: WASD or arrow keys to move, left mouse button to attack, Space to dodge, Q for Ultimate 1.
- Mobile UI: on-screen joystick, attack, dodge, and four Ultimate buttons.

## Validation

The GitHub Actions workflow imports the Godot project, starts the arena, checks the four monster rigs and their animation clips, captures a 1280×720 rendered preview, runs the Ranger combat/progression smoke test, and audits all four hero GLBs. The asset staging script hard-fails unless the in-project Ranger file is exactly 27,972,204 bytes; it never overwrites it with the smaller legacy Ranger export. Ranger checks now target the original 21-bone rig and its eight authored clips rather than assuming node names from the previous model.

The automated checks verify project loading and scripted behavior. They do not replace visual review of character likeness, animation deformation, hit contact timing, actual Android touch handling, or real-device performance.

## Still required before phone testing

- Review the newest rendered preview and refine any camera, terrain, enemy-spacing, or animation issues it exposes.
- Continue Ranger attack/dodge animation timing and bow/hand presentation.
- Improve terrain materials, water appearance, environmental lighting, and prop quality beyond the current procedural prototype.
- Restore the approved hero reference sheet and compare Ranger face/proportions directly.
- Configure Android export, build an APK, and validate touch controls and performance on a real device.

## Migration rules

- Keep the Flutter project intact as legacy source.
- Continue development on `migration/godot4`.
- Keep PR #35 in Draft until the user approves promotion.
- Never merge this work into `main` without explicit user approval.
## Android test APK

The `MATAR Godot 4 validation` GitHub Actions workflow also exports a debug APK for ARM64 Android devices and uploads it as the `MATAR-Android-debug-APK` artifact when the export step succeeds. This is a development build signed with the Android debug key, not a Play Store release.
