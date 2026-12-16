#!/usr/bin/env bash
# Compare screen captures against their OpenPencil exports.
#
# Usage: tool/openpencil_compare_screens.sh <page>/<row> [stem-substring]
#
# For every build/openpencil_compare/screens/<page>/<row>/*.png, compares it with the
# OpenPencil export of the same name and writes a side-by-side diff to
# build/openpencil_compare/_diff/screens/<page>/<row>/. Prints one table row per
# capture: capture, changed %, difference bounding box, size/no-export note.
set -uo pipefail

if [[ $# -lt 1 || $# -gt 2 ]]; then
  echo "Usage: ${0##*/} <page>/<row> [stem-substring]" >&2
  exit 1
fi

page_row="$1"
filter="${2:-}"

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
capture_dir="$root/build/openpencil_compare/screens/$page_row"

# docs/local/ is untracked and lives only in the primary checkout, so fall
# back to it when this script runs from a worktree.
common_dir=$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
main_root=""
if [[ -n "$common_dir" ]]; then
  main_root=$(dirname "$common_dir")
fi

exports_dir=""
for candidate in \
  "$root/docs/local/openpencil/exports" \
  "$main_root/docs/local/openpencil/exports"; do
  if [[ -d "$candidate" ]]; then
    exports_dir="$candidate"
    break
  fi
done
openpencil_dir=""
if [[ -n "$exports_dir" ]]; then
  openpencil_dir="${exports_dir%/exports}"
fi

if [[ ! -d "$capture_dir" ]]; then
  echo "No captures in $capture_dir" >&2
  exit 0
fi

printf 'capture\tchanged %%\tbbox\tSIZE/NO EXPORT\n'
while IFS= read -r png; do
  rel="${png#"$capture_dir"/}"
  if [[ -n "$filter" && "$rel" != *"$filter"* ]]; then
    continue
  fi

  export="$exports_dir/$page_row/$rel"
  if [[ -z "$exports_dir" || ! -f "$export" ]]; then
    printf '%s\t-\t-\tNO EXPORT\n' "$rel"
    continue
  fi

  out="$root/build/openpencil_compare/_diff/screens/$page_row/$rel"
  mkdir -p "$(dirname "$out")"
  result=$(uv run "$openpencil_dir/compare.py" "$export" "$png" "$out" 2>&1)
  size_line=$(grep '^SIZE ' <<<"$result" | head -1)
  changed_line=$(grep '^changed ' <<<"$result" | head -1)

  if [[ -z "$changed_line" ]]; then
    printf '%s\tERROR\t%s\t-\n' "$rel" "${result//$'\n'/ }"
    continue
  fi

  pct=$(sed -E 's/^changed ([0-9.]+%).*/\1/' <<<"$changed_line")
  bbox=$(sed -E 's/^changed [0-9.]+% bbox //' <<<"$changed_line")
  printf '%s\t%s\t%s\t%s\n' "$rel" "$pct" "$bbox" "${size_line:--}"
done < <(find "$capture_dir" -name '*.png' -not -path '*/_diff/*' | sort)

exit 0
