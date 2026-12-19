#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
godot="$root/tools/godot-4.7/Godot_v4.7-stable_linux.x86_64"
mode=${1:-local}
case "$mode" in
  local|portable|check) ;;
  *) echo "usage: $0 [local|portable|check]" >&2; exit 2 ;;
esac
mkdir -p "$root/build"
tmp="$(mktemp -d "$root/build/.pack.XXXXXX")"
trap 'rm -rf -- "$tmp"' EXIT
export XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" XDG_CACHE_HOME="$tmp/cache"

# Start each process in a new empty directory without project.godot or assets.
# Godot can report script errors with status 0, so inspect the log as well.
run_pack() {
  local pck=$1 log=$2 cwd
  shift 2
  cwd=$(mktemp -d "$tmp/run.XXXXXX") || return 1
  (cd "$cwd" && XDG_DATA_HOME="$cwd/data" timeout 60 "$godot" --headless --main-pack "$pck" "$@") >"$log" 2>&1 || return $?
  ! grep -Eq 'SCRIPT ERROR:|^ERROR:' "$log"
}

build_and_check() {
  local kind=$1 pck="$tmp/$1.pck" log="$tmp/$1.log"
  if [[ "$kind" == portable ]]; then
    python3 "$root/tools/private_asset_hashes.py" > "$tmp/private.sha256"
  fi
  timeout 120 "$godot" --headless --path "$root/prototype" --script "$root/tools/build_playtest_pack.gd" -- "$pck" "$kind" 2>&1 | tee "$log"
  if grep -Eq 'SCRIPT ERROR:|^ERROR:' "$log"; then exit 1; fi
  run_pack "$pck" "$log" --quit-after 2 || { cat "$log" >&2; exit 1; }
  run_pack "$pck" "$log" --fixed-fps 60 --script "$root/tools/check_playtest_pack.gd" -- "$kind" "$tmp/private.sha256" ||
    { cat "$log" >&2; exit 1; }
  grep -F "PACK CHECK PASS $kind " "$log" || { cat "$log" >&2; exit 1; }
}

expect_rejection() {
  local path=$1 reason=$2 log="$tmp/fixture.log" pck="$tmp/fixture.pck"
  run_pack "$tmp/portable.pck" "$log" --script "$root/tools/tests/make_pack_fixture.gd" -- "$pck" "$path" "$tmp/marker" ||
    { cat "$log" >&2; exit 1; }
  if run_pack "$pck" "$log" --fixed-fps 60 --script "$root/tools/check_playtest_pack.gd" -- portable "$tmp/private.sha256"; then
    echo "Expected rejection of $path" >&2
    exit 1
  fi
  grep -Fq "ERROR: PACK CHECK $reason" "$log" || { cat "$log" >&2; exit 1; }
  echo "PASS rejected $path"
}

if [[ "$mode" == check ]]; then
  build_and_check local
  build_and_check portable
  printf 'QA04 synthetic marker\n' > "$tmp/marker"
  expect_rejection res://assets_local/qa04.txt 'private directory res://assets_local'
  expect_rejection res://.godot/imported/qa04.ctex 'unreferenced import res://.godot/imported/qa04.ctex'
  sha256sum "$tmp/marker" | cut -d ' ' -f 1 >> "$tmp/private.sha256"
  expect_rejection res://assets/renamed.txt 'private asset content res://assets/renamed.txt'
else
  build_and_check "$mode"
  mv "$tmp/$mode.pck" "$root/build/Ferric-$mode.pck"
fi
