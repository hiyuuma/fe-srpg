#!/bin/sh
# Link repo-level art into the Godot project (run once from game/).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
mkdir -p "$ROOT/assets/portraits" "$ROOT/assets/art-gate" "$ROOT/assets/tiles"
for f in "$REPO/assets/portraits"/*.png; do
  [ -e "$f" ] || continue
  ln -sfn "$f" "$ROOT/assets/portraits/"
done
for f in "$REPO/assets/art-gate"/*.png; do
  [ -e "$f" ] || continue
  ln -sfn "$f" "$ROOT/assets/art-gate/"
done
for f in "$REPO/assets/tiles"/TILE_*.png; do
  [ -e "$f" ] || continue
  ln -sfn "$f" "$ROOT/assets/tiles/"
done
mkdir -p "$ROOT/assets/fonts"
for f in "$REPO/assets/fonts"/*; do
  [ -e "$f" ] || continue
  ln -sfn "$f" "$ROOT/assets/fonts/"
done
echo "Linked portraits, art-gate, tiles, and fonts into $ROOT/assets/"
# Title key art (Phase 7)
[ -e "$REPO/assets/title-key-art.png" ] && ln -sfn "$REPO/assets/title-key-art.png" "$ROOT/assets/title-key-art.png"

# Audio (Phase 7)
mkdir -p "$ROOT/assets/audio/bgm" "$ROOT/assets/audio/se"
for f in "$REPO/assets/audio/bgm"/*.mp3; do [ -e "$f" ] && ln -sfn "$f" "$ROOT/assets/audio/bgm/"; done
for f in "$REPO/assets/audio/se"/*.wav; do [ -e "$f" ] && ln -sfn "$f" "$ROOT/assets/audio/se/"; done

# Battle backgrounds (Phase 8)
mkdir -p "$ROOT/assets/battle_bg"
for f in "$REPO/assets/battle_bg"/*.png; do [ -e "$f" ] && ln -sfn "$f" "$ROOT/assets/battle_bg/"; done
