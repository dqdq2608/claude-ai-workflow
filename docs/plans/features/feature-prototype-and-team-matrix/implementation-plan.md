# Prototype stage + team matrix — Implementation Plan
Plan: ./feature-plan.md · Status: Approved

Contracts: feature-plan.md AC1–AC7, matrix table (AC3), prototyper spec (Proposed Design). Paste the needed parts into each task packet. Exact shared strings (both T2 and T7 use them): step heading `Prototype (optional)`, skip line `Prototype: skipped (`, matrix header `| Stage | Always | On trigger | Never |`, rows starting `| Prototype |`, `| Planning |`, `| Execute |`, `| Amendment`.

## Phase 1
### T1 — prototyper agent + README agents row
- owner: implementer · status: verified
- depends_on: []
- files: [agents/prototyper.md, README.md]
- risk: low (new read/write-only role, no Bash) → review: self
- model: sonnet
- acceptance: prototyper spec per feature-plan Proposed Design (frontmatter `name: prototyper`, `model: sonnet`, `tools: Read, Write, Edit, Glob, Grep`; writes only the packet path; one self-contained HTML, no network/deps; return ≤ 10 lines). README agents list gets `prototyper.md  # sonnet, chỉ ghi prototype.html: dựng prototype ở planning`.
- verify: `test -f agents/prototyper.md && grep -q '^model: sonnet' agents/prototyper.md && grep -q 'prototype.html' agents/prototyper.md && ! grep -E '^tools:' agents/prototyper.md | grep -qE 'Bash|Agent' && grep -q 'prototyper.md' README.md && ./tests/model-policy.sh`
- attempts: 1/3
- findings: —
- evidence: verify → pass ("OK: model policy …"); self-review of diff OK

### T2 — feature-workflow SKILL: prototype step, matrix, amendment, UI split
- owner: implementer · status: verified
- depends_on: []
- files: [skills/feature-workflow/SKILL.md]
- risk: high (workflow core: every future plan) → review: reviewer
- model: sonnet
- acceptance: AC1 (new step between §2 Explore and §4 Impact and design, renumber as needed), AC2, AC3 (only matrix copy in Stage 1 §5, replacing the three trigger bullets; Execute row points to `## Risk → review`; `S<n>` rule in §6; amendment rule once in Checkpoint C, critic before the user is asked), AC4 UI split in §6. Rewrite line 16 ("Do not ask the user during Stage 1 (except …)") to name both exceptions; do not append a note next to the old text. Keep the lines `tests/model-policy.sh` greps (implementer always runs on sonnet; reviewer `model: opus` … Core Domain or high-risk).
- verify: `grep -q 'Prototype (optional)' skills/feature-workflow/SKILL.md && grep -q 'Prototype: skipped (' skills/feature-workflow/SKILL.md && grep -q '| Stage | Always | On trigger | Never |' skills/feature-workflow/SKILL.md && grep -q 'S<n>' skills/feature-workflow/SKILL.md && grep -q 'one view/component' skills/feature-workflow/SKILL.md && ! grep -q 'security-reviewer when relevant' skills/feature-workflow/SKILL.md && ./tests/model-policy.sh`
- attempts: 1/3
- findings: F1 [minor] skills/feature-workflow/SKILL.md:166 — Execute packet step does not repeat "+ prototype.html when task implements prototyped UI" (steps 3, 7 already require it) · class: doc-gap · status: follow-up; F2 [minor] SKILL.md:268-283 — feature-plan structure does not name the section for `Prototype: skipped (…)` · class: doc-gap · status: follow-up
- evidence: reviewer (opus) verified; verify → pass ("OK: model policy …"). Note: new step 3 renumbered Stage 1: matrix is in step 6 (Reviews), S<n>/UI split in step 7 (Build)

### T3 — PROTOCOL + global policy: allowed prototype touchpoint, defer triggers
- owner: implementer · status: verified
- depends_on: []
- files: [skills/planning-team/PROTOCOL.md, CLAUDE.md]
- risk: high (global policy for all projects) → review: reviewer
- model: sonnet
- acceptance: PROTOCOL §1 and §3 rewritten: planning asks nothing except the no-deliverable question and the `/feature-workflow` prototype review (≤ 3 rounds, only when its trigger fires); §2 `feature` "security-reviewer when relevant" → "security-reviewer per the calling skill's triggers"; §5 keeps "one rewrite" text. CLAUDE.md lines 69, 79 ("no mid-planning questions") and 88 ("Planning does not stop to ask") rewritten to name the prototype exception. Superseded phrases removed, not annotated.
- verify: `! grep -q 'security-reviewer when relevant' skills/planning-team/PROTOCOL.md && ! grep -q 'The user prompts once' skills/planning-team/PROTOCOL.md && grep -q 'prototype' skills/planning-team/PROTOCOL.md && grep -q 'one rewrite' skills/planning-team/PROTOCOL.md && grep -c 'prototype' CLAUDE.md | grep -qv '^0$' && ./tests/model-policy.sh`
- attempts: 1/3
- findings: F3 [minor] CLAUDE.md:69 — `project` profile line names the `/feature-workflow` prototype exception, which cannot fire in /project-init · class: wording · status: follow-up; F4 [minor] skills/planning-team/PROTOCOL.md:18 — §3 heading still "No mid-planning questions" while body lists two touchpoints · class: wording · status: follow-up
- evidence: reviewer (opus) verified; verify → pass ("OK: model policy …")

