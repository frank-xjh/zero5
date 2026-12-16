#!/usr/bin/env bash
set -euo pipefail

project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
default_rom='/mnt/d/VisualBoyAdvance1.8CN/1457 - 洛克人ZERO3 Rockman Zero 3(JP)(Capcom)(64Mb).gba'

rom_path="${1:-$default_rom}"
source_root="${2:-/tmp/rmz3-src}"
output_root="${3:-$project_root/assets_local/rmz3_rom_extract}"

node "$project_root/tools/extract_rmz3_zero_assets.mjs" "$rom_path" "$source_root" "$output_root"
