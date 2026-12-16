#!/usr/bin/env bash
# Compare Flutter OpenPencil captures against the OpenPencil masters.
#
# Usage: tool/openpencil_compare.sh [component]
#
# For every build/openpencil_compare/**/*.png, finds the master with the same relative
# path and writes a side-by-side diff to build/openpencil_compare/_diff/. Prints one
# row per capture: path, changed %, difference bounding box.
set -uo pipefail

root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
capture_dir="$root/build/openpencil_compare"
filter="${1:-}"

# docs/local/ is untracked and lives only in the primary checkout, so fall
# back to it when this script runs from a worktree.
common_dir=$(git -C "$root" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
main_root=""
if [[ -n "$common_dir" ]]; then
  main_root=$(dirname "$common_dir")
fi

masters_dir=""
openpencil_dir=""
for candidate in \
  "$root/docs/local/openpencil/exports/design-system/masters" \
  "$main_root/docs/local/openpencil/exports/design-system/masters"; do
  if [[ -d "$candidate" ]]; then
    masters_dir="$candidate"
    openpencil_dir="${candidate%/exports/design-system/masters}"
    break
  fi
done

if [[ ! -d "$capture_dir" ]]; then
  echo "No captures in $capture_dir" >&2
  exit 0
fi

while IFS= read -r png; do
  rel="${png#"$capture_dir"/}"
  rel="${rel#./}"
  if [[ -n "$filter" && "$rel" != "$filter"/* ]]; then
    continue
  fi

  master="$masters_dir/$rel"
  if [[ -z "$masters_dir" || ! -f "$master" ]]; then
    printf '%s\tNO MASTER\n' "$rel"
    continue
  fi

  out="$capture_dir/_diff/$rel"
  mkdir -p "$(dirname "$out")"
  result=$(uv run "$openpencil_dir/compare.py" "$master" "$png" "$out" 2>&1)
  size_line=$(grep '^SIZE ' <<<"$result" | head -1)
  changed_line=$(grep '^changed ' <<<"$result" | head -1)

  if [[ -z "$changed_line" ]]; then
    printf '%s\tERROR\t%s\n' "$rel" "${result//$'\n'/ }"
    continue
  fi

  pct=$(sed -E 's/^changed ([0-9.]+%).*/\1/' <<<"$changed_line")
  bbox=$(sed -E 's/^changed [0-9.]+% bbox //' <<<"$changed_line")
  if [[ -n "$size_line" ]]; then
    printf '%s\t%s\t%s\t%s\n' "$rel" "$pct" "$bbox" "$size_line"
  else
    printf '%s\t%s\t%s\n' "$rel" "$pct" "$bbox"
  fi
done < <(find "$capture_dir" -name '*.png' -not -path '*/_diff/*' | sort)

exit 0
