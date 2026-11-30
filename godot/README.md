# MATAR — Godot 4

This directory is the new Godot 4 game project. The legacy Flutter project remains in the repository as a read-only migration source until the Godot version reaches feature parity.

## Open the project

Open this directory in Godot 4.x by selecting `godot/project.godot`.

Before opening the Ranger preview scene, run the staging script from the repository root:

```bash
bash tools/godot/prepare_assets.sh
```

Then open `res://scenes/heroes/ranger_preview.tscn` from the Godot editor. The script stages the original GLB from the preserved legacy asset directory; it does not alter or delete the source model.

## Current scope

- Project identity: MATAR
- Engine: Godot 4
- Language: GDScript (for gameplay systems)
- Target: Android, landscape 16:9
- Renderer: Compatibility renderer as the initial mobile baseline

## Migration policy

Do not delete or rewrite legacy Flutter files during migration. Move reusable assets only after auditing their format, license, size, rig, materials, and animation compatibility. Reimplement Flutter/Dart gameplay code in GDScript; it is not directly portable.

## Current limitations

This is a starter project only. Ranger has a staging script and preview scene, but the Godot import/runtime check is still pending. The full arena, combat, UI, multiplayer, save systems, and Android export configuration have not yet been migrated or verified.
