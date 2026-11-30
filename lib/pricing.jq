# Shared pricing for hooks/log-subagent.sh, bin/cost-report.sh and bin/task-stats.sh.
# Prices live in lib/prices.json (rows {model,since,input,cw5m,cw1h,cache_read,output}, $ per 1M tokens); none here.
import "prices" as $prices;

# Price row of a model at time $ts (ISO string, or null = newest row); null if unknown.
# Dated IDs (-YYYYMMDD) match the undated model. An unknown model falls back to its family:opus|sonnet|haiku row.
def price_at($m; $ts):
  if $m == "<synthetic>" then {input: 0, cw5m: 0, cw1h: 0, cache_read: 0, output: 0}  # client-side message, no API call
  else
    ($m // "" | sub("-[0-9]{8}$"; "")) as $id
    | ($prices[0] | map(select(.model == $id))) as $exact
    | (if ($exact | length) > 0 then $exact
       else $prices[0] | map(select(.model as $f | ($f | startswith("family:")) and ($id | contains($f[7:])))) end) as $rows
    | if ($rows | length) == 0 then null
      else ($rows | sort_by(.since)) as $r
        | if $ts == null then $r[-1]
          else ([ $r[] | select(.since <= $ts[0:10]) ] | last) // $r[0] end
      end
  end;

# Cost in $ of one assistant message object (.model, .usage) priced at $ts; null if model unknown.
def msg_cost($ts): . as $x | price_at($x.model; $ts) as $p
  | if $p == null then null else
      ( ($x.usage.input_tokens // 0) * $p.input
      + ($x.usage.cache_creation.ephemeral_5m_input_tokens // $x.usage.cache_creation_input_tokens // 0) * $p.cw5m
      + ($x.usage.cache_creation.ephemeral_1h_input_tokens // 0) * $p.cw1h
      + ($x.usage.cache_read_input_tokens // 0) * $p.cache_read
      + ($x.usage.output_tokens // 0) * $p.output ) / 1e6 end;

# Output-token part of the cost only.
def msg_out_cost($ts): price_at(.model; $ts) as $p | if $p == null then 0 else (.usage.output_tokens // 0) * $p.output / 1e6 end;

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
      cw5m: ($m | map(.message.usage | .cache_creation.ephemeral_5m_input_tokens // .cache_creation_input_tokens // 0) | add),   # same precedence as msg_cost
      cw1h: ($m | map(.message.usage.cache_creation.ephemeral_1h_input_tokens // 0) | add),
      think: ($m | map(.message.usage.output_tokens_details.thinking_tokens // 0) | add),
      tools: ($uses | length),
      usd: ($m | map(.timestamp as $ts | .message | msg_cost($ts)) | if any(.[]; . == null) then null else add end),
      usd_out: ($m | map(.timestamp as $ts | .message | msg_out_cost($ts)) | add),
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
