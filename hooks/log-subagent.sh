#!/usr/bin/env bash
# SubagentStop hook: append one line per finished subagent to ~/.claude/logs/agents.log
# Format: time | project | agent | model(s) | in (fresh) | cw (cache write) | cr (cache read) | out | $ cost | duration | description
# Never blocks Claude: always exits 0.
log_dir="$HOME/.claude/logs"
mkdir -p "$log_dir"
in=$(cat)
printf '%s\n' "$in" > "$log_dir/last-subagent-hook.json"   # raw payload, for debugging

field() { jq -r ".$1 // empty" <<<"$in" 2>/dev/null; }
project=$(basename "$(field cwd)")
type=$(field agent_type)
t=$(field agent_transcript_path)
if [ -z "$t" ]; then
  # Older payloads without agent_transcript_path: newest subagent transcript of this session
  s=$(field transcript_path)
  t=$(ls -t "${s%.jsonl}/subagents/"agent-*.jsonl 2>/dev/null | head -1)
fi

line() { printf '%s  %-14s %-18s %s\n' "$(date '+%F %T')" "${project:-?}" "${type:-internal}" "$1" >> "$log_dir/agents.log"; }

# Internal agents (no type, transcript not persisted) still get a line, without stats.
[ -f "$t" ] || { line "(no transcript) id=$(field agent_id)"; exit 0; }

meta="${t%.jsonl}.meta.json"
[ -n "$type" ] || type=$(jq -r '.agentType // empty' "$meta" 2>/dev/null)
desc=$(jq -r '.description // ""' "$meta" 2>/dev/null)

# Prices and token math live in lib/pricing.jq (shared with bin/cost-report.sh).
lib="$(dirname "$(readlink -f "$0")")/../lib"
stats=$(jq -cR 'fromjson? // empty' "$t" 2>/dev/null | jq -rs -L "$lib" 'include "pricing"; run_summary(false)
  | "\(.models)\t\(.in)\t\(.cw)\t\(.cr)\t\(.out)\t\(if .usd == null then "?" else (.usd * 10000 | round / 10000) end)\t\(.dur)"' 2>/dev/null)
IFS=$'\t' read -r models tin tcw tcr tout usd dur <<<"$stats"

line "$(printf '%-18s in=%-6s cw=%-8s cr=%-9s out=%-7s $%-8s %4ss  %s' "${models:-?}" "${tin:-0}" "${tcw:-0}" "${tcr:-0}" "${tout:-0}" "${usd:-?}" "${dur:-0}" "$desc")"
exit 0
