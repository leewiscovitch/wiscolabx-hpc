#!/usr/bin/env bash
# Every key the roles write into slurm.conf, cgroup.conf, gres.conf and slurmdbd.conf has an entry in docs/config.md:
# a heading that holds its name. The files are the ones tests/render.yml renders with made-up values (kept in a
# temporary folder through HPC_RENDER_KEEP); a key is a word on the left of an `=` at a line's start. Exit 1,
# naming each key with no heading.
#   tests/config_documented_test.sh
set -uo pipefail
cd "$(dirname "$0")/.."

keep=$(mktemp -d)
trap 'rm -rf "$keep"' EXIT
if ! HPC_RENDER_KEEP="$keep" ansible-playbook tests/render.yml > "$keep.log" 2>&1; then
  cat "$keep.log" >&2
  rm -f "$keep.log"
  echo "config_documented_test: the render cases fail, so there is nothing to read" >&2
  exit 1
fi
rm -f "$keep.log"

files=()
for f in slurm.conf slurm-params.conf slurm-one.conf cgroup.conf gres.conf slurmdbd.conf slurmdbd-comm.conf; do
  [ -f "$keep/$f" ] || { echo "config_documented_test: $f was not rendered" >&2; exit 1; }
  files+=("$keep/$f")
done

fail=0
while read -r key; do
  if ! grep -Eq "^#{2,4} .*(^|[^A-Za-z])${key}([^A-Za-z]|\$)" docs/config.md; then
    echo "no heading in docs/config.md for: $key" >&2
    fail=1
  fi
done < <(sed -nE 's/^([A-Za-z][A-Za-z0-9]*)=.*/\1/p' "${files[@]}" | sort -u)

if [ "$fail" -ne 0 ]; then
  echo "config_documented_test: FAILED (keys above)" >&2
  exit 1
fi
echo "config_documented_test: every key has its heading"
