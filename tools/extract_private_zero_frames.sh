#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE="${1:-$ROOT/assets_local/capcom_reference/zero_mmz3/zero_top_2500.png}"
OUTPUT="$ROOT/prototype/assets_local/zero_mmz3/frames"
RMZ3_ZERO_SOURCE="${2:-${RMZ3_ZERO_SOURCE:-/tmp/rmz3-src/sprites/dynamic/zero}}"
RMZ3_ROM="${3:-${RMZ3_ROM:-}}"
GODOT="$ROOT/tools/godot-4.7/Godot_v4.7-stable_linux.x86_64"

if [[ ! -f "$SOURCE" ]]; then
	printf 'Missing source sheet: %s\n' "$SOURCE" >&2
	exit 1
fi

if command -v magick >/dev/null 2>&1; then
	IM=(magick)
elif command -v convert >/dev/null 2>&1; then
	IM=(convert)
else
	printf 'ImageMagick is required (magick or convert).\n' >&2
	exit 1
fi

mkdir -p "$OUTPUT"

# The TSR sheet uses 172x132 cells. Crops share an x pivot of 48; the standing
# frames' last foot pixel is y=75 and is aligned in player.gd.
extract_frame() {
	local animation="$1"
	local output_index="$2"
	local row="$3"
	local column="$4"
	local x=$((56 + column * 172))
	local y=$((20 + row * 132))
	"${IM[@]}" "$SOURCE" \
		-crop "96x96+${x}+${y}" +repage \
		-alpha on -fuzz 1% -transparent white \
		-define png:color-type=6 \
		"$OUTPUT/${animation}_$(printf '%02d' "$output_index").png"
}

for column in 0 1 2 3; do
	extract_frame idle "$column" 0 "$column"
done

for column in $(seq 0 10); do
	extract_frame run "$column" 2 "$column"
done

for column in 0 1 2; do
	extract_frame dash "$column" 3 "$column"
done

for column in $(seq 0 9); do
	extract_frame jump "$column" 4 "$column"
done

for column in $(seq 0 6); do
	extract_frame wall "$column" 5 "$column"
done

# Six hit/tumble poses immediately following the wall movement row.
for column in $(seq 0 5); do
	extract_frame hurt "$column" 6 "$column"
done

printf 'Extracted private Zero movement frames to %s\n' "$OUTPUT"

if [[ -f "$RMZ3_ZERO_SOURCE/idle/metasprite.json" && -x "$GODOT" ]]; then
	render_arguments=("$RMZ3_ZERO_SOURCE")
	if [[ -n "$RMZ3_ROM" ]]; then
		render_arguments+=("$RMZ3_ROM")
	fi
	"$GODOT" --headless --path "$ROOT/prototype" \
		--script "$ROOT/tools/render_rmz3_zero_reference.gd" -- "${render_arguments[@]}"
	# Atomic publication replaces the PNG directory after the renderer's initial
	# filesystem scan, so refresh imports in a separate editor process.
	"$GODOT" --headless --editor --path "$ROOT/prototype" --import --quit
	"$GODOT" --headless --path "$ROOT/prototype" \
		--script "$ROOT/tools/build_rmz3_saber_resources.gd"
	"$GODOT" --headless --path "$ROOT/prototype" \
		--script "$ROOT/tools/build_rmz3_combat_resources.gd"
	"$GODOT" --headless --editor --path "$ROOT/prototype" --import --quit
else
	printf 'Skipped exact OAM reference; full RMZ3 Zero source or Godot is missing.\n' >&2
	printf 'Expected source metadata: %s\n' "$RMZ3_ZERO_SOURCE/idle/metasprite.json" >&2
fi
