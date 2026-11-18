#!/usr/bin/env bash
# SessionStart hook (startup, /clear, resume, compact):
# 1. Stamp which workflow version this session runs, for bin/cost-report.sh:
#    ~/.claude/logs/workflow-version.log  (TSV: time, session_id, source, project, workflow HEAD, branch, dirty)
# 2. Point a fresh context at the active plan: prints one line (added to Claude's context) or nothing.
# 3. Link repo skills into ~/.claude/skills (bin/link-skills.sh).
# Never blocks: always exits 0.
in=$(cat)
field() { jq -r ".$1 // empty" <<<"$in" 2>/dev/null; }
cwd=$(field cwd)

wf="$(dirname "$(readlink -f "$0")")/.."
if head=$(git -C "$wf" rev-parse --short HEAD 2>/dev/null); then
  mkdir -p "$HOME/.claude/logs"
  dirty=$([ -n "$(git -C "$wf" status --porcelain 2>/dev/null)" ] && echo dirty || echo clean)
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$(date -u +%FT%TZ)" "$(field session_id)" "$(field source)" "${cwd:-?}" \
    "$head" "$(git -C "$wf" branch --show-current 2>/dev/null)" "$dirty" >> "$HOME/.claude/logs/workflow-version.log"
fi
# 3. Only conflicts reach Claude's context.
"$wf/bin/link-skills.sh" 2>/dev/null | grep '^skip:' | sed 's/$/ — ask the user before replacing it./'

cd "${cwd:-.}" 2>/dev/null || exit 0
[ -d docs/plans ] || exit 0
plans=$(grep -rlE --include='*implementation-plan.md' 'Status: *(Approved|In Progress)' docs/plans 2>/dev/null | sort | paste -sd, -)
[ -n "$plans" ] || exit 0
echo "Active plan(s): ${plans//,/, }. When the user says \"tiếp tục\", follow Resume in /feature-workflow for it (ask which one if several). Do not read it before that."
exit 0
