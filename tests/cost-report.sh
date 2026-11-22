#!/usr/bin/env bash
# Fixture test for bin/cost-report.sh outcomes + attempt/verdict columns. Never touches the real ~/.claude (HOME=temp).
# Usage: bash tests/cost-report.sh
set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1   # fixture git never reads the real ~/.gitconfig
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fail=0; n=0
ok() { n=$((n+1)); if ! grep -qF -- "$2" <<<"$out"; then echo "FAIL: $1 — missing: $2"; fail=1; fi; }
eq() { n=$((n+1)); if [ "$2" != "$3" ]; then echo "FAIL: $1 — got '$2', want '$3'"; fail=1; fi; }

# --- fixture builders (globals: H=fake HOME, P=project dir, B=transcript dir, k=file counter) ---
newproj() { # name [git]
  H=$tmp/$1/home; P=$tmp/$1/my_proj; mkdir -p "$H" "$P"   # underscore: regression for the path encoding
  [ "${2:-git}" = git ] && git -C "$P" init -q -b main
  B=$H/.claude/projects/$(printf '%s' "$(cd "$P" && pwd -P)" | sed 's|[^A-Za-z0-9]|-|g'); mkdir -p "$B"; k=0
}
msg() { # file ts out_tokens text id
  jq -nc --arg ts "$2" --argjson o "$3" --arg tx "$4" --arg id "$5" '{type:"assistant",timestamp:$ts,message:{id:$id,model:"claude-sonnet-4",
    usage:{output_tokens:$o},content:(if $tx == "" then [] else [{type:"text",text:$tx}] end)}}' >> "$1"
}
session() { # id version start end out_tokens   ($10 per 1M output tokens)
  msg "$B/$1.jsonl" "$3" "$5" "" "$1-a"; msg "$B/$1.jsonl" "$4" 0 "" "$1-b"
  mkdir -p "$H/.claude/logs"; printf 'x\t%s\tx\tx\t%s\tx\tclean\n' "$1" "$2" >> "$H/.claude/logs/workflow-version.log"
}
sub() { # session desc ts out_tokens text
  k=$((k+1)); mkdir -p "$B/$1/subagents"; LASTSUB=$B/$1/subagents/agent-$k.jsonl
  msg "$LASTSUB" "$3" "$4" "$5" "$1-s$k"
  jq -nc --arg d "$2" '{agentType:"implementer",description:$d}' > "${LASTSUB%.jsonl}.meta.json"
}
cm() { # iso lines message
  if [ "$2" -gt 0 ]; then k=$((k+1)); seq "$2" > "$P/f$k"; fi; git -C "$P" add -A
  GIT_AUTHOR_DATE=$1 GIT_COMMITTER_DATE=$1 git -C "$P" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m "$3"
}
tc() { cm "$1" "$2" "$(printf 'feat: x\n\nTask: %s\nSession: %s\nAttempts: %s' "$3" "$4" "$5")"; } # iso lines task session attempts
rep() { out=$(HOME=$H bash "$repo/bin/cost-report.sh" "$P") || { echo "FAIL: exit code"; fail=1; out=""; }; }

# --- S1: hand-checked fixture, two versions ---
newproj s1
session sA A1 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000
sub sA "T1 a1: x" 2026-01-01T00:10:00Z 100000 "Review: rejected, see notes"
sub sA "T1 a2: x" 2026-01-01T00:20:00Z 100000 "completed and verified"; HOOKSUB=$LASTSUB
session sB B1 2026-01-02T00:00:00Z 2026-01-02T00:30:00Z 200000
sub sB "T1: y" 2026-01-02T00:05:00Z 50000 "All good"
sub sB "T2 attempt 2: z" 2026-01-02T00:10:00Z 50000 "Blocked: needs X. verified?"
tc 2025-12-31T00:00:00Z 5 T0 "" 1                       # before any session -> dropped
tc 2026-01-01T00:05:00Z 50 T1 sA 1                       # Session trailer
tc 2026-01-01T00:15:00Z 50 T2 sA 2                       # Attempts: 2
tc 2026-01-01T05:00:00Z 50 T3 "" 1                       # no trailer, after window -> latest session started before (A1)
tc 2026-01-01T00:30:00Z 50 T4 "" 1                       # no trailer, inside A1 window
cm 2026-01-01T06:00:00Z 10 "$(printf 'Revert T4\n\nThis reverts commit %s.' "$(git -C "$P" rev-parse HEAD)")"
for i in 1 2 3 4; do tc "2026-01-02T00:0${i}:00Z" 50 "T$i" sB 1; done
rep
ok "A1 row" '| A1 | 1 | $6 | 4 | 200 | $1.5 | $3 | 75% | 16.67% | $1 | 25% | 900s |'
ok "B1 row" '| B1 | 1 | $3 | 4 | 200 | $0.75 | $1.5 | 100% | 0% | $0.5 | 0% | 450s |'
ok "verdict" 'A1 → B1: better'
ok "footer squash" 'Squash-merge loses trailers'
ok "footer abandoned" 'Abandoned tasks'
ok "footer indicative" 'confirm with the benchmark'
ok "attempt a1/verdict" '| implementer | T1 a1: x | 1 | rejected |'
ok "attempt a2/first word wins" '| implementer | T1 a2: x | 2 | completed |'
ok "no attempt/no verdict word" '| implementer | T1: y | 1 | - |'
ok "attempt N/blocked" '| implementer | T2 attempt 2: z | 2 | blocked |'

