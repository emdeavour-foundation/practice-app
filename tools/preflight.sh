#!/usr/bin/env bash
# Checks that SHA may be promoted: it is on main, and it is the commit staging has.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_main
need_sha "${SHA:-}" "sha"
refresh
[[ -n "$(commit_of "$SHA")" ]] || die "There is no such commit in this repository."
is_ancestor "$SHA" refs/remotes/origin/main || die "The commit is not on main."
staging="$(commit_of refs/tags/deployed-functions-release-staging)"
[[ -n "$staging" ]] || die "Nothing is on staging yet."
[[ "$staging" == "$SHA" ]] || die "Staging has $staging, not this commit."
echo "The commit is on main, and staging has it."
