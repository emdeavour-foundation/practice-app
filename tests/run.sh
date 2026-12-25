#!/usr/bin/env bash
# Tests the scripts in tools/ against a bare repository on this computer, with a stand-in for gh. It reaches no network.
# KEEP=<folder> also saves each script's output there, one file for each case.
# shellcheck disable=SC2016
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com
export GITHUB_REPOSITORY=example/practice GITHUB_REF=refs/heads/main GITHUB_RUN_ID=42 GITHUB_OUTPUT="$work/output" GH_LOG="$work/gh.log"
fails=0
count=0

mkdir "$work/bin"
cat > "$work/bin/gh" <<'GH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GH_LOG"
[[ -z "${GH_FAILS:-}" ]] || exit 1
case "$*" in *POST*) echo 7 ;; *PATCH*) echo done ;; esac
GH
printf '#!/usr/bin/env bash\necho "sleep $*" >> "$GH_LOG"\n' > "$work/bin/sleep"
chmod +x "$work/bin/"*
export PATH="$work/bin:$PATH"

git init -q --bare -b main "$work/origin.git"
git clone -q "$work/origin.git" "$work/clone" 2>/dev/null
cd "$work/clone" || exit 1
git checkout -q -b main
commit() { echo "$1" > version; git add version; git commit -qm "$1"; git rev-parse HEAD; }
A="$(commit 1)"; B="$(commit 2)"; C="$(commit 3)"
git push -q origin main
git checkout -q -b side "$A"; S="$(commit side)"; git push -q origin side
git checkout -q main
git tag -a approved/1 -m start "$A"
git tag -a deployed-functions-release -m start "$A"
git push -q origin approved/1 deployed-functions-release "$A:refs/heads/production"

at() { git --git-dir="$work/origin.git" rev-parse --quiet --verify "$1^{commit}" 2>/dev/null; }
kind() { git --git-dir="$work/origin.git" cat-file -t "$1" 2>/dev/null; }

# run <case> <expected exit code> <text the output must have> <script> [NAME=value ...]
run() {
  local name="$1" code="$2" text="$3" script="$4" got out
  shift 4
  : > "$GITHUB_OUTPUT"; : > "$GH_LOG"
  out="$(env "$@" "$root/tools/$script.sh" 2>&1)"; got=$?
  [[ -z "${KEEP:-}" ]] || printf '%s\n' "$out" > "$KEEP/$name.log"
  check "$name" "$([[ $got == "$code" && "$out" == *"$text"* ]] && echo yes)" yes "exit $got: $out"
}
# check <case> <found> <expected> [more]
check() {
  count=$((count + 1))
  if [[ "$2" == "$3" ]]; then echo "ok    $1"; else echo "FAIL  $1: found '$2', expected '$3'. ${4:-}"; fails=$((fails + 1)); fi
}

run nothing-on-staging 1 "Nothing is on staging" preflight SHA="$B"
run staging-dry 0 "would move" staging SHA="$B" DRY=true
check staging-dry-changes-nothing "$(at deployed-functions-release-staging)" ""
run staging 0 "Staging has $B" staging SHA="$B" DRY=false
check staging-tag "$(at deployed-functions-release-staging)" "$B"
run staging-bad-dry 1 "dry_run" staging SHA="$B" DRY=

run preflight 0 "staging has it" preflight SHA="$B"
run preflight-not-staging 1 "not this commit" preflight SHA="$C"
run preflight-not-on-main 1 "not on main" preflight SHA="$S"
run preflight-short 1 "full commit id" preflight SHA="${B:0:10}"
run preflight-unknown 1 "no such commit" preflight SHA=1111111111111111111111111111111111111111
run preflight-injection 1 "full commit id" preflight SHA="$B; touch $work/bad"
run preflight-other-branch 1 "from main" preflight SHA="$B" GITHUB_REF=refs/heads/side

run deletions-none 0 "No functions would be deleted." deletions WANT=none GOT= DRY=true
run deletions-unset 0 "No functions would be deleted." deletions WANT= GOT= DRY=false
run deletions-dry 0 "not approved (add to allow_deletions to approve): one, two." deletions WANT="one,two" GOT= DRY=true
run deletions-equal 0 "right ones: one, two" deletions WANT="one, two" GOT="two,one" DRY=false
run deletions-missing 1 "approve): two." deletions WANT="one,two" GOT=one DRY=false
run deletions-extra 1 "not a deletion: three" deletions WANT=one GOT="one,three" DRY=false
run deletions-both 1 "approve): one; approved, but not a deletion: two." deletions WANT=one GOT=two DRY=false
run deletions-twice 1 "each name once" deletions WANT="one,one" GOT= DRY=true
run deletions-bad-name 1 "each name once" deletions WANT=one GOT='$(id)' DRY=false
run deletions-empty-name 1 "each name once" deletions WANT="one,,two" GOT= DRY=true

