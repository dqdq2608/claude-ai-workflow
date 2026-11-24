#!/usr/bin/env bash
# Fixture test for bin/dashboard.sh. Never touches the real ~/.claude (HOME=temp) or the real lib/prices.json.
# Usage: ./tests/dashboard.sh
set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
wf=$tmp/wf; mkdir -p "$wf"; cp -r "$repo/bin" "$repo/hooks" "$repo/lib" "$wf/"
git -C "$wf" init -q -b main; git -C "$wf" add -A; GIT_AUTHOR_DATE=2026-06-01T00:00:00Z GIT_COMMITTER_DATE=2026-06-01T00:00:00Z git -C "$wf" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m wf
# sonnet: input 4 -> cw5m 5 (1.25x), cw1h 8 (2x), cache_read 0.4 (0.1x), output 20 (5x); older row = price history.
cat > "$wf/lib/prices.json" <<'J'
[
{"model":"claude-sonnet-5-5","since":"2026-01-01","input":4,"cw5m":5,"cw1h":8,"cache_read":0.4,"output":20},
{"model":"claude-sonnet-5-5","since":"2025-12-01","input":3,"cw5m":3.75,"cw1h":6,"cache_read":0.3,"output":15}
]
J
fail=0; n=0
ok() { n=$((n+1)); grep -qF -- "$2" "$html" || { echo "FAIL: $1 — missing: $2"; fail=1; }; }
no() { n=$((n+1)); ! grep -qF -- "$2" "$html" || { echo "FAIL: $1 — unexpected: $2"; fail=1; }; }
eq() { n=$((n+1)); [ "$2" = "$3" ] || { echo "FAIL: $1 — got '$2', want '$3'"; fail=1; }; }

H=$tmp/home; L=$H/.claude/logs; mkdir -p "$L/exec" "$L/bench/x"
BAD='<script>alert(1)</script> & " '"'"
msg() { # file ts in out id [model]
  jq -nc --arg ts "$2" --argjson i "$3" --argjson o "$4" --arg id "$5" --arg mo "${6:-claude-sonnet-5-5}" '{type:"assistant",timestamp:$ts,message:{id:$id,model:$mo,
    usage:{input_tokens:$i,output_tokens:$o},content:[]}}' >> "$1"
}
proj() { # dir -> sets P, B (transcript dir)
  P=$1; mkdir -p "$P"; B=$H/.claude/projects/$(printf '%s' "$(cd "$P" && pwd -P)" | sed 's|[^A-Za-z0-9]|-|g'); mkdir -p "$B"
  printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$P" >> "$L/workflow-version.log"
}
sess() { # id start end out   (main, $20/1M output)
  msg "$B/$1.jsonl" "$2" 0 "$4" "$1-a"; msg "$B/$1.jsonl" "$3" 0 0 "$1-b"
}
sub() { # session desc ts in out [model]
  mkdir -p "$B/$1/subagents"; f=$B/$1/subagents/agent-$RANDOM.jsonl; msg "$f" "$3" "$4" "$5" "$1-s$RANDOM" "${6:-claude-sonnet-5-5}"
  jq -nc --arg d "$2" '{agentType:"implementer",description:$d}' > "${f%.jsonl}.meta.json"
}
cm() { git -C "$P" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m "$(printf 'feat: x\n\nTask: %s\nSession: %s\nAttempts: %s' "$2" "$3" "$4")" --date="$1"; }

# Project A: git, 2 sessions, task commits, report link, In Progress plan, unknown-price run.
proj "$tmp/proj_a"; git -C "$P" init -q -b main
sess sA 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000
sub sA "T1 OLDMARK $BAD" 2026-01-01T00:10:00Z 100000 100000
sess sB 2026-01-05T00:00:00Z 2026-01-05T01:00:00Z 200000
sub sB "T2 late" 2026-01-05T00:10:00Z 0 1000
sub sB "T3 mystery" 2026-01-05T00:20:00Z 10 10 claude-zzz
cm 2026-01-01T00:20:00Z T1 sA 1; cm 2026-01-01T00:30:00Z T2 sA 2
mkdir -p "$P/docs/plans"; : > "$P/docs/cost-report-2026-01-01.md"
printf '**Status:** In Progress\n' > "$P/docs/plans/plan-<b>x & \" '.md"
# Project with a quote in its path, and one without transcripts. Bench cwd and missing cwd must not get sections.
proj "$tmp/q\"uote"; sess sQ 2026-01-02T00:00:00Z 2026-01-02T01:00:00Z 50000
mkdir -p "$tmp/empty_proj"; printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$tmp/empty_proj" >> "$L/workflow-version.log"
mkdir -p "$L/bench/x"; printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$L/bench/x" >> "$L/workflow-version.log"
printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$tmp/gone_dir" >> "$L/workflow-version.log"
printf '%s\n' "$BAD" > "$L/exec/e1.err"; : > "$L/exec/e2.err"
printf '2026-01-01T00:00:00Z\twfA\tt1\t1\t1.5\t3\t60\t1\t1\t1\n' > "$L/bench.tsv"
printf 'a b proj_a x in=1 out=1 $99999 5s T1\n' > "$L/agents.log"
printf '{"type":"system","subtype":"init","cwd":"/STATICLOGMARK"}\n' > "$L/exec/s1.jsonl"; echo STATICLOGMARK >> "$L/agents.log"
html=$tmp/out.html
dash() { (cd "$tmp" && HOME=$H DASH_NOW=2026-02-01T00:00:00Z bash "$wf/bin/dashboard.sh" "$@"); }
dash > "$html" || { echo "FAIL: exit code"; fail=1; }

