# MATAR Unity Project Rules

- Unity 6 only; use C# for gameplay and editor tooling.
- Do not add Godot or Flutter runtime code to this project.
- Do not rename or move existing files without explicit permission.
- Keep all new Unity work inside this folder.
- Preserve the legacy Archer-fm project outside this folder.
- Before edits, inspect the relevant files and make a commit or backup.
- Make focused changes; avoid unnecessary whole-file rewrites.
- Do not claim Unity import, play-mode, build, or device tests unless actually run in Unity.
- After code changes, run Unity batch validation when an Editor is available and report exact errors.
- Treat the imported Ranger GLB as source art; validate scale, materials, rig, and all animation clips before gameplay integration.
