#!/usr/bin/env bash
# Moves the production branch back from FROM to TARGET, as planned, and starts the pretend rollout.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_sha "${FROM:-}" "The current commit"
need_sha "${TARGET:-}" "The target"
refresh
[[ "$(commit_of refs/remotes/origin/production)" == "$FROM" ]] || die "The production branch moved after the plan was made. Start again."
is_ancestor "$TARGET" "$FROM" || die "The target is not behind the production branch."
move_production "$FROM" "$TARGET"
