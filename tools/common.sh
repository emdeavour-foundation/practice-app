# shellcheck shell=bash
# Shared by the scripts in this folder. Every value arrives in an environment variable and is checked here before use.
export LC_ALL=C

die() {
  echo "::error::$1"
  exit 1
}

# need_sha <value> <what it is>
need_sha() {
  [[ "$1" =~ ^[0-9a-f]{40}$ ]] || die "$2 must be a full commit id: 40 characters, lower case."
}

# need_bool <value> <what it is>
need_bool() {
  [[ "$1" == true || "$1" == false ]] || die "$2 must be true or false."
}

need_main() {
  [[ "${GITHUB_REF:-}" == refs/heads/main ]] || die "Start this workflow from main."
}

# Reads every branch and tag again, because they can move while a job waits.
refresh() {
  git fetch --quiet --force --prune origin '+refs/heads/*:refs/remotes/origin/*' '+refs/tags/*:refs/tags/*'
}

# The commit a ref names, or nothing.
commit_of() {
  git rev-parse --quiet --verify "$1^{commit}" || true
}

is_ancestor() {
  git merge-base --is-ancestor "$1" "$2"
}

# The numbers of the approved/<n> tags, highest first.
approved_numbers() {
  git tag --list 'approved/*' | sed -nE 's#^approved/([0-9]{1,9})$#\1#p' | sort -rn
}

is_annotated() {
  [[ "$(git cat-file -t "refs/tags/$1" 2>/dev/null)" == tag ]]
}

# move_marker <tag> <commit>
move_marker() {
  git push --quiet --force origin "$2:refs/tags/$1"
}

# move_production <from> <to>: only when the branch is still at <from>. Then the pretend rollout starts.
move_production() {
  git push --quiet "--force-with-lease=refs/heads/production:$1" origin "$2:refs/heads/production"
  echo "Moved the production branch from $1 to $2."
  gh workflow run rollout.yml --repo "$GITHUB_REPOSITORY" --ref main -f "commit=$2" \
    || die "The branch moved, but the pretend rollout could not be started. Start it by hand."
}
