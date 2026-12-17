# Verify runs the full suite twice — Feature Plan

## What This Feature Does

**Original request (verbatim):** "ok, lập plan cho verify chạy toàn bộ test 2 lần" — following the chat analysis: "verify của mỗi task phải chạy toàn bộ test suite của project và chạy 2 lần (phát hiện test chập chờn và test hỏng ngoài write-set)". The user chose this (option A) over a security checklist in the packet (option B).

**Deviation (user decides at the gate, D1):** the literal request is the whole suite ×2 on every implementer attempt (D1-A). This plan recommends D1-C: task `verify` ×2 + whole Suite ×1 per attempt, whole Suite ×2 at each phase gate and at the baseline. D1-A remains open; choosing it changes only AC3, AC4 and T1's acceptance.

**Problem.** Rework is 55% of Execute cost (`docs/workflow-efficiency-2026-12-14.md`). Of 66 review findings that forced a retry (7 implementation plans, claude-ai-workflow + agent-city, counted 2026-12-17), 4 of 6 blockers were tests that the implementer's `verify` did not catch:
- agent-city `tests/test_ws.py:119`: time-dependent, "fail 2/2 lần chạy đủ bộ" (fails only in the full suite).
- agent-city `web/e2e/connect.spec.mjs:140`: fixed `waitForTimeout(500)`, flaky; the task's own test.
- agent-city `server/tests/test_store.py:157`: a migration broke an existing test outside the write-set.
- agent-city `server/tests/test_device.py:85`: broken test call.
Ledger lesson `verify-omits-unit-suite` (learnly_system) is the same cause. Today the full suite runs only at the phase gate, after tasks are already `verified`, and its command is re-derived each time (learnly phase gates logged "not re-run").

**Behavior.** Each implementation plan declares one full-suite command (`Suite:`). The implementer runs its task `verify` twice and the Suite once before reporting `completed`; the reviewer runs the Suite; the phase gate runs the Suite twice plus live-stack E2E.

**Acceptance criteria**
- AC1: The `implementation-plan.md` template has a `Suite:` header line: the exact literal command(s) running every test runner of the project except live-stack E2E, chained with `&&`; chosen at planning (test-strategist proposes it), checked against the shell allowlist.
- AC2: Before Phase 1 (and on Resume when missing), Main has a `runner` run `Suite` twice on the unchanged base and records `Suite baseline: pass | <failing or flaky scripts>`, marking SKIPs separately. Implementers and reviewers ignore baseline failures.
- AC3: The implementer runs the task `verify` twice and `Suite` once, and reports `suite: <cmd> → pass | fail (<first failing script>)`.
  - `verify` fails in one of its two runs → flaky test in the write-set → fix it (not `completed`).
  - `Suite` fails, not a baseline failure, in a test outside the write-set → `blocked`, naming the test.
  - A flaky test outside the write-set that passes the single Suite run is caught later by the reviewer's run or the phase gate's ×2; Main records it as a `follow-up` finding, or the gate fails → Checkpoint C.
- AC4: The reviewer runs `Suite` once in addition to `verify`; `verified` requires both to pass (baseline failures excepted). The self-review path records the implementer's `suite:` line as evidence.
- AC5: The phase gate runs `Suite` twice plus any live-stack E2E scripts, never skips a part as "not re-run".
- AC6: `CLAUDE.md` Definition of Done includes the suite; the "do not re-run a passing `verify`" line carries an explicit exception for the required second run.
- AC7: `bin/docs-check.sh` rule (f): fails a plan with no `Suite:` header in its first 10 lines, an empty one, or `Suite: n/a`; fails a `verified` task whose `evidence:` lacks `suite:`. `Suite: legacy` (a plan drafted before this change) is accepted and skips the evidence check. Tested in `tests/docs-check.sh`.
- AC8: `tests/planning-policy.sh` pins the new rules (positive pins; a negative pin that CLAUDE.md no longer has the bare "do not re-run a passing `verify`" sentence). AC2–AC6 are text pins only: behavior cannot be tested.

