#!/usr/bin/env bash
# Records SHA as approved: the next annotated approved/<n> tag, or none when a tag already records it.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_sha "${SHA:-}" "sha"
refresh
[[ "$(commit_of refs/tags/deployed-functions-release)" == "$SHA" ]] || die "The deploy did not reach this commit, so it is not recorded."

highest=""
existing=""
for n in $(approved_numbers); do
  highest="${highest:-$n}"
  if is_annotated "approved/$n" && [[ "$(commit_of "refs/tags/approved/$n")" == "$SHA" ]]; then
    existing="approved/$n"
    break
  fi
done

if [[ -n "$existing" ]]; then
  echo "$existing already records $SHA; nothing created"
else
  tag="approved/$((10#${highest:-0} + 1))"
  git -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
    tag -a "$tag" -m "Practice approval of $SHA" "$SHA"
  git push --quiet origin "refs/tags/$tag"
  echo "Made $tag."
fi
echo "Production now runs $SHA"
