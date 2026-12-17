#!/usr/bin/env bash
# Fixture test for `dashboard.sh --serve` (live server, token/Host checks, cache, cleanup). HOME=temp, loopback only.
# Usage: ./tests/dashboard-serve.sh      Prints SKIP (exit 0) when the sandbox refuses a loopback bind.
set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); pids=()
trap 'for p in ${pids[@]+"${pids[@]}"}; do kill -TERM -- "-$p" 2>/dev/null || true; done; chmod -R u+rwx "$tmp" 2>/dev/null; rm -rf "$tmp"' EXIT
wf=$tmp/wf; mkdir -p "$wf"; cp -r "$repo/bin" "$repo/hooks" "$repo/lib" "$wf/"
git -C "$wf" init -q -b main; git -C "$wf" add -A; GIT_AUTHOR_DATE=2026-06-01T00:00:00Z GIT_COMMITTER_DATE=2026-06-01T00:00:00Z git -C "$wf" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m wf
cat > "$wf/lib/prices.json" <<'J'
[{"model":"claude-sonnet-5-5","since":"2026-01-01","input":4,"cw5m":5,"cw1h":8,"cache_read":0.4,"output":20}]
J
fail=0; n=0
eq() { n=$((n+1)); [ "$2" = "$3" ] || { echo "FAIL: $1 — got '$2', want '$3'"; fail=1; }; }
yes() { n=$((n+1)); if eval "$2"; then :; else echo "FAIL: $1"; fail=1; fi; }
export DASH_NOW=2026-02-01T00:00:00Z

H=$tmp/home; live=$H/.claude/logs/dashboard-live; cache=$H/.claude/logs/dashboard-cache; P=$tmp/proj; mkdir -p "$P"
B=$H/.claude/projects/$(printf '%s' "$(cd "$P" && pwd -P)" | sed 's|[^A-Za-z0-9]|-|g'); mkdir -p "$B/s1/subagents"
msg() { jq -nc --arg ts "$2" --argjson o "$3" --arg id "$4" '{type:"assistant",timestamp:$ts,message:{id:$id,model:"claude-sonnet-5-5",usage:{input_tokens:0,output_tokens:$o},content:[]}}' >> "$1"; }
msg "$B/s1.jsonl" 2026-01-01T00:00:00Z 400000 a1; msg "$B/s1.jsonl" 2026-01-01T01:00:00Z 0 a2
msg "$B/s1/subagents/agent-1.jsonl" 2026-01-01T00:10:00Z 1000 b1; echo '{"agentType":"implementer","description":"T1 x"}' > "$B/s1/subagents/agent-1.meta.json"
export H live cache P wf
export DASH_OFFICE_OUT=$tmp/office-live.json O=$tmp/office-live.json   # every render (server ticks too) also writes its office data here

