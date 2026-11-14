#!/usr/bin/env bash
# SubagentStop hook: append one line per finished subagent to ~/.claude/logs/agents.log
# Format: time | agent type | model(s) | in/out tokens | duration | description
# Never blocks Claude: always exits 0.
log_dir="$HOME/.claude/logs"
mkdir -p "$log_dir"
in=$(cat)
printf '%s\n' "$in" > "$log_dir/last-subagent-hook.json"   # raw payload, for debugging field names

t=$(jq -r '.agent_transcript_path // empty' <<<"$in" 2>/dev/null)
if [ -z "$t" ] || [ ! -f "$t" ]; then
  # Fallback: newest subagent transcript of this session (<session>.jsonl → <session>/subagents/)
  s=$(jq -r '.transcript_path // empty' <<<"$in" 2>/dev/null)
  t=$(ls -t "${s%.jsonl}/subagents/"agent-*.jsonl 2>/dev/null | head -1)
fi
[ -f "$t" ] || { echo "$(date '+%F %T')  ?  (no subagent transcript found)" >> "$log_dir/agents.log"; exit 0; }

meta="${t%.jsonl}.meta.json"
type=$(jq -r '.agentType // "?"' "$meta" 2>/dev/null || echo "?")
desc=$(jq -r '.description // ""' "$meta" 2>/dev/null)

# Dedupe assistant messages by id: one API response can span several transcript lines.
stats=$(jq -rs '
  [ .[] | select(.type=="assistant" and .message.id != null) ] | unique_by(.message.id) as $m
  | ($m | map(.message.model) | unique | join(",")) as $models
  | ($m | map(.message.usage | (.input_tokens//0)+(.cache_creation_input_tokens//0)+(.cache_read_input_tokens//0)) | add // 0) as $in
  | ($m | map(.message.usage.output_tokens//0) | add // 0) as $out
  | ([ .[] | .timestamp // empty ] | if length>1 then ((last|sub("\\.[0-9]+Z$";"Z")|fromdate) - (first|sub("\\.[0-9]+Z$";"Z")|fromdate)) else 0 end) as $dur
  | "\($models)\t\($in)\t\($out)\t\($dur)"' "$t" 2>/dev/null)
IFS=$'\t' read -r models tin tout dur <<<"$stats"

printf '%s  %-18s %-36s in=%-8s out=%-7s %4ss  %s\n' \
  "$(date '+%F %T')" "$type" "${models:-?}" "${tin:-0}" "${tout:-0}" "${dur:-0}" "$desc" >> "$log_dir/agents.log"
exit 0
