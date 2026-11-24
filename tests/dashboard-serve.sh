#!/usr/bin/env bash
# Fixture test for `dashboard.sh --serve` (live server, token/Host checks, cache, cleanup). HOME=temp, loopback only.
# Usage: ./tests/dashboard-serve.sh      Prints SKIP (exit 0) when the sandbox refuses a loopback bind.
set -euo pipefail
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
repo="$(cd "$(dirname "$0")/.." && pwd)"
tmp=$(mktemp -d); pids=()
trap 'for p in ${pids[@]+"${pids[@]}"}; do kill -TERM -- "-$p" 2>/dev/null || true; done; rm -rf "$tmp"' EXIT
wf=$tmp/wf; mkdir -p "$wf"; cp -r "$repo/bin" "$repo/hooks" "$repo/lib" "$wf/"
git -C "$wf" init -q -b main; git -C "$wf" add -A; GIT_AUTHOR_DATE=2026-06-01T00:00:00Z GIT_COMMITTER_DATE=2026-06-01T00:00:00Z git -C "$wf" -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q -m wf
cat > "$wf/lib/prices.json" <<'J'
[{"model":"claude-sonnet-5-5","since":"2026-01-01","input":4,"cw5m":5,"cw1h":8,"cache_read":0.4,"output":20}]
J
fail=0; n=0
eq() { n=$((n+1)); [ "$2" = "$3" ] || { echo "FAIL: $1 — got '$2', want '$3'"; fail=1; }; }
yes() { n=$((n+1)); if eval "$2"; then :; else echo "FAIL: $1"; fail=1; fi; }

