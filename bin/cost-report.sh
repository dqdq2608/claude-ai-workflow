#!/usr/bin/env bash
# Cost report for one project from Claude Code transcripts (main agent + every subagent run).
# Usage: cost-report.sh [project_dir] > cost-report.md      (default: current directory)
# Needs jq. Reads ~/.claude/projects/<encoded project path>/ — makes no API calls.
set -euo pipefail
lib="$(cd "$(dirname "$(readlink -f "$0")")/../lib" && pwd)"
dir=$(cd "${1:-.}" && pwd -P)
base="$HOME/.claude/projects/$(printf '%s' "$dir" | sed 's|[^A-Za-z0-9]|-|g')"  # Claude Code maps every non-alphanumeric char (/ . _ …) to -
[ -d "$base" ] || { echo "No Claude Code transcripts for $dir (looked in $base)" >&2; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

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
} > "$tmp/runs.jsonl"

# Workflow version per session: stamped by hooks/active-plan.sh (SessionStart); sessions from before stamping
# get the workflow commit that was HEAD at their start (inferred: misses uncommitted edits and branch switches).
log="$HOME/.claude/logs/workflow-version.log"
{ [ -f "$log" ] && cat "$log"; true; } | jq -Rs 'split("\n") | map(split("\t") | select(length >= 7)
  | {session: .[1], v: (.[4] + (if .[6] == "dirty" then "+dirty" else "" end))})' > "$tmp/stamps.json"
git -C "$lib/.." log --format='%ct %h' 2>/dev/null | jq -Rs 'split("\n") | map(select(. != "") | split(" ") | {t: (.[0] | tonumber), h: .[1]})' > "$tmp/commits.json"

# Task commits come from the PROJECT's history (not the workflow repo); no repo -> empty -> outcomes show "-".
git -C "$dir" log --all --no-merges --numstat --format='%x1e%H%x1f%ct%x1f%B%x1f' > "$tmp/git.txt" 2>/dev/null || : > "$tmp/git.txt"

jq -rs --arg project "$dir" --rawfile git "$tmp/git.txt" --slurpfile stamps "$tmp/stamps.json" --slurpfile commits "$tmp/commits.json" \
  -f "$lib/report.jq" "$tmp/runs.jsonl"
