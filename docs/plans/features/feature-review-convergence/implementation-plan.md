# Review convergence — Implementation Plan
Plan: ./feature-plan.md · Status: Done

Contracts (finding record, triage return, label handling, R-safe, plan-change path): feature-plan.md §Proposed Design and AC1–AC5 (paste the needed parts into each task packet).

## Phase 1
### T1 — reviewer.md bounded re-review + critic triage line
- owner: implementer (no learning task: A1) · status: verified
- depends_on: []
- files: [agents/reviewer.md, agents/requirements-critic.md]
- risk: high (every reviewed task's verdict) → review: reviewer
- model: sonnet
- acceptance: AC1, AC3. Keep the existing Check list and the `verified requires` line; extend them. The `prior:` line sits in the return code block at column 0.
- verify: `grep -q "Known pitfalls" agents/reviewer.md && grep -q "prior findings" agents/reviewer.md && grep -q "^prior:" agents/reviewer.md && grep -q "follow-up" agents/reviewer.md && grep -qi "never.*follow-up" agents/reviewer.md && grep -qi "blocker =" agents/reviewer.md && grep -q "triage" agents/requirements-critic.md`
- attempts: 2/3
- findings: F1 [major] agents/reviewer.md:33 — `verified requires` line not extended; contradicts re-review rule · class: new rule not propagated to existing rule lines · status: resolved. F2 [minor] reviewer.md:14 — effect of an `open` prior blocker/major unstated · class: same · status: resolved
- evidence: verify grep chain → pass; reviewer (opus) a2: verified, prior F1/F2 resolved

### T2 — PROTOCOL §11 Execute triage
- owner: implementer · status: verified
- depends_on: []
- files: [skills/planning-team/PROTOCOL.md]
- risk: low (append-only section) → review: self
- model: sonnet
- acceptance: AC2. Append only.
- verify: `grep -q "^## 11. Execute triage" skills/planning-team/PROTOCOL.md && grep -q "out-of-acceptance" skills/planning-team/PROTOCOL.md && grep -q "plan-change" skills/planning-team/PROTOCOL.md && grep -q "real-defect" skills/planning-team/PROTOCOL.md && grep -q "never approves" skills/planning-team/PROTOCOL.md && grep -q "most restrictive" skills/planning-team/PROTOCOL.md && ! git diff -U0 skills/planning-team/PROTOCOL.md | grep -q "^-[^-]"`
- attempts: 1/3
- evidence: verify grep chain incl. append-only diff check → pass (rc=0); Main read the diff

## Phase 2
### T3 — feature-workflow SKILL.md loop, triage, cap, Resume
- owner: implementer · status: verified
- depends_on: [T1, T2]
- files: [skills/feature-workflow/SKILL.md]
- risk: high (every Execute run) → review: reviewer
- model: sonnet
- acceptance: AC4. The new text must stay consistent with these existing rules (name them in the packet): the Models rule (Opus ceiling), Checkpoint C list, Task lifecycle, template, Finish step 9, `owner: human` flow (unchanged), PR follow-up `≤ 2 attempts` (unchanged), single writer / one plan write per transition, Resume. Use the label names from T2 and the `prior:` / `follow-up` / blocker wording from T1 verbatim. Net growth ≤ ~30 lines.
- verify: `grep -q "triage: done" skills/feature-workflow/SKILL.md && grep -q "attempts: 0/3" skills/feature-workflow/SKILL.md && ! grep -q "attempts: 0/2" skills/feature-workflow/SKILL.md && grep -q "plan-change" skills/feature-workflow/SKILL.md && grep -q "max 3 attempts, 1 triage" skills/feature-workflow/SKILL.md && grep -q "rejected a 3rd time" skills/feature-workflow/SKILL.md && ! grep -q "rejected twice" skills/feature-workflow/SKILL.md && ! grep -q "max 2 attempts" skills/feature-workflow/SKILL.md && ! grep -q "After 2 failed attempts" skills/feature-workflow/SKILL.md && ! grep -q "opus only on attempt 2 of" skills/feature-workflow/SKILL.md && grep -q "prior findings" skills/feature-workflow/SKILL.md` (net growth: reviewer checks `git diff --numstat`; an awk `$1` clause would trip the shell allowlist)
- attempts: 1/3
- findings: F1 [minor] SKILL.md:146 — Resume triage rule lacks "review: reviewer… only" · status: follow-up. F2 [minor] SKILL.md:146 — pre-existing "plan is written only at verified" now stale · status: follow-up
- evidence: verify grep chain → pass; net +3 lines (numstat 13/10); reviewer (opus) a1: verified

## Phase 3
### T4 — user docs + cross-file consistency
- owner: implementer · status: verified
- depends_on: [T3]
- files: [docs/rules.md, docs/usage.md, README.md]
- risk: low → review: self
- model: sonnet
- acceptance: AC5. Vietnamese, matching the existing tone.
- verify: `grep -q "0/3" docs/rules.md && ! grep -q "0/2" docs/rules.md && ! grep -q "tối đa 2 lần, sau đó" docs/rules.md && grep -qi "triage" docs/rules.md && grep -qi "triage" docs/usage.md && ! grep -q "opus chỉ ở lần thử 2" README.md && grep -q "real-defect" skills/feature-workflow/SKILL.md && grep -q "real-defect" skills/planning-team/PROTOCOL.md && grep -q "follow-up" agents/reviewer.md && grep -q "follow-up" skills/feature-workflow/SKILL.md`
- attempts: 1/3
- evidence: verify grep chain → pass; Main read the diff

## Phase gate log
- Phase 1: `./tests/link-skills.sh` → all passed
- Phase 2: `./tests/link-skills.sh` → all passed
- Phase 3: `./tests/link-skills.sh` → all passed
