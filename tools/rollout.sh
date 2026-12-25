#!/usr/bin/env bash
# Writes a check on COMMIT that looks like a rollout. MODE says how it goes: pass, fail or slow.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_sha "${COMMIT:-}" "commit"
case "${MODE:-pass}" in
  pass) seconds=20 result=success ;;
  fail) seconds=20 result=failure ;;
  slow) seconds=600 result=success ;;
  *) die "PRETEND_ROLLOUT must be pass, fail, slow or never." ;;
esac
now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

checks="repos/$GITHUB_REPOSITORY/check-runs"
id="$(gh api -X POST "$checks" -f name='App Hosting - Rollout (practice-pretend/us-east4/practice-app)' \
  -f head_sha="$COMMIT" -f status=in_progress -f started_at="$(now)" -f external_id="pretend-$GITHUB_RUN_ID" --jq .id)"
[[ "$id" =~ ^[0-9]+$ ]] || die "GitHub gave no id for the check."
echo "The pretend rollout started."
sleep "$seconds"
gh api -X PATCH "$checks/$id" -f status=completed -f conclusion="$result" -f completed_at="$(now)" --jq .conclusion
