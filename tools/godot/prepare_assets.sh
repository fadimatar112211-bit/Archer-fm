#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
HERO_SOURCE_ROOT="$ROOT_DIR/assets/heroes"
HERO_TARGET_ROOT="$ROOT_DIR/godot/assets/heroes"
MONSTER_SOURCE_ROOT="$ROOT_DIR/assets/monsters"
MONSTER_TARGET_ROOT="$ROOT_DIR/godot/assets/monsters"

# Ranger is intentionally pinned to the original 27.97 MB animated source asset.
# Do not replace it with the smaller legacy 2.69 MB Ranger export.
ranger_model="$HERO_TARGET_ROOT/ranger/ranger_animated.glb"
if [[ ! -f "$ranger_model" ]]; then
  echo "ERROR: original 27.97 MB Ranger GLB is missing: $ranger_model" >&2
  exit 1
fi
ranger_size="$(stat -c%s "$ranger_model")"
if [[ "$ranger_size" != "27972204" ]]; then
  echo "ERROR: wrong Ranger model size ($ranger_size bytes); expected 27972204 bytes." >&2
  exit 1
fi
echo "Verified original Ranger GLB: $ranger_model ($ranger_size bytes)"

# The other three hero models continue to be staged from their existing source assets.
heroes=(flame shadow storm)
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

# Stage a small, mobile-friendly subset of Quaternius' CC0 Stylized Nature models.
# The source collection and license are documented in godot/assets/environment/ASSET_SOURCES.md.
NATURE_SOURCE="https://raw.githubusercontent.com/petroulacl/fps-buildings-env-kit/1dd8e932402deb82422920df2e7fd079391e55d3/environment/vegetation/polypizza-stylized-nature-gltf"
NATURE_TARGET="$ROOT_DIR/godot/assets/environment/vegetation"
mkdir -p "$NATURE_TARGET"
nature_models=(
  "Pine.glb"
  "Tree.glb"
  "Bush.glb"
  "Fern.glb"
  "Rock Medium.glb"
  "Grass Wispy.glb"
  "Dead Tree.glb"
)
for model in "${nature_models[@]}"; do
  encoded_model="${model// /%20}"
  curl -L --fail --retry 3 "$NATURE_SOURCE/$encoded_model" -o "$NATURE_TARGET/$model"
  test -s "$NATURE_TARGET/$model"
  echo "Staged CC0 environment model: $model"
done
