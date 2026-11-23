# Review convergence — What to learn
## Key decisions
- Fixed cap 3 attempts + 1 triage · predictable, matches past cases where a3 passed · rejected: risk-based cap, "while shrinking" cap (reviewer variance makes the signal noisy).
- Triage via PROTOCOL §11 + existing critic · one format source, no new agent · rejected: dedicated triage agent.
- Re-review counts only blockers as new findings; the rest are `follow-up` · no diff baseline exists to scope by changed lines.
## Concepts used
- Cumulative finding record (`F<n>`, status) · `skills/feature-workflow/SKILL.md` Per-task loop step 3 · every retry sees all rounds.
- Bounded re-review · `agents/reviewer.md` (blocker definition, `prior:` line).
- Most-restrictive-label rule · `skills/planning-team/PROTOCOL.md` §11.
## What review caught
- T1 a1: the old `verified requires` line contradicted the new follow-up rule — a new rule must be propagated to existing lines (lesson `skill-text-contradicts-existing-rule`).
- T3 minors (follow-ups): Resume triage wording lacks "reviewer… only"; "plan is written only at verified" is now stale.
## Read next
1. agents/reviewer.md 2. skills/planning-team/PROTOCOL.md §11 3. skills/feature-workflow/SKILL.md Per-task loop 4. docs/rules.md line 4
