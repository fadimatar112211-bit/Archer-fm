#!/usr/bin/env python3
"""Validate the Ranger combat animation/VFX specification without Unreal."""
from __future__ import annotations
import json
import sys
from pathlib import Path

SPEC = Path(__file__).resolve().parents[1] / "Config" / "RangerCombatSpec.json"
BASE_CLIPS = {"idle", "walk", "run", "attack", "dodge", "hit", "death", "skill"}
REQUIRED_COMBO_EVENTS = {"attack_start", "projectile_spawn", "recovery_complete"}
REQUIRED_ULT_EVENTS = {"cast_start", "release", "recovery_complete", "impact_wave"}

def main() -> int:
    data = json.loads(SPEC.read_text(encoding="utf-8"))
    errors: list[str] = []
    character = data.get("character_model", {})
    if character.get("preserve_original") is not True:
        errors.append("original character preservation must be enabled")
    if set(character.get("existing_clips", [])) != BASE_CLIPS:
        errors.append("base clip list must contain exactly the 8 verified Ranger clips")

    combo = data.get("combo", [])
    if len(combo) != 5:
        errors.append(f"expected 5 combo attacks, found {len(combo)}")
    if [x.get("tap") for x in combo] != [1, 2, 3, 4, 5]:
        errors.append("combo taps must be ordered 1 through 5")
    if len({x.get("clip") for x in combo}) != len(combo):
        errors.append("combo clip names must be unique")
    for action in combo:
        errors.extend(validate_action(action, REQUIRED_COMBO_EVENTS, "combo"))

    ultimates = data.get("ultimates", [])
    if len(ultimates) != 4:
        errors.append(f"expected 4 ultimates, found {len(ultimates)}")
    if len({x.get("clip") for x in ultimates}) != len(ultimates):
        errors.append("ultimate clip names must be unique")
    for action in ultimates:
        errors.extend(validate_action(action, REQUIRED_ULT_EVENTS, "ultimate"))
        cues = action.get("vfx_requirements", [])
        if len(cues) < 4 or len(cues) != len(set(cues)):
            errors.append(f"{action.get('id')}: expected at least 4 unique VFX cues")

    print(f"Base clips: {len(character.get('existing_clips', []))}")
    print(f"Combo actions: {len(combo)}")
    print(f"Ultimate actions: {len(ultimates)}")
    print(f"Custom animation clips specified: {len(combo) + len(ultimates)}")
    if errors:
        print("RESULT: FAIL")
        for error in errors:
            print(" - " + error)
        return 1
    print("RESULT: PASS — combat specification structure, event timing and unique clip names are valid.")
    print("NOTE: this validates the design data only; it does not claim custom clips or VFX have been authored.")
    return 0

def validate_action(action: dict, required_events: set[str], group: str) -> list[str]:
    errors: list[str] = []
    name = action.get("id", "<unnamed>")
    duration = action.get("duration", 0)
    if not action.get("clip"):
        errors.append(f"{group} {name}: missing clip name")
    if not isinstance(duration, (int, float)) or duration <= 0:
        errors.append(f"{group} {name}: invalid duration")
        return errors
    events = action.get("events", [])
    event_names = {event.get("event") for event in events}
    missing = required_events - event_names
    if missing:
        errors.append(f"{group} {name}: missing events {sorted(missing)}")
    times = [event.get("time", -1) for event in events]
    if times != sorted(times):
        errors.append(f"{group} {name}: events are not time ordered")
    for event in events:
        t = event.get("time")
        if not isinstance(t, (int, float)) or t < 0 or t > duration:
            errors.append(f"{group} {name}: event time {t!r} is outside clip duration")
    return errors

if __name__ == "__main__":
    raise SystemExit(main())
