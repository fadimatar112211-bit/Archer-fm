#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SOURCE_ROOT="$ROOT_DIR/assets/heroes"
TARGET_ROOT="$ROOT_DIR/godot/assets/heroes"

heroes=(ranger flame shadow storm)
for hero in "${heroes[@]}"; do
  source_model="$SOURCE_ROOT/$hero/model/${hero}_animated.glb"
  target_dir="$TARGET_ROOT/$hero"
  target_model="$target_dir/${hero}_animated.glb"

  if [[ ! -f "$source_model" ]]; then
    echo "ERROR: $hero GLB source is missing: $source_model" >&2
    exit 1
  fi

  mkdir -p "$target_dir"
  cp "$source_model" "$target_model"
  echo "Staged $hero GLB for Godot: $target_model"
done
