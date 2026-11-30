# MATAR — Godot 4 migration and Ranger vertical slice

## Project boundaries

- Repository: `fadimatar112211-bit/Archer-fm`
- Active branch: `migration/godot4`
- Review PR: [#35](https://github.com/fadimatar112211-bit/Archer-fm/pull/35) — Draft, not merged
- New Godot project: `godot/`
- Legacy Flutter project: preserved at the repository root; not deleted or replaced
- Engine: Godot 4.4.1, GDScript, Compatibility renderer
- Target layout: landscape 16:9, initial viewport 1280×720
- UI language: Arabic

No work in this migration should be merged to `main` without explicit user approval.

## Hero assets and import evidence

Source GLBs remain in the existing repository asset tree and are staged into `godot/assets/heroes/` by `tools/godot/prepare_assets.sh` during CI:

- Ranger: `assets/heroes/ranger/model/ranger_animated.glb`
- Flame: `assets/heroes/flame/model/flame_animated.glb`
- Shadow: `assets/heroes/shadow/model/shadow_animated.glb`
- Storm: `assets/heroes/storm/model/storm_animated.glb`

The successful audit confirms for each hero: 30 bones, 8 imported animation clips, and active Idle playback. Animation categories are Attack, Death, Dodge, Hit, Idle, Run, Skill, and Walk. This proves the GLBs import and their Idle animation can play; it does not prove correct skin deformation, visual likeness, or every transition in real gameplay.

## Current Ranger vertical slice

The Godot main scene loads:

- A procedural 3D arena with sculpted grass terrain and collision, stone lanes, river channel, riverbanks, a broad plank bridge, cover, rounded rocks, trees, arena boundaries, and a glowing crystal objective.
- A Ranger `CharacterBody3D` using the imported animated GLB.
- A smoothed, elevated follow camera with closer framing.
- Three temporary training enemies with chase/attack behavior, a visible wind-up warning ring, health labels, floating damage numbers, hit flash, defeat burst, and a short emissive melee slash effect when their attack connects.
- Arabic HUD with health, level/XP, five-hit combo, virtual joystick, attack, dodge, and four Ultimate buttons.

Desktop test controls: WASD/arrow keys move, left mouse fires one arrow, Space dodges, Q casts Ultimate 1. Mobile movement uses the on-screen joystick and action buttons.

### Ranger visual/material correction

The first rendered capture exposed that the imported Ranger GLB had 199 mesh parts whose imported materials had black albedo, no albedo textures or vertex colors, and white emission enabled. That made the character render as an overexposed white silhouette.

A runtime material restoration pass now assigns a named-part palette based on the existing mesh names:
- warm skin, brown hair, blue eyes
- forest-green cloak/cloth and bow frame
- muted armor/metal and gold accents
- selective green/blue emission for the bow, arrow, aura, and eye-glow details

The Ranger model is automatically fitted to a 2.85-unit visual height and grounded using its imported mesh bounds. CI checks the scale and face material. This is a practical recovery of the current GLB's intended palette, not final reference-image sign-off.

### Combat and progression

- Manual attack: one tap fires one 3D arrow.
- Five-hit combo with staged damage multipliers.
- Dodge with brief invulnerability.
- Four separate Ultimates, independent of the five-hit combo, unlocked at levels 1, 10, 20, and 30:
  1. Empowered aimed arrow
  2. Chain lightning that jumps between nearby targets
  3. Long-range shadow execution
  4. Arrow storm with visible falling arrow projectiles and area damage
- XP progression is capped at level 40.
- Ultimates share a cooldown and display unlock/cooldown state on the HUD.

The combat smoke test checks enemy silhouette parts and idle-hidden warning rings, green arrow impact VFX, enemy melee slash VFX, combo progression, unlock thresholds, the empowered projectile, actual chain-lightning damage, and arrow-storm projectile creation.

## Latest verified build — PASS

GitHub Actions [run 46422706016](https://github.com/fadimatar112211-bit/Archer-fm/actions/runs/46422706016) passed on commit `ab5fdab2569198ace8e7cb8c2d9a6e4f18c6d65b`.

Passed steps:
1. Godot 4.4.1 project import/resource validation
2. Ranger arena startup and exactly three training enemies
3. Software-rendered 1280×720 Ranger preview capture
4. Ranger combat/progression smoke test
5. Ranger, Flame, Shadow, and Storm GLB audits
6. Upload of audit reports and rendered preview

[Download the four-hero audit reports](https://github.com/fadimatar112211-bit/Archer-fm/actions/runs/46422706016/artifacts/15379278343)

The preview is an automated software-rendered CI capture. It is useful for checking camera framing, material palette, scale, arena layout, and HUD composition, but it is not a device capture or final art approval.

The latest verified enemy-visual pass adds a horned brute silhouette (head, glowing eyes, mouth, horns, belly armor, arms, claws, and feet), a warning ring before enemy attacks, and an emissive slash when an attack connects. The subsequent locomotion pass adds procedural arm and leg swings while chasing, a subtle body lean/bob, and a distinct arm pose during attack wind-up. The smoke test checks the presence of both arms and legs per enemy, verifies their rotations actually change during locomotion, and exercises the full enemy attack warning → timed damage → slash VFX sequence. Enemy limb references are cached per instance so the animation update does not scan global scene groups every physics frame; training enemies are now added to the scene only after all limb nodes are built, and smoke tests assert the cached arrays contain both arms and legs. The full Godot validation passed on the preceding visual commit; the newest limb-animation commits are queued for CI validation.

## Visual review and known limitations

The latest capture shows the Ranger's face/palette, the river crossing and bridge, the current camera framing, and the Arabic HUD. The scene is still a prototype:
- Training enemies are procedural capsule-based placeholders, not the final animated monster roster.
- Environment geometry and props are still simple low-poly prototypes; production materials, terrain detail, and environmental dressing remain.
- Hero face likeness still needs comparison with the authoritative reference sheet.
- Animation transitions, weapon attachment, hit timing, and combat VFX still need visual review in a live rendered session.
- Android export, touch ergonomics on a real phone, thermal/performance profiling, and multiplayer are not verified.

The expected reference path `assets/heroes/reference/heroes_reference_sheet.jpg` is currently absent from the checked branch (404). A repository QA report also records it as missing. Do not claim exact face/reference fidelity or substitute a generated design without the user's approval. Restore the approved reference image before final visual sign-off.

## Next work

1. Continue Ranger-first visual refinement: scale/framing, animation transitions, weapon attachment, hit timing, and readable skill VFX. Replace procedural monster limb motion with proper skeletal animation when final rigged monsters are integrated.
2. Replace the temporary training enemies with proper rigged/animated 3D monster assets.
3. Improve terrain, water, bridge, props, lighting, and materials to production quality.
4. Restore the authoritative hero reference sheet and perform a direct face/material/proportion comparison.
5. Build and test an Android export on a real device, then profile performance.
6. Only after Ranger passes visual acceptance, begin gameplay integration for Flame, Shadow, and Storm.

## Safety and migration rules

- Keep the existing Flutter project intact as the legacy source.
- Continue development on `migration/godot4`.
- Keep PR #35 in Draft until the user explicitly approves promotion.
- Never merge this work into `main` without explicit approval.
