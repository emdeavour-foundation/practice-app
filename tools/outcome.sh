#!/usr/bin/env bash
# Makes a real rollback run fail when nothing was rolled back.
set -euo pipefail
source "$(dirname "$0")/common.sh"

[[ "${PLAN:-}" == success ]] || die "The plan failed, so nothing was rolled back."
[[ "${STATUS:-}" != already ]] || die "Production is already at the target, so nothing was rolled back."
[[ "${ROLLBACK:-}" == success ]] || die "The rollback did not succeed."
echo "Rolled back."
