#!/usr/bin/env bash
# Compares the pretend deletions (WANT) with the approved ones (GOT). Both are lists with commas; nothing is deleted.
# DRY=true only reports a difference. DRY=false stops on it.
set -euo pipefail
source "$(dirname "$0")/common.sh"

need_bool "${DRY:-}" "dry_run"

name='[A-Za-z][A-Za-z0-9_-]{0,62}'

# One name on each line, in the order given.
names() {
  local list
  [[ -n "$1" ]] || return 0
  [[ "$1" =~ ^$name(,\ *$name)*$ ]] || return 1
  list="$(printf '%s' "$1" | tr ',' '\n' | sed 's/^ *//')"
  [[ -z "$(sort <<< "$list" | uniq -d)" ]] || return 1
  printf '%s\n' "$list"
}

# The lines of $1 that are not in $2.
without() {
  local line
  while IFS= read -r line; do
    [[ -z "$line" ]] || grep -qxF -- "$line" <<< "$2" || printf '%s\n' "$line"
  done <<< "$1"
}

joined() {
  paste -sd, - <<< "$1" | sed 's/,/, /g'
}

[[ "${WANT:-}" != none ]] || WANT=""
want="$(names "${WANT:-}")" || die "PRETEND_DELETIONS must be names with commas between them, each name once."
got="$(names "${GOT:-}")" || die "allow_deletions must be names with commas between them, each name once."
missing="$(without "$want" "$got")"
extra="$(without "$got" "$want")"

if [[ -z "$missing$extra" ]]; then
  if [[ -z "$want" ]]; then
    echo "No functions would be deleted."
  else
    echo "The approved deletions are the right ones: $(joined "$want")."
  fi
  exit 0
fi

parts=""
[[ -z "$missing" ]] || parts="not approved (add to allow_deletions to approve): $(joined "$missing")"
[[ -z "$extra" ]] || parts="${parts:+$parts; }approved, but not a deletion: $(joined "$extra")"
echo "The deletions and allow_deletions differ. $parts."
[[ "$DRY" == true ]] || die "allow_deletions must name exactly the deletions."
