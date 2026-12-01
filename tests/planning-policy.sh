#!/usr/bin/env bash
# Policy check: prototype step, planning team matrix, amendment review and narrow-read rules stay in the docs.
set -euo pipefail
cd "$(dirname "$0")/.."
skill=skills/feature-workflow/SKILL.md
proto=skills/planning-team/PROTOCOL.md
fail=0
bad() { echo "FAIL: $*"; fail=1; }
has() { grep -qF -- "$2" "$1" || bad "$1 lacks '$2'"; }
lacks() { ! grep -qF -- "$2" "$1" || bad "$1 still has '$2'"; }
line() { grep -nE -- "$2" "$1" | head -1 | cut -d: -f1; }

# AC1: prototype step sits between Explore and Impact and design
p=$(line "$skill" '^### [0-9]+\. Prototype \(optional\)'); e=$(line "$skill" '^### [0-9]+\. Explore'); i=$(line "$skill" '^### [0-9]+\. Impact and design')
[ -n "$p" ] && [ -n "$e" ] && [ -n "$i" ] && [ "$e" -lt "$p" ] && [ "$p" -lt "$i" ] || bad "Prototype step not between Explore and Impact and design"
for s in 'Prototype: skipped (' 'SendMessage' 'matches prototype.html'; do has "$skill" "$s"; done
grep -q '^model: sonnet' agents/prototyper.md || bad "prototyper not on sonnet"
has agents/prototyper.md 'prototype.html'
grep '^tools:' agents/prototyper.md | grep -qE 'Bash|Agent' && bad "prototyper tools include Bash/Agent"
# AC2: context sections only while rounds are open; one rewrite kept
has "$skill" 'only *What This Feature Does* and *Existing System Context*'
has "$proto" 'one rewrite'
# AC3: team matrix, S<n> rule, amendment review in Checkpoint C
[ "$(grep -cF '| Stage | Always | On trigger | Never |' "$skill")" -eq 1 ] || bad "matrix header count != 1"
for r in '| Prototype |' '| Planning |' '| Execute |' '| Amendment'; do grep -qF -- "$r" "$skill" || bad "matrix row '$r' missing"; done
has "$skill" '(cite `S<n>`)'
awk '/^### Checkpoint C/{f=1;next} f&&/^###? /{f=0} f' "$skill" | grep -q 'requirements-critic' || bad "Checkpoint C lacks amendment requirements-critic"
lacks "$skill" 'security-reviewer when relevant'; lacks "$proto" 'security-reviewer when relevant'
# AC4: narrow reads and one view/component tasks
for s in 'grep -n' 'offset' '150 lines'; do has agents/implementer.md "$s"; done
has "$skill" 'one view/component'
# AC6: docs mention the prototype step and agent
has docs/usage.md 'Prototype'; has docs/usage.md 'prototyper'; has README.md 'prototyper.md'
# Superseded wording gone
lacks "$proto" 'The user prompts once'
lacks "$skill" 'Do not ask the user during Stage 1 (except'
grep -F 'no mid-planning questions' CLAUDE.md | grep -vq prototype && bad "CLAUDE.md 'no mid-planning questions' line without prototype exception"
grep -F 'Planning does not stop to ask' CLAUDE.md | grep -vq prototype && bad "CLAUDE.md 'Planning does not stop to ask' line without prototype exception"

[ "$fail" -eq 0 ] || exit 1
echo "OK: planning policy (prototype step, team matrix, amendment review, narrow reads)"
