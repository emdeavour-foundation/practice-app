#!/usr/bin/env bash
# Pretends to deploy SHA to staging: moves the staging tag to it. DRY=true changes nothing.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_main
need_sha "${SHA:-}" "The commit"
need_bool "${DRY:-}" "dry_run"
if [[ "$DRY" == true ]]; then
  echo "Dry run: the staging tag would move to $SHA."
  exit 0
fi
move_marker deployed-functions-release-staging "$SHA"
echo "Staging has $SHA."
