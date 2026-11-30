#!/usr/bin/env bash
# Fixture test for bin/dashboard.sh (static office page). Never touches the real ~/.claude (HOME=temp) or the real lib/prices.json.
# Usage: ./tests/dashboard.sh
set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
wf=$tmp/wf; mkdir -p "$wf"; cp -r "$repo/bin" "$repo/hooks" "$repo/lib" "$wf/"
git -C "$wf" init -q -b main; git -C "$wf" add -A; GIT_AUTHOR_DATE=2026-06-01T00:00:00Z GIT_COMMITTER_DATE=2026-06-01T00:00:00Z git -C "$wf" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m wf
# sonnet: input 4, cw5m 5, cw1h 8, cache_read 0.4, output 20 ($ per 1M); older row = price history.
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
od() { sed -n 's|.*<script type=application/json id=od>\([^<]*\)</script>.*|\1|p' "$1"; }   # the data block holds no "<"
q() { jq -r "$1" "$J"; }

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
c=0
sub() { # session desc ts in out [model]  -> f = transcript path
  c=$((c+1)); mkdir -p "$B/$1/subagents"; f=$B/$1/subagents/agent-a$c.jsonl; msg "$f" "$3" "$4" "$5" "$1-s$c" "${6:-claude-sonnet-5-5}"
  jq -nc --arg d "$2" '{agentType:"implementer",description:$d}' > "${f%.jsonl}.meta.json"
}
idof() { basename "$1" .jsonl; }

# Project A: 2 sessions; same-desc runs (id join); hostile descriptions; a finished run with report text (never in the static file).
proj "$tmp/proj_a"
sess sA 2026-01-01T00:00:00Z 2026-01-01T01:00:00Z 400000
sub sA "T1 OLDMARK $BAD" 2026-01-01T00:10:00Z 100000 100000
sess sB 2026-01-05T00:00:00Z 2026-01-05T01:00:00Z 200000
sub sB "T2 late" 2026-01-05T00:10:00Z 0 1000
sub sB "T3 mystery" 2026-01-05T00:20:00Z 10 10 claude-zzz
sub sB DUPDESC 2026-01-05T00:21:00Z 0 111; d1=$(idof "$f")
sub sB DUPDESC 2026-01-05T00:22:00Z 0 222; d2=$(idof "$f")
sub sB '</script><img onerror=x>' 2026-01-05T00:23:00Z 0 1
sub sB '<!--<script' 2026-01-05T00:24:00Z 0 1
sub sB 'SECDESC sk-ant-api03-Zq9xVb7Lk2Mn4Pw8Rt6Ys' 2026-01-05T00:24:30Z 0 1
sub sB FINDESC 2026-01-05T00:25:00Z 0 1
jq -nc '{type:"assistant",timestamp:"2026-01-05T00:26:00Z",message:{id:"fin1",model:"claude-sonnet-5-5",stop_reason:"end_turn",usage:{input_tokens:0,output_tokens:1},
  content:[{type:"text",text:"EVTEXTMARK status: completed"}]}}' >> "$f"
# Project with a quote in its path, and one without transcripts. Bench cwd and missing cwd must not get floors.
proj "$tmp/q\"uote"; sess sQ 2026-01-02T00:00:00Z 2026-01-02T01:00:00Z 50000
mkdir -p "$tmp/empty_proj"; printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$tmp/empty_proj" >> "$L/workflow-version.log"
mkdir -p "$L/bench/x"; printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$L/bench/x" >> "$L/workflow-version.log"
printf 'x\ty\tz\t%s\th\tmain\tclean\n' "$tmp/gone_dir" >> "$L/workflow-version.log"
printf 'a b proj_a x in=1 out=1 $99999 5s T1\n' > "$L/agents.log"
printf '{"type":"system","subtype":"init","cwd":"/STATICLOGMARK"}\n' > "$L/exec/sA.jsonl"; echo STATICLOGMARK >> "$L/agents.log"
html=$tmp/out.html; J=$tmp/od.json
dash() { (cd "$tmp" && HOME=$H DASH_NOW=2026-02-01T00:00:00Z bash "$wf/bin/dashboard.sh" "$@"); }
dash > "$html" || { echo "FAIL: exit code"; fail=1; }
od "$html" > "$J"

