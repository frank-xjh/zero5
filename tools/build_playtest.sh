#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
godot="$root/tools/godot-4.7/Godot_v4.7-stable_linux.x86_64"
mode=${1:-local}
case "$mode" in
  local|portable) ;;
  *) echo "usage: $0 [local|portable]" >&2; exit 2 ;;
esac
mkdir -p "$root/build"
tmp="$(mktemp -d "$root/build/.pack.XXXXXX")"
trap 'rm -rf -- "$tmp"' EXIT
"$godot" --headless --path "$root/prototype" --script "$root/tools/build_playtest_pack.gd" -- "$tmp/game.pck" "$mode"
(cd "$tmp" && "$godot" --headless --main-pack game.pck --quit-after 2 >startup.log 2>&1) || { cat "$tmp/startup.log"; exit 1; }
if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$tmp/startup.log"; then cat "$tmp/startup.log"; exit 1; fi
mv "$tmp/game.pck" "$root/build/Ferric-$mode.pck"
