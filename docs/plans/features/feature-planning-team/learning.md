# Planning Team — What to learn

## Key decisions — decision · why · alternative rejected
- Hub-and-spoke review, Main is the only writer · cheap, one consistent plan · agent teams (peer-to-peer): more tokens, rounds drift
- ≤ 2 rounds, Round 2 only on disagree/blocker/conflict · Round 3+ mostly repeats · fixed N rounds
- Former Checkpoint A/B triggers → `Assumptions to confirm` + listed in final chat reply · keeps "user sees scope creep before approving" without stopping · keep stops for migration/dependency
- Protocol in `skills/planning-team/PROTOCOL.md` (no SKILL.md) · neutral location, user's choice · `skills/feature-workflow/planning-team.md` (no symlink needed)
- Execute in headless `claude -p` session · subagents cannot spawn subagents, so coordinator must be top-level · Sonnet subagent as coordinator

## Concepts used — concept · where in code · 1-line explanation
- Role marker · `skills/feature-workflow/SKILL.md` `### Hand-off` · one skill serves two roles; the prompt string `headless Execute` decides which steps a session runs
- Exit contract · same section · last line `HANDOFF: done|checkpoint|blocked|failed`; unknown → checkpoint (fail safe)
- `-p` lifecycle · same section, child rules · in print mode ending a turn ends the process, so subagents must run in the foreground
- Protected-range verify · `implementation-plan.md` T3–T5 · `diff <(git show HEAD:f | sed -n '/A/,/B/p') <(sed -n ...)` proves "unchanged" instead of trusting it
- Delta re-review · PROTOCOL §6 · `SendMessage` to the same reviewer keeps its context; only the delta is sent

## What review caught — finding · why it mattered
- Child exits mid-Execute if it backgrounds subagents (architect R2, critical) · whole hand-off would silently produce half-done work
- Spike proved nothing (output text can be faked) → check `agents.log`, hook plan path, sandbox stderr · evidence must come from side effects, not the model's own words
- T3 rejected: parent/child role ambiguity; hook says "follow Resume" to every session · parent would have run Execute in chat, defeating the feature
- T1 verify passed with no `tools:` line (agent would inherit all tools) · negative greps prove absence, not correctness
- `/code-map` suggestion was a hidden mid-planning stop · "no asking" needs a sweep for every ask, not just the named checkpoints

## Read next
1. `skills/planning-team/PROTOCOL.md`
2. `skills/feature-workflow/SKILL.md` — `### Hand-off`
3. `hooks/active-plan.sh` — why the role rule is needed
4. `agents/requirements-critic.md`
5. `docs/changes/13-planning-team.md`
