# Phase 3 — Hero combat and five-hit combo visuals

## Scope

This phase improves the existing manual basic-attack flow. The joystick and the
existing attack/ability control layout are intentionally unchanged. Ultimate
abilities remain separate and are not part of the five-hit combo.

## Implemented in this branch

- Exposed the active combo step and a monotonically increasing attack serial
  from `Hero3D`, so the 3D renderer can distinguish consecutive strikes that
  share the same GLB attack clip.
- Restarted the production GLB attack animation for every combo strike instead
  of treating `attack1` through `attack5` as one unchanged animation state.
- Added a forgiving 0.72-second link window between manually tapped attacks.
  Taps buffered during an active attack still chain immediately.
- Kept the five-hit sequence ordered and distinct; the fifth hit closes and
  resets the combo.
- Kept the hero's slash/projectile/impact effects visible as an overlay while
  the Filament 3D world is active, without drawing a duplicate 2D hero model.
- Added five colored combo pips and a compact progress label above heroes while
  a combo is active. The tint follows the hero identity.
- Added floating world-space damage numbers, with a stronger fifth-hit marker.
- Added hero and monster hit reactions when health decreases.
- Added automated tests for all five steps, attack serial progression, combo
  timeout/reset behavior, and fifth-hit damage feedback.

## Validation still required

- Run `flutter analyze` and the full `flutter test` suite on this branch.
- Verify that every hero's GLB attack clip restarts for each of the five hits.
- Visually inspect the five-hit combo in the actual 3D arena during the single
  combined Android emulator run after the remaining feature phases.
- Confirm that the attack and joystick controls remain unchanged.

This phase is code-complete pending the combined in-game visual acceptance.
