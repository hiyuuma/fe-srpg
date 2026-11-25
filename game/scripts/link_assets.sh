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
echo "Linked portraits, art-gate, and tiles into $ROOT/assets/"
# Title key art (Phase 7)
[ -e "$REPO/assets/title-key-art.png" ] && ln -sfn "$REPO/assets/title-key-art.png" "$ROOT/assets/title-key-art.png"