# --- --since/--until: one milestone = sessions starting in [since, until) + task commits in that range ---
no() { n=$((n+1)); if grep -qF -- "$2" <<<"$out"; then echo "FAIL: $1 — unexpected: $2"; fail=1; fi; }
out=$(HOME=$H bash "$repo/bin/cost-report.sh" "$P" --since 2026-01-02T00:00:00Z)
ok "since: sessions" 'Sessions: 1 '; ok "since: B1 row" '| B1 | 1 | $3 | 4 | 200 | $0.75 | $1.5 | 100% | 0% | $0.5 | 0% | 450s |'; no "since: no A1" '| A1 |'
out=$(HOME=$H bash "$repo/bin/cost-report.sh" --until 2026-01-02T00:00:00Z "$P")
ok "until: sessions" 'Sessions: 1 '; ok "until: A1 row" '| A1 | 1 | $6 | 4 | 200 | $1.5 | $3 | 75% | 16.67% | $1 | 25% | 900s |'; no "until: no B1" '| B1 |'; ok "until: range footer" '_Range: since - · until 2026-01-02T00:00:00Z_'
out=$(HOME=$H bash "$repo/bin/cost-report.sh" "$P" --since nonsense 2>&1) && { echo "FAIL: bad time accepted"; fail=1; }; n=$((n+1))
# a session starting before --since is counted with only its after-since messages (100k tokens before, 200k after -> $2)
newproj mid; msg "$B/sM.jsonl" 2026-01-01T23:00:00Z 100000 "" m1; msg "$B/sM.jsonl" 2026-01-02T01:00:00.500Z 200000 "" m2
out=$(HOME=$H bash "$repo/bin/cost-report.sh" "$P" --since 2026-01-02T00:00:00Z); ok "since: mid-session tail" '| 1 | claude-sonnet-4 | 1 | 0 | 0 | 0 | 200k |'; ok "since: mid-session cost" '$2 |'; no "since: pre-since msg dropped" '300k'

# <synthetic> message (client-side notice) costs $0 and no longer nulls the run's usd
f=$tmp/syn.jsonl; msg "$f" 2026-01-01T00:00:01Z 1000000 "" y1; msg "$f" 2026-01-01T00:00:02Z 5 "" y2; sed -i '2s/claude-sonnet-4/<synthetic>/' "$f"
eq "synthetic cost" "$(jq -cs -L "$repo/lib" 'include "pricing"; run_summary(false) | .usd' "$f")" 10

# --- AC5 jq unit: last assistant text, first verdict word by position ---
verdict() { # texts... (one assistant message each) -> verdict of the run
  local f=$tmp/v.jsonl i=0; : > "$f"; for t in "$@"; do i=$((i+1)); msg "$f" "2026-01-01T00:00:0${i}Z" 1 "$t" "v$i"; done
  jq -cs -L "$repo/lib" 'include "pricing"; run_summary(false) | .verdict' "$f" | tr -d '"'
}
eq "verdict verified" "$(verdict 'ok, Verified.')" verified
eq "verdict rejected" "$(verdict 'Rejected: bad')" rejected
eq "verdict none" "$(verdict 'nothing')" -
eq "verdict line wins over prose" "$(verdict 'the child stops at a blocker.
Verdict: agree-with-changes')" agree-with-changes
eq "status line" "$(verdict 'task: T1
status: completed
notes: was blocked earlier')" completed
eq "verdict empty text" "$(verdict '')" -
eq "verdict last text wins" "$(verdict 'verified' 'rejected')" rejected
eq "verdict both words" "$(verdict 'blocked, then verified')" blocked
f=$tmp/hb.jsonl; msg "$f" 2026-01-01T00:00:01Z 1 "working on it" h1
jq -nc '{type:"assistant",timestamp:"2026-01-01T00:00:02Z",message:{id:"h2",model:"claude-sonnet-4",usage:{output_tokens:1},
  content:[{type:"tool_use",name:"SubagentHandback",input:{message:"task: T1\nstatus: completed"}}]}}' >> "$f"
