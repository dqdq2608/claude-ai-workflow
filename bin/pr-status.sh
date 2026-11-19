#!/usr/bin/env bash
# PR CI/conflict status for the current user's PRs.
# Usage: pr-status.sh watch [<pr>] [--timeout S]   one line: status=<ok|no-checks|ci-failed|conflict|pending> pr=<n> base=<b> failed=<run ids>
#                                                   exit 0 ok/no-checks, 1 ci-failed/conflict, 2 pending, 3 gh/parse error
#        pr-status.sh list                          "#<n> <branch> <ci-failed|conflict>" per open PR needing action (silent on any failure)
# Needs gh, jq, timeout, git. Test seams: PRS_SLEEP (poll sleep, s), PRS_GRACE (no-checks grace, s).
usage="usage: pr-status.sh watch [<pr>] [--timeout S] | list"

# The only place that classifies statusCheckRollup items. Whitelist: anything not known good or known bad is pending.
# Items with "state" are StatusContexts, others CheckRuns.
defs='
def bad: if has("state") then .state | IN("FAILURE","ERROR")
         else .conclusion | IN("FAILURE","CANCELLED","TIMED_OUT","STARTUP_FAILURE","ACTION_REQUIRED") end;
def good: if has("state") then .state == "SUCCESS"
          else .status == "COMPLETED" and (.conclusion | IN("SUCCESS","SKIPPED","NEUTRAL")) end;
def pend: (bad or good) | not;
def rollup: if (.statusCheckRollup | type) == "array" then .statusCheckRollup else error("no rollup") end;
def nz: if . == null or . == "" then "-" else tostring end;
def ids: [rollup[] | select(bad) | .detailsUrl | strings | capture("/actions/runs/(?<i>[0-9]+)")? | .i] | join(",");
'

# Exit 0 when the PR head has files under .github/workflows/ OR that cannot be verified: an unknown must wait, never no-checks.
has_wf() {
  local top out
  [ -z "$pr" ] || return 0 # explicit PR: a local ref is no evidence about the remote head, so assume workflows
  top=$(git rev-parse --show-toplevel 2>/dev/null) || return 0
  out=$(cd "$top" && git ls-tree --name-only HEAD .github/workflows/ 2>/dev/null) || return 0
  [ -n "$out" ]
}

cmd=${1:-}; shift
case $cmd in
watch)
  pr= S=540
  while [ $# -gt 0 ]; do
    case $1 in
      --timeout) case ${2:-} in ''|*[!0-9]*|0*) echo "$usage" >&2; exit 3 ;; esac; S=$2; shift ;;
      ''|*[!0-9]*) echo "$usage" >&2; exit 3 ;; # unknown flag or non-numeric PR
      *) [ -z "$pr" ] || { echo "$usage" >&2; exit 3; }; pr=$1 ;;
    esac; shift
  done
  # poll until end; D = hard stop: each gh call gets <= D-now-1 s plus -k 1, so all work ends before D+1 = start+S+4.
  # watch and sleep stop by end-4 (end-3 if gh ignores TERM), so every later pr view still gets >= 5 s.
  start=$(date +%s); end=$((start + S)); D=$((end + 3))
  grace=${PRS_GRACE:-60}; case $grace in ''|*[!0-9]*) grace=60 ;; esac
  slp=${PRS_SLEEP:-5}; case $slp in ''|*[!0-9]*) slp=5 ;; esac
  wf= zt= st=
  while :; do
    r=$((end - $(date +%s) - 4))
    # only a wait: gh can exit early ("no checks reported") or while checks still run; state comes from pr view
    [ $r -ge 1 ] && timeout -k 1 "$r" gh pr checks ${pr:+"$pr"} --watch --fail-fast >/dev/null 2>&1
    r=$((D - $(date +%s) - 1)); [ $r -gt 20 ] && r=20
    [ $r -ge 1 ] || break
    out=$(timeout -k 1 "$r" gh pr view ${pr:+"$pr"} --json number,baseRefName,mergeable,statusCheckRollup 2>/dev/null) \
      || { echo "pr-status: gh failed" >&2; exit 3; }
    row=$(jq -er "$defs"'[(.mergeable | if IN("MERGEABLE","CONFLICTING") then . else "UNKNOWN" end), (.baseRefName|nz), (.number|nz),
        (rollup|map(select(bad))|length), (rollup|map(select(pend))|length), (rollup|length), ids] | @tsv' <<<"$out" 2>/dev/null) \
      || { echo "pr-status: unparsable gh output" >&2; exit 3; }
    IFS=$'\t' read -r m base n nf np nt ids <<<"$row"
    for v in "$n" "$nf" "$np" "$nt"; do case $v in ''|*[!0-9]*) echo "pr-status: unparsable gh output" >&2; exit 3 ;; esac; done
    now=$(date +%s)
    if [ "$nt" = 0 ]; then zt=${zt:-$now}; [ -n "$wf" ] || { has_wf && wf=1 || wf=0; }; else zt=; fi
    if [ "$m" = CONFLICTING ]; then st=conflict
    elif [ "$nf" -gt 0 ]; then st=ci-failed
    elif [ "$np" -gt 0 ] || [ "$m" = UNKNOWN ]; then st=pending
    elif [ "$nt" -gt 0 ]; then st=ok
    elif [ "$wf" = 1 ] && [ $((now - zt)) -lt "$grace" ]; then st=pending # checks may not have registered yet
    else st=no-checks; fi
    [ "$st" = pending ] || break
    r=$((end - now - 4)); [ $r -gt 0 ] || break
    sl=$slp; [ "$sl" -gt $r ] && sl=$r
    sleep "$sl"
  done
  [ -n "$st" ] || { echo "pr-status: no state before deadline" >&2; exit 3; }
  echo "status=$st pr=$n base=$base failed=$ids"
  case $st in ok|no-checks) exit 0 ;; pending) exit 2 ;; *) exit 1 ;; esac ;;
list)
  git remote -v 2>/dev/null | grep -q github.com || exit 0
  # per-PR try: one malformed PR must not drop the others
  timeout -k 1 1 gh pr list --author @me --state open --json number,headRefName,mergeable,statusCheckRollup 2>/dev/null \
    | jq -r "$defs"'.[] | try (select(.mergeable != "UNKNOWN") | .statusCheckRollup |= (. // [])
        | (if .mergeable == "CONFLICTING" then "conflict" elif (rollup | any(bad)) then "ci-failed" else empty end) as $s
        | "#\(.number) \(.headRefName) \($s)")' 2>/dev/null
  exit 0 ;;
*) echo "$usage" >&2; exit 3 ;;
esac
