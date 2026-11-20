#!/bin/sh
# Verify Phase 3 UI + create U01–U07 commits (does NOT reset HEAD or touch verify_and_split).
set -e
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(cd "$ROOT/.." && pwd)"
GODOT="${GODOT:-$HOME/.local/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64}"

echo "=== 1) link_assets ==="
sh "$ROOT/scripts/link_assets.sh"

echo "=== 2) run_tests ==="
cd "$ROOT"
"$ROOT/run_tests.sh"
TEST_RC=$?
echo "run_tests exit: $TEST_RC"

echo "=== 3) headless main boot ==="
BOOT_OUT=$("$GODOT" --headless --path "$ROOT" --quit-after 120 2>&1) || true
echo "$BOOT_OUT"
if echo "$BOOT_OUT" | grep -iE 'SCRIPT ERROR|Parse Error|Failed to load'; then
  echo "Headless boot reported script errors (see above)."
  exit 1
fi
echo "main boot: no script errors detected in output"

if [ "$TEST_RC" -ne 0 ]; then
  echo "Tests failed; not committing."
  exit "$TEST_RC"
fi

cd "$REPO"
if ! git status --porcelain | grep -q .; then
  echo "No uncommitted changes; skip commits."
  git log -7 --oneline
  exit 0
fi

git add \
  game/src/ui/game_flow.gd \
  game/scenes/main.tscn \
  game/scenes/main.gd \
  game/scenes/screens/title_screen.gd \
  game/scenes/screens/prep_stub_screen.gd \
  game/scenes/screens/next_stub_screen.gd \
  game/project.godot \
  game/README.md \
  game/scripts/link_assets.sh \
  game/scripts/verify_and_commit_u.sh
git -c user.email=muse@local -c user.name=Muse commit -m "$(cat <<'EOF'
U01: GameFlow autoload, main scene, title/prep/next stubs.

EOF
)"

git add \
  game/scenes/screens/map_board.gd \
  game/src/ui/terrain_palette.gd \
  game/src/ui/map_loader.gd \
  game/data/maps/prologue_training.json \
  game/scenes/screens/map_screen.gd
git -c user.email=muse@local -c user.name=Muse commit -m "$(cat <<'EOF'
U02: Map board, terrain palette, loader, prologue training map.

EOF
)"

git add game/src/ui/combat_resolve.gd
git -c user.email=muse@local -c user.name=Muse commit -m "$(cat <<'EOF'
U03: UI combat resolve helper wired to map battle flow.

EOF
)"

git add game/scenes/screens/status_panel.gd
git -c user.email=muse@local -c user.name=Muse commit -m "$(cat <<'EOF'
U04: Unit status panel with portrait and support list.

EOF
)"

git add game/scenes/screens/dialogue_screen.gd game/src/ui/portrait_db.gd
git -c user.email=muse@local -c user.name=Muse commit -m "$(cat <<'EOF'
U05: Dialogue screen with portrait paths and F06 integration.

EOF
)"

git add game/scenes/screens/base_camp_screen.gd
git -c user.email=muse@local -c user.name=Muse commit -m "$(cat <<'EOF'
U06: Base camp screen wired to F07 BaseCamp.

EOF
)"

git add game/scenes/screens/settings_panel.gd game/data/balance.json
git -c user.email=muse@local -c user.name=Muse commit -m "$(cat <<'EOF'
U07: Loss mode and turn rewind UI; balance.json meta defaults.

EOF
)"

git log -7 --oneline --format='%h %s'