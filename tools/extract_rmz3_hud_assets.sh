#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source_png="${1:-/tmp/rmz3-src/graphics/bg/hp_gauge.png}"
output_dir="${2:-${project_root}/prototype/assets_local/rmz3_hud}"
expected_sha256="0f096f53f0088c99abd880f9c802bb579812a38516fbc1ef8e81ba589a5b3772"

if [[ ! -f "${source_png}" ]]; then
  printf 'RMZ3 HUD source not found: %s\n' "${source_png}" >&2
  exit 1
fi

actual_sha256="$(sha256sum "${source_png}" | cut -d' ' -f1)"
if [[ "${actual_sha256}" != "${expected_sha256}" ]]; then
  printf 'Unexpected RMZ3 HUD source SHA-256: %s\n' "${actual_sha256}" >&2
  exit 1
fi

if command -v magick >/dev/null 2>&1; then
  image_tool=(magick)
elif command -v convert >/dev/null 2>&1; then
  image_tool=(convert)
else
  printf 'ImageMagick (magick or convert) is required.\n' >&2
  exit 1
fi

dimensions="$(identify -format '%wx%h' "${source_png}")"
if [[ "${dimensions}" != "16x760" ]]; then
  printf 'Unexpected RMZ3 HUD atlas dimensions: %s\n' "${dimensions}" >&2
  exit 1
fi

mkdir -p "${output_dir}"
output_png="${output_dir}/hp_gauge.png"
"${image_tool[@]}" "${source_png}" -alpha on -transparent '#000000' "PNG32:${output_png}"

output_dimensions="$(identify -format '%wx%h' "${output_png}")"
if [[ "${output_dimensions}" != "16x760" ]]; then
  printf 'Generated HUD atlas has unexpected dimensions: %s\n' "${output_dimensions}" >&2
  exit 1
fi

printf 'Generated %s\n' "${output_png}"
sha256sum "${output_png}"
