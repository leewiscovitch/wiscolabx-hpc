#!/usr/bin/env bash
# No value of the lab this collection was built in, in a tracked file.
#
#   tests/no_values_test.sh              # every file git tracks (and every file staged or new, not ignored)
#   tests/no_values_test.sh PATH ...     # only these files
#
# Looks, ignoring case, for: 10.42. and 192.168.1. (the lab's addresses), wiscovitch, sexbobomb (its domain), labx
# and "wisco" followed by a letter (its names and hosts), and a 12-digit number standing alone (an AWS account id).
#
# Let through, because the collection has to name itself: its own name (wiscolabx-hpc, wiscolabx.hpc, a role's
# full name wiscolabx.hpc.<role>), galaxy.yml's "namespace: wiscolabx", its address on GitHub
# (leewiscovitch/wiscolabx-hpc) and its author's name. They are taken out of each line before it is looked at, so
# a line that holds one of them and also a value is still a hit. This file itself is let through: it has to name
# what it looks for.
# Exit: 0 nothing found; 1 found (each hit printed as file:line:text); 2 not inside a git checkout.
set -euo pipefail

cd "$(git rev-parse --show-toplevel 2>/dev/null)" || { echo "no_values_test: not in a git checkout" >&2; exit 2; }

pattern='10\.42\.|192\.168\.1\.|wiscovitch|sexbobomb|wisco[a-z]|labx|(^|[^0-9])[0-9]{12}([^0-9]|$)'
# sed -E expressions, in this order: the address first (it holds the name)
allowed=(
  -e 's#leewiscovitch/wiscolabx-hpc##gI'
  -e 's#Lee Wiscovitch##gI'
  -e 's#wiscolabx[.-]hpc##gI'
  -e 's#^namespace: wiscolabx$##I'
)
self='tests/no_values_test.sh'

if [ $# -gt 0 ]; then
  files=("$@")
else
  mapfile -t files < <(git ls-files --cached --others --exclude-standard)
fi

hits=0
for f in "${files[@]}"; do
  [ "$f" = "$self" ] && continue
  [ -f "$f" ] || continue
  grep -Iq '' "$f" || continue   # binary or empty: nothing to read
  # sed keeps every line (only text is removed), so grep's line numbers are the file's; the hit is printed as the
  # file has it
  while IFS= read -r n; do
    printf '%s:%s:%s\n' "$f" "$n" "$(sed -n "${n}p" "$f")"
    hits=1
  done < <(sed -E "${allowed[@]}" "$f" | grep -nEi "$pattern" | cut -d: -f1 || true)
done

if [ "$hits" -ne 0 ]; then
  echo "no_values_test: FAILED, a value that must not be here (above)" >&2
  exit 1
fi
echo "no_values_test: ok (${#files[@]} files)"
