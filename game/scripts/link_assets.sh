#!/bin/sh
# Link repo-level art into the Godot project (run once from game/).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
mkdir -p "$ROOT/assets/portraits" "$ROOT/assets/art-gate"
for f in "$REPO/assets/portraits"/*.png; do
  [ -e "$f" ] || continue
  ln -sfn "$f" "$ROOT/assets/portraits/"
done
for f in "$REPO/assets/art-gate"/*.png; do
  [ -e "$f" ] || continue
  ln -sfn "$f" "$ROOT/assets/art-gate/"
done
echo "Linked portraits and art-gate into $ROOT/assets/"