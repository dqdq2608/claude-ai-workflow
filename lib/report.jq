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

def epoch: sub("\\.[0-9]+Z$"; "Z") | fromdate;
def avg($n; $d): if $d > 0 then ($n / $d | round) else "-" end;

. as $runs
| ($runs | agg) as $T
| ($stamps[0] // []) as $S
| ($commits[0] // []) as $C
# One row per session: workflow version + normalized metrics of its main agent and subagents.
| ($runs | group_by(.session) | map(
    .[0].session as $s
    | (map(select(.agent == "main"))) as $mn
    | (map(select(.agent != "main"))) as $sb
    | (map(.start) | map(select(. != "")) | min // "") as $start
    | ([$S[] | select(.session == $s) | .v] | reduce .[] as $v ([]; if index([$v]) then . else . + [$v] end)) as $vs
    | { s: $s, start: $start,
        wf: (if ($vs | length) > 0 then ($vs | join(" → "))
             elif $start == "" then "?"
             else ($start | epoch) as $e | ([$C[] | select(.t <= $e)] | first | if . then "≈\(.h)" else "?" end) end),
        usd: sum(.usd // 0), main: ($mn | agg | .usd), sub: ($sb | agg),
        calls: ($mn | sum(.calls)), cr: ($mn | sum(.cr)), bash: ($mn | sum(.bash // 0)),
        compacts: ($mn | sum(.compacts // 0)), hb: ($mn | sum(.handbacks // 0)), hb_tok: ($mn | sum(.handback_tok // 0)),
        tasks: ($sb | map(select(.agent == "implementer") | .desc) | unique | length) }
  ) | sort_by(.start)) as $sessions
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
  "- Repeated agent+task (possible rejected attempts): " + ($subs | group_by(.agent + "|" + (((.desc | capture("^(?<id>T[0-9]+)\\b") | .id)?) // .desc)) | map(select(length > 1) | "\(.[0].agent) “\(.[0].desc | cell)” ×\(length)") | if length == 0 then "none" else join("; ") end),
  "",
  "## By workflow version",
  "Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.",
  "",
  "| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |",
  "|---|---|---|---|---|---|---|---|---|---|---|---|",
  ($sessions | group_by(.wf) | map({wf: .[0].wf, n: length, start: (map(.start) | min), usd: sum(.usd), tasks: sum(.tasks), calls: sum(.calls), cr: sum(.cr),
      bash: sum(.bash), compacts: sum(.compacts), hb: sum(.hb), hb_tok: sum(.hb_tok)}) | sort_by(.start) | .[]
    | "| \(.wf) | \(.n) | \(.usd | usd) | \(.tasks) | \(if .tasks > 0 then (.usd / .tasks | usd) else "-" end) | \(.calls) | \(avg(.calls; .tasks)) | \(avg(.cr; .calls) | if type == "number" then k else . end) | \(.bash) | \(.compacts) | \(.hb) | \(avg(.hb_tok; .hb)) |"),
  "",
  "## Sessions",
  "| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |",
  "|---|---|---|---|---|---|---|---|---|",
  ($sessions[]
    | "| \(.s[0:8]) | \(.start[0:16]) | \(.wf) | \(.main | usd) | \(.sub.usd | usd) | \(.sub.runs) | \(.calls) | \(.bash) | \(.compacts) |"),
  "",
  "_Prices: lib/pricing.jq (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._"
] | .[]
