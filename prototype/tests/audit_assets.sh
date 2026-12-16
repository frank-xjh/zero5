#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
ASSETS="$ROOT/assets"

required=(
  "$ASSETS/cc0/mega_bot/LICENSE.txt"
  "$ASSETS/cc0/mega_bot/SOURCE.md"
  "$ASSETS/cc0/hero_swordsman/SOURCE.md"
  "$ASSETS/cc0/sci_fi_tiles/SOURCE.md"
  "$ASSETS/cc0/sword_slash/SOURCE.md"
)

for path in "${required[@]}"; do
  test -f "$path" || { printf 'Missing asset record: %s\n' "$path" >&2; exit 1; }
done

forbidden="$(find "$ASSETS" -type f \( -iname '*.gba' -o -iname '*.gb' -o -iname '*.sav' -o -iname '*.ips' -o -iname '*.bps' -o -iname '*rom*' \) -print -quit)"
test -z "$forbidden" || { printf 'Forbidden ROM-derived file: %s\n' "$forbidden" >&2; exit 1; }

printf '%s  %s\n' \
  '3200dfb69f872cbb87476729c88efacfc654842b6185af6017b61a449c8b7100' \
  "$ASSETS/cc0/sci_fi_tiles/sheet.png" | sha256sum -c -
printf '%s  %s\n' \
  '7642aa4698828f6cc908b3fd2873c3b3d8555138bae188991c6b775ae0c96915' \
  "$ASSETS/cc0/sword_slash/slash.png" | sha256sum -c -

printf 'ASSET_AUDIT: PASS\n'
