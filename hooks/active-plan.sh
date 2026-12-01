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

cd "${cwd:-.}" 2>/dev/null
if [ -d docs/plans ]; then
  # Only the first Status: line (the header) counts; body lines may quote other statuses.
  plans=$(find docs/plans -name '*implementation-plan.md' 2>/dev/null | sort | while IFS= read -r f; do
    grep -m1 'Status:' "$f" | grep -qE 'Status:\**[[:space:]]*(Approved|In Progress)' && echo "$f"; done | paste -sd, -)
  [ -z "$plans" ] || echo "Active plan(s): ${plans//,/, }. When the user says \"tiếp tục\", follow Resume in /feature-workflow for it (ask which one if several). Do not read it before that."
fi
# 4. Open PRs needing attention (skipped on compact: mid-session context reset).
if [ "$(field source)" != compact ]; then
  "$wf/bin/pr-status.sh" list 2>/dev/null | while read -r n b c; do
    [ -n "$c" ] && echo "Open PR needs attention: $n $b ($c). Act only if not mid-Execute and the tree is clean: follow PR follow-up in /feature-workflow."
  done
  # 5. Weekly price check (1 day after a failure), detached so the hook never waits. touch first: one fetch per window.
  pf="$HOME/.claude/logs/price-diff.txt"; win=10080
  grep -q '^price check failed' "$pf" 2>/dev/null && win=1440
  if [ ! -e "$pf" ] || [ -n "$(find "$pf" -mmin +$win 2>/dev/null)" ]; then
    mkdir -p "${pf%/*}"; touch "$pf"
    price_job() {
      tmp="$pf.$$"
      "$wf/bin/update-prices.sh" --check >"$tmp" 2>"$tmp.err" </dev/null
      case $? in 0) : >"$tmp" ;; 10) ;; *) { printf 'price check failed: '; cat "$tmp.err"; } >"$tmp" ;; esac
      mv "$tmp" "$pf"; rm -f "$tmp.err"
    }
    if [ -n "$PRICE_CHECK_SYNC" ]; then price_job; else (trap '' HUP; price_job) </dev/null >/dev/null 2>&1 & fi
  fi
fi
if [ -s "${pf:=$HOME/.claude/logs/price-diff.txt}" ]; then
  if grep -q '^price check failed' "$pf"; then echo "Model price check failed (details: $pf); retries daily."
  else echo "Model price changes found (diff: $pf). Apply with: bin/update-prices.sh --apply"; fi
fi
exit 0
