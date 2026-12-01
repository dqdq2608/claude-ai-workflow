#!/usr/bin/env bash
# Fixture test for bin/cost-report.sh outcomes + attempt/verdict columns. Never touches the real ~/.claude (HOME=temp).
# Usage: bash tests/cost-report.sh
set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1   # fixture git never reads the real ~/.gitconfig
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
# Never reads the real lib/prices.json: run a copy of the workflow (bin, hooks, lib) with a fixture price table.
wf=$tmp/wf; mkdir -p "$wf"; cp -r "$repo/bin" "$repo/hooks" "$repo/lib" "$wf/"
# cost-report.sh reads the workflow repo history: give the copy one fixed-date commit.
git -C "$wf" init -q -b main; git -C "$wf" add -A; GIT_AUTHOR_DATE=2026-06-01T00:00:00Z GIT_COMMITTER_DATE=2026-06-01T00:00:00Z git -C "$wf" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m wf
# Rows deliberately out of order. claude-tp: two versions (D2 = 2026-03-10); claude-cw: cw5m/cw1h are not 1.25x/2x input.
cat > "$wf/lib/prices.json" <<'J'
[
{"model":"family:sonnet","since":"2026-01-01","input":2,"cw5m":2.50,"cw1h":4,"cache_read":0.10,"output":10},
{"model":"claude-tp","since":"2026-03-10","input":2,"cw5m":7,"cw1h":9,"cache_read":1,"output":20},
{"model":"claude-sonnet-5-5","since":"2026-01-01","input":2,"cw5m":2.50,"cw1h":4,"cache_read":0.10,"output":10},
{"model":"claude-tp","since":"2026-02-01","input":1,"cw5m":3,"cw1h":5,"cache_read":0.5,"output":10},
{"model":"claude-cw","since":"2026-01-01","input":4,"cw5m":6,"cw1h":11,"cache_read":0.4,"output":8}
]
J
# Golden reports (T4 diffs them): regenerate with `GOLDEN=1 ./tests/cost-report.sh`; project path and time normalized.
norm() { sed "s|$P|/proj|g; s|^Generated [^ ]*|Generated T|" <<<"$out"; }
golden() { # GOLDEN=1 regenerates tests/golden/cost-report-<name>.md, else diff against it
  if [ -n "${GOLDEN:-}" ]; then mkdir -p "$repo/tests/golden"; norm > "$repo/tests/golden/cost-report-$1.md"
  else n=$((n+1)); diff <(norm) "$repo/tests/golden/cost-report-$1.md" >/dev/null || { echo "FAIL: golden $1 differs"; fail=1; }; fi; }
fail=0; n=0
ok() { n=$((n+1)); if ! grep -qF -- "$2" <<<"$out"; then echo "FAIL: $1 — missing: $2"; fail=1; fi; }
eq() { n=$((n+1)); if [ "$2" != "$3" ]; then echo "FAIL: $1 — got '$2', want '$3'"; fail=1; fi; }

