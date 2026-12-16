# Diagrams for reviewers + Playwright E2E — What to learn

## Key decisions
- Diagrams live in three files by lifetime · a reviewer opens one file for the standing truth and sees deltas next to their reasoning · rejected: one file per diagram, everything in `plan.md`, a split.
- Task graph is hand-written by Main · `depends_on` changes only at planning or an amendment · rejected: a generator script (follow-up if drift shows up).
- Browser checks use `npx --no-install playwright cli` · pinned by the project's lockfile, snapshots stay on disk · rejected: global `@playwright/cli`, Playwright MCP.

## Concepts used
- Single owner of a rule · `skills/architecture-review/diagrams.md:9` · other skills link to the thresholds and do not restate them.
- Standing truth vs delta · `skills/feature-workflow/SKILL.md:50` · the feature plan shows the change, `docs/architecture.md` owns the model.
- Test-level selection · `skills/test-strategy/SKILL.md:43` · E2E only for what is observable only in a browser.
- `npx --no-install` · `agents/reviewer.md:10` · fails instead of downloading a package the project does not depend on.
- Policy test as regression pin · `tests/planning-policy.sh:42` · greps prove a rule's wording exists, not that agents follow it.

## What review caught
- No rejections: all 8 tasks passed on attempt 1 (review: self). No human task.

## Read next
1. `skills/architecture-review/diagrams.md` — placement and thresholds
2. `skills/feature-workflow/SKILL.md` — Stage 1 steps 5 and 7, Per-task loop step 2
3. `agents/reviewer.md` — browser check rules
4. `skills/test-strategy/SKILL.md` — Browser E2E level
5. `tests/planning-policy.sh` — what is pinned
