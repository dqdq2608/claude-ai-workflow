#!/usr/bin/env bash
# SubagentStop hook: append one line per finished subagent to ~/.claude/logs/agents.log
# Format: time | project | agent type | model(s) | in/out tokens | duration | description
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

# Dedupe assistant messages by id: one API response can span several transcript lines.
stats=$(jq -rs '
  [ .[] | select(.type=="assistant" and .message.id != null) ] | unique_by(.message.id) as $m
  | ($m | map(.message.model) | unique | join(",")) as $models
  | ($m | map(.message.usage | (.input_tokens//0)+(.cache_creation_input_tokens//0)+(.cache_read_input_tokens//0)) | add // 0) as $in
  | ($m | map(.message.usage.output_tokens//0) | add // 0) as $out
  | ([ .[] | .timestamp // empty ] | if length>1 then ((last|sub("\\.[0-9]+Z$";"Z")|fromdate) - (first|sub("\\.[0-9]+Z$";"Z")|fromdate)) else 0 end) as $dur
  | "\($models)\t\($in)\t\($out)\t\($dur)"' "$t" 2>/dev/null)
IFS=$'\t' read -r models tin tout dur <<<"$stats"

line "$(printf '%-24s in=%-8s out=%-7s %4ss  %s' "${models:-?}" "${tin:-0}" "${tout:-0}" "${dur:-0}" "$desc")"
exit 0
