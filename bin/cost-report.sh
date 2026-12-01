#!/usr/bin/env bash
# Cost report for one project from Claude Code transcripts (main agent + every subagent run).
# Usage: cost-report.sh [project_dir] [--since T] [--until T] > cost-report.md      (default: current directory)
#   --since/--until keep only messages timestamped in [since, until) and task commits in that range (one milestone).
#   T is anything `date -d` reads; without a zone it is local time. No flags = the whole project.
# Needs jq. Reads ~/.claude/projects/<encoded project path>/ — makes no API calls.
set -euo pipefail
lib="$(cd "$(dirname "$(readlink -f "$0")")/../lib" && pwd)"
pd=.; since=""; until=""; fmt=md   # --json: same data as one JSON object
while [ $# -gt 0 ]; do
  case "$1" in
    --json) fmt=json; shift ;;
    --since|--until) [ $# -ge 2 ] || { echo "$1 needs a time" >&2; exit 2; }
      t=$(date -u -d "$2" +%FT%TZ) || { echo "bad time for $1: $2" >&2; exit 2; }
      if [ "$1" = --since ]; then since=$t; else until=$t; fi; shift 2 ;;
    *) pd=$1; shift ;;
  esac
done
dir=$(cd "$pd" && pwd -P)
# Warn when an earlier milestone report ends after --since (double-counted range). project-cost-report-* covers all, skipped;
# a report without a Generated line (e.g. the file this run's stdout is redirected to) is skipped.
if [ -n "$since" ]; then
  for r in "$dir"/docs/*-cost-report-*.md; do
    case ${r##*/} in project-cost-report-*) continue ;; esac
    [ -f "$r" ] || continue
    g=$(sed -n 's/^Generated \([^ ]*\).*/\1/p' "$r" | head -1); [ -n "$g" ] || continue
    e=$(sed -n 's/^_Range: since .* · until \([^_]*\)_$/\1/p' "$r" | tail -1)
    if [ -z "$e" ] || [ "$e" = - ]; then e=$g; fi
    if [ "$(date -u -d "$e" +%s 2>/dev/null || echo 0)" -gt "$(date -u -d "$since" +%s)" ]; then
      echo "cost-report: warning: --since $since overlaps $r (ends $e)" >&2; fi
  done
fi
base="$HOME/.claude/projects/$(printf '%s' "$dir" | sed 's|[^A-Za-z0-9]|-|g')"  # Claude Code maps every non-alphanumeric char (/ . _ …) to -
[ -d "$base" ] || { echo "No Claude Code transcripts for $dir (looked in $base)" >&2; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

# One run record per transcript file. `fromjson?` skips a half-written last line.
summ_raw() { # file session agent desc main(true|false)
  # Time filter on message timestamps, fraction dropped so the string compare is exact; lines without one are kept.
  jq -cR 'fromjson? // empty' "$1" | jq -cs -L "$lib" --arg s "$2" --arg a "$3" --arg d "$4" --argjson main "$5" --arg id "$(basename "$1" .jsonl)" --arg since "$since" --arg until "$until" \
    'include "pricing"; map(select((.timestamp | type) != "string" or (.timestamp | sub("\\.[0-9]+"; "")) as $t
      | ($since == "" or $t >= $since) and ($until == "" or $t < $until))) | run_summary($main) | . + {session: $s, agent: $a, desc: $d, id: $id}'
}

# DASH_CACHE=<dir>: reuse a transcript's summary while path/size/mtime/range/price files are unchanged (dashboard --serve); v2 = record format (bump when summ_raw fields change)
hits=0; misses=0
if [ -n "${DASH_CACHE:-}" ]; then umask 077; mkdir -p "$DASH_CACHE"; chmod 700 "$DASH_CACHE"; fi
summ() {
  [ -n "${DASH_CACHE:-}" ] || { summ_raw "$@"; return; }
  local k c t
  k=$(printf '%s\n' v2 "$*" "$(stat -c '%s %y' "$1")" "$since" "$until" "$(stat -c %y "$lib/prices.json" "$lib/pricing.jq")" | sha1sum | cut -d' ' -f1)
  c=$DASH_CACHE/$k
  if [ -f "$c" ]; then hits=$((hits+1))
  else misses=$((misses+1)); t=$(mktemp "$DASH_CACHE/.tmp.XXXXXX"); summ_raw "$@" > "$t" || { rm -f "$t"; return 1; }; mv "$t" "$c"; fi
  echo "$k" >> "$DASH_CACHE/used"   # dashboard --serve prunes entries missing from this list after each tick
  cat "$c"
}

{
  for f in "$base"/*.jsonl; do
    [ -f "$f" ] || continue
    s=$(basename "$f" .jsonl)
    summ "$f" "$s" main "" true
    for a in "$base/$s"/subagents/agent-*.jsonl; do
      [ -f "$a" ] || continue
      m="${a%.jsonl}.meta.json"
      summ "$a" "$s" "$(jq -r '.agentType // "?"' "$m" 2>/dev/null || echo '?')" "$(jq -r '.description // ""' "$m" 2>/dev/null)" false
    done
  done
} > "$tmp/runs.jsonl"
[ -z "${DASH_CACHE:-}" ] || printf 'hits %d misses %d\n' "$hits" "$misses" >> "$DASH_CACHE/stats"

# Workflow version per session: stamped by hooks/active-plan.sh (SessionStart); sessions from before stamping
# get the workflow commit that was HEAD at their start (inferred: misses uncommitted edits and branch switches).
log="$HOME/.claude/logs/workflow-version.log"
{ [ -f "$log" ] && cat "$log"; true; } | jq -Rs 'split("\n") | map(split("\t") | select(length >= 7)
  | {session: .[1], v: (.[4] + (if .[6] == "dirty" then "+dirty" else "" end))})' > "$tmp/stamps.json"
git -C "$lib/.." log --format='%ct %h' 2>/dev/null | jq -Rs 'split("\n") | map(select(. != "") | split(" ") | {t: (.[0] | tonumber), h: .[1]})' > "$tmp/commits.json"

# Task commits come from the PROJECT's history (not the workflow repo); no repo -> empty -> outcomes show "-".
git -C "$dir" log --all --no-merges ${since:+--since="$since"} ${until:+--until="$until"} --numstat --format='%x1e%H%x1f%ct%x1f%B%x1f' > "$tmp/git.txt" 2>/dev/null || : > "$tmp/git.txt"

jq -rs --arg fmt "$fmt" --arg project "$dir" --rawfile git "$tmp/git.txt" --slurpfile stamps "$tmp/stamps.json" --slurpfile commits "$tmp/commits.json" \
  -f "$lib/report.jq" "$tmp/runs.jsonl"
# The range a later milestone report starts from (its --since = this until, else this report's Generated).
[ -z "$since$until" ] || [ "$fmt" = json ] || printf '\n_Range: since %s · until %s_\n' "${since:--}" "${until:--}"
