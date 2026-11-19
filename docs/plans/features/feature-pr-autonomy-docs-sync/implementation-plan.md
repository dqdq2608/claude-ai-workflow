# PR autonomy + milestone docs sync — Implementation Plan
Plan: ./feature-plan.md · Status: In Progress

Contracts, classification rules and test cases: feature-plan.md §Proposed Design and §Test Strategy (paste the needed parts into each task packet).

## Phase 1
### T1 — `bin/pr-status.sh` (watch, list) + tests
- owner: implementer · status: verified
- depends_on: []
- files: [bin/pr-status.sh, tests/pr-status.sh]
- risk: high (a false `ok` defeats the feature) → review: reviewer
- model: sonnet
- acceptance: AC1, AC2 with the contracts in feature-plan (gh 2.45 has no `gh pr checks --json`; state from `gh pr view --json number,baseRefName,mergeable,statusCheckRollup`; `timeout -k 1`; `PRS_SLEEP` seam; one jq filter for parsing). Tests: every AC1/AC2 row of the Test Strategy table, strict stub gh.
- verify: `./tests/pr-status.sh`
- attempts: 4 (3rd and 4th attempts user-approved, opus; review scope bounded to the 4 findings of review 3, new minors → follow-ups)
- evidence: `./tests/pr-status.sh` → all passed; reviewer (opus, bounded scope) verified on attempt 4 (a1-a3 rejected; a3, a4 user-approved)

### T3 — `bin/docs-check.sh` + tests
- owner: implementer (no learning task: lesson plan-human-task-declined) · status: verified
- depends_on: []
- files: [bin/docs-check.sh, tests/docs-check.sh]
- risk: high (a gate that passes falsely defeats the feature) → review: reviewer
- model: sonnet
- acceptance: AC4 with the docs-check contract (base fallback, map detection, token filter, `/`-boundary coverage, exemptions with a `shortcut:` comment, `--no-renames --diff-filter=A`, exact `Step <N>` match, ok line with ticked steps and next step). Tests: every AC4 row of the Test Strategy table.
- verify: `./tests/docs-check.sh`
- attempts: 1/2
- evidence: `./tests/docs-check.sh` → all passed; reviewer (opus) verified on attempt 2 (attempt 1 rejected: bad --base silent false pass)

## Phase 2
### T2 — PR line in `hooks/active-plan.sh` + first test
- owner: implementer · status: verified
- depends_on: [T1]
- files: [hooks/active-plan.sh, tests/active-plan.sh]
- risk: low → review: self
- model: sonnet
- acceptance: AC3. Plan line printed first and unchanged; then `"$wf/bin/pr-status.sh" list` (also when `docs/plans` is missing: restructure the early exits); each line `Open PR needs attention: #<n> <branch> (<class>). Act only if not mid-Execute and the tree is clean: follow PR follow-up in /feature-workflow.`; skip on `source=compact`; exit 0 always.
- verify: `./tests/active-plan.sh`
- attempts: 0/2
- evidence: `./tests/active-plan.sh` → all passed; self-review of git diff hooks/active-plan.sh

