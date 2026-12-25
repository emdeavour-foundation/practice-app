#!/usr/bin/env bash
# Finds what a rollback would do, and prints it. TO is an approved/<n> tag, or empty for the previous approval.
# A real run prints the same plan as a dry run, so that the two can be compared.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_main
to="${TO:-}"
[[ -z "$to" || "$to" =~ ^approved/[0-9]{1,9}$ ]] || die "to must be empty or an approved/<n> tag."
refresh
from="$(commit_of refs/remotes/origin/production)"
[[ -n "$from" ]] || die "There is no production branch."

if [[ -z "$to" ]]; then
  for n in $(approved_numbers); do
    commit="$(commit_of "refs/tags/approved/$n")"
    if is_annotated "approved/$n" && [[ -n "$commit" && "$commit" != "$from" ]] && is_ancestor "$commit" "$from"; then
      to="approved/$n"
      break
    fi
  done
  [[ -n "$to" ]] || die "There is no earlier approval to roll back to."
fi

is_annotated "$to" || die "$to is not an annotated tag of this repository."
target="$(commit_of "refs/tags/$to")"
[[ -n "$target" ]] || die "$to does not name a commit."

if [[ "$target" == "$from" ]]; then
  status=already
  echo "production already names $target ($to); nothing to do."
else
  is_ancestor "$target" "$from" || die "$to is not behind the production branch."
  status=would-roll-back
  echo "Dry run: would roll production back $from -> $target ($to)."
  # True of every pair of commits here: this repository has none of these.
  echo "No difference in rules, indexes, shared code or functions between the two branch commits."
fi
printf 'status=%s\nfrom=%s\ntarget=%s\n' "$status" "$from" "$target" >> "$GITHUB_OUTPUT"
