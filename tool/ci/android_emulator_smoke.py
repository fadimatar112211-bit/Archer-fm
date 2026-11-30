#!/usr/bin/env python3
"""Android emulator smoke test: launch Archer FM and enter a match."""
from pathlib import Path
import re
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

OUT = Path("build")
PACKAGE = "com.archerfm.archer_fm"


def adb(*args, check=True, capture=False):
    return subprocess.run(
        ["adb", *map(str, args)],
        check=check,
        text=True,
        stdout=subprocess.PIPE if capture else None,
        stderr=subprocess.STDOUT if capture else None,
    )


def dump_ui(name):
    remote = f"/sdcard/{name}"
    adb("shell", "uiautomator", "dump", "--compressed", remote, check=False)
    adb("pull", remote, OUT / name, check=False)
    path = OUT / name
    if not path.exists():
        raise RuntimeError(f"UI hierarchy was not created: {name}")
    return path


def tap_text(path, needles):
    try:
        root = ET.parse(path).getroot()
    except (ET.ParseError, OSError) as error:
        print(f"Cannot parse UI hierarchy {path}: {error}")
        return False

    for node in root.iter("node"):
        label = " ".join(
            node.attrib.get(key, "") for key in ("text", "content-desc")
        )
        if not any(needle in label for needle in needles):
            continue
        match = re.search(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", node.attrib.get("bounds", ""))
        if not match:
            continue
        x1, y1, x2, y2 = map(int, match.groups())
        x, y = (x1 + x2) // 2, (y1 + y2) // 2
        print(f"Tapping {label!r} at {x},{y}")
        adb("shell", "input", "tap", x, y)
        return True
    print(f"No visible control matched: {needles}")
    return False


def screenshot(remote_name, local_name):
    adb("shell", "screencap", "-p", f"/sdcard/{remote_name}")
    adb("pull", f"/sdcard/{remote_name}", OUT / local_name)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    if not adb("shell", "pidof", PACKAGE, check=False, capture=True).stdout.strip():
        adb("shell", "am", "start", "-n", f"{PACKAGE}/.MainActivity")
    time.sleep(35)

    pid = adb("shell", "pidof", PACKAGE, check=False, capture=True).stdout.strip()
    if not pid:
        raise RuntimeError("Archer FM process is not running after launch")
    resumed = adb("shell", "dumpsys", "activity", "activities", capture=True).stdout
    if "com.archerfm.archer_fm/.MainActivity" not in resumed:
        print("Warning: MainActivity is not confirmed as the resumed activity")

    screenshot("archer-fm-home.png", "archer-fm-home.png")
    home_xml = dump_ui("archer-fm-home.xml")
    if not tap_text(home_xml, ["العب الآن", "تدريب ضد البوتات"]):
        raise RuntimeError("Could not locate a play/training button on the home screen")

    time.sleep(8)
    setup_xml = dump_ui("archer-fm-setup.xml")
    if not tap_text(setup_xml, ["ابدأ المباراة"]):
        # The setup panel can extend below the fold on some emulator densities.
        adb("shell", "input", "swipe", "900", "650", "900", "250", "450")
        time.sleep(2)
        setup_xml = dump_ui("archer-fm-setup.xml")
        if not tap_text(setup_xml, ["ابدأ المباراة"]):
            screenshot("archer-fm-setup-failed.png", "archer-fm-setup-failed.png")
            raise RuntimeError("Could not locate the match-start button on setup screen")

    time.sleep(90)
    pid = adb("shell", "pidof", PACKAGE, check=False, capture=True).stdout.strip()
    if not pid:
        raise RuntimeError("App process exited after requesting match start")

    activity = adb("shell", "dumpsys", "activity", "activities", capture=True).stdout
    (OUT / "arena-activity.txt").write_text(activity, encoding="utf-8")

    # Three untouched runtime frames: full arena, live combat, terrain depth.
    screenshot("archer-fm-arena.png", "archer-fm-arena.png")
    time.sleep(20)
    screenshot("archer-fm-arena-combat.png", "archer-fm-arena-combat.png")
    time.sleep(20)
    screenshot("archer-fm-arena-terrain.png", "archer-fm-arena-terrain.png")

    logcat = adb("logcat", "-d", "-t", "24000", capture=True).stdout
    (OUT / "android-logcat-smoke.txt").write_text(logcat, encoding="utf-8")

    # Renderer diagnostics: did Filament/stage_3d initialise, or did the Canvas
    # fallback report an error? This is evidence for the acceptance report.
    needles = (
        "stage_3d",
        "stage3d",
        "Filament",
        "filament",
        "Arena 3D renderer",
        "GLES",
        "OpenGL",
        "libflutter",
    )
    diagnostics = [
        line
        for line in logcat.splitlines()
        if any(needle in line for needle in needles)
    ]
    (OUT / "renderer-diagnostics.txt").write_text(
        "\n".join(diagnostics) + "\n", encoding="utf-8"
    )
    print("Android emulator smoke test reached the match and captured its screen.")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"ANDROID_SMOKE_FAILED: {error}", file=sys.stderr)
        try:
            logcat = adb("logcat", "-d", "-t", "24000", capture=True).stdout
            (OUT / "android-logcat-smoke.txt").write_text(logcat, encoding="utf-8")
        except Exception:
            pass
        raise