### T4 — implementer ranged reads
- owner: implementer · status: verified
- depends_on: []
- files: [agents/implementer.md]
- risk: low (one rule bullet) → review: self
- model: sonnet
- acceptance: AC4 implementer part, as one bullet under Rules; keep "Always runs on sonnet" frontmatter description.
- verify: `grep -q 'grep -n' agents/implementer.md && grep -q 'offset' agents/implementer.md && grep -q '150 lines' agents/implementer.md && ./tests/model-policy.sh`
- attempts: 1/3
- findings: —
- evidence: verify → pass ("OK: model policy …"); self-review of diff OK

### T5 — cost-report --since overlap warning
- owner: implementer · status: verified
- depends_on: []
- files: [bin/cost-report.sh, tests/cost-report.sh]
- risk: low (stderr only; stdout contract unchanged) → review: self
- model: sonnet
- acceptance: AC5 and the AC5 test cases in feature-plan Test Strategy, as fixtures inside tests/cost-report.sh (stderr captured to a file, separate from stdout). Do not run `GOLDEN=1`.
- verify: `./tests/cost-report.sh` then, as a separate call, `git diff --exit-code tests/golden`
- attempts: 1/3
- findings: —
- evidence: ./tests/cost-report.sh → PASS: 80 assertions; git diff --exit-code tests/golden → rc 0; self-review of diff OK

### T8 — active-plan hook reads only the header Status
- owner: implementer · status: verified
- depends_on: []
- files: [hooks/active-plan.sh, tests/active-plan.sh]
- risk: low (SessionStart hint only; fixture-tested) → review: self
- model: sonnet
- acceptance: AC8. Line 24: a plan is active only if its first `Status:` line matches `Status:\**[[:space:]]*(Approved|In Progress)`. New fixture cases in tests/active-plan.sh: header `Status: Done` + body line `Status: Approved` → no `Active plan(s)`; header `Status: In Progress` → reported. Keep the hook's output text unchanged.
- verify: `./tests/active-plan.sh`
- attempts: 1/3
- findings: —
- evidence: ./tests/active-plan.sh → all passed; self-review of diff OK

## Phase 2
### T6 — user docs + annotate overlapping report
- owner: implementer · status: verified
- depends_on: [T2, T3]
- files: [docs/usage.md, docs/feature-review-convergence-cost-report-2026-11-23.md]
- risk: low (docs) → review: self
- model: sonnet
- acceptance: AC6 (Vietnamese, matching T2/T3 wording: §B step list gets the Prototype step and the matrix summary; "Phân bổ model" gets `prototyper | Sonnet`). Old report: append a `## Manual note` saying its range overlaps `feature-pr-autonomy-docs-sync` ($20.59 of its $35.03); correct since `2026-11-19T04:04:59Z`; own share ≈ $14.4.
- verify: `grep -q 'Prototype' docs/usage.md && grep -q 'prototyper' docs/usage.md && grep -q 'feature-pr-autonomy-docs-sync' docs/feature-review-convergence-cost-report-2026-11-23.md && grep -q '2026-11-19T04:04:59Z' docs/feature-review-convergence-cost-report-2026-11-23.md`
- attempts: 1/3
- findings: —
- evidence: verify grep chain → pass; self-review of diff OK (Prototype as sub-bullet of §B step 1, matrix table in step 2)

### T7 — planning-policy regression test
- owner: implementer · status: verified
- depends_on: [T1, T2, T3, T4, T6]
- files: [tests/planning-policy.sh]
- risk: low (test only) → review: self
- model: sonnet
- acceptance: AC7 per feature-plan Test Strategy rows AC1–AC4 and AC6, pattern of tests/model-policy.sh (`set -euo pipefail`, `bad()`, `grep -q`); includes the line-order check for `Prototype (optional)` and the negative greps for superseded wording in SKILL.md, PROTOCOL.md, CLAUDE.md.
- verify: `./tests/planning-policy.sh`
- attempts: 1/3
- findings: —
- evidence: ./tests/planning-policy.sh → "OK: planning policy …"; self-review of script OK (failure branches not exercised by mutation)

## Phase gate log
Gate (literal separate calls): `./tests/model-policy.sh`, `./tests/planning-policy.sh` (phase 2), `./tests/cost-report.sh`, `./tests/docs-check.sh`, `./tests/link-skills.sh`, `./tests/dashboard.sh`, `./tests/active-plan.sh`
- Phase 1: model-policy OK; cost-report PASS 80; docs-check all passed; link-skills all passed; dashboard 122 passed; active-plan all passed
- Phase 2: planning-policy OK; model-policy OK; cost-report PASS 80; docs-check all passed; link-skills all passed; dashboard 122 passed; active-plan all passed
