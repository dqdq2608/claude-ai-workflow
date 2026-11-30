#!/usr/bin/env bash
# Policy check: implementer always runs on sonnet; reviewer/security-reviewer keep opus for Core Domain/high-risk.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
skill="$root/skills/feature-workflow/SKILL.md"
files=("$skill" "$root/agents/implementer.md" "$root/README.md" "$root/docs/rules.md")
fail=0
bad() { echo "FAIL: $*"; fail=1; }

hits=$(grep -n -i -E 'only attempt 2|opus on attempt|opus ở lần|a3 runs on .model: opus|docs-sync.*opus' "${files[@]}" || true)
[ -z "$hits" ] || bad "implementer-opus phrase remains:"$'\n'"$hits"
grep -q -i -E 'implementer.? always runs on sonnet' "$skill" || bad "SKILL.md lacks 'implementer always runs on sonnet'"
grep -q -E 'reviewer.*`model: opus`.*Core Domain or high-risk' "$skill" || bad "SKILL.md lacks the reviewer opus rule for Core Domain/high-risk"

[ "$fail" -eq 0 ] || exit 1
echo "OK: model policy (implementer sonnet-only, reviewer opus for high-risk)"
