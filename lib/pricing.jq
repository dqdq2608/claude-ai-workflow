# Shared pricing for hooks/log-subagent.sh and bin/cost-report.sh.
# $/MTok [input, cache_read, output], Anthropic first-party prices as of 2026-11-03.
# Cache write = input x1.25 (5m TTL) or x2 (1h TTL).
# shortcut: matches model family only (older Opus/Sonnet/Haiku versions priced differently), ignores fast mode
# and Haiku's >100K-prompt tier; update this table when prices or models change.
def price: if . == "<synthetic>" then [0, 0, 0]  # client-side message (e.g. usage-limit notice), no API call
  elif test("opus") then [4, 0.20, 20]
  elif test("sonnet") then [2, 0.10, 10]
  elif test("haiku") then [0.10, 0.01, 0.50]
  else null end;

# Cost in $ of one assistant message object (.model, .usage); null if model unknown.
def msg_cost: . as $x | ($x.model | price) as $p
  | if $p == null then null else
      ( ($x.usage.input_tokens // 0) * $p[0]
      + ($x.usage.cache_creation.ephemeral_5m_input_tokens // $x.usage.cache_creation_input_tokens // 0) * $p[0] * 1.25
      + ($x.usage.cache_creation.ephemeral_1h_input_tokens // 0) * $p[0] * 2
      + ($x.usage.cache_read_input_tokens // 0) * $p[1]
      + ($x.usage.output_tokens // 0) * $p[2] ) / 1e6 end;

# Output-token part of the cost only.
def msg_out_cost: (.model | price) as $p | if $p == null then 0 else (.usage.output_tokens // 0) * $p[2] / 1e6 end;

def ts: sub("\\.[0-9]+Z$"; "Z") | fromdate;

# Summarize one transcript (slurped array of lines) into a run record.
# $main=true keeps only non-sidechain messages (main agent file).
def run_summary($main):
  [ .[] | select(($main | not) or ((.isSidechain // false) | not)) ] as $all
  | [ $all[] | select(.type == "assistant") | .message.content[]? | select(.type == "tool_use") ] as $uses
  | ($uses | map(select(.name == "Agent") | {key: .id, value: true}) | from_entries) as $agent_ids
  # Subagent reports reaching this agent: foreground Agent tool results + background hand-back messages.
  | [ $all[] | select(.type == "user" and (.isCompactSummary | not)) | .message.content
      | if type == "string" then select(test("\\[Subagent hand-back\\]")) | length
        else .[] | if .type == "tool_result" and $agent_ids[.tool_use_id] and ((.content | tostring | test("Async agent launched")) | not)
            then (.content | tostring | length)
          elif .type == "text" and (.text | test("\\[Subagent hand-back\\]")) then (.text | length)
          else empty end end ] as $hb
  | [ $all[] | select(.type == "assistant" and .message.id != null) ]
  | unique_by(.message.id) as $m
  | [ .[] | .timestamp // empty ] as $t
  # Verdict word in the last assistant report (text or SubagentHandback message); first one by position, else "-".
  | ([ $all[] | select(.type == "assistant") | [.message.content[]? | if .type == "text" then .text
        elif .type == "tool_use" and .name == "SubagentHandback" then (.input.message // empty | tostring) else empty end]
      | select(length > 0) | join(" ") ] | last // "") as $lt
  | if ($m | length) == 0 then empty else {
      calls: ($m | length),
      model: ($m | group_by(.message.model) | max_by(length) | .[0].message.model),
      models: ($m | map(.message.model) | unique | join(",")),
      in:  ($m | map(.message.usage.input_tokens // 0) | add),
      cw:  ($m | map(.message.usage.cache_creation_input_tokens // 0) | add),
      cr:  ($m | map(.message.usage.cache_read_input_tokens // 0) | add),
      out: ($m | map(.message.usage.output_tokens // 0) | add),
      usd: ($m | map(.message | msg_cost) | if any(.[]; . == null) then null else add end),
      usd_out: ($m | map(.message | msg_out_cost) | add),
      bash: ($uses | map(select(.name == "Bash")) | length),
      compacts: ($all | map(select(.subtype == "compact_boundary")) | length),
      handbacks: ($hb | length),
      handback_tok: (($hb | add // 0) / 4 | floor),   # estimate: chars / 4
      # A `verdict:`/`status:` line of the agent's return format wins; else first keyword in the prose.
      verdict: ($lt | ascii_downcase | (capture("(?m)^\\W*(verdict|status)\\W*:\\W*(?<v>agree-with-changes|agree|disagree|verified|rejected|completed|blocked)") | .v)
                // ([match("verified|rejected|completed|blocked")] | .[0].string) // "-"),
      start: ($t | first // ""),
      dur: (if ($t | length) > 1 then (($t | last | ts) - ($t | first | ts)) else 0 end)
    } end;
