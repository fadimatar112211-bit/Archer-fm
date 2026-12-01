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
        return finish(False, "invalid GLB 2.0 header or declared length")

    offset = 12
    document = None
    bin_chunk = None
    chunk_names = []
    while offset < len(raw):
        if offset + 8 > len(raw):
            return finish(False, "truncated chunk header")
        size, kind = struct.unpack_from("<I4s", raw, offset)
        offset += 8
        end = offset + size
        if end > len(raw):
            return finish(False, "chunk extends beyond file")
        chunk_names.append(kind.decode("ascii", "replace").replace(chr(0), ""))
        if kind == b"JSON":
            if document is not None:
                return finish(False, "multiple JSON chunks found")
            try:
                document = json.loads(raw[offset:end].decode("utf-8").rstrip(" \t\r\n\x00"))
            except (UnicodeDecodeError, json.JSONDecodeError) as exc:
                return finish(False, "invalid JSON chunk: " + str(exc))
        elif kind == b"BIN\\x00":
            if bin_chunk is not None:
                return finish(False, "multiple BIN chunks found")
            bin_chunk = raw[offset:end]
        offset = end

    if document is None or document.get("asset", {}).get("version") != "2.0":
        return finish(False, "missing glTF 2.0 JSON document")
    if "JSON" not in chunk_names or "BIN" not in chunk_names:
        return finish(False, "required JSON or BIN chunk is missing")

    nodes = document.get("nodes", [])
    meshes = document.get("meshes", [])
    skins = document.get("skins", [])
    animations = document.get("animations", [])
    accessors = document.get("accessors", [])
    buffer_views = document.get("bufferViews", [])
    buffers = document.get("buffers", [])
    images = document.get("images", [])
    textures = document.get("textures", [])
    errors = []

    if len(buffers) != 1:
        errors.append(f"expected exactly one GLB buffer, found {len(buffers)}")
    elif buffers[0].get("uri") is not None:
        errors.append("GLB buffer unexpectedly contains an external URI")
    elif bin_chunk is None:
        errors.append("GLB BIN chunk is missing")
    else:
        declared_buffer_length = buffers[0].get("byteLength", 0)
        if declared_buffer_length > len(bin_chunk):
            errors.append("declared buffer byteLength exceeds available BIN chunk")
        elif len(bin_chunk) - declared_buffer_length > 3:
            errors.append("BIN chunk has more than 3 padding bytes beyond declared buffer length")

    for i, view in enumerate(buffer_views):
        buffer_index = view.get("buffer", 0)
        if buffer_index >= len(buffers):
            errors.append(f"bufferView[{i}] references missing buffer {buffer_index}")
            continue
        end = view.get("byteOffset", 0) + view.get("byteLength", 0)
        if end > buffers[buffer_index].get("byteLength", 0):
            errors.append(f"bufferView[{i}] exceeds declared buffer length")

    for i, accessor in enumerate(accessors):
        view_index = accessor.get("bufferView")
        if view_index is not None and view_index >= len(buffer_views):
            errors.append(f"accessor[{i}] references missing bufferView {view_index}")

    def check_accessor(index, context):
        if not isinstance(index, int) or index < 0 or index >= len(accessors):
            errors.append(f"{context} references invalid accessor {index}")

    for mesh_index, mesh in enumerate(meshes):
        for primitive_index, primitive in enumerate(mesh.get("primitives", [])):
            context = f"mesh[{mesh_index}].primitive[{primitive_index}]"
            for semantic, accessor_index in primitive.get("attributes", {}).items():
                check_accessor(accessor_index, context + "." + semantic)
            if "indices" in primitive:
                check_accessor(primitive["indices"], context + ".indices")
            if "material" in primitive and primitive["material"] >= len(document.get("materials", [])):
                errors.append(context + " references missing material")

    for i, node in enumerate(nodes):
        for child in node.get("children", []):
            if child < 0 or child >= len(nodes):
                errors.append(f"node[{i}] references invalid child {child}")
        if "mesh" in node and node["mesh"] >= len(meshes):
            errors.append(f"node[{i}] references missing mesh")
        if "skin" in node and node["skin"] >= len(skins):
            errors.append(f"node[{i}] references missing skin")

    for i, skin in enumerate(skins):
        joints = skin.get("joints", [])
        if not joints:
            errors.append(f"skin[{i}] has no joints")
        for joint in joints:
            if joint < 0 or joint >= len(nodes):
                errors.append(f"skin[{i}] references invalid joint node {joint}")
        if "inverseBindMatrices" in skin:
            check_accessor(skin["inverseBindMatrices"], f"skin[{i}].inverseBindMatrices")

    for i, image in enumerate(images):
        if "bufferView" in image and image["bufferView"] >= len(buffer_views):
            errors.append(f"image[{i}] references missing bufferView")
        if "uri" not in image and "bufferView" not in image:
            errors.append(f"image[{i}] has neither URI nor bufferView")
    for i, texture in enumerate(textures):
        if "source" in texture and texture["source"] >= len(images):
            errors.append(f"texture[{i}] references missing image")

    animation_channels = 0
    for animation_index, animation in enumerate(animations):
        samplers = animation.get("samplers", [])
        channels = animation.get("channels", [])
        animation_channels += len(channels)
        for channel_index, channel in enumerate(channels):
            sampler_index = channel.get("sampler", -1)
            if sampler_index < 0 or sampler_index >= len(samplers):
                errors.append(f"animation[{animation_index}].channel[{channel_index}] has invalid sampler")
            target_node = channel.get("target", {}).get("node")
            if target_node is not None and (target_node < 0 or target_node >= len(nodes)):
                errors.append(f"animation[{animation_index}].channel[{channel_index}] has invalid target node")
        for sampler_index, sampler in enumerate(samplers):
            check_accessor(sampler.get("input"), f"animation[{animation_index}].sampler[{sampler_index}].input")
            check_accessor(sampler.get("output"), f"animation[{animation_index}].sampler[{sampler_index}].output")

    lines.extend([
        f"GLB version: {version}",
        "Chunks: " + ", ".join(chunk_names),
        f"Scenes: {len(document.get('scenes', []))}",
        f"Nodes: {len(nodes)}",
        f"Meshes: {len(meshes)}",
        f"Mesh primitives: {sum(len(m.get('primitives', [])) for m in meshes)}",
        f"Skins: {len(skins)}",
        f"Skin joints: {sum(len(s.get('joints', [])) for s in skins)}",
        f"Materials: {len(document.get('materials', []))}",
        f"Textures: {len(textures)}",
        f"Images: {len(images)}",
        f"Buffer views: {len(buffer_views)}",
        f"Accessors: {len(accessors)}",
        f"Animations: {len(animations)}",
        f"Animation channels: {animation_channels}",
    ])

    positions = []
    for mesh in meshes:
        for primitive in mesh.get("primitives", []):
            index = primitive.get("attributes", {}).get("POSITION")
            if isinstance(index, int) and 0 <= index < len(accessors):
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
        errors.append("POSITION accessor bounds unavailable")

    expected = ("idle", "walk", "run", "attack", "dodge", "hit", "death", "skill")
    names = [a.get("name", f"Animation_{i}") for i, a in enumerate(animations)]
    for animation in animations:
        name = animation.get("name", "Unnamed")
        duration = 0.0
        for sampler in animation.get("samplers", []):
            input_index = sampler.get("input")
            if isinstance(input_index, int) and 0 <= input_index < len(accessors):
                maximum = accessors[input_index].get("max", [])
                if maximum:
                    duration = max(duration, float(maximum[0]))
        lines.append(f"ANIMATION: {name} | duration_seconds≈{duration:.3f} | channels={len(animation.get('channels', []))}")
        if duration <= 0:
            errors.append(f"animation '{name}' has no positive duration metadata")

    missing = [key for key in expected if not any(key in name.lower() for name in names)]
    if missing:
        errors.append("missing required animation names: " + ", ".join(missing))
    if skins:
        joint_names = [
            nodes[i].get("name", f"node_{i}")
            for i in skins[0].get("joints", [])
            if isinstance(i, int) and 0 <= i < len(nodes)
        ]
        lines.append("JOINT NAMES: " + ", ".join(joint_names))

    if not meshes or not nodes or not skins or not animations:
        errors.append("mesh, node, skin, or animation data is absent")
    if errors:
        lines.extend("ERROR: " + error for error in errors)
        return finish(False, f"{len(errors)} structural or metadata issue(s) found")

    return finish(
        True,
        "GLB 2.0 references, buffer bounds, rig metadata, and required animation metadata valid; Unreal import and visual checks are NOT verified",
    )


if __name__ == "__main__":
    sys.exit(main())
