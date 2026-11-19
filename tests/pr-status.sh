#!/usr/bin/env bash
# Tests for bin/pr-status.sh with a stub gh; no network.
bin="$(cd "$(dirname "$0")/.." && pwd)/bin/pr-status.sh"
t=$(mktemp -d); trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin" "$t/nowf" "$t/norepo" "$t/wf/.github/workflows" "$t/wf/sub"
export PATH="$t/bin:$PATH" PRS_SLEEP=0 PRS_GRACE=1 HOME="$t" GIT_CONFIG_GLOBAL=/dev/null GH_COUNT="$t/count" GIT_CEILING_DIRECTORIES="$t"
touch "$t/wf/.github/workflows/ci.yml"; git init -q "$t/wf"; git init -q "$t/nowf"
git -C "$t/wf" add .github && git -C "$t/wf" -c user.name=t -c user.email=t@t commit -qm init
git -C "$t/nowf" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
fail=0
# gh stub: GH_IGNORE_TERM hangs every call ignoring TERM; `pr checks` sleeps if GH_WATCH_SLEEP;
# `pr view|list` serves the Nth file of $FX (last one repeats). STRICT on --json fields.
cat > "$t/bin/gh" <<'STUB'
#!/usr/bin/env bash
[ -n "$GH_IGNORE_TERM" ] && { trap '' TERM; exec sleep 30; }
if [ "$1 $2" = "pr checks" ]; then [ -n "$GH_WATCH_SLEEP" ] && exec sleep 30; exit 0; fi
[ -n "$GH_VIEW_SLEEP" ] && sleep "$GH_VIEW_SLEEP"
[ -n "$GH_SLEEP" ] && exec sleep 30
[ -n "$GH_FAIL" ] && exit 1
while [ $# -gt 0 ]; do
  if [ "$1" = --json ]; then
    IFS=, read -ra f <<<"$2"
    for x in "${f[@]}"; do case $x in number|baseRefName|headRefName|mergeable|mergeStateStatus|statusCheckRollup) ;; *) echo "bad field $x" >&2; exit 1 ;; esac; done
  fi; shift