run record-too-early 1 "did not reach" record SHA="$B"
run deploy-fails 1 "on purpose" pretend-deploy SHA="$B" FAIL=deploy
check deploy-fails-moves-nothing "$(at deployed-functions-release)" "$A"
run deploy-bad-setting 1 "PRETEND_FAIL" pretend-deploy SHA="$B" FAIL=other
run deploy 0 "Pretended" pretend-deploy SHA="$B" FAIL=
check deploy-tag "$(at deployed-functions-release)" "$B"
run record 0 "Production now runs $B" record SHA="$B"
check record-tag "$(at approved/2) $(kind approved/2)" "$B tag"
run record-again 0 "approved/2 already records $B; nothing created" record SHA="$B"
check record-again-makes-no-tag "$(at approved/3)" ""

run move 0 "from $A to $B" move-production SHA="$B"
check move-branch "$(at production)" "$B"
check move-starts-rollout "$(cat "$GH_LOG")" "workflow run rollout.yml --repo example/practice --ref main -f commit=$B"
run move-again 0 "already at" move-production SHA="$B"
check move-again-no-rollout "$(cat "$GH_LOG")" ""
run move-backward 1 "not behind" move-production SHA="$A"

run plan-previous 0 "Dry run: would roll production back $B -> $A (approved/1)." plan TO=
check plan-output "$(paste -sd' ' "$GITHUB_OUTPUT")" "status=would-roll-back from=$B target=$A"
run plan-tag 0 "(approved/1)." plan TO=approved/1
run plan-already 0 "production already names $B (approved/2); nothing to do." plan TO=approved/2
run plan-no-tag 1 "not an annotated tag" plan TO=approved/9
run plan-bad 1 "must be empty or" plan TO=main
git push -q origin "$C:refs/tags/approved/3"
run plan-plain-tag 1 "not an annotated tag" plan TO=approved/3
git push -q origin :refs/tags/approved/3
git tag -a approved/4 -m later "$C"; git push -q origin approved/4
run plan-forward 1 "not behind" plan TO=approved/4
git push -q origin :refs/tags/approved/4

run roll-back-moved 1 "moved after the plan" roll-back FROM="$C" TARGET="$A"
run roll-back 0 "from $B to $A" roll-back FROM="$B" TARGET="$A"
check roll-back-branch "$(at production)" "$A"
check roll-back-starts-rollout "$(cat "$GH_LOG")" "workflow run rollout.yml --repo example/practice --ref main -f commit=$A"
run plan-nothing-earlier 1 "no earlier approval" plan TO=
run move-gh-fails 1 "could not be started" move-production SHA="$B" GH_FAILS=1
check move-gh-fails-branch "$(at production)" "$B"

run outcome 0 "Rolled back" outcome PLAN=success STATUS=would-roll-back ROLLBACK=success
run outcome-already 1 "already at the target" outcome PLAN=success STATUS=already ROLLBACK=skipped
run outcome-rejected 1 "did not succeed" outcome PLAN=success STATUS=would-roll-back ROLLBACK=failure
run outcome-plan 1 "plan failed" outcome PLAN=failure STATUS= ROLLBACK=skipped

for mode in "" pass fail slow; do
  want=success; seconds=20
  [[ "$mode" != fail ]] || want=failure
  [[ "$mode" != slow ]] || seconds=600
  run "rollout-${mode:-unset}" 0 "started" rollout COMMIT="$B" MODE="$mode"
  check "rollout-${mode:-unset}-result" "$(grep -c -e "sleep $seconds\$" -e "check-runs/7 .*conclusion=$want -f completed_at=20" "$GH_LOG")" 2
done
run rollout-other 1 "PRETEND_ROLLOUT" rollout COMMIT="$B" MODE=other
run rollout-bad-commit 1 "full commit id" rollout COMMIT=main MODE=pass
check nothing-injected "$(ls "$work/bad" 2>/dev/null)" ""

echo "$((count - fails)) of $count passed."
[[ $fails == 0 ]]
