#!/usr/bin/env bash
# Tests for bin/task-stats.sh. Self-contained: HOME and the project repo are temp dirs.
set -uo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0
ok() { echo "ok   $1"; }
bad() { echo "FAIL $1"; fail=$((fail + 1)); }
has() { case "$3" in *"$2"*) ok "$1" ;; *) bad "$1: wanted '$2' in: $3" ;; esac; }
hasnt() { case "$3" in *"$2"*) bad "$1: unwanted '$2' in: $3" ;; *) ok "$1" ;; esac; }

# fresh <n>: temp HOME + repo "proj" with n task commits T1..Tn (1 file, Review: self, Attempts: 1);
# agents.log gives Tk a sonnet run costing $k (out = k*100000 tokens at $10/MTok).
fresh() {
  rm -rf "$tmp/h" "$tmp/proj"; export HOME="$tmp/h"; mkdir -p "$HOME/.claude/logs" "$tmp/proj"
  git -C "$tmp/proj" init -q
  for i in $(seq 1 "$1"); do
    echo "$i" > "$tmp/proj/f$i"; git -C "$tmp/proj" add .
    git -C "$tmp/proj" -c user.name=t -c user.email=t@t commit -q -m "feat: x" -m "$(printf 'Task: T%s\nSession: s1\nAttempts: 1\nReview: self' "$i")"
    printf '2026-01-01 00:00:00  proj           implementer        claude-sonnet-5-5        in=0      cw=0        cr=0         out=%-7s $1        1s  T%s thing\n' $((i * 100000)) "$i" >> "$HOME/.claude/logs/agents.log"
  done
}

# n, p25, p50, p75 (hand-checked nearest rank on costs $1..$n)
for c in "1 1 1 1" "2 1 1 2" "9 3 5 7" "10 3 5 8"; do
  set -- $c; fresh "$1"
  out=$("$root/bin/task-stats.sh" "$tmp/proj")
  has "n=$1 percentiles" "| $1 | 100% | \$$2 | \$$3 | \$$4 |" "$out"
  if [ "$1" = 10 ]; then hasnt "n=10 not low data" "low data" "$out"; elif [ "$1" = 9 ]; then has "n=9 low data" "low data" "$out"; fi
done

# rerun does not duplicate rows
fresh 3; "$root/bin/task-stats.sh" "$tmp/proj" >/dev/null; "$root/bin/task-stats.sh" "$tmp/proj" >/dev/null
[ "$(wc -l < "$HOME/.claude/logs/tasks.tsv")" = 4 ] && ok "rerun keeps 1 header + 3 rows" || bad "rerun rows: $(wc -l < "$HOME/.claude/logs/tasks.tsv")"

# a changed pricing fixture changes the output ($ is not stored)
mkdir -p "$tmp/w/bin" "$tmp/w/lib"; cp "$root/bin/task-stats.sh" "$tmp/w/bin/"; cp "$root/lib/pricing.jq" "$tmp/w/lib/"
fresh 1
a=$("$tmp/w/bin/task-stats.sh" "$tmp/proj")
sed -i 's/\[2, 0.10, 10\]/[2, 0.10, 20]/' "$tmp/w/lib/pricing.jq"
b=$("$tmp/w/bin/task-stats.sh" "$tmp/proj")
has "price before" '$1 | $1 | $1' "$a"; has "price after" '$2 | $2 | $2' "$b"

# --wf filter
fresh 2
printf '2026-01-01T00:00:00Z\ts1\tstartup\t/x\tabc1234\tmain\tclean\n' > "$HOME/.claude/logs/workflow-version.log"
has "wf match" "| 2 | 100% |" "$("$root/bin/task-stats.sh" "$tmp/proj" --wf abc1234)"
has "wf mismatch" "no task history yet" "$("$root/bin/task-stats.sh" "$tmp/proj" --wf zzz)"

# missing data
fresh 0
has "no history" "no task history yet" "$("$root/bin/task-stats.sh" "$tmp/proj")"

[ $fail = 0 ] && echo "all passed"; exit $fail