freeport() { python3 -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1", 0)); print(s.getsockname()[1])' 2>/dev/null; }
# Own session (so `kill 0` stays inside it), SIGINT back to default (background jobs of a script start with it ignored).
launch() { # port [extra args]; sets pid, output in $tmp/out, $tmp/err
  local port=$1; shift
  HOME=$H DASH_INTERVAL=1 python3 -c 'import os,signal,sys; signal.signal(2, signal.SIG_DFL); os.setsid(); os.execvp("bash", ["bash"] + sys.argv[1:])' \
    "$wf/bin/dashboard.sh" --serve --port "$port" "$@" "$P" > "$tmp/out" 2> "$tmp/err" &
  pid=$!; pids+=("$pid"); export pid
}
ready() { [ -s "$tmp/out" ] || ! kill -0 "$pid" 2>/dev/null; }
wait_for() { local t=$1; shift; timeout "$t" bash -c "until $*; do sleep 0.1; done"; }
start() { # [extra args]; sets port, url, tok; one retry if the port was taken in between
  local i
  for i in 1 2; do
    port=$(freeport) || { echo "SKIP: loopback bind refused by the sandbox"; exit 0; }
    rm -rf "$live"; launch "$port" "$@"; export port
    wait_for 20 ready || true
    kill -0 "$pid" 2>/dev/null && break
    grep -q 'in use or cannot' "$tmp/err" || break
  done
  kill -0 "$pid" 2>/dev/null || { if grep -q 'in use or cannot' "$tmp/err"; then echo "SKIP: loopback bind refused: $(cat "$tmp/err")"; exit 0; fi; echo "FAIL: server did not start: $(cat "$tmp/err")"; exit 1; }
  url=$(head -1 "$tmp/out"); tok=${url#*k=}; base=http://127.0.0.1:$port
}
code() { curl -s --noproxy '*' --path-as-is -o /dev/null -w '%{http_code}' "$@"; }
stats_is() { grep -qx "$*" "$cache/stats" 2>/dev/null; }
ver() { jq -r .version "$live/version.json"; }
odj() { sed -n 's|.*<script type=application/json id=od>\([^<]*\)</script>.*|\1|p' "$live/index.html"; }   # the page's data block (holds no "<")
total() { odj | jq -r '[.floors[].people[].r.usd // 0] | add'; }
no_tmp() { [ -z "$(find "$live" "$cache" -name '*.tmp*' 2>/dev/null)" ]; }
all_dead() { local p; for p in $ps_before; do ! kill -0 "$p" 2>/dev/null || return 1; done; }
entries() { find "$cache" -maxdepth 1 -type f ! -name stats ! -name used ! -name '.*' | wc -l; }
fails() { grep -c 'render failed, keeping previous data' "$tmp/err" || true; }
export -f stats_is ver odj total no_tmp ready all_dead entries fails
export tmp

loopback_only() { yes loopback-only 'ss -ltn "sport = :$port" | grep -q "127.0.0.1:$port" && ! ss -ltn "sport = :$port" | grep -qE "(0.0.0.0|\*|\[::\]):$port"'; }
no_leak() {
  yes token-not-in-argv '! for q in $(pgrep -g "$pid"); do cat "/proc/$q/cmdline" 2>/dev/null; done | grep -qaF "$tok"'
  yes log-redacted 'grep -qF "GET /" "$tmp/err" && ! grep -qF "?k=" "$tmp/err" && ! grep -qF "$tok" "$tmp/err"'
}
# --- serving and security ---
start
yes live-data '[ "$(odj | jq .live)" = true ]'
eq url "$url" "http://127.0.0.1:$port/?k=$tok"; yes token-hex '[[ $tok =~ ^[0-9a-f]{32}$ ]]'
eq page "$(code "$base/?k=$tok")" 200; eq version "$(code "$base/version.json?k=$tok")" 200
eq no-token "$(code "$base/")" 403; eq bad-token "$(code "$base/?k=nope")" 403
eq bad-host "$(code -H 'Host: evil.com' "$base/?k=$tok")" 403; eq bad-host-port "$(code -H "Host: localhost:1" "$base/?k=$tok")" 403
eq localhost-host "$(code -H "Host: localhost:$port" "$base/?k=$tok")" 200
eq host-not-allowed "$(code -H 'Host: box.tail0.ts.net' "$base/?k=$tok")" 403
for p in '/../' '/%2e%2e/' '/..%2f..%2fetc/passwd' '/sub/' '/../dashboard-cache/' '/dashboard-cache/stats' '/index.html.tmp'; do
  yes "blocked $p" '[[ $(code "$base$p?k=$tok") =~ ^(403|404)$ ]]'
done
loopback_only
yes live-js 'curl -s --noproxy "*" "$url" > "$tmp/live.html" && grep -q setInterval "$tmp/live.html"'
yes headers '[ "$(curl -s --noproxy "*" -D - -o /dev/null "$url" | tr -d "\r" | grep -cxE "Referrer-Policy: no-referrer|X-Content-Type-Options: nosniff|Cache-Control: no-store")" = 3 ]'
yes server-in-group 'pgrep -g "$pid" -f dashboard-server.py >/dev/null'
no_leak

# --- files ---
eq live-dir "$(stat -c %a "$live")" 700; eq cache-dir "$(stat -c %a "$cache")" 700
eq live-files "$(stat -c %a "$live/index.html" "$live/version.json" | sort -u)" 600
eq cache-files "$(find "$cache" -type f -exec stat -c %a {} + | sort -u)" 600

# --- updates and cache (stats of the last tick; a tick is 1 s apart) ---
wait_for 10 stats_is 'hits 2 misses 0' || true; eq unchanged "$(cat "$cache/stats")" "hits 2 misses 0"
v1=$(ver); t1=$(total); export v1 t1
msg "$B/s1.jsonl" 2026-01-01T02:00:00Z 1000 a3
wait_for 10 stats_is 'hits 1 misses 1' || true; eq one-miss "$(cat "$cache/stats")" "hits 1 misses 1"
wait_for 10 '[ "$(ver)" != "$v1" ]' || true; yes version-changes '[ "$(ver)" != "$v1" ]'
rm "$B/s1/subagents/agent-1.jsonl"
wait_for 10 stats_is 'hits 1 misses 0' || true; eq deleted "$(cat "$cache/stats")" "hits 1 misses 0"; yes alive-after-delete 'kill -0 $pid'
wait_for 10 '[ "$(entries)" = 1 ]' || true; eq pruned "$(entries)" 1   # stale s1 key and the deleted agent's entry are gone
t1=$(total); export t1; sed -i 's/"output":20/"output":40/' "$wf/lib/prices.json"
wait_for 10 '[ "$(total)" != "$t1" ]' || true; yes price-change '[ "$(total)" != "$t1" ]'
# render failure: previous files stay, message on stderr, loop keeps running, then it recovers
cp "$wf/lib/prices.json" "$tmp/prices.ok"; c0=$(fails); export c0
echo '{broken' > "$wf/lib/prices.json"
wait_for 10 '[ "$(fails)" -gt "$c0" ]' || true; i0=$(md5sum < "$live/index.html"); j0=$(cat "$live/version.json"); c1=$(fails); export c1
wait_for 10 '[ "$(fails)" -gt "$c1" ]' || true; yes broken-msg '[ "$(fails)" -gt "$c1" ]'
eq broken-index "$(md5sum < "$live/index.html")" "$i0"; eq broken-version "$(cat "$live/version.json")" "$j0"; yes broken-alive 'kill -0 $pid'
mkdir "$tmp/td"; rc=0; (cd "$tmp" && TMPDIR=$tmp/td HOME=$H bash "$wf/bin/dashboard.sh" "$P") > /dev/null 2>&1 || rc=$?
yes static-fail-rc '[ "$rc" != 0 ]'; eq static-fail-no-tmp "$(ls -A "$tmp/td")" ""
t1=$(total); export t1; sed 's/"output":40/"output":60/' "$tmp/prices.ok" > "$wf/lib/prices.json"
wait_for 10 '[ "$(total)" != "$t1" ]' || true; yes recovers '[ "$(total)" != "$t1" ]'
wait_for 10 no_tmp || true; yes no-tmp no_tmp
(cd "$tmp" && HOME=$H bash "$wf/bin/dashboard.sh" "$P") > "$tmp/static.html"
# three.min.js (inlined as <script id=three>) contains fetch(; check the page without it.
nothree() { LC_ALL=C awk 'BEGIN{RS="\001"} {i=index($0,"<script id=three>"); if(!i){printf "%s",$0; next} r=substr($0,i); j=index(r,"</script>"); printf "%s%s",substr($0,1,i-1),substr(r,j+9)}' "$1"; }
nothree "$tmp/static.html" > "$tmp/static-nothree.html"
yes static-no-polling '! grep -qE "setInterval|fetch\(|id=st>" "$tmp/static-nothree.html"'

# --- Manager panels: exec/*.jsonl (10 newest) of a session, --serve only. Secret-shaped fixtures are concatenated so gitleaks does not flag this file. ---
# Every fixture exec log gets a main transcript of the same session (so the project has a manager for it). Fixtures are built in a staging dir and moved in at once.
# $I = every text of the page's data block, decoded (the block itself is JSON with "<" escaped).
E=$tmp/exec-stage; I=$tmp/od.txt; mkdir -p "$E"; c0=$(fails)
strs() { odj | jq -r '.. | strings' > "$I"; }
mgr() { odj | jq -r --arg s "$1" "[.floors[].people[] | select(.mgr and .sess == \$s)] | first | $2"; }
hv() { n=$((n+1)); grep -qF -- "$2" "$I" || { echo "FAIL: $1 — missing: $2"; fail=1; }; }
nv() { n=$((n+1)); ! grep -qF -- "$2" "$I" || { echo "FAIL: $1 — unexpected: $2"; fail=1; }; }
tx() { jq -nc --arg t "$1" '{type:"assistant",message:{content:[{type:"text",text:$t}]}}'; }
tu() { jq -nc --arg n "$1" --argjson i "$2" '{type:"assistant",message:{content:[{type:"tool_use",name:$n,input:$i}]}}'; }
sy() { jq -nc --arg s "$1" --arg a "$2" --arg d "$3" --arg st "$4" '{type:"system",subtype:$s,subagent_type:$a,prompt:"PROMPTMARK"} + (if $d != "" then {description:$d} else {status:$st} end)'; }
res() { jq -nc --arg s "$1" --argjson e "$2" --arg r "$3" '{type:"result",subtype:$s,is_error:$e,result:$r}'; }
init() { jq -nc --arg c "$1" '{type:"system",subtype:"init",cwd:$c}'; }
mk() { cat > "$E/$1.jsonl"; touch -d "$2" "$E/$1.jsonl"; }   # stdin = content, $2 = absolute mtime
iA=id000001-sess iC=id000002-ev iR=id000003-red iRu=id000004-run iId=id000005-idl iFu=id000006-fut iEr=id000007-err iDo=id000008-done iBg=id00000a-big iEm=id00000a-big-2
AK="AK""IA"; ANT="sk-""ant-""api03xyz"; GHP="gh""p_abc123"; V1="QK""VAL1abc"; V2="QK""VAL2def"; V3="QK""VAL3ghi"; V4="QK""VAL4jkl"; V5="QK""VAL5mno"; V6="QK""VAL6pqr"; V7="QK""VAL7stu"; V8="QK""VAL8vwx"; V9="QK""VAL9yza"; VF5="QK""VALF5zz"
{ echo '{"type":"system","subtype":"hook_started"}'; echo '{"type":"system","subtype":"hook_started"}'; echo '{"type":"system","subtype":"hook_started"}'
  init "/work/CWDMARK\"'><img src=x onerror=alert(1)>"
  tu Bash '{"description":"LOGCMD<script>alert(1)</script>","command":"CMDNEVERMARK1"}'; tu Bash '{"command":"CMDNEVERMARK2","description":"DESCSHOWNMARK"}'; tu Bash '{"command":"CMDNEVERMARK3"}'; tu Read '{"file_path":"/p/FPMARK"}'; tu Agent '{"description":"DESCMARK"}'; tu Skill '{"skill":"SKILLMARK"}'
  tu Grep '{"pattern":"PATMARK"}'; tu Task '{"command":"CMDNEVERMARK4","description":{"a":"OBJMARK"}}'
  echo '{"type":"assistant","message":{"content":[{"type":"thinking","thinking":"THINKMARK"}]}}'
  echo '{"type":"user","message":{"content":[{"type":"tool_result","content":"RESULTMARK"}]}}'
  sy task_started reviewer "T3 \"'><img src=x onerror=alert(1)>" ""; sy task_progress reviewer PROGMARK ""; sy task_notification reviewer "" NOTIFMARK
  res success false $'done\nHANDOFF: checkpoint'; } | mk $iA "2026-01-25 10:00:00 UTC"
{ for i in $(seq -w 1 45); do tx "EV$i"; done; } | mk $iC "2026-01-20 10:11:12 UTC"
{ jq -nc '{type:"system",subtype:"init",cwd:("S9CWDXX " + ("token " * 9000))}'   # S9: ~54 KB cwd of keyword matches renders in time
  tx "$(printf 'y%.0s' $(seq 190))$ANT-SECRETSUFFIX tail";tx "$(printf 'x%.0s' $(seq 250))TAILMARK"
  tu Bash "$(jq -nc --arg c "GH_TOKEN=$GHP curl -H \"Authorization: Bearer xyz789\"" '{description:$c, command:$c}')"
  tx "see $ANT and ${AK}ABCDEFGHIJKLMNOP and k=deadbeef01 end"; tx $'a\xe2\x80\xaeb\x1bc BIDIOK'
  tx "{\"api_key\": \"$V1 with-dash\"} QAMARK"; tx "{\"password\" : \"$V2\"} QBMARK"; tx "'token': '$V3' QCMARK"
  # S4: key that only contains a keyword; S5: keyword + long whitespace must not fail the render (Oniguruma retry limit)
  tx "{\"aws_secret_access_key\": \"$V4\"} SAMARK"; tx "{\"secretKey\": \"$V5\"} SBMARK"; tx "{\"password_hash\": \"$V6\"} SCMARK"
  tx "x-api-key: $V7 SDMARK"; tx "MY_SECRET_TOKEN=$V8 SEMARK"; tx "{\"tokens\": [\"$V9\"]} SFMARK"
  jq -nc '{type:"assistant",message:{content:[{type:"text",text:("S5EVMARK password" + ("\n" * 1980) + "end")}]}}'
  # F5: column-aligned value; F1: stripped control chars must not move a key across a cap; S9: >64 KB event line
  tx "password:$(printf '%20s' '')$VF5 F5MARK"
  for k in 1990 2190; do jq -nc --arg a "$AK" --argjson k $k '{type:"assistant",message:{content:[{type:"text",text:(("\u001b" * $k) + $a + "ABCDEFGHIJKLMNOP F1EV\($k)")}]}}'; done
  jq -nc '{type:"assistant",message:{content:[{type:"text",text:("S9EVMARK " + ("token " * 17000))}]}}'; } | mk $iR "2026-01-21 00:00:00 UTC"
tx RUNNING | mk $iRu "2026-01-31 23:55:01 UTC"; tx IDLE | mk $iId "2026-01-31 23:54:59 UTC"; tx FUTURE | mk $iFu "2026-02-02 00:00:00 UTC"
{ tx E1; res error_during_execution true "boom"; } | mk $iEr "2026-01-30 00:00:00 UTC"
{ tx D1; res success false ok; printf '{"type":"assistant","message":{"content":[{"type":"text","text":"HALFMARK'; } | mk $iDo "2026-01-29 00:00:00 UTC"
head -c 5000000 /dev/zero | tr '\0' x | mk $iBg "2026-01-22 00:00:00 UTC"; : | mk $iEm "2026-01-23 00:00:00 UTC"
tx OLD1 | mk id0000f1-old "2026-01-01 00:00:00 UTC"; tx OLD2 | mk id0000f2-old "2026-01-02 00:00:00 UTC"
tx SYMLINKMARK > "$tmp/linkmark"; ln -s "$tmp/linkmark" "$E/zz.jsonl"
for id in $iA $iC $iR $iRu $iId $iFu $iEr $iDo $iBg $iEm id0000f1-old id0000f2-old; do msg "$B/$id.jsonl" 2026-01-01T00:00:00Z 1 "x$id"; done
mv "$E" "$H/.claude/logs/exec"; E=$H/.claude/logs/exec
wait_for 10 'grep -qF "HANDOFF: checkpoint" "$live/index.html"' || true; strs
for id in $iA $iC $iR $iRu $iId $iFu $iEr $iDo $iBg $iEm id0000f1-old; do eq "mgr $id" "$(mgr $id .kind)" execute; done
eq ev-10-newest "$(odj | jq -c '[.floors[].people[] | select(.mgr and (.ev | length) > 0) | .sess] | sort')" "[\"$iA\",\"$iC\",\"$iR\",\"$iRu\",\"$iId\",\"$iFu\",\"$iEr\",\"$iDo\"]"
nv oldest1 OLD1; nv oldest2 OLD2; nv symlink SYMLINKMARK
hv ev-cmd 'LOGCMD<script>alert(1)</script>'; yes raw-script '! grep -qF "<script>alert" "$live/index.html"'; yes raw-img '! grep -qF "<img" "$live/index.html"'
for m in FPMARK DESCMARK SKILLMARK PATMARK OBJMARK PROGMARK NOTIFMARK 'task_started [reviewer]' 'HANDOFF: checkpoint'; do hv "ev $m" "$m"; done
for m in THINKMARK RESULTMARK PROMPTMARK; do nv "never $m" "$m"; done
o45=$(grep -bo 'EV45' "$I" | head -1 | cut -d: -f1); o44=$(grep -bo 'EV44' "$I" | head -1 | cut -d: -f1)
yes ev-order '[ -n "$o45" ] && [ -n "$o44" ] && [ "$o45" -lt "$o44" ]'; hv ev06 EV06; nv ev05 EV05; nv tail-cap TAILMARK
nv secret-prefix 'sk-ant'; nv secret-suffix SECRETSUFFIX; hv redact-mark '***'; hv redact-env 'GH_TOKEN=***'; nv ghp "$GHP"; nv bearer xyz789; nv akia "$AK"; nv k-hex deadbeef01; nv q-dq "$V1"; nv q-dash with-dash; nv q-space "$V2"; nv q-sq "$V3"; for m in QAMARK QBMARK QCMARK; do hv "q-shown $m" "$m"; done
nv s4-aws "$V4"; nv s4-camel "$V5"; nv s4-hash "$V6"; nv s4-header "$V7"; nv s4-env "$V8"; nv s4-list "$V9"; for m in SAMARK SBMARK SCMARK SDMARK SEMARK SFMARK S5EVMARK; do hv "s4s5-shown $m" "$m"; done
nv bash-cmd CMDNEVERMARK; hv bash-desc DESCSHOWNMARK; yes bash-name-only 'grep -qx Bash "$I"'; nv f5-aligned "$VF5"; nv f1-key ABCDEFGHIJ
for m in F5MARK F1EV1990 F1EV2190 S9EVMARK; do hv "f1f5s9-shown $m" "$m"; done
hv ctrl-stripped 'abc BIDIOK'; nv bidi $'\xe2\x80\xae'; nv esc-char $'\x1b'
eq handoff "$(mgr $iA .fin)" 'HANDOFF: checkpoint'; eq verdict-done "$(mgr $iA .verdict)" done; eq verdict-err "$(mgr $iEr .verdict)" error
eq ev-cap-40 "$(mgr $iC '.ev | length')" 40; nv half HALFMARK; yes render-ok '[ "$(fails)" = "$c0" ]'
# live append shows up on the next tick
export v=$(ver); tx LOGMARK >> "$E/$iA.jsonl"
wait_for 10 'grep -qF LOGMARK "$live/index.html"' || true; strs; hv live-append LOGMARK; yes live-version '[ "$(ver)" != "$v" ]'

# --- Office data (DASH_OFFICE_OUT = data file of each render): employees, managers, msgs. ev/d only in --serve. ---
S=$B/s3/subagents; mkdir -p "$S"; OS=$tmp/office-static.json
at() { echo "$(date -u -d "@$((1780000000 + $1))" +%FT%T).${2:-000}Z"; }   # transcript timestamp, $1 s after a base, $2 = ms
otx() { jq -nc --arg t "$1" --arg ts "$2" --arg sr "${3:-}" '{type:"assistant",timestamp:$ts,message:({id:("m" + $t),model:"claude-sonnet-5-5",
  usage:{input_tokens:3,output_tokens:4,output_tokens_details:{thinking_tokens:2},cache_read_input_tokens:5,cache_creation:{ephemeral_5m_input_tokens:6,ephemeral_1h_input_tokens:7}},
  content:[{type:"text",text:$t}]} + (if $sr != "" then {stop_reason:$sr} else {} end))}'; }
