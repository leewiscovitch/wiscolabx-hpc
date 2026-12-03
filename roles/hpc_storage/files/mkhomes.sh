#!/usr/bin/env bash
# A home for each member of a group, on the file server itself (it knows the users' ids; a client's root is nobody
# on the share, so pam_mkhomedir there cannot do it). Run by mkhomes.service, from its timer.
#   mkhomes.sh <group> <root>          e.g. mkhomes.sh hpc-users /srv/hpc/home
# For each member with no <root>/<user> yet: made, 0700, the user's uid and primary gid. An existing home is never
# touched (its mode, owner, content); a user who left the group keeps theirs: nothing is ever removed.
# Exit: 0 all done; 1 the group unknown (the domain not answering) or a name refused; 2 wrong use.
set -uo pipefail

[ $# -eq 2 ] || { echo "usage: mkhomes.sh <group> <root>" >&2; exit 2; }
group=$1 root=$2
[ -d "$root" ] || { echo "mkhomes: $root is not a folder" >&2; exit 2; }

line=$(getent group "$group") || { echo "mkhomes: group $group not known (is the domain answering?)" >&2; exit 1; }
members=$(cut -d: -f4 <<< "$line")

rc=0
IFS=, read -ra users <<< "$members"
for user in "${users[@]}"; do
  [ -n "$user" ] || continue
  # a name is a plain word: no slash, not starting with a dot (it would leave the root or hide)
  if [[ ! "$user" =~ ^[A-Za-z0-9_][A-Za-z0-9_.-]*$ ]]; then
    echo "mkhomes: refused the name '$user'" >&2; rc=1; continue
  fi
  home="$root/$user"
  [ -e "$home" ] && continue
  ids=$(getent passwd "$user" | cut -d: -f3,4)
  [ -n "$ids" ] || { echo "mkhomes: $user has no passwd entry, skipped" >&2; rc=1; continue; }
  if mkdir -m 0700 "$home" && chown "$ids" "$home"; then
    echo "mkhomes: made $home ($ids)"
  else
    rmdir "$home" 2>/dev/null; rc=1
  fi
done
exit $rc