# Old views are gone (O0).
for t in '<nav' 'data-view=' '<select id=sel>' 'Total $' 'window.print' 'Xem trước' '<table'; do no removed "$t"; done
# Layout: list, stage, panel outside #lb; #lb holds only the data block.
for t in 'id=list' 'id=floors' 'id=groups' 'id=stage' 'id=panel' 'aria-live=polite'; do ok layout "$t"; done
n=$((n+1)); grep -qE '<div id=lb><script type=application/json id=od>[^<]*</script></div>' "$html" || { echo "FAIL: #lb holds only #od"; fail=1; }
o_lb=$(grep -bo 'id=lb' "$html" | cut -d: -f1)
for t in id=list id=stage id=panel; do o=$(grep -bo "$t" "$html" | head -1 | cut -d: -f1); n=$((n+1)); [ "$o" -lt "$o_lb" ] || { echo "FAIL: $t inside/after #lb"; fail=1; }; done
eq od-parses "$(q type)" object; eq static-live "$(q .live)" false
eq scripts "$(grep -o '<script' "$html" | wc -l)" 2
# Floors: one per project, bench and missing cwds skipped.
eq floors "$(q '.floors | length')" 3; no bench-cwd "$L/bench/x"; no missing-cwd gone_dir
eq floor-quote "$(q '[.floors[].project | select(endswith("q\"uote"))] | length')" 1; no raw-quote 'q"uote'
# Escaping: descriptions raw in the data, never raw in the page.
no raw-desc1 '</script><img'; no raw-desc2 '<img onerror'; no raw-desc3 '<!--<script'; no raw-desc4 '<script>alert(1)'
eq desc-data "$(q '[.floors[].people[].desc | select(. == "</script><img onerror=x>" or . == "<!--<script")] | length')" 2
# Short fields are redacted too: a token in a description never reaches the shareable page.
no desc-secret 'Zq9xVb7Lk2Mn4Pw8Rt6Ys'; eq desc-masked "$(q '[.floors[].people[].desc | select(. == "SECDESC ***")] | length')" 1
# Static privacy: no event text, no report text, no exec log, hint instead.
no static-log STATICLOGMARK; no static-ev EVTEXTMARK; ok hint 'chạy bin/dashboard.sh --serve để xem log'
eq static-no-ev "$(q '[.floors[].people[].ev[]] | length')" 0; eq static-no-fin "$(q '[.floors[].people[].fin | select(. != null)] | length')" 0
eq finished "$(q '.floors[].people[] | select(.desc == "FINDESC") | [.st, .r.verdict] | @json')" '["done","completed"]'
# Rooms data: managers per session (★ Chat), employees with type.
eq managers-a "$(jq -r --arg p "$tmp/proj_a" '[.floors[] | select(.project == $p) | .people[] | select(.mgr) | .sess] | sort | @json' "$J")" '["sA","sB"]'
eq mgr-kind "$(q '[.floors[].people[] | select(.mgr) | [.sess, .kind]] | sort | @json')" '[["sA","execute"],["sB","chat"],["sQ","chat"]]'   # exec/sA.jsonl -> Execute
# Tokens and $ from run records joined by transcript id: same desc, own totals; manager = main run of its session.
eq id-join "$(q '[.floors[].people[] | select(.desc == "DUPDESC") | [.id, .r.out]] | sort_by(.[1]) | @json')" "[[\"$d1\",111],[\"$d2\",222]]"
eq mgr-main "$(q '.floors[].people[] | select(.mgr and .sess == "sA") | [.r.out, .r.usd] | @json')" '[400000,8]'
eq emp-usd "$(q '.floors[].people[] | select(.desc | startswith("T1 OLDMARK")) | [.r.in, .r.out, .r.usd] | @json')" '[100000,100000,2.4]'
eq unknown-price "$(q '.floors[].people[] | select(.desc == "T3 mystery") | .r.usd')" null
# JS: DOM only, buttons with aria, Esc handler, office hook; no polling in the static file.
for t in "el('button','row')" "setAttribute('aria-pressed'" "setAttribute('aria-label'" "e.key!=='Escape'" "b.focus()" 'function office()' 'textContent' "'Đã xong ('" 'Quản lý' 'Planning' 'Implement' 'Review' "'⏱ đang chạy '" "'—'" 'Kết quả' 'Phiên kết thúc' 'Cache write 1h'; do ok js "$t"; done
no innerHTML innerHTML; n=$((n+1)); ! grep -qE 'setInterval|fetch\(|id=st>' "$html" || { echo "FAIL: static polling"; fail=1; }
if command -v node >/dev/null; then
  awk '/<\/script><\/div><script>/{p=1;sub(/.*<\/script><\/div><script>/,"")} p{if(sub(/<\/script>.*/,"")){print;exit}print}' "$html" > "$tmp/o.js"
  n=$((n+1)); [ -s "$tmp/o.js" ] && node --check "$tmp/o.js" 2>/dev/null || { echo "FAIL: office JS does not parse"; fail=1; }
