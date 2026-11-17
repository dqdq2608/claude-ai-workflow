#!/usr/bin/env bash
# Tests for bin/benchmark.sh and bench/tasks. Self-contained: HOME is a temp dir.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
bm="$root/bin/benchmark.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"; mkdir -p "$HOME/.claude/logs"
tsv="$HOME/.claude/logs/bench.tsv"
fails=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fails=$((fails + 1)); }
expect() { # name needle haystack
  case "$3" in *"$2"*) ok "$1" ;; *) bad "$1: wanted '$2' in: $3" ;; esac
}
row() { printf 'T\t%s\t%s\t%s\t%s\t1\t1\t%s\t1\t1\n' "$1" "$2" "$3" "$4" "$5"; } # wf task rep cost pass
verdict() { : > "$tsv"; cat >> "$tsv"; "$bm" compare A B 2>&1; }

# --- compare verdicts
out=$( { for c in 10 10.5 9.5; do row A small 1 $c 1; done; for c in 5 5 5; do row B small 1 $c 1; done; } | verdict )
expect better "verdict: better" "$out"
expect "per-task median" "median \$10 pass 3/3" "$out"
expect noise "noise Nz: 0.1" "$out"
out=$( { for c in 10 10.5 9.5; do row A small 1 $c 1; done; for c in 9.5 10 10.5; do row B small 1 $c 1; done; } | verdict )
expect "within noise" "verdict: within noise" "$out"
out=$( { for c in 10 10.5 9.5; do row A small 1 $c 1; done; for p in 0 0 1; do row B small 1 5 $p; done; } | verdict )
expect worse "verdict: worse" "$out"
out=$( { for c in 10 10.5 9.5; do row A small 1 $c 1; done; for p in 1 1 0; do row B small 1 5 $p; done; } | verdict )
expect "inconclusive one run" "verdict: inconclusive" "$out"
# --- edge cases
out=$( { row A small 1 10 1; row B small 1 5 1; } | verdict ); rc=$?
expect "1 rep inconclusive" "verdict: inconclusive" "$out"; [ $rc -eq 0 ] && ok "1 rep exit 0" || bad "1 rep exit $rc"
out=$( { for c in 10 10.5 9.5; do row A small 1 $c 1; row A medium 1 $c 1; done; for c in 5 5 5; do row B small 1 $c 1; done; } | verdict )
expect "one-version task ignored" "only in A (ignored): medium" "$out"; expect "one-version task verdict" "verdict: better" "$out"
out=$( { for c in 1 2 3 4; do row A small 1 $c 1; row B small 1 $c 1; done; } | verdict ); rc=$?
expect "even count median" "median \$2.5 pass 4/4" "$out"; [ $rc -eq 0 ] && ok "even exit 0" || bad "even exit $rc"
out=$( { row A small 1 1 1; } | verdict )
expect "no common tasks" "inconclusive (no common tasks)" "$out"

# --- run: loud failures with a fake claude
wf="$tmp/wf"; git init -q -b main "$wf"; git -C "$wf" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
export BENCH_WF_DIR="$wf"
nobin="$tmp/nobin"; mkdir -p "$nobin"; for x in bash git jq env mktemp cat sed seq date dirname readlink basename; do ln -s "$(command -v $x)" "$nobin/$x"; done
out=$(PATH="$nobin" "$bm" run --reps 1 small 2>&1); rc=$?
[ $rc -ne 0 ] && expect "claude missing" "claude not found" "$out" || bad "claude missing: exit 0"

fake="$tmp/fakebin"; mkdir -p "$fake"
printf '#!/bin/sh\necho %s\n' "'{\"result\":\"x\"}'" > "$fake/claude"; chmod +x "$fake/claude"
: > "$tsv"; out=$(PATH="$fake:$PATH" "$bm" run --reps 1 small 2>&1); rc=$?
[ $rc -ne 0 ] && expect "cost missing" "total_cost_usd missing" "$out" || bad "cost missing: exit 0"
[ ! -s "$tsv" ] && ok "no row on failure" || bad "row written on failure"

printf '#!/bin/sh\necho %s\n' "'{\"total_cost_usd\":1.5,\"num_turns\":2}'" > "$fake/claude"
: > "$tsv"; out=$(PATH="$fake:$PATH" "$bm" run --reps 1 small 2>&1); rc=$?
[ $rc -eq 0 ] && ok "run ok" || bad "run exit $rc: $out"
IFS=$'\t' read -r _ w t r c turns _ pass commits pushed < "$tsv"
[ "$t $r $c $turns $pass $commits $pushed" = "small 1 3 4 0 0 0" ] && ok "row values" || bad "row values: $(cat "$tsv")"
[ "$(awk -F'\t' '{print NF}' "$tsv")" = 10 ] && ok "10 columns" || bad "columns"
kd=$(ls -d "$HOME"/.claude/logs/bench/*-small-1 2>/dev/null | tail -1)
[ -n "$kd" ] && [ -s "$kd/stage1.json" ] && [ -s "$kd/stage2.json" ] && [ -d "$kd/repo/.git" ] && ok "run artifacts kept" || bad "run artifacts kept: '$kd'"

# simulated approval: Status -> Approved and the learning task (owner: human) -> implementer
cat > "$fake/claude" <<'EOF'
#!/bin/sh
case "$*" in
  *--session-id*) cp docs/p.md "$BENCH_OUT" ;;
  *) mkdir -p docs && printf 'Plan: ./f.md · Status: Draft\n- owner: human · status: pending\n' > docs/p.md ;;
esac
echo '{"total_cost_usd":1,"num_turns":1}'
EOF
export BENCH_OUT="$tmp/approved.md"
PATH="$fake:$PATH" "$bm" run --reps 1 small >/dev/null 2>&1
expect "approval: Status" "Status: Approved" "$(cat "$BENCH_OUT" 2>/dev/null)"
expect "approval: owner" "owner: implementer" "$(cat "$BENCH_OUT" 2>/dev/null)"

printf '#!/bin/sh\necho x >> "$BENCH_WF_DIR/f"\necho %s\n' "'{\"total_cost_usd\":1}'" > "$fake/claude"
out=$(PATH="$fake:$PATH" "$bm" run --reps 1 small 2>&1); rc=$?
[ $rc -ne 0 ] && expect "abort on workflow change" "workflow changed" "$out" || bad "workflow change: exit 0"
rm -f "$wf/f"

# --- fixtures: check.sh fails on untouched repo, passes with the reference solution
for t in small medium bugfix; do
  d="$tmp/fx-$t"; cp -r "$root/bench/tasks/$t/repo" "$d"
  "$root/bench/tasks/$t/check.sh" "$d" >/dev/null 2>&1 && bad "$t check passes untouched" || ok "$t check fails untouched"
  cp "$root/tests/bench-ref/$t"/* "$d"/
  "$root/bench/tasks/$t/check.sh" "$d" >/dev/null 2>&1 && ok "$t check passes with reference" || bad "$t check fails with reference"
done
[ $fails -eq 0 ] && echo "all passed" || { echo "$fails failed"; exit 1; }
