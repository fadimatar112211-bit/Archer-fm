#!/usr/bin/env python3
"""License-free structural preflight for MATAR's Ranger GLB.

This validates the GLB 2.0 container and reports glTF scene/model metadata.
It does NOT replace Unity/glTFast import, visual inspection, or animation playback.
"""
from __future__ import annotations

import json
import struct
import sys
from pathlib import Path

MODEL = Path("Matar-Unity/Assets/Art/Heroes/Ranger/ranger_merged_animated.glb")
REPORT = Path("Matar-Unity/Artifacts/ranger-glb-preflight.txt")


def fail(message: str, lines: list[str]) -> int:
    lines.append("RESULT: FAIL")
    lines.append("ERROR: " + message)
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 1


def main() -> int:
    lines = ["MATAR RANGER GLB PREFLIGHT", f"File: {MODEL.as_posix()}"]
    if not MODEL.is_file():
        return fail("Ranger GLB is missing.", lines)

    raw = MODEL.read_bytes()
    lines.append(f"File bytes: {len(raw)}")
    if len(raw) < 20:
        return fail("File is too small to be a valid GLB 2.0 container.", lines)

    magic, version, declared_length = struct.unpack_from("<4sII", raw, 0)
    if magic != b"glTF":
        return fail("Invalid GLB magic header.", lines)
    if version != 2:
        return fail(f"Expected GLB version 2, found {version}.", lines)
    if declared_length != len(raw):
        return fail(f"Header length {declared_length} does not match file length {len(raw)}.", lines)

    offset = 12
    document = None
    chunk_types: list[str] = []
    while offset < len(raw):
        if offset + 8 > len(raw):
            return fail("Truncated GLB chunk header.", lines)
        chunk_length, chunk_type = struct.unpack_from("<I4s", raw, offset)
        offset += 8
        end = offset + chunk_length
        if end > len(raw):
            return fail("GLB chunk extends beyond end of file.", lines)
        chunk_types.append(chunk_type.decode("ascii", errors="replace"))
        if chunk_type == b"JSON":
            try:
                document = json.loads(raw[offset:end].decode("utf-8").rstrip(" \t\r\n\0"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                return fail(f"Invalid glTF JSON chunk: {exc}", lines)
        offset = end

    if document is None:
        return fail("GLB has no JSON chunk.", lines)

    asset = document.get("asset", {})
    if asset.get("version") != "2.0":
        return fail(f"Expected glTF asset.version 2.0, found {asset.get('version')!r}.", lines)

    meshes = document.get("meshes", [])
    nodes = document.get("nodes", [])
    skins = document.get("skins", [])
    animations = document.get("animations", [])
    materials = document.get("materials", [])
    accessors = document.get("accessors", [])
    scenes = document.get("scenes", [])

    lines.extend([
        f"GLB version: {version}",
        f"Chunks: {', '.join(chunk_types)}",
        f"Scenes: {len(scenes)}",
        f"Nodes: {len(nodes)}",
        f"Meshes: {len(meshes)}",
        f"Skins: {len(skins)}",
        f"Materials: {len(materials)}",
        f"Accessors: {len(accessors)}",
        f"Animations: {len(animations)}",
    ])

    animation_names = [a.get("name", f"Animation_{i}") for i, a in enumerate(animations)]
    for name in animation_names:
        lines.append(f"ANIMATION: {name}")

    expected = ("idle", "walk", "run", "attack", "dodge", "hit", "death", "skill")
    lower_names = [name.lower() for name in animation_names]
    missing = [key for key in expected if not any(key in name for name in lower_names)]
    if missing:
        lines.append("WARNING: No animation name matched: " + ", ".join(missing))

    if not meshes:
        return fail("No mesh objects found in glTF document.", lines)
    if not nodes:
        return fail("No nodes found in glTF document.", lines)
    if not animations:
        return fail("No animation clips found in glTF document.", lines)

    lines.append("RESULT: PASS (GLB structure only; Unity import and visual quality remain unverified)")
    REPORT.parent.mkdir(parents=True, exist_ok=True)
    REPORT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print("\n".join(lines))
    return 0


if __name__ == "__main__":
    sys.exit(main())
