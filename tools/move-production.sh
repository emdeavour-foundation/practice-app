#!/usr/bin/env bash
# Moves the production branch forward to SHA, and starts the pretend rollout.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_sha "${SHA:-}" "sha"
refresh
from="$(commit_of refs/remotes/origin/production)"
[[ -n "$from" ]] || die "There is no production branch."
if [[ "$from" == "$SHA" ]]; then
  echo "The production branch is already at $SHA, so no rollout starts."
  exit 0
fi
is_ancestor "$from" "$SHA" || die "The production branch is at $from, which is not behind this commit."
move_production "$from" "$SHA"
