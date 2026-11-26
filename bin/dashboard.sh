#!/usr/bin/env bash
# Static HTML dashboard over the cost reports of several projects.
# Usage: dashboard.sh [project_dir...] [--since T] > dashboard.html
#        dashboard.sh --serve [--port N] [project_dir...] [--since T]   live page on 127.0.0.1 (default port 8765), URL carries a per-run token
#   Default projects: unique cwds in ~/.claude/logs/workflow-version.log, minus benchmark dirs and dirs that no longer exist.
# Needs jq (--serve also python3). Every $ is computed from transcript tokens (cost-report.sh --json); agents.log is never used for $.
# Only --serve reads child logs (exec/*.jsonl, agents.log) for the Logs view; log text never appears in the static file.
# DASH_NOW fixes the generated-time stamp (deterministic output). DASH_INTERVAL = seconds between --serve refreshes (default 5).
set -euo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"; lib="$here/../lib"
logs="$HOME/.claude/logs"
dirs=(); since=""; serve=""; port=8765
while [ $# -gt 0 ]; do
  case "$1" in
    --since) [ $# -ge 2 ] || { echo "--since needs a time" >&2; exit 2; }
      date -u -d "$2" >/dev/null 2>&1 || { echo "bad time for --since: $2" >&2; exit 2; }; since=$2; shift 2 ;;
    --serve) serve=1; shift ;;
    --port) [ $# -ge 2 ] && [[ $2 =~ ^[0-9]+$ ]] || { echo "--port needs a number" >&2; exit 2; }; port=$2; shift 2 ;;
    *) dirs+=("$1"); shift ;;
  esac
