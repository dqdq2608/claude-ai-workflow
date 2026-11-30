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
# Assistant events also carry u (usage of the whole message; one line per content block, so show it once per mid), mid and tid (tool_use id).
evjq='objects | if .type=="assistant" then (.message? | objects) as $m
    | ($m.usage | if type == "object" then {in: (.input_tokens // 0), out: (.output_tokens // 0), think: (.output_tokens_details.thinking_tokens? // 0),
        cr: (.cache_read_input_tokens // 0), cw5m: (.cache_creation.ephemeral_5m_input_tokens? // .cache_creation_input_tokens // 0),
        cw1h: (.cache_creation.ephemeral_1h_input_tokens? // 0)} else null end) as $u
    | ($m.content? // [] | arrays | .[] | objects
    | if .type=="text" then {t: (.text | tostring)}
      elif .type=="tool_use" then {t: ([(.name | tostring), ((.input | objects | (.description // .file_path // .skill // .pattern)) // empty | tostring)] | join(" ")), tid: .id}   # never .command: Bash shows its description, else just "Bash"
      else empty end) + {u: $u, mid: $m.id}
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
# Office view data -> $1 as {employees: [{project, session, id, type, desc, model, finished, mt, fin, ev}], managers: [{project, session, kind, mt, status}],
#   msgs: [{session, at, from, to, kind, text}]}. Static and --serve; ev only in --serve. Bounded reads (tail -c 64K); raw text, dashboard.jq redacts.
#   Any unreadable file, corrupt meta or bad line is skipped; this function never fails the render. DASH_OFFICE_OUT=<file> also copies the data there (tests).
officejq='def secs: try (capture("^(?<b>[^.]*?)(?<f>\\.[0-9]+)?Z$") | (.b + "Z" | fromdate) + ("0" + (.f // "") | tonumber)) catch null;
  def dsec($a; $b): ($a | secs) as $x | ($b | secs) as $y | if $x == null or $y == null then null else ($x - $y) * 1000 | round / 1000 end;'
build_office() { # out project_paths...
  local out=$1 p b f m s t mt now=$(date +%s) bases=() emp=$root/office-emp.jsonl ses=$root/office-ses.txt; shift
  local -A proj=()
  for p in "$@"; do
    b=$HOME/.claude/projects/$(printf '%s' "$p" | sed 's|[^A-Za-z0-9]|-|g')   # same encoding as bin/cost-report.sh:20
    [ -d "$b" ] && [ -z "${proj[$b]+x}" ] && bases+=("$b") && proj[$b]=$p
  done
  : > "$emp"; : > "$ses"; : > "$root/office-msgs.jsonl"
  if [ ${#bases[@]} -gt 0 ]; then
    # NUL-delimited, mtime validated before arithmetic, names with tab/newline skipped: a file name never injects a line, a path or code.
    # Process substitution: an unreadable dir (find exits non-zero) never trips set -e/pipefail.
    while IFS=$'\t' read -r -d '' t f; do
      [[ $t =~ ^[0-9]+(\.[0-9]+)?$ ]] || continue
      case $f in *$'\n'*|*$'\t'*) continue ;; esac
      [ -f "$f" ] && [ -r "$f" ] || continue
      m=${f%.jsonl}.meta.json; [ -f "$m" ] || m=/dev/null
      s=${f%/subagents/*}; b=${s%/*}; p=${f##*/}
      # finished = meta .finished (Claude Code sets it when the run ends) or the last assistant line stopped with end_turn (no pending tool use).
      tail -c 65536 "$f" | jq -Rc 'fromjson? // empty | objects' | jq -sc --slurpfile meta "$m" --arg p "${proj[$b]-}" --arg s "${s##*/}" --arg id "${p%.jsonl}" \
        --argjson mt $((now - ${t%.*})) --arg serve "$serve" "$officejq def ev: $evjq
        ;
        (\$meta[0] // {}) as \$mm | if (\$mm | type) != \"object\" then error(\"meta\") else . end | . as \$L
        | [\$L[] | select(.type == \"assistant\")] as \$A
        | ((\$mm.finished == true) or (\$A[-1].message.stop_reason? == \"end_turn\")) as \$done
        | ([\$L[] | select(.type == \"user\") | .timestamp as \$ts | .message.content? | arrays | .[] | objects | select(.type == \"tool_result\")
            | {key: (.tool_use_id | tostring), value: \$ts}] | from_entries) as \$res
        | {project: \$p, session: \$s, id: \$id, type: (\$mm.agentType // \"?\" | tostring), desc: (\$mm.description // \"\" | tostring), tool: (\$mm.toolUseId // null),
           model: ([\$A[] | .message.model? // empty] | last), finished: \$done, mt: \$mt,
           fin: (if \$done then [\$A[] | [.message.content[]? | objects | if .type == \"text\" then .text
               elif .type == \"tool_use\" and .name == \"SubagentHandback\" then (.input.message // empty) else empty end | tostring]
               | select(length > 0) | join(\" \")] | last else null end),
           ev: (if \$serve == \"\" then [] else [foreach \$L[] as \$l ({}; {p: .c, c: (\$l.timestamp // .c)}; .p)] as \$P   # \$P[i]: last timestamp before line i, one pass
             | [range(0; \$L | length) as \$i | \$L[\$i] as \$l | \$l | ev | . + {at: \$l.timestamp,
               d: (if .tid != null then (if \$res[.tid | tostring] == null then null else dsec(\$res[.tid | tostring]; \$l.timestamp) end)   # null: no result yet
                   elif \$l.type == \"assistant\" then \$P[\$i] as \$pv | (if \$pv == null then -1 else dsec(\$l.timestamp; \$pv) end)   # -1: previous line outside the tail
                   else null end)}] | .[-40:] | reverse end)}" >> "$emp" 2>/dev/null || true
    done < <(find "${bases[@]}" -maxdepth 3 -path '*/subagents/agent-*.jsonl' -mmin -1440 -printf '%T@\t%p\0' 2>/dev/null | sort -z -rn | head -z -n 24)
    # Sessions: those with employees, plus main transcripts touched in the window.
    { jq -r '[.project, .session] | @tsv' "$emp"
      while IFS= read -r -d '' f; do
        case $f in *$'\n'*|*$'\t'*) continue ;; esac
        s=${f##*/}; b=${f%/*}; printf '%s\t%s\n' "${proj[$b]-}" "${s%.jsonl}"
      done < <(find "${bases[@]}" -maxdepth 1 -name '*.jsonl' -mmin -1440 -printf '%T@\t%p\0' 2>/dev/null | sort -z -rn | head -z -n 24 | cut -z -f2-)
    } 2>/dev/null | sort -u > "$ses" || true
  fi
  local exe; exe=$(find "$logs/exec" -maxdepth 1 -name '*.jsonl' -printf '%f\n' 2>/dev/null | sed 's/\.jsonl$//' | jq -Rsc 'split("\n") | map(select(. != ""))') || exe='[]'
  # One pass over the employees: per session the toolUseId -> employee id map and the newest employee mt (manager mt when its transcript has no mtime).
  local ix; ix=$(jq -sc 'map(select(.mgr != true)) | group_by(.session) | map({key: .[0].session,
    value: {tu: (map(select(.tool != null) | {key: (.tool | tostring), value: .id}) | from_entries), mt: (map(.mt) | min)}}) | from_entries' "$emp" 2>/dev/null) || ix='{}'
  local -A has=()
  while IFS= read -r s; do [ -n "$s" ] && has[$s]=1; done < <(jq -r 'keys[] | select(test("[\t\n]") | not)' <<< "$ix" 2>/dev/null)
  while IFS=$'\t' read -r p s; do
    [ -n "$s" ] || continue
    f=$HOME/.claude/projects/$(printf '%s' "$p" | sed 's|[^A-Za-z0-9]|-|g')/$s.jsonl
    t=$(stat -c %Y -- "$f" 2>/dev/null) && [[ $t =~ ^[0-9]+$ ]] || t=""
    jq -nc --arg p "$p" --arg s "$s" --arg t "$t" --argjson now "$now" --argjson ix "$ix" --argjson exe "$exe" \
      '(if $t != "" then $now - ($t | tonumber) else $ix[$s].mt // $now end) as $mt
      | {project: $p, session: $s, kind: (if $exe | index([$s]) then "execute" else "chat" end), mt: $mt,
        status: (if $mt < 120 then "working" elif $mt < 1800 then "waiting" else "done" end), mgr: true}' >> "$emp" 2>/dev/null || true
    # Communication: Agent tasks, SendMessage and reports in the main transcript of a session that has employees. Never prompts or .command.
    [ -n "${has[$s]-}" ] && [ -r "$f" ] || continue
    tail -c 65536 "$f" | jq -Rc 'fromjson? // empty | objects' | jq -sc --arg s "$s" --argjson ix "$ix" '
      ($ix[$s].tu // {}) as $tu |
      def verdict: tostring | ascii_downcase | ((capture("(?m)^\\W*(verdict|status)\\W*:\\W*(?<v>agree-with-changes|agree|disagree|verified|rejected|completed|blocked|done)") | .v)
        // ([match("completed|verified|rejected|blocked|done")] | .[0].string) // "report");
      def hb: {from: null, to: "main", kind: "report", text: verdict};
      . as $L | ([$L[] | select(.type == "assistant") | .message.content[]? | objects | select(.type == "tool_use" and .name == "Agent") | {key: (.id | tostring), value: true}] | from_entries) as $ag
      | $L[] | .timestamp as $at | (
        if .type == "assistant" then .message.content[]? | objects | select(.type == "tool_use")
          | if .name == "Agent" then {from: "main", to: $tu[.id | tostring], kind: "task", text: (.input.description // "" | tostring)}
            elif .name == "SendMessage" then {from: "main", to: (.input.to // null), kind: "send", text: (.input.summary // "" | tostring)}   # never .input.message (body)
            else empty end
        elif .type == "user" then .message.content? | if type == "string" then select(test("\\[Subagent hand-back\\]")) | hb
          elif type == "array" then .[] | objects
            | if .type == "tool_result" and ($ag[.tool_use_id | tostring] or $tu[.tool_use_id | tostring] != null) and ((.content | tostring | test("Async agent launched")) | not)
              then {from: $tu[.tool_use_id | tostring], to: "main", kind: "report", text: (.content | verdict)}
              elif .type == "text" and (.text | tostring | test("\\[Subagent hand-back\\]")) then .text | hb
              else empty end
          else empty end
        else empty end) | {session: $s, at: $at} + .' >> "$root/office-msgs.jsonl" 2>/dev/null || true
  done < "$ses"
  jq -sc '{employees: map(select(.mgr != true) | del(.tool)), managers: map(select(.mgr == true) | del(.mgr))}' "$emp" 2>/dev/null > "$root/office-a.json" || echo '{"employees":[],"managers":[]}' > "$root/office-a.json"
  { jq -sc --slurpfile a "$root/office-a.json" '$a[0] + {msgs: .}' "$root/office-msgs.jsonl" 2>/dev/null || echo '{"employees":[],"managers":[],"msgs":[]}'; } > "$out"
  rm -f "$emp" "$ses" "$root/office-a.json" "$root/office-msgs.jsonl"
  if [ -n "${DASH_OFFICE_OUT:-}" ]; then   # mktemp: unpredictable name, mode 600
    local o; o=$(mktemp "$DASH_OFFICE_OUT.XXXXXX") && { cat "$out" > "$o" && mv -f "$o" "$DASH_OFFICE_OUT" || rm -f "$o"; }
  fi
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
  build_office "$tmp/office.json" ${paths[@]+"${paths[@]}"} || true   # best effort (errexit is off inside it): never fails the page
  [ -s "$tmp/office.json" ] || echo '{"employees":[],"managers":[],"msgs":[]}' > "$tmp/office.json" || return
  for x in bench.tsv tasks.tsv; do if [ -f "$logs/$x" ]; then cp "$logs/$x" "$tmp/$x" || return; else : > "$tmp/$x" || return; fi; done
  if ls "$tmp"/p*.json >/dev/null 2>&1; then jq -s . "$tmp"/p*.json > "$tmp/projects.json" || return; else echo '[]' > "$tmp/projects.json" || return; fi

  jq -nr --slurpfile projects "$tmp/projects.json" --slurpfile errs "$tmp/errs.jsonl" --slurpfile prices "$lib/prices.json" \
    --slurpfile logs "$tmp/logs.json" --rawfile agents "$tmp/agents.txt" --slurpfile office "$tmp/office.json" \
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
