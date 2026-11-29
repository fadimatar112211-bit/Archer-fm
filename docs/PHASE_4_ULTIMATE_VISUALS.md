# Phase 4 — Hero ultimate abilities

## Scope

Implement and visually distinguish all 16 ultimate abilities: four per hero
(Ranger, Flame, Shadow, Storm). Ultimates are independent from the manual
five-hit basic-attack combo. The existing combat-button layout and joystick
remain unchanged.

## Ability names and unlock levels

| Hero | Level 1 | Level 10 | Level 20 | Level 30 |
|---|---|---|---|---|
| Ranger | وابل النجوم | السهم الثاقب | حارس الغابة | القنص الأسطوري |
| Flame | ثوران الجحيم | مذنب اللهب | وسم الاحتراق | صحوة العنقاء |
| Shadow | اختفاء قاتل | تقاطع الظلال | سم العتمة | حكم الظلام |
| Storm | صاعقة السماء | سلسلة الرعد | حقل العاصفة | طوفان البرق |

## Implemented

- Added 16 hero-and-slot-specific visual presentations to Hero3D.
- Ranger effects emphasize arrow volleys, piercing shots, leaf guardians, and
  precision targeting.
- Flame effects emphasize eruptions, falling meteors, burning sigils, and
  phoenix wings.
- Shadow effects emphasize afterimages, cross-slashes, poison clouds, and a
  dark vortex.
- Storm effects emphasize targeted lightning, chained bolts, storm fields,
  and radial thunder pillars.
- Kept authoritative damage, status effects, cooldowns, and energy costs in
  ArenaMatch; the Hero3D layer supplies visuals only, avoiding duplicate
  damage application.
- Preserved unlock gates at levels 1, 10, 20, and 30, four independent
  cooldowns, and the 40-level cap.
- Kept ultimates independent from comboStep and the five-hit sequence.
- Added automated coverage for all 16 visual signatures, unlock milestones,
  cooldown activation, and combo separation.
- Changed Android workflow so emulator smoke testing is manual-only. Pushes
  still run Flutter analysis, unit tests, and APK compilation; a full emulator
  run can be dispatched once all requested features are ready.

## Validation

- Automated checks are required before this phase can be accepted.
- No emulator is to be started during this phase.
- Final visual acceptance is deferred to the single combined emulator test
  after the remaining game phases are complete.