done
if [ ${#dirs[@]} -eq 0 ] && [ -f "$logs/workflow-version.log" ]; then
  while IFS= read -r d; do
    case "$d" in "$logs"/bench/*) continue ;; esac
    [ -n "$d" ] && [ -d "$d" ] && dirs+=("$d")
  done < <(cut -f4 "$logs/workflow-version.log" | sort -u)
fi

root=$(mktemp -d)   # one tmp root for every render; removed on every exit path
trap 'rm -rf "$root"' EXIT
# Logs view data (--serve only). Bounded reads: events tail -c 256K, cwd head -c 64K, agents tail -c 64K. Raw text; dashboard.jq redacts, caps and escapes it.
evjq='objects | if .type=="assistant" then (.message.content? // [] | arrays | .[] | objects
    | if .type=="text" then {t: (.text | tostring)}
      elif .type=="tool_use" then {t: ([(.name | tostring), ((.input | objects | (.description // .file_path // .skill // .pattern)) // empty | tostring)] | join(" "))}   # never .command: Bash shows its description, else just "Bash"
      else empty end)
  elif .type=="system" and (.subtype | IN("task_started", "task_progress", "task_notification")) then {t: "\(.subtype) [\(.subagent_type // "?")] \(.description // .status // "")"}
  elif .type=="result" then {sub: (.subtype | tostring), err: (.is_error == true), h: (((.result // "") | tostring | split("\n") | map(select(startswith("HANDOFF:"))) | first) // "")}
    | {r: ., t: "result \(.sub)\(if .err then " error" else "" end) \(.h)"}
  else empty end'
build_logs() { # sessions -> $1 (one JSON object per line), agents -> $2
  local f mt cwd
  find "$logs/exec" -maxdepth 1 -type f -name '*.jsonl' -printf '%T@\t%p\n' 2>/dev/null | sort -rn | head -n 10 | while IFS=$'\t' read -r _ f; do
    mt=$(stat -c %Y "$f") || continue
    cwd=$(head -c 65536 "$f" | jq -Rc 'fromjson? // empty | objects | select(.type == "system" and .subtype == "init") | .cwd' | head -n 1) || true
    tail -c 262144 "$f" | jq -Rc "(fromjson? // empty) | $evjq" | jq -sc --arg s "$(basename "$f" .jsonl)" --argjson mt "$mt" --argjson cwd "${cwd:-null}" \
      '{s: $s, mt: $mt, cwd: $cwd, res: (map(.r | select(. != null)) | last), ev: (.[-40:] | reverse | map(.t))}' || true
  done > "$1" || true
  tail -c 65536 "$logs/agents.log" 2>/dev/null | tail -n 30 > "$2" || true
}
render() { # whole page to stdout. Called from `if` (set -e is off there): every step that matters returns its own status.
  local tmp=$root/r paths=() d p n f l e x rc=0
  rm -rf "$tmp"; mkdir "$tmp" || return
  for d in ${dirs[@]+"${dirs[@]}"}; do p=$(cd "$d" 2>/dev/null && pwd -P) && paths+=("$p"); done
  n=0
  while IFS= read -r p; do
    [ -n "$p" ] || continue
    n=$((n+1)); f=$(printf '%s/p%04d' "$tmp" "$n")
    # No transcripts (or any report failure) -> report null: the project still gets a section, flagged in Health.
    bash "$here/cost-report.sh" "$p" --json ${since:+--since "$since"} > "$f.rep" 2>/dev/null || echo null > "$f.rep" || return
    : > "$f.links" || return
    for l in "$p"/docs/*cost-report*.md; do if [ -f "$l" ]; then realpath -m --relative-to="$PWD" "$l" >> "$f.links" || return; fi; done
    { grep -rliE 'status[^a-z]*in progress' --include='*.md' -Z "$p/docs/plans" 2>/dev/null || true; } > "$f.plans" || return
    jq -nc --arg dir "$p" --slurpfile rep "$f.rep" --rawfile links "$f.links" --rawfile plans "$f.plans" \
      '{dir: $dir, report: $rep[0], links: ($links | split("\n") | map(select(. != ""))),
        plans: ($plans | split("\u0000") | map(select(. != "") | ltrimstr($dir + "/docs/plans/")))}' > "$f.json" || return
  done < <(printf '%s\n' ${paths[@]+"${paths[@]}"} | sort -u)

  for e in "$logs"/exec/*.err; do
    if [ -s "$e" ]; then jq -nc --arg f "$(basename "$e")" --arg t "$(head -c 300 "$e")" '{f: $f, t: $t}' || return; fi
  done > "$tmp/errs.jsonl" || return
  : > "$tmp/logs.json" || return; : > "$tmp/agents.txt" || return
  if [ -n "$serve" ]; then build_logs "$tmp/logs.json" "$tmp/agents.txt"; fi
  for x in bench.tsv tasks.tsv; do if [ -f "$logs/$x" ]; then cp "$logs/$x" "$tmp/$x" || return; else : > "$tmp/$x" || return; fi; done
  if ls "$tmp"/p*.json >/dev/null 2>&1; then jq -s . "$tmp"/p*.json > "$tmp/projects.json" || return; else echo '[]' > "$tmp/projects.json" || return; fi

  jq -nr --slurpfile projects "$tmp/projects.json" --slurpfile errs "$tmp/errs.jsonl" --slurpfile prices "$lib/prices.json" \
    --slurpfile logs "$tmp/logs.json" --rawfile agents "$tmp/agents.txt" \
    --rawfile bench "$tmp/bench.tsv" --rawfile tasks "$tmp/tasks.tsv" --arg now "${DASH_NOW:-$(date -u +%FT%TZ)}" --arg since "$since" --arg live "$serve" \
    -f "$lib/dashboard.jq" || rc=$?
  rm -rf "$tmp"; return $rc
}

if [ -z "$serve" ]; then render; exit; fi

command -v python3 >/dev/null || { echo "dashboard --serve needs python3 (static mode: dashboard.sh > dashboard.html)" >&2; exit 1; }
python3 -c 'import socket,sys; s=socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1); s.bind(("127.0.0.1", int(sys.argv[1])))' "$port" 2>/dev/null \
  || { echo "port $port is in use or cannot be bound on 127.0.0.1 (try --port N)" >&2; exit 1; }
umask 077
live=$logs/dashboard-live; export DASH_CACHE=$logs/dashboard-cache
mkdir -p "$live" "$DASH_CACHE"; chmod 700 "$live" "$DASH_CACHE"
token=$(head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n')   # never in argv (/proc/<pid>/cmdline): python gets it via DASH_TOKEN
# kill 0 ends the whole process group (server, running jq, sleep); run this script in its own group (setsid) if the caller must survive.
# This shell ignores the TERM it sends itself, so it exits with its own status.
cleanup() { local rc=$?; trap - EXIT; trap '' INT TERM HUP; rm -rf "$root" "$live"/*.tmp; kill 0; exit "$rc"; }
trap cleanup EXIT INT TERM HUP
prune() { # drop cache entries that no cost-report used in this tick
  local c
  for c in "$DASH_CACHE"/*; do
    case $c in */stats|*/used) continue ;; esac
    grep -qxF "${c##*/}" "$DASH_CACHE/used" 2>/dev/null || rm -f "$c"
  done
}
tick() {
  rm -f "$DASH_CACHE/stats" "$DASH_CACHE/used"
  if render > "$live/index.html.tmp"; then
    local v; v=$(sed 's/Generated [0-9TZ:-]*//g' "$live/index.html.tmp" | sha1sum | cut -d' ' -f1)   # version ignores the generated stamp
    mv "$live/index.html.tmp" "$live/index.html"
    printf '{"version":"%s","ts":"%s"}\n' "$v" "$(date +%T)" > "$live/version.json.tmp"; mv "$live/version.json.tmp" "$live/version.json"
    prune
  else rm -f "$live/index.html.tmp"; echo "dashboard: render failed, keeping previous data" >&2; fi
}
DASH_TOKEN=$token python3 "$lib/dashboard-server.py" "$port" "$live" >&2 &
spid=$!
tick
# Alive and answering this token (404 = up but the first render failed) before the URL is printed.
kill -0 "$spid" 2>/dev/null && DASH_TOKEN=$token python3 -c '
import os, sys, time, urllib.request, urllib.error
u = "http://127.0.0.1:%s/version.json?k=%s" % (sys.argv[1], os.environ["DASH_TOKEN"])
o = urllib.request.build_opener(urllib.request.ProxyHandler({}))
for _ in range(50):
    try: o.open(u, timeout=1); sys.exit(0)
    except urllib.error.HTTPError as e: sys.exit(0 if e.code == 404 else 1)
    except OSError: time.sleep(0.1)
sys.exit(1)' "$port" || { echo "dashboard: server did not start or answer on 127.0.0.1:$port" >&2; exit 1; }
echo "http://127.0.0.1:$port/?k=$token"
while :; do sleep "${DASH_INTERVAL:-5}" & wait $!; tick; done
