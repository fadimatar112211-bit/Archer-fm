#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GODOT_ASSETS_DIR="$ROOT_DIR/godot/assets/heroes/ranger"

SOURCE_MODEL="$ROOT_DIR/assets/heroes/ranger/model/ranger_animated.glb"
TARGET_MODEL="$GODOT_ASSETS_DIR/ranger_animated.glb"

if [[ ! -f "$SOURCE_MODEL" ]]; then
  echo "ERROR: Ranger GLB source is missing: $SOURCE_MODEL" >&2
  exit 1
fi

mkdir -p "$GODOT_ASSETS_DIR"
cp "$SOURCE_MODEL" "$TARGET_MODEL"

echo "Staged Ranger GLB for Godot: $TARGET_MODEL"