### T4 — feature-workflow SKILL.md: Finish, PR follow-up, roles
- owner: implementer · status: verified
- depends_on: [T1, T3]
- files: [skills/feature-workflow/SKILL.md]
- risk: high (every Execute run; force-push authority) → review: reviewer
- model: sonnet
- acceptance: AC5.
  - Finish, in order: set `Status: Done`; docs sync by an `implementer` subagent with `model: opus` spawned by Main (KD6; packet: `git diff --stat origin/<base>...HEAD`, plan `Steps:`, code-map + roadmap sections, task deliverables; edits code map, README, roadmap — full edit authority; returns the list of roadmap changes for the report); Main commits `docs(<slug>): finish sync`; `~/claude-ai-workflow/bin/docs-check.sh <plan>` (fail → fix, re-run once, still failing → Checkpoint C); report ticked steps + next step; then "Open a PR?". Replaces "Propose (do not make)…".
  - New `### PR follow-up` (Main = the child resumed with "yes", or the direct/fallback session; parent only relays): `pr-status.sh watch <pr>` as one Bash call with `timeout: 600000`; PR write-set = `git diff --name-only origin/<base>...HEAD`; ci-failed → `gh run view <id> --log-failed | tail -80` → implementer packet (write-set only, do not weaken tests/CI); conflict → `git rebase origin/<base>`, implementer edits conflicted files, Main runs `git add <files>` and `git -c core.editor=true rebase --continue`; phase gate; commit `Task: PR-fix` trailers, review `reviewer` if a high-risk task's files are touched; push (`--force-with-lease` after rebase); ≤ 2 attempts; pending → `HANDOFF: checkpoint`.
  - SessionStart PR line: information only; act when not mid-Execute and the tree is clean (switch to the PR head branch); parent+child: tell the user, on yes launch child `headless Execute PR follow-up #<n>`.
  - Checkpoint C gains: fix outside the PR write-set, manifest fix (stack-change-detect after Done), 2nd failed fix, `watch` exit 3.
  - Git-roles rows: Finish docs commit (child), PR follow-up (child), PR-fix commits (child). Template header gains `Steps:`.
  - Hand-off (KD7): default after approval = parent + child. Main commits the plan docs, then tells the user to send `/clear` and `tiếp tục` (no `/model` switch); that cleared session is the parent: it launches the headless Sonnet child and, at each `HANDOFF:`, relays a short summary of the question and resumes the child with the answer. Direct mode (`/model sonnet` + `tiếp tục — headless Execute`) stays as the fallback when `claude` is blocked. Update the "Default after approval: direct mode" paragraph and the reason (relay cost came from the planning context, which `/clear` removes).
  - Net growth ≤ ~30 lines.
- verify: `grep -q "### PR follow-up" skills/feature-workflow/SKILL.md && grep -q "pr-status.sh watch" skills/feature-workflow/SKILL.md && grep -q "docs-check.sh" skills/feature-workflow/SKILL.md && grep -q "force-with-lease" skills/feature-workflow/SKILL.md && grep -q "Status: Done" skills/feature-workflow/SKILL.md && grep -q "Task: PR-fix" skills/feature-workflow/SKILL.md && grep -q "Steps:" skills/feature-workflow/SKILL.md && ! grep -q "Propose (do not make)" skills/feature-workflow/SKILL.md`
- attempts: 1/2
- evidence: verify grep chain rc=0; reviewer (opus) verified on attempt 2 (a1 rejected: Models rule contradiction, Finish order)

### T5 — Policy and user docs
- owner: implementer · status: verified
- depends_on: [T1, T3]
- files: [CLAUDE.md, skills/project-init/SKILL.md, README.md, docs/usage.md, docs/rules.md, docs/hooks-sandbox.md]
- risk: high (global policy, symlinked) → review: reviewer
- model: sonnet
- acceptance: AC6. CLAUDE.md §8: Main updates the roadmap at Finish (A2) and reports changes; Git line: `--force-with-lease` on own non-main branch after a rebase pre-authorized; Orchestration: PR follow-up ≤ 2 attempts, then ask. project-init:160 milestone plan header `Steps:`. usage.md:54 and rules.md:35 match. README lists `bin/pr-status.sh`, `bin/docs-check.sh`. hooks-sandbox.md documents the PR line of active-plan.sh.
- verify: `! grep -q "only after feature approval and with the user's agreement" CLAUDE.md && grep -q "force-with-lease" CLAUDE.md && grep -q "Steps:" skills/project-init/SKILL.md && grep -q "pr-status.sh" README.md && grep -q "docs-check.sh" README.md && grep -q "pr-status.sh" docs/hooks-sandbox.md && ! grep -q "chỉ đề xuất, không tự sửa" docs/usage.md`
- attempts: 0/2
- evidence: verify grep chain rc=0; reviewer (opus) verified, no unrelated policy weakened

## Phase gate log
Gate (all phases): `./tests/pr-status.sh && ./tests/docs-check.sh && ./tests/active-plan.sh && ./tests/git-guard.sh`
- Phase 1: all four test scripts → passed (T1, T3 verified)
- Phase 2: ./tests/pr-status.sh, docs-check.sh, active-plan.sh, git-guard.sh → all passed (T2, T4, T5 verified)

## Follow-ups
- pr-status.sh minors (review 4): silence bash "Killed" job message when gh ignores TERM; note in usage that --timeout <= 5 leaves the watch ~1 s; leading-zero PRS_* values accepted as decimal.
- SKILL.md minors (T4 review): template `model:` line could mention the Finish opus exception; Git-roles push row could say "and at Finish"; Cost report: include path in the step 9 report.
- Smoke test on the first real PR with CI (A8): run `pr-status.sh watch` and compare with the GitHub UI.
