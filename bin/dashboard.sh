#!/usr/bin/env bash
# Static HTML dashboard over the cost reports of several projects.
# Usage: dashboard.sh [project_dir...] [--since T] > dashboard.html
#   Default projects: unique cwds in ~/.claude/logs/workflow-version.log, minus benchmark dirs and dirs that no longer exist.
# Needs jq. Every $ is computed from transcript tokens (cost-report.sh --json); agents.log is never read.
# DASH_NOW fixes the generated-time stamp (deterministic output).
set -euo pipefail
here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"; lib="$here/../lib"
logs="$HOME/.claude/logs"
dirs=(); since=""
while [ $# -gt 0 ]; do
  case "$1" in
    --since) [ $# -ge 2 ] || { echo "--since needs a time" >&2; exit 2; }
      date -u -d "$2" >/dev/null 2>&1 || { echo "bad time for --since: $2" >&2; exit 2; }; since=$2; shift 2 ;;
    *) dirs+=("$1"); shift ;;
  esac
done
if [ ${#dirs[@]} -eq 0 ] && [ -f "$logs/workflow-version.log" ]; then
  while IFS= read -r d; do
    case "$d" in "$logs"/bench/*) continue ;; esac
    [ -n "$d" ] && [ -d "$d" ] && dirs+=("$d")
  done < <(cut -f4 "$logs/workflow-version.log" | sort -u)
fi
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT

paths=()
for d in ${dirs[@]+"${dirs[@]}"}; do p=$(cd "$d" 2>/dev/null && pwd -P) && paths+=("$p"); done
n=0
while IFS= read -r p; do
  [ -n "$p" ] || continue
  n=$((n+1)); f=$(printf '%s/p%04d' "$tmp" "$n")
  # No transcripts (or any report failure) -> report null: the project still gets a section, flagged in Health.
  bash "$here/cost-report.sh" "$p" --json ${since:+--since "$since"} > "$f.rep" 2>/dev/null || echo null > "$f.rep"
  : > "$f.links"
  for l in "$p"/docs/*cost-report*.md; do [ -f "$l" ] && realpath -m --relative-to="$PWD" "$l" >> "$f.links"; done
  { grep -rliE 'status[^a-z]*in progress' --include='*.md' -Z "$p/docs/plans" 2>/dev/null || true; } > "$f.plans"
  jq -nc --arg dir "$p" --slurpfile rep "$f.rep" --rawfile links "$f.links" --rawfile plans "$f.plans" \
    '{dir: $dir, report: $rep[0], links: ($links | split("\n") | map(select(. != ""))),
      plans: ($plans | split("\u0000") | map(select(. != "") | ltrimstr($dir + "/docs/plans/")))}' > "$f.json"
done < <(printf '%s\n' ${paths[@]+"${paths[@]}"} | sort -u)

for e in "$logs"/exec/*.err; do
  [ -s "$e" ] && jq -nc --arg f "$(basename "$e")" --arg t "$(head -c 300 "$e")" '{f: $f, t: $t}'
  true
done > "$tmp/errs.jsonl"
for x in bench.tsv tasks.tsv; do [ -f "$logs/$x" ] && cp "$logs/$x" "$tmp/$x" || : > "$tmp/$x"; done
ls "$tmp"/p*.json >/dev/null 2>&1 && jq -s . "$tmp"/p*.json > "$tmp/projects.json" || echo '[]' > "$tmp/projects.json"

jq -nr --slurpfile projects "$tmp/projects.json" --slurpfile errs "$tmp/errs.jsonl" --slurpfile prices "$lib/prices.json" \
  --rawfile bench "$tmp/bench.tsv" --rawfile tasks "$tmp/tasks.tsv" --arg now "${DASH_NOW:-$(date -u +%FT%TZ)}" --arg since "$since" \
  -f "$lib/dashboard.jq"