# --- fixture builders (globals: H=fake HOME, P=project dir, B=transcript dir, k=file counter) ---
newproj() { # name [git]
  H=$tmp/$1/home; P=$tmp/$1/my_proj; mkdir -p "$H" "$P"   # underscore: regression for the path encoding
  [ "${2:-git}" = git ] && git -C "$P" init -q -b main
  B=$H/.claude/projects/$(printf '%s' "$(cd "$P" && pwd -P)" | sed 's|[^A-Za-z0-9]|-|g'); mkdir -p "$B"; k=0
}
msg() { # file ts out_tokens text id [model]
  jq -nc --arg ts "$2" --argjson o "$3" --arg tx "$4" --arg id "$5" --arg mo "${6:-claude-sonnet-5-5}" '{type:"assistant",timestamp:$ts,message:{id:$id,model:$mo,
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
rep() { out=$(HOME=$H bash "$wf/bin/cost-report.sh" "$P") || { echo "FAIL: exit code"; fail=1; out=""; }; }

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
golden s1

# --- --since/--until: one milestone = sessions starting in [since, until) + task commits in that range ---
no() { n=$((n+1)); if grep -qF -- "$2" <<<"$out"; then echo "FAIL: $1 — unexpected: $2"; fail=1; fi; }
out=$(HOME=$H bash "$wf/bin/cost-report.sh" "$P" --since 2026-01-02T00:00:00Z)
ok "since: sessions" 'Sessions: 1 '; ok "since: B1 row" '| B1 | 1 | $3 | 4 | 200 | $0.75 | $1.5 | 100% | 0% | $0.5 | 0% | 450s |'; no "since: no A1" '| A1 |'
golden since
out=$(HOME=$H bash "$wf/bin/cost-report.sh" --until 2026-01-02T00:00:00Z "$P")
ok "until: sessions" 'Sessions: 1 '; ok "until: A1 row" '| A1 | 1 | $6 | 4 | 200 | $1.5 | $3 | 75% | 16.67% | $1 | 25% | 900s |'; no "until: no B1" '| B1 |'; ok "until: range footer" '_Range: since - · until 2026-01-02T00:00:00Z_'
out=$(HOME=$H bash "$wf/bin/cost-report.sh" "$P" --since nonsense 2>&1) && { echo "FAIL: bad time accepted"; fail=1; }; n=$((n+1))
# a session starting before --since is counted with only its after-since messages (100k tokens before, 200k after -> $2)
newproj mid; msg "$B/sM.jsonl" 2026-01-01T23:00:00Z 100000 "" m1 claude-sonnet-4; msg "$B/sM.jsonl" 2026-01-02T01:00:00.500Z 200000 "" m2 claude-sonnet-4
out=$(HOME=$H bash "$wf/bin/cost-report.sh" "$P" --since 2026-01-02T00:00:00Z); ok "since: mid-session tail" '| 1 | claude-sonnet-4 | 1 | 0 | 0 | 0 | 200k |'; ok "since: mid-session cost" '$2 |'; no "since: pre-since msg dropped" '300k'

# <synthetic> message (client-side notice) costs $0 and no longer nulls the run's usd
f=$tmp/syn.jsonl; msg "$f" 2026-01-01T00:00:01Z 1000000 "" y1; msg "$f" 2026-01-01T00:00:02Z 5 "" y2; sed -i '2s/claude-sonnet-5-5/<synthetic>/' "$f"
eq "synthetic cost" "$(jq -cs -L "$wf/lib" 'include "pricing"; run_summary(false) | .usd' "$f")" 10

# --- AC5 jq unit: last assistant text, first verdict word by position ---
verdict() { # texts... (one assistant message each) -> verdict of the run
  local f=$tmp/v.jsonl i=0; : > "$f"; for t in "$@"; do i=$((i+1)); msg "$f" "2026-01-01T00:00:0${i}Z" 1 "$t" "v$i"; done
  jq -cs -L "$wf/lib" 'include "pricing"; run_summary(false) | .verdict' "$f" | tr -d '"'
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
jq -nc '{type:"assistant",timestamp:"2026-01-01T00:00:02Z",message:{id:"h2",model:"claude-sonnet-5-5",usage:{output_tokens:1},
  content:[{type:"tool_use",name:"SubagentHandback",input:{message:"task: T1\nstatus: completed"}}]}}' >> "$f"
eq "verdict handback only" "$(jq -cs -L "$wf/lib" 'include "pricing"; run_summary(false) | .verdict' "$f" | tr -d '"')" completed

# --- log-subagent.sh still writes its line under a fake HOME ---
printf '{"cwd":"%s","agent_type":"implementer","agent_transcript_path":"%s"}' "$P" "$HOOKSUB" | HOME=$H bash "$wf/hooks/log-subagent.sh"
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
golden verdict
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


