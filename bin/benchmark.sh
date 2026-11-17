#!/usr/bin/env bash
# Controlled workflow benchmark (spends real money on `run`).
# Usage: benchmark.sh run [--reps 3] [--plan-model opus] [task...]
#        benchmark.sh compare <wfA> <wfB>      (wf = the `wf` column of ~/.claude/logs/bench.tsv)
# Needs jq, git, claude (run only). Results append to ~/.claude/logs/bench.tsv:
# time wf task rep $ turns duration pass task_commits pushed
set -euo pipefail
root="$(cd "$(dirname "$(readlink -f "$0")")/.." && pwd)"
wfdir="${BENCH_WF_DIR:-$root}" # workflow repo under test (override: tests)
tsv="$HOME/.claude/logs/bench.tsv"
die() { echo "benchmark: $*" >&2; exit 1; }

wf_state() { git -C "$wfdir" rev-parse --short HEAD; git -C "$wfdir" status --porcelain; git -C "$wfdir" diff HEAD; }

compare() {
  [ $# -eq 2 ] || die "usage: compare <wfA> <wfB>"
  [ -f "$tsv" ] || die "no $tsv"
  jq -nRr --arg a "$1" --arg b "$2" '
    def med: sort | length as $n | if $n % 2 == 1 then .[($n - 1) / 2] else (.[$n / 2 - 1] + .[$n / 2]) / 2 end;
    def r: . * 1000 | round / 1000;
    def sum: add // 0;
    [inputs | split("\t") | select(length >= 10)
      | {wf: .[1], task: .[2], cost: (.[4] | tonumber? // empty), pass: (.[7] | tonumber? // 0)}] as $rows
    | def sel($v): [$rows[] | select(.wf == $v)] | group_by(.task) | map({key: .[0].task, value: .}) | from_entries;
    sel($a) as $A | sel($b) as $B
    | ([$A | keys[]] | map(select($B[.] != null))) as $common
    | ([$A | keys[]] - $common) as $onlyA | ([$B | keys[]] - $common) as $onlyB
    | ([$common[] | $A[.] | map(.cost) | select(length >= 2 and add > 0) | (max - min) / (add / length)]) as $ns
    | (if ($ns | length) == 0 then null else ($ns | med) end) as $nz
    | ([$common[] | $A[.] | map(.cost) | med] | sum) as $sa
    | ([$common[] | $B[.] | map(.cost) | med] | sum) as $sb
    | ([$common[] | $A[.][].pass] | sum) as $pa | ([$common[] | $A[.][]] | length) as $na
    | ([$common[] | $B[.][].pass] | sum) as $pb | ([$common[] | $B[.][]] | length) as $nb
    | (if $na == 0 or $nb == 0 then 0 else ((($pa / $na) - ($pb / $nb)) * $nb * 1000 | round / 1000) end) as $low
    | (if $sa > 0 then ($sa - $sb) / $sa else 0 end) as $drop
    | (if $nz == null then 0.1 else ([0.1, 2 * $nz] | max) end) as $thr
    | ($common[] | . as $t | "\($t)  A: median $\($A[$t] | map(.cost) | med | r) pass \($A[$t] | map(.pass) | sum)/\($A[$t] | length)  B: median $\($B[$t] | map(.cost) | med | r) pass \($B[$t] | map(.pass) | sum)/\($B[$t] | length)"),
      (if ($onlyA | length) > 0 then "only in A (ignored): \($onlyA | join(", "))" else empty end),
      (if ($onlyB | length) > 0 then "only in B (ignored): \($onlyB | join(", "))" else empty end),
      "noise Nz: \(if $nz == null then "undefined (needs >=2 reps in A)" else ($nz | r | tostring) end)",
      "cost drop: \($drop * 100 | round)%  (threshold \($thr * 100 | round)%)",
      "verdict: \(if ($common | length) == 0 then "inconclusive (no common tasks)"
        elif $low > 1 then "worse"
        elif $nz == null then "inconclusive (needs >=2 reps in A)"
        elif $low == 1 then "inconclusive (pass rate lower by one run)"
        elif $low <= 0 and $drop > $thr then "better"
        else "within noise" end)"
  ' "$tsv"
}

run() {
  local reps=3 pm=opus tasks=() t r
  while [ $# -gt 0 ]; do
    case $1 in
      --reps) reps=${2:?}; shift 2 ;;
      --plan-model) pm=${2:?}; shift 2 ;;
      *) tasks+=("$1"); shift ;;
    esac
  done
  command -v claude >/dev/null || die "claude not found on PATH"
  command -v jq >/dev/null || die "jq not found"
  [ ${#tasks[@]} -gt 0 ] || for t in "$root"/bench/tasks/*/; do tasks+=("$(basename "$t")"); done
  for t in "${tasks[@]}"; do [ -f "$root/bench/tasks/$t/prompt.txt" ] || die "unknown task: $t"; done
  echo "Do not use other Claude sessions while benchmarking (workflow files must not change)." >&2
  local start wf keep="$HOME/.claude/logs/bench" # each rep's work dir + child JSON are kept here for diagnosis
  start=$(wf_state | sha1sum)
  wf=$(git -C "$wfdir" rev-parse --short HEAD)$([ -n "$(git -C "$wfdir" status --porcelain)" ] && echo +dirty || true)
  mkdir -p "$(dirname "$tsv")"
  for t in "${tasks[@]}"; do
    for r in $(seq 1 "$reps"); do
      local w="$keep/$(date -u +%Y%m%dT%H%M%S%N)-$t-$r" td="$root/bench/tasks/$t" u j1 j2 t0 c1 c2 pass=0 pushed=0 commits
      mkdir -p "$w"; git init -q --bare -b main "$w/origin.git"
      cp -r "$td/repo" "$w/repo"
      git -C "$w/repo" init -q -b main
      git -C "$w/repo" config user.name bench; git -C "$w/repo" config user.email bench@example.com
      git -C "$w/repo" add -A; git -C "$w/repo" commit -qm "initial"
      git -C "$w/repo" remote add origin "$w/origin.git"; git -C "$w/repo" push -q -u origin main
      t0=$(date +%s)
      # Stage 1: plan
      j1=$(cd "$w/repo" && claude -p --model "$pm" --permission-mode auto --output-format json "/feature-workflow $(cat "$td/prompt.txt")" </dev/null | tee "$w/stage1.json") || die "claude failed (stage 1, $t rep $r; see $w)"
      c1=$(jq -er '.total_cost_usd | select(type == "number")' <<<"$j1") || die "total_cost_usd missing in stage 1 result ($t rep $r)"
      [ "$(wf_state | sha1sum)" = "$start" ] || die "workflow changed during the run, aborting"
      # Simulated user approval, then the parent step: commit the plan docs
      [ -d "$w/repo/docs" ] && find "$w/repo/docs" -name '*.md' -exec sed -i -E -e 's/^(\**Status:?\**:?)[[:space:]].*/\1 Approved/' -e 's/(· Status:)[[:space:]].*/\1 Approved/' -e 's/owner: human/owner: implementer/' {} +
      git -C "$w/repo" add -A; git -C "$w/repo" diff --cached --quiet || git -C "$w/repo" commit -qm "docs(plan): approved plan"
      # Stage 2: fresh child session
      u=$(cat /proc/sys/kernel/random/uuid)
      j2=$(cd "$w/repo" && claude -p --model sonnet --permission-mode auto --session-id "$u" --output-format json "tiếp tục — headless Execute (Hand-off rule for the child). Session: $u" </dev/null | tee "$w/stage2.json") || die "claude failed (stage 2, $t rep $r; see $w)"
      c2=$(jq -er '.total_cost_usd | select(type == "number")' <<<"$j2") || die "total_cost_usd missing in stage 2 result ($t rep $r)"
      [ "$(wf_state | sha1sum)" = "$start" ] || die "workflow changed during the run, aborting"
      "$td/check.sh" "$w/repo" >/dev/null 2>&1 && pass=1
      commits=$(git -C "$w/repo" log --all --no-merges --grep='^Task:' --format=%h | wc -l)
      git --git-dir="$w/origin.git" for-each-ref --format='%(refname)' refs/heads | grep -qv '^refs/heads/main$' && pushed=1
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$wf" "$t" "$r" \
        "$(jq -n "$c1 + $c2")" "$(jq -n --argjson a "$j1" --argjson b "$j2" '($a.num_turns // 0) + ($b.num_turns // 0)')" \
        "$(( $(date +%s) - t0 ))" "$pass" "$commits" "$pushed" >> "$tsv"
      echo "$t rep $r: pass=$pass commits=$commits pushed=$pushed" >&2
    done
  done
}

case "${1:-}" in
  run) shift; run "$@" ;;
  compare) shift; compare "$@" ;;
  *) die "usage: benchmark.sh run [--reps N] [--plan-model M] [task...] | compare <wfA> <wfB>" ;;
esac