eq sections "$(grep -o '<section data-project=' "$html" | wc -l)" 3
no bench-cwd "$L/bench/x"; no missing-cwd gone_dir
ok select '<option value="">All</option>'; ok select-A "<option value=\"$tmp/proj_a\">"
no raw-quote 'q"uote'; ok esc-attr "data-project=\"$tmp/q&quot;uote\""
for p in "<h3>Cost</h3>" "<h3>Convergence</h3>" "<h3>Outcomes" "<h3>Tasks</h3>" "<h3>Health</h3>" "<h3>Prices"; do ok panel "$p"; done
no old-title 'P1 Cost'
ok health-none '<li>(no transcript)</li>'; ok health-plan "In Progress: plan-&lt;b&gt;x &amp; &quot; &#39;.md"
ok health-err "err e1.err: &lt;script&gt;alert(1)&lt;/script&gt; &amp; &quot; &#39;"; no empty-err 'e2.err'
ok health-unknown 'unknown price: implementer T3 mystery claude-zzz'
ok p6-cw5m '$5 (1.25×)'; ok p6-cw1h '$8 (2×)'; ok p6-cr '$0.4 (0.1×)'; ok p6-out '$20 (5×)'; ok p6-since '<td>2026-01-01</td>'
ok p6-hist '2025-12-01: $3/3.75/6/0.3/15'
# A: main 8+4, subs 2.4+0.02+(zzz null=0) -> $14.42 / tokens 600000+200000+1000+20 ... computed below from the same numbers
ok eff-A "$(jq -n '(8+4+2.4+0.02) / (400000+200000+200000+1000) * 1e6 | . * 10000 | round / 10000 | "$\(.)"' -r)"
ok fpa 'FPA): 50% of 2'; ok bench '<td>wfA</td>'
no esc-raw '<script>alert(1)</script>'; ok esc-desc '&lt;script&gt;alert(1)&lt;/script&gt; &amp; &quot; &#39;'
eq scripts "$(grep -o '<script' "$html" | wc -l)" 1
n=$((n+1)); ! grep -qE '(href|src)=.?http' "$html" || { echo "FAIL: external ref"; fail=1; }
ok preview 'Xem trước báo cáo'; ok pdf 'window.print()'; ok print-css '@media print'
# Navigation, KPIs, design (UI1-UI6).
eq nav-links "$(grep -oE 'href="#(overview|cost|convergence|outcomes|tasks|health|prices|logs)"' "$html" | wc -l)" 8; ok nav '<nav'
eq panel-views "$(grep -o 'class=panel data-view=' "$html" | wc -l)" "$(grep -o 'class=panel' "$html" | wc -l)"
ok view-css 'body[data-view='; ok view-body '<body data-view=overview>'; ok hash-js 'onhashchange'; ok aria 'aria-current'
ok enc 'encodeURIComponent'; ok dec 'decodeURIComponent'
# Totals over the fixture: $ = A (8+4+2.4+0.02) + quote project (50000 out x $20/1M = 1); runs 5+1; sessions 2+1; unknown-price runs 1 (T3 mystery).
ok kpi-total "Total $(jq -n '(8+4+2.4+0.02+1) | . * 10000 | round / 10000 | "$\(.)"' -r)<"
ok kpi-runs '<b>6</b><small>runs</small>'; ok kpi-sessions '<b>3</b><small>sessions</small>'; ok kpi-unknown '<b>1</b><small>unknown-price runs</small>'
ok sel-tag '<select id=sel>'
o_nav=$(grep -bo '<nav' "$html" | head -1 | cut -d: -f1); o_sel=$(grep -bo 'id=sel' "$html" | head -1 | cut -d: -f1); o_lb=$(grep -bo 'id=lb' "$html" | head -1 | cut -d: -f1)
n=$((n+1)); [ "$o_nav" -lt "$o_sel" ] && [ "$o_sel" -lt "$o_lb" ] || { echo "FAIL: order nav<sel<lb: $o_nav $o_sel $o_lb"; fail=1; }
for t in '#0F172A' '#22C55E' '#EF4444' 'IBM Plex Sans' 'JetBrains Mono' 'prefers-color-scheme:light' 'prefers-reduced-motion' 'transition' 'tabular-nums' 'class=bar' ':focus-visible' 'cursor:pointer' '@media(max-width:768px)' 'overflow-x:auto'; do ok design "$t"; done
no web-font 'fonts.googleapis'
eq print-panels "$(grep -o '\.panel{display:block!important}' "$html" | wc -l)" 2
ok link 'docs/cost-report-2026-01-01.md">'
no ac9 99999
no static-log STATICLOGMARK; ok logs-hint 'Logs: chạy `bin/dashboard.sh --serve` để xem'; ok logs-css 'body[data-view=logs] .panel:not([data-view=logs])'; ok logs-print '.panel[data-view=logs]{display:none!important}'
ok since-base OLDMARK
dash --since 2026-01-03 > "$html"; no since OLDMARK; ok since-keeps 'T2 late'
d1=$(dash); d2=$(dash); eq deterministic "$d1" "$d2"
dash "$tmp/empty_proj" > "$html" || { echo "FAIL: empty exit"; fail=1; }
ok empty '<li>(no transcript)</li>'; eq empty-sections "$(grep -o '<section data-project=' "$html" | wc -l)" 1
[ "$fail" = 0 ] && echo "dashboard: $n checks passed" || exit 1