eq "verdict handback only" "$(jq -cs -L "$repo/lib" 'include "pricing"; run_summary(false) | .verdict' "$f" | tr -d '"')" completed

# --- log-subagent.sh still writes its line under a fake HOME ---
printf '{"cwd":"%s","agent_type":"implementer","agent_transcript_path":"%s"}' "$P" "$HOOKSUB" | HOME=$H bash "$repo/hooks/log-subagent.sh"
out=$(cat "$H/.claude/logs/agents.log"); ok "log-subagent line" 'T1 a2: x'

# --- edge cases: no git repo / commits without trailers -> "-", exit 0, single version -> no verdict ---
newproj nogit none; session sA A1 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000; rep
ok "no git" '| A1 | 1 | $4 | 0 | 0 | - | - | - |'; ok "no git verdict" 'no verdict'
newproj notrailer; session sA A1 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000
cm 2026-01-01T00:10:00Z 5 "plain commit"; rep
ok "no trailers" '| A1 | 1 | $4 | 0 | 0 | - | - | - |'

# --- N<3 ---
newproj small
session sA A1 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000; session sB B1 2026-01-02T00:00:00Z 2026-01-02T01:00:00Z 400000
tc 2026-01-01T00:10:00Z 0 T1 sA 1; tc 2026-01-02T00:10:00Z 10 T1 sB 1; rep
ok "L=0 row" '| A1 | 1 | $4 | 1 | 0 | $4 | - | 100% |'; ok "N<3" 'A1 → B1: inconclusive (N<3)'

# --- verdict boundaries: scenario <name> nA linesA tokA nB linesB tokB retriesB want ---
scenario() {
  newproj "$1"
  session sA A1 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z "$4"; session sB B1 2026-01-02T00:00:00Z 2026-01-02T01:00:00Z "$7"
  for ((i=0; i<$2; i++)); do tc 2026-01-01T00:10:00Z "$3" "T$i" sA 1; done
  for ((i=0; i<$5; i++)); do tc 2026-01-02T00:10:00Z "$6" "T$i" sB "$(( i < $8 ? 2 : 1 ))"; done
  rep; ok "$1" "A1 → B1: $9"
}
scenario exact-boundary 20 10 1000000 20 10 900000 1 better                # Cn = 0.9x exactly, FPA = -0.05 exactly
scenario fpa-drop       20 10 1000000 20 10 900000 2 worse                 # FPA -0.10
scenario cost-no-gain   20 10 1000000 20 10 950000 0 "no clear change"
scenario zero-lines      3  0 1000000  3  0 1000000 0 "inconclusive (L=0)"

# --- E branch: B would be "better" but one B commit is reverted -> worse; empty `Fixes:` in A must not count ---
newproj revert
session sA A1 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 1000000; session sB B1 2026-01-02T00:00:00Z 2026-01-02T01:00:00Z 900000
cm 2026-01-01T00:10:00Z 10 "$(printf 'feat: x\n\nTask: T0\nSession: sA\nAttempts: 1\nFixes: ')"
for ((i=1; i<20; i++)); do tc 2026-01-01T00:10:00Z 10 "T$i" sA 1; done
for ((i=0; i<20; i++)); do tc 2026-01-02T00:10:00Z 10 "T$i" sB 1; done
cm 2026-01-02T00:20:00Z 10 "$(printf 'Revert T19\n\nThis reverts commit %s.' "$(git -C "$P" rev-parse HEAD)")"
rep; ok "E worse" 'A1 → B1: worse'; ok "empty Fixes ignored" '| A1 | 1 | $10 | 20 | 200 | $0.5 | $5 | 100% | 0% | $0.5 | 0% |'

[ $fail = 0 ] && echo "PASS: $n assertions" || { echo "FAILED"; exit 1; }
