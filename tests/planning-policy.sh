#!/usr/bin/env bash
# Policy check: prototype step, planning team matrix, amendment review, narrow-read, diagrams and Playwright rules stay in the docs.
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

# Diagrams and Playwright
has skills/architecture-review/diagrams.md '## Where diagrams live'
has skills/architecture-review/diagrams.md 'erDiagram'
has skills/architecture-review/diagrams.md 'stateDiagram-v2'
has skills/architecture-review/diagrams.md 'flowchart'
has skills/architecture-review/diagrams.md '## Task graph'
has skills/architecture-review/diagrams.md '## Data model'
has skills/architecture-review/diagrams.md '## Lifecycles'
has skills/architecture-review/diagrams.md 'docs/architecture.md'
has skills/architecture-review/diagrams.md 'feature-plan.md'
has skills/architecture-review/diagrams.md 'implementation-plan.md'
has skills/architecture-review/diagrams.md 'Mermaid'
lacks skills/architecture-review/diagrams.md '## What to draw, where'
has skills/project-init/SKILL.md 'docs/architecture.md'
has skills/project-init/SKILL.md 'erDiagram'
has skills/code-map/SKILL.md '## Data model'
has skills/code-map/SKILL.md '## Lifecycles'
has skills/feature-workflow/SKILL.md '## Task graph'
has skills/feature-workflow/SKILL.md 'stateDiagram-v2'
has skills/feature-workflow/SKILL.md '@playwright/test'
has skills/feature-workflow/SKILL.md './tests/e2e.sh'
has skills/feature-workflow/SKILL.md '.playwright-cli/'
has skills/feature-workflow/SKILL.md 'npx --no-install playwright cli'
has skills/test-strategy/SKILL.md '@playwright/test'
has skills/test-strategy/SKILL.md './tests/e2e.sh'
has skills/test-strategy/SKILL.md 'web UI'
has agents/test-strategist.md '@playwright/test'
has agents/test-strategist.md './tests/e2e.sh'
has agents/implementer.md 'npx --no-install playwright cli'
has agents/implementer.md 'playwright cli close'
has agents/implementer.md '.playwright-cli/'
has agents/reviewer.md 'npx --no-install playwright cli'
has agents/reviewer.md 'playwright cli close'
has agents/reviewer.md '.playwright-cli/'
has agents/architect-reviewer.md 'Task graph'
has agents/architect-reviewer.md 'erDiagram'
# Full-suite verification
has "$skill" 'Suite: <literal command(s), every test runner except live-stack E2E, chained with &&>'
has "$skill" 'Suite baseline: <pass | failing or flaky scripts; SKIPs separate>'
has "$skill" "Pick the plan's \`Suite:\` (test-strategist proposes it)"
has agents/test-strategist.md "propose the plan's \`Suite:\`"
has "$skill" 'run `Suite` twice on the unchanged base'
has "$skill" 'Implementers and reviewers ignore baseline failures'
has agents/implementer.md 'run the `verify` command twice and `Suite` once'
has agents/implementer.md 'flaky test in the write-set: fix it, not `completed`'
has agents/implementer.md 'in a test outside the write-set → `blocked`, naming the test'
has agents/implementer.md 'left to the reviewer'"'"'s run and the phase gate'
has agents/implementer.md 'suite: <cmd> → pass | fail (<first failing script>)'
has agents/reviewer.md 'verify and Suite both passed (baseline failures excepted)'
has "$skill" 'it runs `Suite` once in addition to `verify`; `verified` needs both'
has "$skill" '`suite:` line from the implementer'"'"'s report as evidence'
has "$skill" '`- evidence: verify: … → pass ×2; suite: … → pass`'
has "$skill" '`Suite` passes twice and any live-stack E2E scripts pass'
has "$skill" 'No part is ever skipped as "not re-run"'
has "$skill" 'add `Suite: legacy` to its header'
has CLAUDE.md "the full suite (the plan's \`Suite:\`) passes"
has CLAUDE.md "exception: the implementer's required second run"
lacks CLAUDE.md 'do not re-run a passing `verify` or re-read'

[ "$fail" -eq 0 ] || exit 1
echo "OK: planning policy (prototype step, team matrix, amendment review, narrow reads, diagrams, Playwright)"