otu() { jq -nc --arg id "$1" --arg n "$2" --argjson i "$3" --arg ts "$4" '{type:"assistant",timestamp:$ts,message:{id:("m" + $id),model:"claude-sonnet-5-5",stop_reason:"tool_use",content:[{type:"tool_use",id:$id,name:$n,input:$i}]}}'; }
ores() { jq -nc --arg id "$1" --arg ts "$2" --arg c "${3:-ok}" '{type:"user",timestamp:$ts,message:{content:[{type:"tool_result",tool_use_id:$id,content:$c}]}}'; }
omk() { cat > "$S/agent-$1.jsonl"; touch -d "@$(( $(date +%s) - $2 ))" "$S/agent-$1.jsonl"; echo "$3" > "$S/agent-$1.meta.json"; }   # stdin, id, age s, meta
{ for i in $(seq -w 1 46); do otx "OEV$i" "$(at $((10#$i)))"; done
  otu tb Bash '{"command":"OFFCMDNEVER","description":"OBASHDESC"}' "$(at 47 250)"; ores tb "$(at 50 750)"
  otx OEV47 "$(at 52)"; otx "OEV48 $ANT-OSECRET" "$(at 53)"; otu tr Read '{"file_path":"/OREAD"}' "$(at 54)"; } | omk owork 10 '{"agentType":"implementer","description":"OWORKDESC","toolUseId":"toolu_OW"}'
