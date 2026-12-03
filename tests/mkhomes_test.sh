#!/usr/bin/env bash
# Role hpc_storage's files/mkhomes.sh, run against a fake getent (a group of a,b) and a temporary root:
#   tests/mkhomes_test.sh        (./test runs it with the rest)
# Proves: a home made for each member (0700, the member's ids); an existing home's mode and content left alone;
# nothing made for a user no longer in the group and nothing removed; an empty group is not an error; a name that
# could leave the root is refused. Talks to no host; writes only in its temporary folder.
set -uo pipefail
cd "$(dirname "$0")/.."
script=roles/hpc_storage/files/mkhomes.sh

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin" "$tmp/root"
uid=$(id -u); gid=$(id -g)

# The fake getent: the group's members come from $tmp/members; every user is this test's own ids
cat > "$tmp/bin/getent" <<FAKE
#!/usr/bin/env bash
case "\$1" in
  group)  [ "\$2" = testers ] || exit 2; echo "testers:*:4242:\$(cat "$tmp/members")" ;;
  passwd) echo "\$2:*:$uid:$gid:\$2:/nowhere:/bin/bash" ;;
  *) exit 1 ;;
esac
FAKE
chmod +x "$tmp/bin/getent"

fail=0
check() { if eval "$2"; then echo "ok   $1"; else echo "FAIL $1"; fail=1; fi; }
run() { PATH="$tmp/bin:$PATH" bash "$script" testers "$tmp/root" > "$tmp/out" 2>&1; }

# 1. a and b are members; a already has a home of its own (mode 0750, a file in it)
echo "a,b" > "$tmp/members"
mkdir -m 0750 "$tmp/root/a"; echo keep > "$tmp/root/a/file"
run; rc=$?
check "exit 0 with two members" '[ $rc -eq 0 ]'
check "b made, 0700"            '[ "$(stat -c %a "$tmp/root/b" 2>/dev/null)" = 700 ]'
check "b owned by its ids"      '[ "$(stat -c %u:%g "$tmp/root/b" 2>/dev/null)" = "$uid:$gid" ]'
check "a's mode left alone"     '[ "$(stat -c %a "$tmp/root/a")" = 750 ]'
check "a's content left alone"  '[ "$(cat "$tmp/root/a/file")" = keep ]'

# 2. b leaves the group, c is new to nobody: b's home stays, nothing for c
echo "a" > "$tmp/members"
run; rc=$?
check "exit 0 with one member"  '[ $rc -eq 0 ]'
check "b's home not removed"    '[ -d "$tmp/root/b" ]'
check "nothing for c"           '[ ! -e "$tmp/root/c" ]'

# 3. an empty group
: > "$tmp/members"
run; rc=$?
check "exit 0 with an empty group" '[ $rc -eq 0 ]'
check "nothing new"                '[ "$(ls "$tmp/root" | tr "\n" " ")" = "a b " ]'

# 4. names that would leave the root, or hide: refused, the others still made
echo "../x,.hidden,d" > "$tmp/members"
run; rc=$?
check "a bad name is an error (exit 1)" '[ $rc -eq 1 ]'
check "nothing outside the root"        '[ ! -e "$tmp/x" ]'
check "no hidden home"                  '[ ! -e "$tmp/root/.hidden" ]'
check "the good name still made"        '[ -d "$tmp/root/d" ]'

# 5. the group unknown (the domain not answering): an error, nothing made
sed -i 's/testers/nobody-here/' "$tmp/bin/getent"
run; rc=$?
check "an unknown group is an error (exit 1)" '[ $rc -eq 1 ]'

if [ $fail -ne 0 ]; then echo "mkhomes_test: FAILED"; cat "$tmp/out"; exit 1; fi
echo "mkhomes_test: all passed"
