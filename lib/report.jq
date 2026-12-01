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
# Task key of a subagent run: its T<n> prefix, else the whole description.
def tkey: ((.desc | capture("^(?<id>T[0-9]+)\\b") | .id)?) // .desc;
def attempt: ((.desc | capture("\\b(?:a|attempt )(?<k>[0-9]+)\\b"; "i") | .k | tonumber)?) // 1;
def nul(f): if . == null then "-" else f end;

# Task commits from `git log --all --no-merges --numstat` (records \u001e, fields \u001f: sha, ctime, body, numstat).
def parse_git: [ $git | split("\u001e")[] | select(length > 0) | split("\u001f")
  | ([.[2] | split("\n")[] | capture("^(?<k>Session|Task|Attempts|Fixes): *(?<v>.*)$")]) as $tr
  | { h: .[0], t: (.[1] | tonumber), task: ([$tr[] | select(.k == "Task")] | length > 0),
      session: ([$tr[] | select(.k == "Session") | .v | gsub("\\s+$"; "")] | first),
      attempts: (([$tr[] | select(.k == "Attempts") | .v | tonumber?] | first) // 1),
      refs: ([$tr[] | select(.k == "Fixes") | .v | gsub("\\s+$"; "") | select(length >= 7)] + [.[2] | scan("This reverts commit ([0-9a-f]{7,40})") | .[0]]),
      l: ([.[3] | split("\n")[] | split("\t") | select(length >= 3) | ((.[0] | tonumber? // 0) + (.[1] | tonumber? // 0))] | add // 0) } ];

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
    | ($start | if . == "" then null else epoch end) as $t0
    | ([.[] | select(.start != "") | (.start | epoch) + .dur] | max) as $end
    | { s: $s, start: $start, t0: $t0, e: $end, wall: (if $t0 == null then 0 else $end - $t0 end),
        rr: ($sb | group_by(.agent + "|" + tkey) | map(sort_by(.start) | .[1:] | sum(.usd // 0)) | add // 0),
        wf: (if ($vs | length) > 0 then ($vs | join(" → "))
             elif $start == "" then "?"
             else ($start | epoch) as $e | ([$C[] | select(.t <= $e)] | first | if . then "≈\(.h)" else "?" end) end),
        usd: sum(.usd // 0), main: ($mn | agg | .usd), sub: ($sb | agg),
        calls: ($mn | sum(.calls)), cr: ($mn | sum(.cr)), bash: ($mn | sum(.bash // 0)),
        compacts: ($mn | sum(.compacts // 0)), hb: ($mn | sum(.handbacks // 0)), hb_tok: ($mn | sum(.handback_tok // 0)),
        tasks: ($sb | map(select(.agent == "implementer") | .desc) | unique | length) }
  ) | sort_by(.start)) as $sessions
| parse_git as $git_all
# Task commit -> session: Session trailer, else the session whose window holds the commit time, else the latest one started before; none -> dropped.
| ([$sessions[] | select(.t0 != null)]) as $ss
| ([$git_all[] | select(.task) | . as $c
    | ([$ss[] | select(.s == $c.session)] | first) // ([$ss[] | select(.t0 <= $c.t and $c.t <= .e)] | first) // ([$ss[] | select(.t0 <= $c.t)] | last)
    | select(. != null) | {wf, c: ($c + {rev: ([$git_all[].refs[] as $r | select($c.h | startswith($r))] | length > 0)})}]) as $tc
| ($sessions | group_by(.wf) | map(
    .[0].wf as $w | [$tc[] | select(.wf == $w) | .c] as $cs
    | { wf: $w, start: (map(.start) | min), n: length, usd: sum(.usd), main: sum(.main), rr: sum(.rr), wall: sum(.wall),
        N: ($cs | length), L: ($cs | sum(.l)), fp: ($cs | map(select(.attempts == 1)) | length), e: ($cs | map(select(.rev)) | length) }
    | . + { C: (if .N > 0 then .usd / .N else null end), Cn: (if .L > 0 then .usd / (.L / 100) else null end),
            FPA: (if .N > 0 then .fp / .N else null end), R: (if .usd > 0 then .rr / .usd else null end),
            M: (if .N > 0 then .main / .N else null end), E: (if .N > 0 then .e / .N else null end), T: (if .N > 0 then .wall / .N else null end) }
  ) | sort_by(.start)) as $outc
| (if ($outc | length) < 2 then "no verdict (needs two workflow versions)"
   else $outc[-2] as $o | $outc[-1] as $n | "\($o.wf) → \($n.wf): " +
     (if $o.N < 3 or $n.N < 3 then "inconclusive (N<3)"
      elif $o.Cn == null or $n.Cn == null then "inconclusive (L=0)"
      elif $n.FPA < $o.FPA - 0.05 - 1e-9 or $n.E > $o.E + 1e-9 then "worse"
      elif $n.Cn <= 0.9 * $o.Cn + 1e-9 then "better" else "no clear change" end) end) as $verdict
| ($runs | map(select(.agent != "main"))) as $subs
| ($runs | map(select(.usd == null)) | length) as $unknown
| if $fmt == "json" then
  {project: $project, runs: $runs, sessions: $sessions, outcomes: $outc, verdict: $verdict, task_commits: [$tc[] | {wf, c}], unknown_price_runs: $unknown}
else [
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
  "| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |",
  "|---|---|---|---|---|---|---|---|---|---|",
  ($subs | sort_by(-(.usd // 0)) | .[:10][]
    | "| \(.agent) | \(.desc | cell) | \(attempt) | \(.verdict // "-") | \(.model) | \(.calls) | \(.cr | k) | \(.out | k) | \(.usd | usd) | \(.dur)s |"),
  "",
  "## Signals",
  "- Cache hit ratio (cache read / all input): \($T.cr | pct($T.in + $T.cw + $T.cr))",
  "- Output share of cost: \($T.usd_out | pct($T.usd))",
  "- Cache write share of input tokens: \($T.cw | pct($T.in + $T.cw + $T.cr))",
  "- Subagent runs with > 50 API calls (possible looping/polling): \($subs | map(select(.calls > 50)) | length)",
  "- Repeated agent+task (possible rejected attempts): " + ($subs | group_by(.session + "|" + .agent + "|" + (((.desc | capture("^(?<id>T[0-9]+)\\b") | .id)?) // .desc)) | map(select(length > 1) | "\(.[0].agent) “\(.[0].desc | cell)” ×\(length)") | if length == 0 then "none" else join("; ") end),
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
  "## Outcomes by workflow version",
  "Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.",
  "",
  "| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |",
  "|---|---|---|---|---|---|---|---|---|---|---|---|",
  ($outc[]
    | "| \(.wf) | \(.n) | \(.usd | usd) | \(.N) | \(.L) | \(.C | nul(usd)) | \(.Cn | nul(usd)) | \(.FPA | nul(pct(1))) | \(.R | nul(pct(1))) | \(.M | nul(usd)) | \(.E | nul(pct(1))) | \(.T | nul("\(round)s")) |"),
  "",
  "N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.",
  "",
  "**Verdict (indicative):** \($verdict)",
  "",
  "_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._",
  "",
  "## Sessions",
  "| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |",
  "|---|---|---|---|---|---|---|---|---|",
  ($sessions[]
    | "| \(.s[0:8]) | \(.start[0:16]) | \(.wf) | \(.main | usd) | \(.sub.usd | usd) | \(.sub.runs) | \(.calls) | \(.bash) | \(.compacts) |"),
  "",
  "_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._"
] | .[]
end