H=$tmp/home; live=$H/.claude/logs/dashboard-live; cache=$H/.claude/logs/dashboard-cache; P=$tmp/proj; mkdir -p "$P"
B=$H/.claude/projects/$(printf '%s' "$(cd "$P" && pwd -P)" | sed 's|[^A-Za-z0-9]|-|g'); mkdir -p "$B/s1/subagents"
msg() { jq -nc --arg ts "$2" --argjson o "$3" --arg id "$4" '{type:"assistant",timestamp:$ts,message:{id:$id,model:"claude-sonnet-5-5",usage:{input_tokens:0,output_tokens:$o},content:[]}}' >> "$1"; }
msg "$B/s1.jsonl" 2026-01-01T00:00:00Z 400000 a1; msg "$B/s1.jsonl" 2026-01-01T01:00:00Z 0 a2
msg "$B/s1/subagents/agent-1.jsonl" 2026-01-01T00:10:00Z 1000 b1; echo '{"agentType":"implementer","description":"T1 x"}' > "$B/s1/subagents/agent-1.meta.json"
export H live cache P wf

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
start() { # sets port, url, tok; one retry if the port was taken in between
  local i
  for i in 1 2; do
    port=$(freeport) || { echo "SKIP: loopback bind refused by the sandbox"; exit 0; }
    rm -rf "$live"; launch "$port"; export port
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
total() { grep -o 'Total \$[0-9.]*' "$live/index.html" | head -1; }
no_tmp() { [ -z "$(find "$live" "$cache" -name '*.tmp*' 2>/dev/null)" ]; }
all_dead() { local p; for p in $ps_before; do ! kill -0 "$p" 2>/dev/null || return 1; done; }
entries() { find "$cache" -maxdepth 1 -type f ! -name stats ! -name used ! -name '.*' | wc -l; }
fails() { grep -c 'render failed, keeping previous data' "$tmp/err" || true; }
export -f stats_is ver total no_tmp ready all_dead entries fails
export tmp

# --- serving and security ---
start
eq url "$url" "http://127.0.0.1:$port/?k=$tok"; yes token-hex '[[ $tok =~ ^[0-9a-f]{32}$ ]]'
eq page "$(code "$base/?k=$tok")" 200; eq version "$(code "$base/version.json?k=$tok")" 200
eq no-token "$(code "$base/")" 403; eq bad-token "$(code "$base/?k=nope")" 403
eq bad-host "$(code -H 'Host: evil.com' "$base/?k=$tok")" 403; eq bad-host-port "$(code -H "Host: localhost:1" "$base/?k=$tok")" 403
eq localhost-host "$(code -H "Host: localhost:$port" "$base/?k=$tok")" 200
for p in '/../' '/%2e%2e/' '/..%2f..%2fetc/passwd' '/sub/' '/../dashboard-cache/' '/dashboard-cache/stats' '/index.html.tmp'; do
  yes "blocked $p" '[[ $(code "$base$p?k=$tok") =~ ^(403|404)$ ]]'
done
yes loopback-only 'ss -ltn "sport = :$port" | grep -q "127.0.0.1:$port" && ! ss -ltn "sport = :$port" | grep -qE "(0.0.0.0|\*|\[::\]):$port"'
yes live-js 'curl -s --noproxy "*" "$url" | grep -q setInterval'
yes headers '[ "$(curl -s --noproxy "*" -D - -o /dev/null "$url" | tr -d "\r" | grep -cxE "Referrer-Policy: no-referrer|X-Content-Type-Options: nosniff|Cache-Control: no-store")" = 3 ]'
yes server-in-group 'pgrep -g "$pid" -f dashboard-server.py >/dev/null'
yes token-not-in-argv '! for q in $(pgrep -g "$pid"); do cat "/proc/$q/cmdline" 2>/dev/null; done | grep -qaF "$tok"'
yes log-redacted 'grep -qF "k=***" "$tmp/err" && ! grep -qF "$tok" "$tmp/err"'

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
yes static-no-polling '! grep -qE "setInterval|fetch\(|id=st" "$tmp/static.html"'

# --- startup errors ---
python3 -c 'import socket,time,sys; s=socket.socket(); s.bind(("127.0.0.1",0)); s.listen(); print(s.getsockname()[1], flush=True); time.sleep(60)' > "$tmp/busy" &
bp=$!; pids+=("$bp"); wait_for 5 '[ -s "$tmp/busy" ]' || true
rc=0; HOME=$H bash "$wf/bin/dashboard.sh" --serve --port "$(cat "$tmp/busy")" "$P" > /dev/null 2> "$tmp/err2" || rc=$?
eq port-busy-rc "$rc" 1; yes port-busy-msg 'grep -q "in use" "$tmp/err2"'; kill "$bp" 2>/dev/null || true
nopy=$tmp/nopy; mkdir "$nopy"
for t in jq git sed grep cut sort mktemp head od tr date realpath cat cp ls rm sleep dirname readlink basename stat sha1sum mv chmod mkdir wc find env; do ln -s "$(command -v $t)" "$nopy/$t"; done
rc=0; PATH=$nopy HOME=$H "$(command -v bash)" "$wf/bin/dashboard.sh" --serve --port "$port" "$P" > /dev/null 2> "$tmp/err3" || rc=$?
eq nopy-rc "$rc" 1; yes nopy-msg 'grep -q python3 "$tmp/err3"'
# server that dies at start: exit 1, message, no URL. Own session (its `kill 0` must not hit this test), own HOME (the first server still writes $live).
cp "$wf/lib/dashboard-server.py" "$tmp/srv.ok"; echo 'import sys; sys.exit(1)' > "$wf/lib/dashboard-server.py"
mkdir "$tmp/h2"; rc=0; HOME=$tmp/h2 python3 -c 'import os,sys; os.setsid(); os.execvp("bash", ["bash"] + sys.argv[1:])' "$wf/bin/dashboard.sh" --serve --port "$(freeport)" "$P" > "$tmp/out4" 2> "$tmp/err4" || rc=$?
cp "$tmp/srv.ok" "$wf/lib/dashboard-server.py"
eq dead-server-rc "$rc" 1; yes dead-server-msg 'grep -q "did not start" "$tmp/err4"'; eq dead-server-no-url "$(cat "$tmp/out4")" ""
yes nopy-static 'PATH=$nopy HOME=$H "$(command -v bash)" "$wf/bin/dashboard.sh" "$P" | grep -q "Workflow dashboard"'

# --- cleanup: stop the first server, then SIGINT / SIGTERM / SIGHUP each leave nothing behind ---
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
