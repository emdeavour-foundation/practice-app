#!/usr/bin/env bash
# Pretends to deploy SHA to production: moves the production tag to it. FAIL=deploy makes it fail before that.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_main
need_sha "${SHA:-}" "The commit"
case "${FAIL:-none}" in
  none) ;;
  deploy) die "This deploy fails on purpose (PRETEND_FAIL is deploy)." ;;
  *) die "PRETEND_FAIL must be none or deploy." ;;
esac
move_marker deployed-functions-release "$SHA"
echo "Pretended to deploy $SHA."
