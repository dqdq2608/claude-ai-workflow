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

# Prices $/MTok [input, cache_read, output] from Anthropic pricing as of 2026-11-03.
# Cache write = input x1.25 (5m TTL) or x2 (1h TTL).
# shortcut: matches model family only (older Opus/Sonnet/Haiku versions priced differently), ignores fast mode
# and Haiku's >100K-prompt tier; update the table when prices or models change.
# Dedupe assistant messages by id: one API response can span several transcript lines.
stats=$(jq -rs '
  def price: if test("opus") then [4,0.20,20] elif test("sonnet") then [2,0.10,10] elif test("haiku") then [0.10,0.01,0.50] else null end;
  [ .[] | select(.type=="assistant" and .message.id != null) ] | unique_by(.message.id) as $m
  | ($m | map(.message.model) | unique | join(",")) as $models
  | ($m | map(.message.usage.input_tokens//0) | add // 0) as $in
  | ($m | map(.message.usage.cache_creation_input_tokens//0) | add // 0) as $cw
  | ($m | map(.message.usage.cache_read_input_tokens//0) | add // 0) as $cr
  | ($m | map(.message.usage.output_tokens//0) | add // 0) as $out
  | ($m | map(.message as $x | ($x.model|price) as $p | if $p == null then null else
        ( ($x.usage.input_tokens//0)*$p[0]
        + ($x.usage.cache_creation.ephemeral_5m_input_tokens // $x.usage.cache_creation_input_tokens // 0)*$p[0]*1.25
        + ($x.usage.cache_creation.ephemeral_1h_input_tokens//0)*$p[0]*2
        + ($x.usage.cache_read_input_tokens//0)*$p[1]
        + ($x.usage.output_tokens//0)*$p[2] ) / 1e6 end)) as $costs
  | (if any($costs[]; . == null) then "?" else ($costs | add // 0 | . * 10000 | round / 10000 | tostring) end) as $usd
  | ([ .[] | .timestamp // empty ] | if length>1 then ((last|sub("\\.[0-9]+Z$";"Z")|fromdate) - (first|sub("\\.[0-9]+Z$";"Z")|fromdate)) else 0 end) as $dur
  | "\($models)\t\($in)\t\($cw)\t\($cr)\t\($out)\t\($usd)\t\($dur)"' "$t" 2>/dev/null)
IFS=$'\t' read -r models tin tcw tcr tout usd dur <<<"$stats"

line "$(printf '%-18s in=%-6s cw=%-8s cr=%-9s out=%-7s $%-8s %4ss  %s' "${models:-?}" "${tin:-0}" "${tcw:-0}" "${tcr:-0}" "${tout:-0}" "${usd:-?}" "${dur:-0}" "$desc")"
exit 0
