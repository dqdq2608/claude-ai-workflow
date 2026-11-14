# Input: array of run records (see run_summary in pricing.jq) + session/agent/desc. Output: markdown.
def r2: . * 100 | round / 100;
def r4: . * 10000 | round / 10000;
def usd: (. // 0) | r4 | "$\(.)";
def pct($t): if $t > 0 then ((. / $t * 100) | r2 | "\(.)%") else "-" end;
def k: if . >= 1000000 then "\(. / 1000000 | r2)M" elif . >= 1000 then "\(. / 1000 | r2)k" else "\(.)" end;
def cell: tostring | gsub("\\|"; "/") | gsub("\n"; " ");
def sum(f): map(f) | add // 0;
def agg: {
  runs: length, calls: sum(.calls), in: sum(.in), cw: sum(.cw), cr: sum(.cr), out: sum(.out),
  usd: sum(.usd // 0), usd_out: sum(.usd_out), dur: sum(.dur),
  models: (map(.models | split(",")[]) | unique | join(", "))
};

. as $runs
| ($runs | agg) as $T
| ($runs | map(select(.agent != "main"))) as $subs
| ($runs | map(select(.usd == null)) | length) as $unknown
| [
  "# Cost report — \($project)",
  "",
  "Generated \(now | todate) · Sessions: \($runs | map(.session) | unique | length) · Period: \($runs | map(.start) | map(select(. != "")) | min // "?") → \($runs | map(.start) | max // "?")",
  "",
  "**Total: \($T.usd | usd)** · Main agent: \($runs | map(select(.agent == "main")) | agg | .usd | usd) · Subagents: \($subs | agg | .usd | usd) (\($subs | length) runs)" + (if $unknown > 0 then " · ⚠️ \($unknown) runs with unknown model price (counted as $0)" else "" end),
  "",
  "## By agent",
  "| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |",
  "|---|---|---|---|---|---|---|---|---|---|---|",
  ($runs | group_by(.agent) | map({agent: .[0].agent} + agg) | sort_by(-.usd) | .[]
    | "| \(.agent) | \(.runs) | \(.models) | \(.calls) | \(.in | k) | \(.cw | k) | \(.cr | k) | \(.out | k) | \(.usd | usd) | \(.usd / .runs | usd) | \(.usd | pct($T.usd)) |"),
  "",
  "## By model",
  "| Model | Runs | API calls | cache read | out | $ | % of total |",
  "|---|---|---|---|---|---|---|",
  ($runs | group_by(.model) | map({model: .[0].model} + agg) | sort_by(-.usd) | .[]
    | "| \(.model) | \(.runs) | \(.calls) | \(.cr | k) | \(.out | k) | \(.usd | usd) | \(.usd | pct($T.usd)) |"),
  "",
  "## Top 10 subagent runs",
  "| Agent | Task | Model | API calls | cache read | out | $ | Duration |",
  "|---|---|---|---|---|---|---|---|",
  ($subs | sort_by(-(.usd // 0)) | .[:10][]
    | "| \(.agent) | \(.desc | cell) | \(.model) | \(.calls) | \(.cr | k) | \(.out | k) | \(.usd | usd) | \(.dur)s |"),
  "",
  "## Signals",
  "- Cache hit ratio (cache read / all input): \($T.cr | pct($T.in + $T.cw + $T.cr))",
  "- Output share of cost: \($T.usd_out | pct($T.usd))",
  "- Cache write share of input tokens: \($T.cw | pct($T.in + $T.cw + $T.cr))",
  "- Subagent runs with > 50 API calls (possible looping/polling): \($subs | map(select(.calls > 50)) | length)",
  "- Repeated agent+task (possible rejected attempts): " + ($subs | group_by(.agent + "|" + .desc) | map(select(length > 1) | "\(.[0].agent) “\(.[0].desc | cell)” ×\(length)") | if length == 0 then "none" else join("; ") end),
  "",
  "## Sessions",
  "| Session | Start | Main $ | Subagent $ | Subagent runs |",
  "|---|---|---|---|---|",
  ($runs | group_by(.session) | map({s: .[0].session, start: (map(.start) | min), main: (map(select(.agent == "main")) | agg | .usd), sub: (map(select(.agent != "main")) | agg), }) | sort_by(.start) | .[]
    | "| \(.s[0:8]) | \(.start[0:16]) | \(.main | usd) | \(.sub.usd | usd) | \(.sub.runs) |"),
  "",
  "_Prices: lib/pricing.jq (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown._"
] | .[]
