#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -n "${GODOT_BIN:-}" ]]; then
    python3 tools/restore_project.py --assets-only
else
    python3 tools/restore_project.py
fi
godot="${GODOT_BIN:-godot}"
if [[ -z "${GODOT_BIN:-}" && -x tools/godot-4.7/Godot_v4.7-stable_linux.x86_64 ]]; then
    godot=tools/godot-4.7/Godot_v4.7-stable_linux.x86_64
fi
version=$("$godot" --version)
echo "$version"
[[ $version == 4.7.stable* ]] || { echo 'Expected Godot 4.7 Stable' >&2; exit 1; }
temp=$(mktemp -d)
trap 'rm -rf "$temp"' EXIT
export XDG_DATA_HOME="$temp/data" XDG_CONFIG_HOME="$temp/config" XDG_CACHE_HOME="$temp/cache"
timeout 120 "$godot" --headless --path prototype --import
for test in foundry_route_test foundry_safety_test input_chords_test; do
    timeout 90 "$godot" --headless --fixed-fps 60 --path prototype --script "res://tests/$test.gd" 2>&1 | tee "$temp/$test.log"
    if grep -Eq 'SCRIPT ERROR:|^ERROR:|failure\(s\)' "$temp/$test.log"; then exit 1; fi
    echo "PASS $test"
done
