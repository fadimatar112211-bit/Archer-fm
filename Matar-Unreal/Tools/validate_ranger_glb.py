#!/usr/bin/env python3
"""License-free structural preflight for MATAR's source Ranger GLB."""
from __future__ import annotations
import json
import struct
import sys
from pathlib import Path

MODEL = Path("Matar-Unity/Assets/Art/Heroes/Ranger/ranger_merged_animated.glb")
REPORT = Path("Matar-Unreal/Artifacts/ranger-glb-preflight.txt")

def main() -> int:
    lines = ["MATAR UNREAL RANGER GLB PREFLIGHT", f"File: {MODEL.as_posix()}"]
    def finish(ok: bool, message: str) -> int:
        lines.append(("RESULT: PASS" if ok else "RESULT: FAIL") + " — " + message)
        REPORT.parent.mkdir(parents=True, exist_ok=True)
        REPORT.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print("\n".join(lines))
        return 0 if ok else 1

    if not MODEL.is_file():
        return finish(False, "Ranger GLB is missing")
    raw = MODEL.read_bytes()
    lines.append(f"File bytes: {len(raw)}")
    if len(raw) < 20:
        return finish(False, "file is too small")
    magic, version, declared_length = struct.unpack_from("<4sII", raw, 0)
    if magic != b"glTF" or version != 2 or declared_length != len(raw):
        return finish(False, "invalid GLB 2.0 header or length")
    offset, document = 12, None
    chunks = []
    while offset < len(raw):
        if offset + 8 > len(raw):
            return finish(False, "truncated chunk header")
        size, kind = struct.unpack_from("<I4s", raw, offset)
        offset += 8
        end = offset + size
        if end > len(raw):
            return finish(False, "chunk extends beyond file")
        chunks.append(kind.decode("ascii", "replace"))
        if kind == b"JSON":
            try:
                document = json.loads(raw[offset:end].decode("utf-8").rstrip(" \t\r\n\0"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                return finish(False, "invalid JSON chunk: " + str(exc))
        offset = end
    if document is None or document.get("asset", {}).get("version") != "2.0":
        return finish(False, "missing glTF 2.0 JSON document")
    for key in ("scenes", "nodes", "meshes", "skins", "materials", "accessors", "animations"):
        lines.append(f"{key}: {len(document.get(key, []))}")
    names = [a.get("name", f"Animation_{i}") for i, a in enumerate(document.get("animations", []))]
    for name in names:
        lines.append("ANIMATION: " + name)
    expected = ("idle", "walk", "run", "attack", "dodge", "hit", "death", "skill")
    missing = [k for k in expected if not any(k in n.lower() for n in names)]
    if missing:
        lines.append("WARNING missing animation name match: " + ", ".join(missing))
    if not document.get("meshes") or not document.get("nodes") or not document.get("animations"):
        return finish(False, "mesh, node, or animation data is absent")
    lines.append("Chunks: " + ", ".join(chunks))
    return finish(True, "GLB 2.0 structure valid; Unreal import and visual checks are NOT verified")

if __name__ == "__main__":
    sys.exit(main())
