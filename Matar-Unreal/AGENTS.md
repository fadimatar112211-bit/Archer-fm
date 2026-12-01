# MATAR Unreal Project Rules

- Use Unreal Engine 5.6 project conventions only.
- Keep this project isolated in `Matar-Unreal/`; do not modify legacy Flutter, Godot, or Unity projects unless explicitly requested.
- Use Blueprint-first gameplay; add C++ only when it materially helps.
- Do not rename or move existing files or source assets without permission.
- Treat the Ranger GLB as immutable source art. Create imported/optimized derivatives separately.
- Before edits, inspect relevant files and commit focused changes.
- Do not claim Editor import, animation playback, visual inspection, Android packaging, or device testing unless actually run.
- Mobile target: landscape Android, scalable quality, optimized materials, meshes, shadows, and effects.
- First milestone: one correctly scaled Ranger with verified idle/run/attack/dodge/hit/death/skill animation playback, then one polished arena.
