# Verify runs the full suite twice — Implementation Plan
Plan: ./feature-plan.md · Status: Done
Profile: D/mvp/team=1 (inferred)
Suite: `./tests/active-plan.sh && ./tests/benchmark.sh && ./tests/cost-report.sh && ./tests/dashboard-serve.sh && ./tests/dashboard.sh && ./tests/docs-check.sh && ./tests/git-guard.sh && ./tests/link-skills.sh && ./tests/machine-profile.sh && ./tests/model-policy.sh && ./tests/planning-policy.sh && ./tests/pr-status.sh && ./tests/resource-guard.sh && ./tests/resource-ledger.sh && ./tests/scale-stage-policy.sh && ./tests/stack-change-detect.sh && ./tests/task-stats.sh && ./tests/update-prices.sh`
Suite baseline: pass (2026-12-17, ×2 on 688ccce, ~2m25s per run, no SKIPs)

## Phase 1
### T1 — Suite rules in the workflow prose
- owner: implementer · status: verified
- depends_on: []
- files: [skills/feature-workflow/SKILL.md, agents/implementer.md, agents/reviewer.md, agents/test-strategist.md, CLAUDE.md, tests/planning-policy.sh]
- risk: high (global rules read by every project's Execute via symlinks) → review: reviewer
- model: sonnet
- acceptance: AC1–AC6 and AC8 of feature-plan.md with D1-C, D3-B, D4-B:
  - template: `Suite:` and `Suite baseline:` header lines; Stage 1 step 7 picks Suite (all non-live-stack runners, literal `&&` chain, allowlist-checked; test-strategist proposes it);
  - baseline: a `runner` runs Suite ×2 before Phase 1 and on Resume when missing; SKIPs recorded separately;
  - implementer: verify ×2 + Suite ×1; return line `suite: <cmd> → pass | fail (<first failing script>)`; the three AC3 cases;
  - reviewer: Suite ×1; `verified` needs verify and Suite (baseline excepted); self-review path records the implementer's `suite:` line;
  - phase gate: Suite ×2 + live-stack E2E, no part skipped;
  - legacy: plan without `Suite:` at Resume/Finish → Main adds `Suite: legacy`, evidence `suite: legacy`;
  - CLAUDE.md DoD includes the suite; the "do not re-run" line carries the exception for the required second run;
  - pins in `tests/planning-policy.sh`: one literal per rule in the file that holds it, plus the negative pin (old bare sentence gone);
  - no string `scale=` in new prose; `docs/rules.md`, `docs/usage.md` unchanged.
- verify: the plan's `Suite:` command (dogfood)
- attempts: 1/3
- findings:
  - F1 [minor] skills/feature-workflow/SKILL.md:177 — a flaky failure outside the write-set in the reviewer's run forces `rejected`; no rule says how that becomes a follow-up · class: rule-gap · status: follow-up
  - F2 [minor] tests/planning-policy.sh:76-97 — packet Suite+baseline, reviewer `suite:` line, legacy evidence, SKIPs have no literal pin · class: test-gap · status: follow-up
  - F3 [minor] skills/feature-workflow/SKILL.md:194 — phase gate Suite ×2 has long output but Main still runs it itself, no quiet form given · class: context-cost · status: follow-up
- evidence: verify: Suite → pass ×2 (implementer), reviewer (opus) pass; suite: 18-script chain → pass

### T2 — docs-check rule (f): Suite header and suite evidence
- owner: implementer · status: verified
- depends_on: []
- files: [bin/docs-check.sh, tests/docs-check.sh]
- risk: low → review: reviewer (it gates every Finish)
- model: sonnet
- acceptance: AC7 (D4-B): rule (f) reads `Suite:` from the first 10 lines; missing, empty or `n/a` → `docs-check: plan has no usable Suite: header`; `Suite: legacy` → ok and evidence not checked; parsed per `### T<n>` block, status from the `- owner: … · status:` line; a `verified` block whose `evidence:` line lacks `suite:` (or has no `evidence:` line) → `docs-check: T<n> verified without suite evidence`. Tests: the `plan()` helper writes a default `Suite:` line (existing cases stay green, `two-problems` stays at 2 lines) + the 12 new cases listed in feature-plan.md Test Strategy.
- verify: the plan's `Suite:` command
- attempts: 1/3
- findings: —
- evidence: verify: Suite → pass ×2 (implementer), reviewer pass; suite: 18-script chain → pass

## Phase 2
### T3 — Change record
- owner: implementer · status: verified
- depends_on: [T1, T2]
- files: [docs/changes/19-verify-full-suite.md, docs/changes/README.md]
- risk: low → review: self
- model: sonnet
- acceptance: change entry in the existing format (Vấn đề, Nguyên nhân, Cách sửa table, Bằng chứng / kiểm tra, Chưa làm / rủi ro) citing the 4 blockers and D1–D4; README index row 19 (18 was taken by #20; user approved 19 at Checkpoint C, 2026-12-17). Manual check: the row exists.
- verify: `./tests/docs-check.sh`
- attempts: 1/3
- findings: —
- evidence: verify: ./tests/docs-check.sh → pass ×2; suite: 18-script chain → pass (implementer), README row 19 checked

## Phase gate log
- Phase 1: Suite ×2 → pass ×2 on 9e59266, no SKIPs
- Phase 2: Suite ×2 → pass ×2 on 8ff913e, no SKIPs
