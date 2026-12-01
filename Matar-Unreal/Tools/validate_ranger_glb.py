#!/usr/bin/env python3
"""License-free structural and metadata preflight for MATAR's Ranger GLB."""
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
        chunks.append(kind.decode("ascii", "replace").rstrip("\\0"))
        if kind == b"JSON":
            try:
                document = json.loads(raw[offset:end].decode("utf-8").rstrip(" \\t\\r\\n\\0"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                return finish(False, "invalid JSON chunk: " + str(exc))
        offset = end
    if document is None or document.get("asset", {}).get("version") != "2.0":
        return finish(False, "missing glTF 2.0 JSON document")

    nodes = document.get("nodes", [])
    meshes = document.get("meshes", [])
    skins = document.get("skins", [])
    animations = document.get("animations", [])
    accessors = document.get("accessors", [])
    lines.extend([
        f"GLB version: {version}",
        "Chunks: " + ", ".join(chunks),
        f"Scenes: {len(document.get('scenes', []))}",
        f"Nodes: {len(nodes)}",
        f"Meshes: {len(meshes)}",
        f"Mesh primitives: {sum(len(m.get('primitives', [])) for m in meshes)}",
        f"Skins: {len(skins)}",
        f"Skin joints: {sum(len(s.get('joints', [])) for s in skins)}",
        f"Materials: {len(document.get('materials', []))}",
        f"Textures: {len(document.get('textures', []))}",
        f"Images: {len(document.get('images', []))}",
        f"Accessors: {len(accessors)}",
        f"Animations: {len(animations)}",
        f"Animation channels: {sum(len(a.get('channels', [])) for a in animations)}",
    ])

    positions = []
    for mesh in meshes:
        for primitive in mesh.get("primitives", []):
            index = primitive.get("attributes", {}).get("POSITION")
            if index is not None and index < len(accessors):
                accessor = accessors[index]
                if "min" in accessor and "max" in accessor:
                    positions.append((accessor["min"], accessor["max"]))
    if positions:
        mins = [min(pair[0][axis] for pair in positions) for axis in range(3)]
        maxs = [max(pair[1][axis] for pair in positions) for axis in range(3)]
        dims = [maxs[i] - mins[i] for i in range(3)]
        lines.append("POSITION bounds min: " + ", ".join(f"{v:.5f}" for v in mins))
        lines.append("POSITION bounds max: " + ", ".join(f"{v:.5f}" for v in maxs))
        lines.append("POSITION dimensions: " + ", ".join(f"{v:.5f}" for v in dims))
    else:
        lines.append("WARNING: POSITION bounds unavailable in accessor metadata")

    expected = ("idle", "walk", "run", "attack", "dodge", "hit", "death", "skill")
    names = [a.get("name", f"Animation_{i}") for i, a in enumerate(animations)]
    for animation in animations:
        name = animation.get("name", "Unnamed")
        duration = 0.0
        for sampler in animation.get("samplers", []):
            input_index = sampler.get("input")
            if input_index is not None and input_index < len(accessors):
                maximum = accessors[input_index].get("max", [])
                if maximum:
                    duration = max(duration, float(maximum[0]))
        lines.append(f"ANIMATION: {name} | duration_seconds≈{duration:.3f} | channels={len(animation.get('channels', []))}")
    missing = [key for key in expected if not any(key in name.lower() for name in names)]
    if missing:
        lines.append("WARNING missing animation name match: " + ", ".join(missing))
    if skins:
        joint_names = [nodes[i].get("name", f"node_{i}") for i in skins[0].get("joints", []) if i < len(nodes)]
        lines.append("JOINT NAMES: " + ", ".join(joint_names))
    if not meshes or not nodes or not skins or not animations:
        return finish(False, "mesh, node, skin, or animation data is absent")
    if missing:
        return finish(False, "one or more required animation names are absent")
    return finish(True, "GLB 2.0 structure and metadata valid; Unreal import and visual checks are NOT verified")

if __name__ == "__main__":
    sys.exit(main())