# --- time-versioned prices (AC2/AC3): price_at on the fixture table; .output tells the row ---
pa() { jq -nc -L "$wf/lib" --arg m "$1" --argjson t "${2:-null}" 'include "pricing"; price_at($m; $t) | if . == null then null else .output end'; }
eq "before D2 -> first row" "$(pa claude-tp '"2026-03-09T23:59:59Z"')" 10
eq "exactly D2 -> second row" "$(pa claude-tp '"2026-03-10T00:00:00Z"')" 20
eq "after D2" "$(pa claude-tp '"2026-07-01T00:00:00Z"')" 20
eq "fractional seconds" "$(pa claude-tp '"2026-03-09T23:59:59.999Z"')" 10
eq "before first row -> earliest" "$(pa claude-tp '"2025-01-01T00:00:00Z"')" 10
eq "ts null -> newest" "$(pa claude-tp)" 20
eq "dated id = undated" "$(pa claude-tp-20260101 '"2026-03-10T00:00:00Z"')" 20
eq "unlisted sonnet -> family row" "$(pa claude-sonnet-4 '"2026-03-10T00:00:00Z"')" 10
eq "unknown model -> null" "$(pa claude-foo '"2026-03-10T00:00:00Z"')" null
eq "synthetic -> 0" "$(pa '<synthetic>')" 0
# exact 5m/1h cache-write prices (row has cw5m != 1.25x input, cw1h != 2x input): 1M 5m x $6 + 1M 1h x $11 = $17
f=$tmp/cw.jsonl
jq -nc '{type:"assistant",timestamp:"2026-05-01T00:00:00Z",message:{id:"c1",model:"claude-cw",usage:{cache_creation:{ephemeral_5m_input_tokens:1000000,ephemeral_1h_input_tokens:1000000}},content:[]}}' > "$f"
eq "cw5m/cw1h exact" "$(jq -cs -L "$wf/lib" 'include "pricing"; run_summary(false) | .usd' "$f")" 17
# run_summary prices each message at its own timestamp: 1M output tokens before D2 ($10) + after ($20)
f=$tmp/tp.jsonl; msg "$f" 2026-03-09T00:00:00Z 1000000 "" t1 claude-tp; msg "$f" 2026-03-10T00:00:00Z 1000000 "" t2 claude-tp
eq "run_summary per-message ts" "$(jq -cs -L "$wf/lib" 'include "pricing"; run_summary(false) | [.usd, .usd_out]' "$f")" "[30,30]"
# tasks.tsv $ = newest row, whatever the run date: 1M out tokens of claude-tp -> $20
newproj ts; tc 2026-01-01T00:00:00Z 1 T1 s1 1; mkdir -p "$H/.claude/logs"
printf '2026-01-01 00:00:00  my_proj  implementer  claude-tp  in=0  cw=0  cr=0  out=1000000  $1  1s  T1 x\n' > "$H/.claude/logs/agents.log"
out=$(HOME=$H bash "$wf/bin/task-stats.sh" "$P"); ok "tasks.tsv uses newest price" '$20 | $20 | $20'
newproj unk; msg "$B/sU.jsonl" 2026-01-01T00:00:00Z 10 "" u1 claude-foo; rep; ok "unknown price shown" "unknown model price"
# --- --json (AC7): same data as markdown ---
cr() { HOME=$H bash "$wf/bin/cost-report.sh" "$@"; }
newproj js; session sA A1 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000; J=$(cr "$P" --json)
jq -e . >/dev/null <<<"$J" || { echo "FAIL: json invalid"; fail=1; }; n=$((n+1))
eq "json keys" "$(jq -c 'keys' <<<"$J")" '["outcomes","project","runs","sessions","task_commits","unknown_price_runs","verdict"]'
eq "json total = md total" "$(jq -r '[.runs[].usd // 0] | add' <<<"$J")" "$(cr "$P" | sed -n 's/^\*\*Total: \$\([0-9.]*\)\*\*.*/\1/p')"
eq "json unknown 0" "$(jq .unknown_price_runs <<<"$J")" 0
# token totals: 5m/1h cache writes (legacy cache_creation_input_tokens counts as 5m when the split is absent), thinking, tool uses, id
jq -nc '{type:"assistant",timestamp:"2026-01-01T00:00:05Z",message:{id:"tk1",model:"claude-sonnet-5-5",usage:{output_tokens:50,output_tokens_details:{thinking_tokens:30},
  cache_creation_input_tokens:999,cache_creation:{ephemeral_5m_input_tokens:100,ephemeral_1h_input_tokens:200}},content:[{type:"tool_use",name:"Read",id:"x",input:{}}]}},
  {type:"assistant",timestamp:"2026-01-01T00:00:06Z",message:{id:"tk2",model:"claude-sonnet-5-5",usage:{output_tokens:5,cache_creation_input_tokens:7},
  content:[{type:"tool_use",name:"Bash",id:"y",input:{}},{type:"tool_use",name:"Grep",id:"z",input:{}}]}}' >> "$B/sA.jsonl"
