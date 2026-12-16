#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
GODOT="$SCRIPT_DIR/../tools/godot-4.7/Godot_v4.7-stable_linux.x86_64"

exec "$GODOT" --path "$SCRIPT_DIR" "$@"

