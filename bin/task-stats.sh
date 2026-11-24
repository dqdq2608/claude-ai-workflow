#!/usr/bin/env bash
# Per-task cost statistics: task commits (Task: trailer) joined with ~/.claude/logs/agents.log.
# Usage: task-stats.sh <project_dir>... [--wf V]      (default: current directory)
# Upserts ~/.claude/logs/tasks.tsv (tokens only; $ is priced at query time with lib/pricing.jq).
set -euo pipefail
lib="$(cd "$(dirname "$(readlink -f "$0")")/../lib" && pwd)"
logs="$HOME/.claude/logs"; tsv="$logs/tasks.tsv"
dirs=(); wf=""
while [ $# -gt 0 ]; do
  case "$1" in --wf) wf="${2:?--wf needs a value}"; shift 2 ;; *) dirs+=("$1"); shift ;; esac
done
[ ${#dirs[@]} -gt 0 ] || dirs=(.)
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$logs"; touch "$logs/agents.log" "$logs/workflow-version.log"
hdr=$'project_path\tsession\ttask\tattempts\treview\tfiles\tlines\twf\truns'
paths=()

# shortcut: one commit per (session, task) is used (the newest); runs are joined by project + task id, not session.
for d in "${dirs[@]}"; do
  p=$(cd "$d" 2>/dev/null && pwd -P) || continue
  paths+=("$p")
  git -C "$p" log --all --no-merges --numstat --format='%x1e%H%x1f%B%x1f' > "$tmp/git" 2>/dev/null || : > "$tmp/git"
  jq -nr --arg proj "$p" --arg name "$(basename "$p")" --rawfile git "$tmp/git" \
    --rawfile log "$logs/agents.log" --rawfile wf "$logs/workflow-version.log" '
    ($wf | split("\n") | map(split("\t") | select(length >= 7)
       | {key: .[1], value: (.[4] + (if .[6] == "dirty" then "+dirty" else "" end))}) | from_entries) as $w
    | ([ $log | split("\n")[]
         | capture("^\\S+ \\S+\\s+(?<p>\\S+)\\s+\\S+\\s+(?<m>\\S+)\\s+in=(?<in>[0-9]+)\\s+(cw=(?<cw>[0-9]+)\\s+cr=(?<cr>[0-9]+)\\s+)?out=(?<out>[0-9]+)\\s+(\\$\\S+\\s+)?[0-9]+s\\s+(Review\\s+)?(?<t>T[0-9]+)\\b")
         | select(.p == $name) ] | unique   # SubagentStop can log a run twice
       | group_by(.t) | map({key: .[0].t, value: (map("\(.m):\(.in):\(.cw // 0):\(.cr // 0):\(.out)") | join(";"))}) | from_entries) as $runs
    | [ $git | split("\u001e")[] | split("\u001f") | select(length >= 3) | .[1] as $b | select($b | test("(?m)^Task: "))
        | { t: ($b | capture("(?m)^Task: *(?<x>\\S+)").x),
            s: (($b | capture("(?m)^Session: *(?<x>\\S+)").x) // "-"),
            a: (($b | capture("(?m)^Attempts: *(?<x>[0-9]+)").x) // "1"),
            r: (($b | capture("(?m)^Review: *(?<x>\\S+)").x) // "-"),
            n: (.[2] | split("\n") | map(select(test("^[0-9-]+\t")) | split("\t")))} ]
    | group_by([.s, .t]) | map(.[0])[]
    | [$proj, .s, .t, .a, .r, (.n | length), (.n | map((.[0] | tonumber? // 0) + (.[1] | tonumber? // 0)) | add // 0),
       ($w[.s] // "-"), ($runs[.t] // "")] | join("\t")' >> "$tmp/new"
done
touch "$tmp/new"
[ ${#paths[@]} -gt 0 ] || { echo "no task history yet"; exit 0; }

# Upsert: key = project_path+session+task, newest row wins.
{ echo "$hdr"
  [ -f "$tsv" ] && awk -F'\t' 'NR==FNR { k[$1 FS $2 FS $3]; next } FNR > 1 && !(($1 FS $2 FS $3) in k)' "$tmp/new" "$tsv"
  cat "$tmp/new"; } > "$tmp/out"
mv "$tmp/out" "$tsv"

printf '%s\n' "${paths[@]}" | jq -Rs 'split("\n") | map(select(. != ""))' > "$tmp/paths.json"
jq -rRs -L "$lib" --slurpfile paths "$tmp/paths.json" --arg wf "$wf" '
  include "pricing";
  def usd: split(";") | map(select(. != "") | split(":") | . as $r | price_at($r[0]; null) as $p
      | if $p == null then 0 else (($r[1] | tonumber) * $p.input + ($r[2] | tonumber) * $p.cw5m
          + ($r[3] | tonumber) * $p.cache_read + ($r[4] | tonumber) * $p.output) / 1e6 end) | add // 0;
  def models: split(";") | map(select(. != "") | split(":")[0]) | unique | join(",") | if . == "" then "-" else . end;
  def nr($s; $q): $s[((($s | length) * $q / 100 | ceil) - 1)];
  def d: "$" + (. * 10000 | round / 10000 | tostring);
  [ split("\n")[1:][] | select(. != "") | split("\t") | select(.[0] as $p | $paths[0] | index($p))
    | select($wf == "" or .[7] == $wf)
    | { cls: ((.[5] | tonumber) as $f | (if $f <= 3 then "S" elif $f <= 8 then "M" else "L" end)
              + " / " + (if (.[4] | ascii_downcase) == "self" then "low" else "high" end) + " risk"),
        m: (.[8] | models), fpa: (.[3] == "1"), usd: (.[8] | usd) } ] as $t
  | if ($t | length) == 0 then "no task history yet" else
    $t | group_by(.cls)[] | "### \(.[0].cls)\n\n| models | n | FPA | p25 $ | p50 $ | p75 $ | note |\n|---|---|---|---|---|---|---|",
      (group_by(.m)[] | (map(.usd) | sort) as $s | length as $n
        | "| \(.[0].m) | \($n) | \(map(select(.fpa)) | length * 100 / $n | round)% | \(nr($s; 25) | d) | \(nr($s; 50) | d) | \(nr($s; 75) | d) | \(if $n < 10 then "low data" else "" end) |"), "" end
' "$tsv"
