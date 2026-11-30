#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HERO_SOURCE_ROOT="$ROOT_DIR/assets/heroes"
HERO_TARGET_ROOT="$ROOT_DIR/godot/assets/heroes"
MONSTER_SOURCE_ROOT="$ROOT_DIR/assets/monsters"
MONSTER_TARGET_ROOT="$ROOT_DIR/godot/assets/monsters"

heroes=(ranger flame shadow storm)
for hero in "${heroes[@]}"; do
  source_model="$HERO_SOURCE_ROOT/$hero/model/${hero}_animated.glb"
  target_dir="$HERO_TARGET_ROOT/$hero"
  target_model="$target_dir/${hero}_animated.glb"
  if [[ ! -f "$source_model" ]]; then
    echo "ERROR: $hero GLB source is missing: $source_model" >&2
    exit 1
  fi
  mkdir -p "$target_dir"
  cp "$source_model" "$target_model"
  echo "Staged $hero GLB for Godot: $target_model"
done

# Stage the four licensed, rigged monster GLBs into the Godot project.
monsters=(bog-monster werewolf stone-golem blind-stalker)
for monster in "${monsters[@]}"; do
  source_model="$MONSTER_SOURCE_ROOT/$monster/$monster.glb"
  target_dir="$MONSTER_TARGET_ROOT"
  target_model="$target_dir/$monster.glb"
  if [[ ! -f "$source_model" ]]; then
    echo "ERROR: $monster GLB source is missing: $source_model" >&2
    exit 1
  fi
  mkdir -p "$target_dir"
  cp "$source_model" "$target_model"
  echo "Staged $monster GLB for Godot: $target_model"
done
