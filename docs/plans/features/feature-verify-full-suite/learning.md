# Verify runs the full suite — What to learn

## Key decisions
- Task `verify` ×2 + Suite ×1 per attempt, Suite ×2 at baseline and phase gate · catches the 4 evidenced blockers with fewer runs · rejected: Suite ×2 on every attempt.
- Enforce with prose + a `docs-check.sh` rule + text pins · prose alone has been skipped before · rejected: a PreToolUse hook parsing plan edits (fragile).
- Older plans carry `Suite: legacy` · in-flight plans in other projects keep finishing · rejected: failing them outright.

## Concepts used
- Suite baseline · `skills/feature-workflow/SKILL.md` (`### Suite`) · run the suite on the unchanged base so existing failures are not blamed on a task.
- Flaky detection by repetition · `agents/implementer.md` · one failure out of two runs of the same code points at the test, not at a deterministic bug.
- Structural gate · `bin/docs-check.sh` rule (f) · checks that evidence was recorded, not that the run really happened.
- Text pins · `tests/planning-policy.sh` · grep for a literal per rule so prose rules cannot disappear silently.

## What review caught
- F1: a flaky failure outside the write-set in the reviewer's run forces `rejected` · it would burn an attempt on code the task does not own.
- F2: several rules have no literal pin · they can be deleted without a test failing.
- F3: the phase gate is now long-output but still assigned to Main · it grows Main's context.

## Read next
1. `skills/feature-workflow/SKILL.md` — `### Suite`, then Per-task loop
2. `agents/implementer.md` — verify and return format
3. `agents/reviewer.md` — when `verified` is allowed
4. `bin/docs-check.sh` — rule (f)
5. `tests/docs-check.sh` — the edge cases of rule (f)