**In scope:** `skills/feature-workflow/SKILL.md`, `agents/implementer.md`, `agents/reviewer.md`, `agents/test-strategist.md`, `CLAUDE.md`, `bin/docs-check.sh`, tests, a `docs/changes/` entry.
**Out of scope:** the security checklist (option B); a new hook; changing `security-reviewer` (it still never runs tests); small-task flow in CLAUDE.md §1; `docs/rules.md`, `docs/usage.md` (no change needed); an all-tests runner script.

## Existing System Context
Verified by reading (Explore haiku + Main + test-strategist):
- `skills/feature-workflow/SKILL.md:74` environment readiness checks every `verify` against the allowlist; `:177` self-review takes verify from the implementer, "the phase gate re-tests everything"; `:186-188` phase gate = "project build plus full test suite", command not stored; `:265,271` template has per-task `verify` and a phase gate log line; `:202` Finish step 7 is the only caller of `docs-check.sh`.
- `agents/implementer.md:19,28` runs `verify` once, return format `verify: <cmd> → pass|fail`.
- `agents/reviewer.md:20,27,33` runs `verify`; `verified` requires it.
- `agents/security-reviewer.md:8` "Do not run the test suite" (unchanged).
- `agents/test-strategist.md:15,21,23` picks test commands and per-task `verify`.
- `CLAUDE.md:93,95` Definition of Done and "do not re-run a passing `verify`"; `CLAUDE.md:131` Known pitfall: allowlist rejects `$var`/`bash <script>`/loops → literal `./tests/<name>.sh` calls.
- Text pins: `tests/model-policy.sh` greps SKILL.md and implementer.md; `tests/scale-stage-policy.sh` greps CLAUDE.md and forbids the string `scale=` in `skills/` and CLAUDE.md; `tests/planning-policy.sh` greps SKILL.md, PROTOCOL.md, implementer.md.
- `tests/docs-check.sh` builds plans with a `plan()` helper (title + Status line + optional text); about 9 existing cases must stay green.
- 18 `tests/*.sh` runners; none needs network or a paid API; `dashboard-serve.sh` prints SKIP with exit 0 when the sandbox refuses a loopback bind.
- No `Suite:` header, no all-tests runner, no CI in this repo.
- `~/.claude/CLAUDE.md` and `~/.claude/agents` are symlinks into this repo: edits apply to every project at once.
- No `plan.md`/`docs/architecture.md` (no code map); Profile inferred.
- Base: `origin/main` at `c42d8d5` (includes #20: Playwright browser check for UI tasks, optional Task graph in the template). Line numbers above were read on the older dashboard branch and may be shifted by a few lines; #20 does not touch verify/phase-gate rules and keeps live-stack E2E in `./tests/e2e.sh`, consistent with D3.

## Domain and Boundaries
Workflow rules (prose read by agents) + one structural checker (`docs-check.sh`). Plan files stay owned by Main (single writer). No new component.

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Plan template | per-task `verify` only | + `Suite:`, `Suite baseline:` header lines | every new plan; in-flight plans get `Suite: legacy` |
| Implementer | verify ×1 | verify ×2 + Suite ×1 | longer attempts; breakage found before review |
| Reviewer | verify | verify + Suite ×1 | longer review |
| Phase gate | re-derived command, parts sometimes skipped | Suite ×2 + E2E | consistent; flaky outside write-set exposed per phase |
| docs-check | 4 rules | + rule (f) | Finish fails without Suite evidence |
| CLAUDE.md DoD | verify | verify + suite | global, all projects |

## Proposed Design
Per task: Main packet (adds `Suite` + baseline) → implementer: change → `verify` run 1, run 2 → `Suite` → report → reviewer: `verify` + `Suite` → Main records evidence `verify: … → pass ×2; suite: … → pass` → phase gate `Suite` ×2 + E2E → Finish `docs-check.sh` rule (f).
- A literal `a && b && …` chain stops at the first failure; agents report the first failing script. Later failures surface on the next run.
- Legacy: a plan without `Suite:` (drafted before this change) found at Resume or Finish → Main adds `Suite: legacy` to its header, uses the phase gate command, records evidence `suite: legacy`.
- Rollback: revert the commits (prose + one checker rule).

## Architecture Review
Not performed: no boundary, dependency or data-ownership change (one checker rule + prose).

## Data Store
None identified.

## Resource budget
D1–D7: no new resources (no dependency, service or infra). Cost is wall time: each attempt adds one `verify` run + one Suite run; each review adds one Suite run; each phase gate one extra Suite run; one ×2 baseline per plan. Suite durations are unknown (A2); the baseline line records them.
D8 tokens: cannot estimate (no per-class data on test-output tokens); agents report one summary line per run.

## Test Strategy
From test-strategist (Round 1), integrated:
| AC | Test |
|---|---|
| AC1, AC7 | `tests/docs-check.sh` new cases: no `Suite:` → fail; `Suite:` only after line 10 → fail; `Suite: n/a` → fail; empty `Suite:` → fail; `Suite: legacy` → ok, evidence not checked; verified task whose `evidence:` lacks `suite:` → fail; verified task with no `evidence:` line → fail; verified with `suite: … pass` → ok; pending/blocked without suite → ok; two verified tasks, one bad → names that task id; `suited` in prose does not count (match `suite:`); `status: verified` in prose outside a task block does not count (parse per `### T` block, status from the `- owner: … · status:` line). Existing fixtures: the `plan()` helper writes a default `Suite:` line; `two-problems` stays at 2 problem lines.
| AC2–AC6 | `tests/planning-policy.sh` text pins (one literal per rule, in the exact file that holds it) |
| AC6, AC8 | negative pin: the bare old CLAUDE.md sentence is gone |
| Regression | T1 and T2 `verify` = the full Suite (dogfood); `tests/model-policy.sh`, `tests/scale-stage-policy.sh`, `tests/task-stats.sh`, `tests/dashboard.sh` included |
Manual at review: delete one pinned phrase and confirm `tests/planning-policy.sh` fails.

## Key Design Decisions

### D1 — How many runs, of what (needs the user's decision)
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Suite ×2 per attempt (literal request) | implementer runs the whole suite twice every attempt | literal; most flake detection inside one attempt | doubles the slowest part on every attempt, plus reviewer and gate runs | highest wall time (estimate) | slow projects (agent-city: 6 scripts + E2E) make every attempt long |
| B. verify ×2 + Suite ×1 per attempt, gate ×1 | task tests twice, whole suite once | covers the 4 evidenced blockers | flaky outside write-set seen only by chance | lowest | gate passes a flaky suite once |
| C. B + Suite ×2 at baseline and each phase gate | as B; the "2 lần" for the whole suite moves to the gate | covers the 4 blockers; whole-suite flakes exposed once per phase at a fixed small cost | a flaky outside write-set found at the gate, not in the task | B + 1 Suite run per phase | gate failure → Checkpoint C |
- **Recommendation:** C.
- **Beats the runner-up (A) because:** it catches each of the 4 evidenced blockers (test_ws fails 2/2 in a full run, test_store/test_device fail deterministically, connect.spec is the task's own test → verify ×2) with fewer runs per attempt; the cost saving is an estimate, Suite durations are unmeasured (A2).
- **Would flip if:** the next plans still see reviewer rejections for flaky tests outside the write-set, or the baseline shows Suite < ~1 min (A's extra cost is then negligible).

### D2 — Enforcement
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Prose only | rules in skill/agents | smallest | ledger shows prose rules skipped (`/cost-estimate` case, change 17) | 0 | silent skipping |
| B. Prose + docs-check rule (f) + policy pins | Finish fails without `Suite:` / suite evidence; tests pin the text | reuses the existing checker, no new hook | catches at Finish, not at the moment of skipping | small | late detection |
| C. B + PreToolUse hook blocking `status: verified` without suite evidence | hook parses plan edits | immediate | new hook; parsing Edit payloads is fragile | medium | false blocks mid-Execute |
- **Recommendation:** B.
- **Beats the runner-up (C) because:** a mechanical check with no new moving part; A has a record of being skipped.
- **Would flip if:** a Finish shows rule (f) failing because Main skipped the suite → add C.

### D3 — Live-stack E2E
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. In `Suite` | every task runs E2E | E2E breakage found early | stack start per run; slow | high | long tasks |
| B. Phase gate only (plus the task's own E2E in its `verify`) | `Suite` = all non-live-stack runners | Suite stays fast | E2E outside the task found at the gate | low | gate failure → Checkpoint C |
- **Recommendation:** B.
- **Beats the runner-up because:** connect.spec (the only E2E blocker) was the task's own test, covered by verify ×2.
- **Would flip if:** gate failures on E2E outside the task appear in the next plans.

### D4 — Plans drafted before this change
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Fail them | docs-check fails any plan without `Suite:` | strict | in-flight plans in other projects block at Finish | 0 | Checkpoint C for unrelated work |
| B. `Suite: legacy` marker | Main adds it on Resume/Finish; docs-check accepts it and skips evidence | explicit, one literal shared by T1 and T2 | a new plan could misuse it | small | misuse visible in the header |
- **Recommendation:** B.
- **Beats the runner-up because:** in-flight plans keep working without silently skipping the rule.
- **Would flip if:** no other project has an in-flight plan at release time (then A is simpler).

## Assumptions to confirm
- A1: Profile `D/mvp/team=1 (inferred)` · no plan.md/architecture.md; git authors last 90 days = 1 (`dqdq`) · if wrong, the reviewer set changes · impact large
- A2: Suite durations are acceptable (minutes, not tens of minutes) · not measured; 18 runners here, agent-city 6 scripts + E2E · if wrong, D1 shifts toward B · impact large
- A3: D1-C deviates from the literal request (Suite ×2 per attempt) · user decides at the gate · if A is chosen, AC3, AC4 and T1's acceptance change, nothing else · impact large
- A4: Editing `CLAUDE.md` and `agents/` changes behavior in every project at once (verified symlinks) · in-flight plans get `Suite: legacy` (D4) · impact large
- A5: No `owner: human` learning task proposed · ledger `plan-human-task-declined` · if wanted, T2 is the candidate · impact small
- A6: This plan's `Suite:` lists every `tests/*.sh` literally (allowlist rejects loops); a new `tests/*.sh` is not added automatically (drift) · Known pitfall CLAUDE.md:131 · follow-up: a pin comparing `ls tests/*.sh` with the Suite line · impact small
- A7: Execute runs on a new branch `feat/verify-full-suite` from `main`, not the current `feat/dashboard-floors-remote` · plan docs are written on the current branch now; the parent's step 0 moves them · impact small
- A8: New prose must not contain the string `scale=` (`tests/scale-stage-policy.sh`) · read by test-strategist · if violated, T1 verify fails · impact small

## Unresolved disagreements
None. Round 1: requirements-critic agree-with-changes (7 findings, all integrated), test-strategist revise-minor (7 findings, all integrated; F5 negative check done as a manual review step plus one negative pin). No Round 2 (no disagree, no blocker).

## Open Questions / Risks
- Longer Execute wall time; measured by the baseline line and the next cost report.
- A pre-existing flaky suite makes AC3 noisy; mitigated by the ×2 baseline.
- `&&` chains hide later failures until the first is fixed.

## Facts, Assumptions, Recommendations, Decisions
- Facts: Existing System Context; the 4 blockers above.
- Assumptions: A1–A8.
- Recommendations: D1-C, D2-B, D3-B, D4-B.
- Decisions: the user chose "full suite, 2 runs" (option A over a security checklist) in chat, 2026-12-17. D1-C approved by the user at the gate, 2026-12-17.

## Approval
Status: Approved · scope: as above · date: 2026-12-17 · approval record: user, 2026-12-17: "duyet plan nay voi D1=C di" (D1-C, D2-B, D3-B, D4-B; assumptions A1–A8 as listed)