done
n=$(( $(cat "$GH_COUNT" 2>/dev/null || echo 0) + 1 )); echo $n > "$GH_COUNT"
read -ra a <<<"$FX"; i=$((n-1)); [ $i -ge ${#a[@]} ] && i=$((${#a[@]}-1))
cat "${a[$i]}"
STUB
chmod +x "$t/bin/gh"
fx() { printf '%s' "$2" > "$t/$1.json"; }
U=https://github.com/o/r/actions/runs
cr() { echo "{\"status\":\"COMPLETED\",\"conclusion\":\"$1\",\"detailsUrl\":\"$U/$2/job/9\"}"; }
pr() { echo "{\"number\":7,\"baseRefName\":\"main\",\"mergeable\":\"$1\",\"statusCheckRollup\":[$2]}"; }
fx pass "$(pr MERGEABLE "$(cr SUCCESS 1),$(cr SKIPPED 2),$(cr NEUTRAL 3)")"
fx empty "$(pr MERGEABLE '')"
fx fail "$(pr MERGEABLE "$(cr FAILURE 11),$(cr SUCCESS 12),$(cr CANCELLED 13)")"
fx odd "$(pr MERGEABLE "$(cr TIMED_OUT 21),$(cr STARTUP_FAILURE 22)")"
fx ctx "$(pr MERGEABLE '{"state":"ERROR"},{"state":"PENDING"}')"
fx conf "$(pr CONFLICTING "$(cr SUCCESS 1)")"
fx conffail "$(pr CONFLICTING "$(cr FAILURE 11)")"
fx unk "$(pr UNKNOWN '')"
fx run "$(pr MERGEABLE '{"status":"IN_PROGRESS","conclusion":""}')"
fx junk 'not json'
fx stale "$(pr MERGEABLE "$(cr SUCCESS 1),$(cr STALE 2)")"
fx nullconc "$(pr MERGEABLE '{"status":"COMPLETED","conclusion":null}')"
fx weird "$(pr MERGEABLE '{"state":"WEIRD"}')"
fx emptyobj "$(pr MERGEABLE '{}')"
fx ctxok "$(pr MERGEABLE '{"state":"SUCCESS"}')"
fx mrun "$(pr '' '{"status":"IN_PROGRESS","conclusion":""}')"
fx mempty "$(pr '' '')"
fx nulls '{"number":null,"baseRefName":null,"mergeable":null,"statusCheckRollup":[]}'
fx obj '{"number":1}'
fx numstr "$(pr MERGEABLE "$(cr SUCCESS 1)" | sed 's/"number":7/"number":"x7"/')"
# check <name> <fixtures> <cwd> <want_exit> <want_output_regex> <max_secs> [args...]; env GH_* pass through
check() {
  local n=$1 fxs=$2 d=$3 we=$4 pat=$5 max=$6; shift 6
  rm -f "$GH_COUNT"; local s; s=$(date +%s%N)
  out=$(cd "$t/$d" && FX=$(for f in $fxs; do printf '%s ' "$t/$f.json"; done) "$bin" "$@" 2>/dev/null); got=$?
  local ms=$((($(date +%s%N) - s) / 1000000))
  [ "$got" = "$we" ] && grep -Eq -- "$pat" <<<"$out" && [ "$ms" -lt $((max * 1000)) ] || { echo "FAIL [$n] exit=$got (${ms}ms): $out"; fail=1; }
}
W=(watch) T=(watch --timeout 1) # T: outcomes that stay pending poll until the deadline
check pass pass nowf 0 '^status=ok pr=7 base=main failed=$' 3 "${W[@]}"
PRS_GRACE=60 check nochecks-immediate empty nowf 0 '^status=no-checks ' 3 "${W[@]}"
check empty-then-fail "empty fail" wf 1 '^status=ci-failed .*failed=11,13$' 3 "${W[@]}"
check fail+pass fail nowf 1 '^status=ci-failed pr=7 base=main failed=11,13$' 3 "${W[@]}"
check odd-conclusions odd nowf 1 'failed=21,22$' 3 "${W[@]}"
check ctx-error ctx nowf 1 '^status=ci-failed .*failed=$' 3 "${W[@]}"
check running run nowf 2 '^status=pending ' 4 "${T[@]}"
check conflict conf nowf 1 '^status=conflict ' 3 "${W[@]}"
check conflict+fail conffail nowf 1 '^status=conflict .*failed=11$' 3 "${W[@]}"
check unknown-then-ok "unk unk pass" nowf 0 '^status=ok ' 3 "${W[@]}"
check unknown-forever unk nowf 2 '^status=pending ' 4 "${T[@]}"
check explicit-pr pass nowf 0 '^status=ok ' 3 watch 7
# an early exit of `gh pr checks --watch` is never trusted: keep polling until resolved
check empty-running-pass "empty run run pass" wf 0 '^status=ok ' 5 watch --timeout 60
check running-fail "run fail" nowf 1 '^status=ci-failed ' 5 watch --timeout 60
check unknown-running-pass "unk run pass" nowf 0 '^status=ok ' 5 watch 7 --timeout 60
GH_WATCH_SLEEP=1 check watch-timeout run nowf 2 '^status=pending ' 4 "${T[@]}"
GH_FAIL=1 check gh-fail pass nowf 3 '^$' 3 "${W[@]}"
check non-json junk nowf 3 '^$' 3 "${W[@]}"
check no-rollup obj nowf 3 '^$' 3 "${W[@]}"
check bad-usage pass nowf 3 '^$' 3 bogus
# arguments are validated before reaching gh
check pr-with-flag pass nowf 3 '^$' 3 watch '7 --repo x'
check unknown-flag pass nowf 3 '^$' 3 watch --bogus
check two-prs pass nowf 3 '^$' 3 watch 7 8
check timeout-zero pass nowf 3 '^$' 3 watch --timeout 0
# whitelist: unrecognised items/fields never count as pass
check stale stale nowf 2 '^status=pending ' 4 "${T[@]}"
check null-conclusion nullconc nowf 2 '^status=pending ' 4 "${T[@]}"
check state-weird weird nowf 2 '^status=pending ' 4 "${T[@]}"
check empty-item emptyobj nowf 2 '^status=pending ' 4 "${T[@]}"
check ctx-success ctxok nowf 0 '^status=ok ' 3 "${W[@]}"
check mergeable-empty+running mrun nowf 2 '^status=pending ' 4 "${T[@]}"
check mergeable-empty+no-rollup mempty nowf 2 '^status=pending ' 4 "${T[@]}"
# malformed fields in the output line never print ok
check null-fields nulls nowf 3 '^$' 3 "${W[@]}"
check number-nonnumeric numstr nowf 3 '^$' 3 "${W[@]}"
# workflows are read from HEAD at the repo root; an explicit PR or an unresolvable head counts as "has workflows"; grace is wall time
check wf-grace-then-nochecks empty wf 0 '^status=no-checks ' 4 "${W[@]}"
check subdir-waits "empty fail" wf/sub 1 '^status=ci-failed ' 3 "${W[@]}"
PRS_GRACE=60 PRS_SLEEP=1 check subdir-grace-pending empty wf/sub 2 '^status=pending ' 5 watch --timeout 2
PRS_GRACE=60 check explicit-pr-nowf-waits empty nowf 2 '^status=pending ' 4 watch 7 --timeout 2
check explicit-pr-grace-then-nochecks empty nowf 0 '^status=no-checks ' 4 watch 7
PRS_GRACE=60 check outside-repo empty norepo 2 '^status=pending ' 4 watch --timeout 2
PRS_GRACE=60 check outside-repo-explicit empty norepo 2 '^status=pending ' 4 watch 7 --timeout 2
# done within S+5 even when gh hangs; GH_IGNORE_TERM = worst case (every call needs -k), bound start+S+4
GH_SLEEP=1 check view-hangs pass nowf 3 '^$' 5 watch --timeout 1
GH_IGNORE_TERM=1 check ignore-term pass nowf 3 '^$' 5 watch --timeout 1
GH_IGNORE_TERM=1 check ignore-term-2 pass nowf 3 '^$' 6 watch --timeout 2
# the watch is capped so a slow pr view near the deadline still answers pending, not a gh error
GH_WATCH_SLEEP=1 GH_VIEW_SLEEP=2.5 check slow-view-at-deadline run nowf 2 '^status=pending ' 10 watch 7 --timeout 5
# garbage env seams fall back to the defaults (grace 60, sleep 5)
PRS_GRACE=x check grace-garbage empty wf 2 '^status=pending ' 4 watch --timeout 2
PRS_SLEEP=x check sleep-garbage run nowf 2 '^status=pending ' 4 watch --timeout 6
[ "$(cat "$GH_COUNT")" = 2 ] || { echo "FAIL [sleep-garbage] views=$(cat "$GH_COUNT")"; fail=1; }
check timeout-missing pass nowf 3 '^$' 3 watch --timeout
check timeout-nonnum pass nowf 3 '^$' 3 watch --timeout abc
# list
la="[{\"number\":1,\"headRefName\":\"a\",\"mergeable\":\"MERGEABLE\",\"statusCheckRollup\":[$(cr SUCCESS 1)]},{\"number\":2,\"headRefName\":\"b\",\"mergeable\":\"MERGEABLE\",\"statusCheckRollup\":[$(cr FAILURE 2)]},{\"number\":3,\"headRefName\":\"c\",\"mergeable\":\"CONFLICTING\",\"statusCheckRollup\":[]},{\"number\":4,\"headRefName\":\"d\",\"mergeable\":\"UNKNOWN\",\"statusCheckRollup\":[$(cr FAILURE 4)]}]"
fx mixed "$la"; fx none '[]'
git -C "$t/wf" remote add origin https://github.com/o/r.git
check list-mixed mixed wf 0 '^#2 b ci-failed
#3 c conflict$' 5 list
check list-none none wf 0 '^$' 5 list
fx nullroll "[{\"number\":1,\"headRefName\":\"a\",\"mergeable\":\"MERGEABLE\",\"statusCheckRollup\":null},{\"number\":2,\"headRefName\":\"b\",\"mergeable\":\"MERGEABLE\",\"statusCheckRollup\":[$(cr FAILURE 2)]}]"
check list-null-rollup nullroll wf 0 '^#2 b ci-failed$' 5 list
check list-no-remote mixed nowf 0 '^$' 5 list
GH_FAIL=1 check list-gh-fail mixed wf 0 '^$' 5 list
check list-junk junk wf 0 '^$' 5 list
GH_SLEEP=1 check list-slow mixed wf 0 '^$' 3 list
GH_IGNORE_TERM=1 check list-ignore-term mixed wf 0 '^$' 3 list
[ $fail = 0 ] && echo "pr-status: all passed"; exit $fail
