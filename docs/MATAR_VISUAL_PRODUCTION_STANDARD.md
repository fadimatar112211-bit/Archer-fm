# MATAR — Mobile 3D Visual Production Standard

**Target engine:** Godot 4.4.1  
**Target renderer:** Mobile  
**Working branch:** `migration/godot4`  
**Status:** Approved production direction; acceptance evidence still required.

## Goal

Deliver a polished, readable 3D mobile arena game with a semi-realistic chibi fantasy art direction. Visual quality must come from the actual runtime assets, materials, animation, lighting and environment—not from concept images or screenshots composited outside the game.

## Non-negotiable art direction

- Preserve each hero's established identity, silhouette, face, hair, colors, armor and weapon.
- Ranger is the first visual benchmark. Do not approve the model until a close-up runtime capture shows the face, eyes, hair, hood, armor, hands, bow and material response clearly.
- Do not replace an existing GLB with a generated image or an unrelated model.
- Keep the four arena regions visually distinct: forest, desert, snow and volcano. A single biome must never dominate the whole arena.
- Use readable proportions and silhouettes at the actual mobile gameplay camera distance; detail that disappears at phone resolution does not count as a successful improvement.
- Keep all in-game text Arabic and preserve landscape mobile composition.

## Production work order

### V1 — Ranger visual benchmark
1. Confirm the exact GLB source path and import settings from the active branch.
2. Produce genuine Godot runtime captures: front, three-quarter, side, back, face close-up, and representative idle/run/attack/dodge poses.
3. Compare those captures against the approved hero reference sheet. Record each mismatch before editing.
4. Correct the source model/materials/rig as needed; retain the existing skeleton and animation clips wherever valid.
5. Verify the model in the live arena at gameplay scale, not only in a preview scene.

**Acceptance:** approved likeness; readable face at gameplay distance; no black/missing materials; correct weapon grip and bow orientation; no visible mesh clipping; all required animation clips play without broken skinning.

### V2 — Materials and rendering
- Prefer authored PBR material maps (base color, normal, roughness/metallic where appropriate) over flat runtime color replacement.
- Use physically plausible roughness/metallic values; reserve emission for eyes, magic, energy and intentional luminous details.
- Keep mobile-friendly shader complexity and texture sizes; avoid unsupported renderer features.
- Validate directional shadows, contact grounding, exposure, tone mapping and bloom on the Mobile renderer.
- Add scalable quality tiers rather than assuming every device can sustain the highest settings.

### V3 — Arena environments
- Build four distinct biome identities with terrain surface variation, landmark silhouettes, props, foliage/rocks, local lighting accents and readable transitions.
- Replace placeholder primitives with authored meshes or carefully assembled modular environment assets where they are prominent in camera.
- Preserve gameplay collision, lanes, objective visibility and fair navigation while improving visuals.
- Validate the arena from the actual elevated gameplay camera at 16:9 and common phone aspect ratios.

### V4 — Combat presentation
- Give attacks anticipation, readable contact frames, hit reactions, impact particles, trails and brief camera feedback.
- Ensure effects communicate damage and ability type without obscuring the hero, enemies, health bars or controls.
- Keep the five-hit combo separate from the four level-unlocked Ultimates.

### V5 — Mobile performance
- Profile on representative physical Android devices; record FPS, frame time, memory, thermal behaviour and loading time.
- Target 60 FPS on capable devices, with stable lower quality tiers for mid-range devices.
- Use LODs, sensible shadow distance, instancing, texture compression and pooled transient effects where measurements justify them.
- Do not call performance complete based only on editor or headless CI runs.

## Required evidence for every visual milestone

1. Commit SHA and exact changed asset/script paths.
2. Godot version and renderer used for the capture.
3. Unedited runtime screenshots at gameplay distance and close-up.
4. Animation/rig validation output.
5. Before/after comparison against the approved reference.
6. CI result plus physical-device result when a milestone claims mobile readiness.

## Current known gates

- The Ranger arena has a Godot runtime scene and a previous headless/render preview path.
- A previous validation run reached arena startup and generated a 1280x720 preview, but the Ranger combat smoke test failed on a terrain vertex-color assertion. Android export and later hero audits were skipped in that run.
- A previous preview is not a visual approval: it does not provide a sufficiently close face inspection.
- The approved hero reference sheet must be present in the active branch or supplied again before a definitive likeness sign-off.
- No APK or physical-device performance result is considered verified until a successful current workflow and device test exist.

## Current Ranger implementation status

- A dedicated studio capture runner now exists at `godot/scripts/tests/ranger_studio_capture.gd`.
- The preview scene at `godot/scenes/heroes/ranger_preview.tscn` now instances the production `RangerPlayer` scene, so captures include the runtime model fit and material palette rather than a raw GLB-only preview.
- The capture runner checks the face mesh, blue iris material and signature hair/cloak/armor/bow parts, then saves front, three-quarter, side, back, face close-up and idle/run/attack/dodge captures under `godot/reports/ranger_visual/`.
- The workflow uploads those captures and the report as part of the Ranger validation artifact.
- This automation is committed, but its latest GitHub Actions run has not yet produced a job result or artifact. Therefore no visual approval or model-edit completion is claimed.
- The official hero reference sheet is still required in the active branch for likeness comparison and final sign-off.

## Immediate next deliverable

Create a dedicated Ranger close-up/turntable preview using the exact imported GLB in Godot, with neutral studio lighting and fixed camera framing. Capture front, three-quarter and side views plus idle and attack poses. This is a diagnostic capture of the real model, not a redesigned replacement. Only after visual review should mesh/material/face edits be selected.
