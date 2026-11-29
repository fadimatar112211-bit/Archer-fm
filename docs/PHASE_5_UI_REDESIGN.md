# Phase 5 — Arabic Game UI Redesign

## Approved visual direction

The user approved the **right-hand design variant** shown for every screen in the Archer FM UI concept sheet. Treat that variant as the visual target for this phase. Do not generate separate mockups or silently switch to the left-hand variants.

## Scope

Redesign the following game-facing screens in Arabic RTL, with a consistent polished fantasy/chibi visual language:

1. Main home hub
2. Hero selection
3. Hero progression and upgrades
4. Weapons and equipment
5. Inventory and rewards
6. Game mode and arena selection
7. Missions and achievements
8. In-game shop (soft currency / earned resources; no ads)
9. Match results (win and loss states)
10. Settings and player profile

## Integration rules

- Keep the existing arena combat HUD, movement joystick, attack controls, combo and Ultimate systems intact.
- Reuse existing game services, inventory/progression controllers, and screen navigation wherever they already provide working behavior.
- Every redesigned button must navigate to or invoke a real existing action. Do not add decorative controls that pretend to work.
- Preserve offline play when optional account services are unavailable.
- Keep the UI fully Arabic and right-to-left; support the existing landscape mobile layout.
- Keep all work on `feature/phase-5-ui-shell` until implementation and tests are reviewed. Do not merge to `main` during the current APK build.
- Do not run an emulator. Run static analysis and automated Flutter tests only when the implementation reaches a coherent checkpoint.

## Delivery sequence

1. Inspect and map existing screens, routes, services, and tests before replacing anything.
2. Establish shared visual tokens and reusable panels, buttons, resource counters, and navigation components.
3. Implement the home hub and connect its navigation to existing working screens.
4. Redesign hero selection and progression using the existing hero catalog and inventory state.
5. Redesign equipment, inventory, modes, missions, shop, results, settings, and profile in small reviewable groups.
6. Add/update widget tests for navigation and key screen states.
7. Review all changes and report exact files, tests, and remaining gaps before proposing a PR.

## Non-goals

- No changes to arena combat controls or combat mechanics as part of this UI phase unless a separate bug requires it.
- No emulator launch or APK build from this feature branch while the user's current main-branch APK workflow is running.
- No merge to `main` until the user has reviewed the completed phase.
