#!/usr/bin/env bash
# SessionStart hook (startup, /clear, resume): point a fresh context at the active plan.
# Prints one line (added to Claude's context) or nothing. Never blocks: always exits 0.
cwd=$(jq -r '.cwd // empty' 2>/dev/null)
cd "${cwd:-.}" 2>/dev/null || exit 0
[ -d docs/plans ] || exit 0
plans=$(grep -rlE --include='*implementation-plan.md' 'Status: *(Approved|In Progress)' docs/plans 2>/dev/null | sort | paste -sd, -)
[ -n "$plans" ] || exit 0
echo "Active plan(s): ${plans//,/, }. When the user says \"tiếp tục\", follow Resume in /feature-workflow for it (ask which one if several). Do not read it before that."
exit 0
