#!/usr/bin/env bash
# Policy check: scale/stage Profile (PROTOCOL §2a) wording stays in the docs.
set -euo pipefail
cd "$(dirname "$0")/.."
skill=skills/feature-workflow/SKILL.md
proto=skills/planning-team/PROTOCOL.md
fail=0
bad() { echo "FAIL: $*"; fail=1; }
has() { grep -qF -- "$2" "$1" || bad "$1 lacks '$2'"; }
cnt() { grep -cF -- "$2" "$1" || true; }
line() { grep -nE -- "$2" "$1" | head -1 | cut -d: -f1; }

for s in '## 2a. Scale and stage' 'Profile: criticality=' '| Knob | explore | mvp | production / maintenance |' '| Knob | small | medium | large |' 'higher of criticality and team' 'unapproved Profile' 'never yields' 'stricter value wins' 'maintenance = production' 'Never relaxed' 'hardening' 'model: sonnet' '.mailmap' 'Cockburn' '3X'; do has "$proto" "$s"; done
a=$(line "$proto" '^## 2\. '); b=$(line "$proto" '^## 2a\. Scale and stage'); c=$(line "$proto" '^## 3\. ')
[ -n "$a" ] && [ -n "$b" ] && [ -n "$c" ] && [ "$a" -lt "$b" ] && [ "$b" -lt "$c" ] || bad "§2a heading not between ## 2. and ## 3."
[ "$(cnt "$proto" '| Knob |')" -eq 2 ] || bad "'| Knob |' count in PROTOCOL != 2"
[ "$(cnt "$skill" '| Knob |')" -eq 0 ] || bad "'| Knob |' present in feature-workflow SKILL.md"
! grep -rqF 'scale=' skills CLAUDE.md || bad "'scale=' found in skills/ or CLAUDE.md"
[ "$(cnt "$skill" 'PROTOCOL §2a')" -ge 4 ] || bad "feature-workflow has < 4 'PROTOCOL §2a'"
[ "$(cnt "$skill" '| Stage | Always | On trigger | Never |')" -eq 1 ] || bad "matrix header count != 1"
p='Profile: <criticality>/<stage>/team=<n> (declared|inferred)'
[ "$(cnt "$skill" "$p")" -eq 1 ] || bad "Profile template header count != 1"
has "$skill" 'Profile: <value of that header line'
grep -A1 '^Steps:' "$skill" | grep -qF -- "$p" || bad "Profile line not right after template Steps: line"
has README.md 'scale-stage-policy.sh'
has skills/project-init/SKILL.md 'Profile: criticality='; has skills/project-init/SKILL.md 'PROTOCOL §2a'
has skills/code-map/SKILL.md 'Profile: criticality='
has CLAUDE.md 'PROTOCOL §2a'
has docs/usage.md 'Profile: criticality='; has docs/usage.md '## Quy mô và giai đoạn (Profile)'

[ "$fail" -eq 0 ] || exit 1
echo "OK: scale/stage policy (PROTOCOL §2a, Profile lines, docs pointers)"
