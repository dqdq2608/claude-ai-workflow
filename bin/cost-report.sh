#!/usr/bin/env bash
# Cost report for one project from Claude Code transcripts (main agent + every subagent run).
# Usage: cost-report.sh [project_dir] > cost-report.md      (default: current directory)
# Needs jq. Reads ~/.claude/projects/<encoded project path>/ — makes no API calls.
set -euo pipefail
lib="$(cd "$(dirname "$(readlink -f "$0")")/../lib" && pwd)"
dir=$(cd "${1:-.}" && pwd -P)
base="$HOME/.claude/projects/$(printf '%s' "$dir" | sed 's|[/.]|-|g')"
[ -d "$base" ] || { echo "No Claude Code transcripts for $dir (looked in $base)" >&2; exit 1; }

# One run record per transcript file. `fromjson?` skips a half-written last line.
summ() { # file session agent desc main(true|false)
  jq -cR 'fromjson? // empty' "$1" | jq -cs -L "$lib" --arg s "$2" --arg a "$3" --arg d "$4" --argjson main "$5" \
    'include "pricing"; run_summary($main) | . + {session: $s, agent: $a, desc: $d}'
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
} | jq -rs --arg project "$dir" -f "$lib/report.jq"