fi
# Self-contained, design.
n=$((n+1)); ! grep -qiE 'https?://|(href|src)=' "$html" || { echo "FAIL: external ref"; fail=1; }
for t in '@media(max-width:1200px)' '@media(max-width:720px)' 'prefers-color-scheme:dark' 'prefers-reduced-motion' ':focus-visible' 'tabular-nums'; do ok design "$t"; done
# O9: only 1200 (list|panel share a row under the stage) and 720 (one column) breakpoints.
no bp-860 'max-width:860px'; ok bp-720-stack "@media(max-width:720px){main{grid-template-columns:1fr;"
no ac9 99999
# --since filters run records ($/tokens), not the people.
dash --since 2026-01-03 > "$html"; od "$html" > "$J"
eq since-old "$(q '.floors[].people[] | select(.desc | startswith("T1 OLDMARK")) | .r')" null
eq since-keeps "$(q '.floors[].people[] | select(.desc == "T2 late") | .r.out')" 1000
r1=$(dash); r2=$(dash); eq deterministic "$r1" "$r2"
dash "$tmp/empty_proj" > "$html" || { echo "FAIL: empty exit"; fail=1; }
od "$html" > "$J"; eq empty-floors "$(q '.floors | length')" 1; eq empty-people "$(q '.floors[0].people | length')" 0

# Renderer unit check (live mode): event text through lgt (redacted, capped, "<" escaped), usage once per mid, fin capped at 400.
SEC="tok""en=abc123SECRET"
off=$(jq -nc --arg s "$SEC" '{now: 1000, managers: [], msgs: [{session: "s", at: null, from: "main", to: "agent-x", kind: "task", text: "</script>MSG"}],
  employees: [{project: "/p", session: "s", id: "agent-x", type: "implementer", desc: "d", model: "m", finished: true, mt: 5, fin: ("F" * 600),
    ev: [{t: ("</script><b>E1 " + $s), mid: "m1", u: {in: 1, out: 2}, at: "2026-01-01T00:00:00Z", d: null},
         {t: "E2", mid: "m1", u: {in: 1, out: 2}, at: "2026-01-01T00:00:00Z", d: 1}, {t: "E3", mid: "m2", u: {in: 3, out: 4}, at: null, d: -1}]}]}')
lj() { jq -nr --argjson projects '[[{"dir":"/p","report":null}]]' --argjson prices '[[]]' --argjson logs '[]' --argjson office "[$off]" \
  --arg now x --arg since '' --arg live "$1" -f "$wf/lib/dashboard.jq"; }
lj 1 > "$html"; od "$html" > "$J"
no lj-raw '</script><b>'; eq lj-text "$(q '.floors[0].people[0].ev[0].t')" '</script><b>E1 token=***'; no lj-secret abc123SECRET
eq lj-mid "$(q '[.floors[0].people[0].ev[] | .u != null] | @json')" '[true,false,true]'
eq lj-fin "$(q '.floors[0].people[0].fin | length')" 400; eq lj-msg "$(q '.msgs[0].text')" '</script>MSG'
lj '' > "$html"; od "$html" > "$J"
eq lj-static "$(q '.floors[0].people[0] | [.ev, .fin] | @json')" '[[],null]'
[ "$fail" = 0 ] && echo "dashboard: $n checks passed" || exit 1
