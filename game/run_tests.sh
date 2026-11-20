#!/bin/sh
# Run all engine tests headlessly.
GODOT="${GODOT:-$HOME/.local/opt/godot-4.7.2/Godot_v4.7.2-stable_linux.x86_64}"
exec "$GODOT" --headless --path "$(dirname "$0")" -s tests/run_tests.gd