eq "json token totals" "$(cr "$P" --json | jq -c '.runs[] | select(.session == "sA") | [.cw5m, .cw1h, .think, .tools, .id]')" '[107,200,30,3,"sA"]'
eq "json --since" "$(cr "$P" --json --since 2026-01-02T00:00:00Z | jq '.runs | length')" 0
# --- DASH_CACHE: same output as without, cold and warm ---
nogen() { sed 's/^Generated .*//'; }
base=$(cr "$P" | nogen); C=$tmp/cache
eq "cache cold = plain" "$(DASH_CACHE=$C cr "$P" | nogen)" "$base"; eq "cache warm = plain" "$(DASH_CACHE=$C cr "$P" | nogen)" "$base"
eq "cache stats" "$(tr '\n' ' ' < "$C/stats")" "hits 0 misses 1 hits 1 misses 0 "
newproj unk2; msg "$B/sU.jsonl" 2026-01-01T00:00:00Z 10 "" u1 claude-foo
eq "json unknown>0" "$(cr "$P" --json | jq '.unknown_price_runs > 0')" true
# --- --since overlap warning (stderr only): earlier milestone report ending after --since ---
wr() { out=$(HOME=$H bash "$wf/bin/cost-report.sh" "$P" "$@" 2>"$tmp/err") || { echo "FAIL: exit code"; fail=1; }; err=$(cat "$tmp/err"); }
newproj ov; session sA A1 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000; D=$(cd "$P" && pwd -P)/docs
wr --since 2026-01-01T00:00:00Z; eq "overlap: no docs dir" "$err" ""
mkdir -p "$D"; printf 'x\nGenerated 2026-01-02T00:00:00Z · Sessions: 1\n' > "$D/a-cost-report-1.md"
printf 'Generated 2026-02-01T00:00:00Z · x\n' > "$D/project-cost-report-1.md"   # ignored
printf 'Generated 2026-03-01T00:00:00Z · x\n\n_Range: since 2026-01-01T00:00:00Z · until 2026-01-05T00:00:00Z_\n' > "$D/b-cost-report-1.md"
printf 'Generated 2026-01-08T00:00:00Z · x\n\n_Range: since 2026-01-01T00:00:00Z · until -_\n' > "$D/c-cost-report-1.md"
printf '_Range: since 2026-01-01T00:00:00Z · until 2026-12-31T00:00:00Z_\n' > "$D/d-cost-report-1.md"   # no Generated -> skipped
: > "$D/e-cost-report-1.md"   # empty stdout target -> skipped
wr --since 2026-01-07T00:00:00Z; eq "overlap: until - falls back to Generated" "$err" "cost-report: warning: --since 2026-01-07T00:00:00Z overlaps $D/c-cost-report-1.md (ends 2026-01-08T00:00:00Z)"
no "overlap: stdout clean" 'warning'
wr --since 2026-01-08T06:00:00+07:00; eq "overlap: non-UTC since normalized" "$err" "cost-report: warning: --since 2026-01-07T23:00:00Z overlaps $D/c-cost-report-1.md (ends 2026-01-08T00:00:00Z)"
wr --since 2026-01-08T00:00:00Z; eq "overlap: since == end silent" "$err" ""
wr --since 2026-01-09T00:00:00Z; eq "overlap: since > end silent" "$err" ""
wr --since 2026-01-06T00:00:00Z; eq "overlap: _Range until preferred over Generated" "$err" "cost-report: warning: --since 2026-01-06T00:00:00Z overlaps $D/c-cost-report-1.md (ends 2026-01-08T00:00:00Z)"
wr --since 2026-01-04T00:00:00Z; eq "overlap: _Range until used" "$(head -1 <<<"$err")" "cost-report: warning: --since 2026-01-04T00:00:00Z overlaps $D/b-cost-report-1.md (ends 2026-01-05T00:00:00Z)"
wr --since 2026-01-01T12:00:00Z; eq "overlap: Generated end, project-* ignored" "$(grep -c . <<<"$err")" 3   # a, b, c only
wr; eq "overlap: no --since silent" "$err" ""
[ $fail = 0 ] && echo "PASS: $n assertions" || { echo "FAILED"; exit 1; }