otx OWAIT "$(at 1)" | omk owait 300 '{"agentType":"reviewer","description":"OWAITDESC"}'
otx 'ODONE status: completed' "$(at 2)" end_turn | omk odone 600 '{"agentType":"reviewer","description":"ODONEDESC"}'
otx OOLD "$(at 3)" | omk oold 90000 '{"agentType":"x","description":"OOLDDESC"}'
for i in $(seq -w 1 23); do otx "OF$i" "$(at 4)" | omk "of$i" 3600 '{"agentType":"x","description":"filler"}'; done   # 26 in the window -> 24 shown
{ otu toolu_OW Agent '{"description":"OTASKDESC","prompt":"OPROMPTNEVER"}' "$(at 0)"; ores toolu_OW "$(at 60)" $'task: T1\nstatus: completed'
  otu toolu_SM SendMessage '{"to":"owork","summary":"OSENDSUM","message":"OSENDBODY"}' "$(at 61)"
  otu toolu_SM2 SendMessage '{"to":"owork","message":"ONOSUMBODY"}' "$(at 62)"; } > "$B/s3.jsonl"   # no summary: text "", never the body
echo '{}' > "$E/s3.jsonl"   # s3 is a headless Execute session
oq() { jq -r "$2" "$1" 2>/dev/null; }
(cd "$tmp" && HOME=$H DASH_OFFICE_OUT=$OS bash "$wf/bin/dashboard.sh" "$P") > /dev/null
eq office-24 "$(oq "$OS" '.employees | length')" 24; eq office-old "$(oq "$OS" '[.employees[] | select(.id == "agent-oold")] | length')" 0
eq office-working "$(oq "$OS" '.employees[] | select(.id == "agent-owork") | .mt < 120')" true
eq office-waiting "$(oq "$OS" '.employees[] | select(.id == "agent-owait") | [.mt >= 120 and .mt < 1800, .finished, .fin] | @json')" '[true,false,null]'
eq office-done "$(oq "$OS" '.employees[] | select(.id == "agent-odone") | [.finished, .fin, .type, .desc, .model] | @json')" '[true,null,"reviewer","ODONEDESC","claude-sonnet-5-5"]'   # fin: --serve only
eq office-static-no-ev "$(oq "$OS" '[.employees[].ev[]] | length')" 0
eq office-mgr-s3 "$(oq "$OS" '.managers[] | select(.session == "s3") | [.kind, .status] | @json')" '["execute","working"]'
eq office-mgr-s1 "$(oq "$OS" '.managers[] | select(.session == "s1") | .kind')" chat
eq office-task "$(oq "$OS" '[.msgs[] | select(.session == "s3" and .kind == "task") | [.from, .to, .text]] | @json')" '[["main","agent-owork","OTASKDESC"]]'
eq office-report "$(oq "$OS" '[.msgs[] | select(.session == "s3" and .kind == "report") | [.from, .to, .text]] | @json')" '[["agent-owork","main","completed"]]'
eq office-send "$(oq "$OS" '[.msgs[] | select(.kind == "send") | [.to, .text]] | @json')" '[["owork","OSENDSUM"],["owork",""]]'
otx OBAD "$(at 5)" | omk obad 20 '{broken'; rc=0
(cd "$tmp" && HOME=$H DASH_OFFICE_OUT=$OS bash "$wf/bin/dashboard.sh" "$P") > /dev/null || rc=$?
eq office-bad-meta-rc "$rc" 0; eq office-bad-meta "$(oq "$OS" '[.employees[] | select(.id == "agent-obad")] | length')" 0
# --serve: ev = last 40 events, newest first, with at/d/u/mid; never .command; tokens redacted by dashboard.jq redact
wait_for 15 '[ "$(jq ".employees[] | select(.id == \"agent-owork\") | .ev | length" "$O" 2>/dev/null)" = 40 ]' || true
W='.employees[] | select(.id == "agent-owork") | .ev'
eq office-ev-40 "$(oq "$O" "$W | length")" 40; eq office-ev-order "$(oq "$O" "$W | [.[0].t, .[-1].t] | @json")" '["Read /OREAD","OEV11"]'
eq office-d-unpaired "$(oq "$O" "$W | .[0].d")" null
eq office-d-paired "$(oq "$O" "$W | .[] | select(.t == \"Bash OBASHDESC\") | .d")" 3.5
eq office-d-text "$(oq "$O" "$W | .[] | select(.t == \"OEV47\") | [.d, .at, .mid] | @json")" "[1.25,\"$(at 52)\",\"mOEV47\"]"
eq office-u "$(oq "$O" "$W | .[] | select(.t == \"OEV47\") | .u | @json")" '{"in":3,"out":4,"think":2,"cr":5,"cw5m":6,"cw1h":7}'
eq office-fin-serve "$(oq "$O" '.employees[] | select(.id == "agent-odone") | .fin')" 'ODONE status: completed'
wait_for 10 'odj | grep -qF "OEV48 ***"' || true   # the page lands just after the office data file of the same tick
eq page-fin "$(odj | jq -r '.floors[].people[] | select(.id == "agent-odone") | [.fin, .st] | @json')" '["ODONE status: completed","done"]'
eq page-ev-redacted "$(odj | jq -r '[.floors[].people[] | select(.id == "agent-owork") | .ev[].t | select(startswith("OEV48"))] | @json')" '["OEV48 ***"]'
for f in "$O" "$OS"; do for m in OFFCMDNEVER OPROMPTNEVER OSENDBODY ONOSUMBODY; do yes "office-never $m" "! grep -qF $m $f"; done; done
red=$(jq -r "$(sed -n '/^def redact:/,/;$/p' "$wf/lib/dashboard.jq") [.employees[].ev[].t | redact] | join(\" \")" "$O")
yes office-redact '[[ $red == *"OEV48 ***"* ]] && [[ $red != *OSECRET* ]] && [[ $red != *sk-ant* ]]'; yes office-render-ok '[ "$(fails)" = "$c0" ]'
# Static mode (set -e on): a file name injecting "<mtime>\t<path>" (old code: bash arithmetic runs $(...)) and an unreadable subagents dir
# -> rc 0, a page, no canary. z.jsonl exists in the cwd so the injected path would pass a readability check.
otx OINJ "$(at 7)" > "$S/"$'agent-inj\nx[$(touch OCANARY)]\tz.jsonl'; : > "$tmp/z.jsonl"
S4=$B/s4/subagents; mkdir -p "$S4"; otx OUNREAD "$(at 6)" > "$S4/agent-ou.jsonl"; chmod 000 "$S4"; rc=0
(cd "$tmp" && HOME=$H bash "$wf/bin/dashboard.sh" "$P") > "$tmp/unread.html" 2>/dev/null || rc=$?
chmod 700 "$S4"; [ "$(id -u)" != 0 ] || echo "NOTE: running as root, chmod 000 does not block reads: office-unreadable is not a real check"
eq office-unreadable-rc "$rc" 0; yes office-unreadable-page '[ -s "$tmp/unread.html" ]'; yes office-no-inject '[ ! -e "$tmp/OCANARY" ]'

# Limits are per project: B's 3 older subagents survive A's 26. A hostile directory name (with more than 24) stays data.
many() { # project dir, count, age s
  local i b; mkdir -p "$1"; b=$H/.claude/projects/$(printf '%s' "$(cd "$1" && pwd -P)" | sed 's|[^A-Za-z0-9]|-|g')
  S=$b/s1/subagents; mkdir -p "$S"
  for i in $(seq 1 "$2"); do otx "M$i" "$(at 1)" | omk "m$i" "$(($3 + i))" '{"agentType":"x"}'; done
}
PA=$tmp/pa PB=$tmp/pb PX="$tmp/x\$(touch CANARY)"; many "$PA" 26 600; many "$PB" 3 7200; many "$PX" 25 600
OM=$tmp/office-multi.json; (cd "$tmp" && HOME=$H DASH_OFFICE_OUT=$OM bash "$wf/bin/dashboard.sh" "$PA" "$PB" "$PX") > /dev/null
per() { jq -r --arg p "$(cd "$1" && pwd -P)" '[([.employees[] | select(.project == $p)] | length), .more[$p] // 0] | @json' "$OM"; }
eq office-per-a "$(per "$PA")" '[24,2]'; eq office-per-b "$(per "$PB")" '[3,0]'; eq office-per-hostile "$(per "$PX")" '[24,1]'
yes office-dir-no-inject '[ ! -e "$tmp/CANARY" ]'
# Overall caps: 5 projects x 24 subagents -> the 96 newest are read, the oldest project is only counted; main transcripts are capped too.
caps=()
for k in 1 2 3 4 5; do
  many "$tmp/cap$k" 24 $((k*1000)); caps+=("$tmp/cap$k")
  for i in $(seq 1 24); do touch -d "@$(( $(date +%s) - k*1000 - i ))" "${S%/s1/subagents}/main$k-$i.jsonl"; done
done
OM=$tmp/office-cap.json; (cd "$tmp" && HOME=$H DASH_OFFICE_OUT=$OM bash "$wf/bin/dashboard.sh" "${caps[@]}") > /dev/null
eq office-cap-total "$(jq '.employees | length' "$OM")" 96
eq office-cap-newest "$(per "$tmp/cap1")$(per "$tmp/cap4")$(per "$tmp/cap5")" '[24,0][24,0][0,24]'
eq office-cap-sessions "$(jq -r '[.managers[] | select(.session | startswith("main"))] | [length, (map(select(.session | startswith("main5-"))) | length)] | @json' "$OM")" '[96,0]'

# --- startup errors ---
python3 -c 'import socket,time,sys; s=socket.socket(); s.bind(("127.0.0.1",0)); s.listen(); print(s.getsockname()[1], flush=True); time.sleep(60)' > "$tmp/busy" &
bp=$!; pids+=("$bp"); wait_for 5 '[ -s "$tmp/busy" ]' || true
rc=0; HOME=$H bash "$wf/bin/dashboard.sh" --serve --port "$(cat "$tmp/busy")" "$P" > /dev/null 2> "$tmp/err2" || rc=$?
eq port-busy-rc "$rc" 1; yes port-busy-msg 'grep -q "in use" "$tmp/err2"'; kill "$bp" 2>/dev/null || true
nopy=$tmp/nopy; mkdir "$nopy"
for t in jq git sed grep cut sort mktemp head od tr date realpath cat cp ls rm sleep dirname readlink basename stat sha1sum mv chmod mkdir wc find env tail; do ln -s "$(command -v $t)" "$nopy/$t"; done
rc=0; PATH=$nopy HOME=$H "$(command -v bash)" "$wf/bin/dashboard.sh" --serve --port "$port" "$P" > /dev/null 2> "$tmp/err3" || rc=$?
eq nopy-rc "$rc" 1; yes nopy-msg 'grep -q python3 "$tmp/err3"'
# server that dies at start: exit 1, message, no URL. Own session (its `kill 0` must not hit this test), own HOME (the first server still writes $live).
cp "$wf/lib/dashboard-server.py" "$tmp/srv.ok"; echo 'import sys; sys.exit(1)' > "$wf/lib/dashboard-server.py"
mkdir "$tmp/h2"; rc=0; HOME=$tmp/h2 python3 -c 'import os,sys; os.setsid(); os.execvp("bash", ["bash"] + sys.argv[1:])' "$wf/bin/dashboard.sh" --serve --port "$(freeport)" "$P" > "$tmp/out4" 2> "$tmp/err4" || rc=$?
cp "$tmp/srv.ok" "$wf/lib/dashboard-server.py"
eq dead-server-rc "$rc" 1; yes dead-server-msg 'grep -q "did not start" "$tmp/err4"'; eq dead-server-no-url "$(cat "$tmp/out4")" ""
yes nopy-static 'PATH=$nopy HOME=$H "$(command -v bash)" "$wf/bin/dashboard.sh" "$P" > "$tmp/nopy.html" && grep -q "<title>Agent Office" "$tmp/nopy.html"'

# --- cleanup: stop the first server, then SIGINT / SIGTERM / SIGHUP each leave nothing behind ---
kill -TERM -- "-$pid" 2>/dev/null || true

# --- --allow-host ---
for v in '' '*.ts.net' 'a@b' 'a/b' 'a?b' 'https://a' 'a b' $'a\n' $'a\nb' 'a:0' 'a:99999' '-a' 'a.' $'b\xc3\xa9'; do
  rc=0; HOME=$H timeout 10 bash "$wf/bin/dashboard.sh" --serve --port "$port" --allow-host "$v" "$P" > "$tmp/out5" 2> "$tmp/err5" || rc=$?
  eq "allow-host bad '$v'" "$rc:$(cat "$tmp/out5")" 2:; yes "allow-host msg '$v'" 'grep -q -- --allow-host "$tmp/err5"'
done
rc=0; HOME=$H timeout 10 bash "$wf/bin/dashboard.sh" --serve "$P" --allow-host > /dev/null 2>&1 || rc=$?; eq allow-host-missing "$rc" 2
start --allow-host box.tail0.ts.net --allow-host Other.example:443 --allow-host zero.example:00443 --allow-host alt.example:080
wait_for 5 '[ "$(wc -l < "$tmp/out")" -ge 5 ]' || true
eq allow-urls "$(cat "$tmp/out")" "http://127.0.0.1:$port/?k=$tok
https://box.tail0.ts.net/?k=$tok
https://Other.example/?k=$tok
https://zero.example/?k=$tok
https://alt.example:80/?k=$tok"
h='Host: box.tail0.ts.net'
eq allow-host "$(code -H "$h" "$base/?k=$tok")" 200; eq allow-host-case "$(code -H 'Host: BOX.TAIL0.TS.NET' "$base/?k=$tok")" 200
eq allow-second "$(code -H 'Host: other.example:443' "$base/?k=$tok")" 200; eq allow-local "$(code "$base/?k=$tok")" 200
eq allow-no-token "$(code -H "$h" "$base/")" 403; eq allow-bad-token "$(code -H "$h" "$base/?k=nope")" 403
for v in other.example Other.example:00443 zero.example zero.example:443 box.tail0.ts.net:443 alt.example:80; do eq "allow-default-port $v" "$(code -H "Host: $v" "$base/?k=$tok")" 200; done
for v in evil.box.tail0.ts.net box.tail0.ts.net.evil.com box.tail0.ts.net:1 box.tail0.ts.net:80 other.example:8443 alt.example alt.example:443 localhost 127.0.0.1; do eq "allow-reject $v" "$(code -H "Host: $v" "$base/?k=$tok")" 403; done
eq allow-no-host "$(code -H 'Host:' "$base/?k=$tok")" 403
eq allow-forwarded "$(code -H 'Host: evil.com' -H 'X-Forwarded-Host: box.tail0.ts.net' "$base/?k=$tok")" 403
eq allow-funnel "$(code -H "$h" -H 'Tailscale-Funnel-Request: ?1' "$base/?k=$tok")" 403
python3 -c 'import socket,sys; s=socket.create_connection(("127.0.0.1", int(sys.argv[1]))); s.sendall(b"GET /CTL\x1b\x1cMARK HTTP/1.0\r\n\r\n"); s.recv(100)' "$port" || true
yes log-no-raw-path '! grep -q CTL "$tmp/err" && ! grep -q $'"'"'\x1b'"'"' "$tmp/err"'
eq encoded-key "$(code -H "$h" "$base/?%6B=$tok")" 200
enc=$(printf %s "$tok" | od -An -tx1 | tr -d ' \n' | sed 's/../%&/g'); export enc
python3 -c 'import socket,sys
enc = sys.argv[3]
for l in ("GET /?%6B=@@ extra junk HTTP/1.0", "GET /?a= %6B=@@ HTTP/9.9", "GET /x&k=@@", "GET http://[k=@@]/ HTTP/1.0", "GET /%3Fk=## HTTP/1.0", "GET /x&k=## HTTP/1.0", "BOGUS /?%6B=@@ HTTP/1.0"):
    s=socket.create_connection(("127.0.0.1", int(sys.argv[1]))); s.sendall((l.replace("@@", sys.argv[2]).replace("##", enc) + "\r\n\r\n").encode())
    try:
        while s.recv(4096): pass
    except ConnectionResetError: pass
    s.close()' "$port" "$tok" "$enc" || true
wait_for 5 'grep -qF "\"- /\" 501" "$tmp/err"' || true
yes log-bracket-400 'grep -qE "\" 400$" "$tmp/err"'
yes log-encoded-key 'grep -qF "\"- /\" 501" "$tmp/err" && ! grep -qiF -e "$tok" -e "$enc" -e "%6B" -e BOGUS "$tmp/err" && ! grep -vxE "https?://[^ ]+/\?k=$tok" "$tmp/out" | grep -qiF -e "$tok" -e "$enc"'
yes allow-no-traceback '! grep -q Traceback "$tmp/err"'
loopback_only; no_leak
kill -TERM -- "-$pid" 2>/dev/null || true

for sig in INT TERM HUP; do
  start; export port; ps_before=$(pgrep -g "$pid" | tr '\n' ' '); gid=$pid
  yes "$sig has children" '[ $(wc -w <<<"$ps_before") -ge 2 ]'
  kill -"$sig" "$pid"
  export ps_before; yes "$sig cleanup" 'timeout 10 bash -c "until all_dead; do sleep 0.1; done"'
  yes "$sig no group left" '[ -z "$(pgrep -g "$gid")" ]'
  yes "$sig port free" 'python3 -c "import socket,sys; s=socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind((\"127.0.0.1\", int(sys.argv[1])))" "$port"'
done
[ "$fail" = 0 ] && echo "dashboard-serve: $n checks passed" || exit 1
