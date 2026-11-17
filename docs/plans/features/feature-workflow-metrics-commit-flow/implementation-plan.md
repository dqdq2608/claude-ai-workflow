# Workflow metrics + benchmark + per-task commits — Implementation Plan
Plan: ./feature-plan.md · Status: Approved

## Phase 1

### T1 — Commit/push/PR policy by role
- owner: implementer · status: verified
- depends_on: []
- files: [CLAUDE.md, skills/feature-workflow/SKILL.md, agents/implementer.md]
- risk: high (workflow core; grants git autonomy) → review: reviewer
- model: sonnet (opus only on attempt 2)
- acceptance: AC1, AC2 — every row of the feature-plan role table, the commit message format with the 5 trailers (`Attempts` = plan attempts + 1), `Session: <uuid>` in the parent's launch prompt, push skipped without remote, PR via HANDOFF + resume, fallback-mode line, spawn description `T<n> a<k>: <deliverable>`, convention check with `git log --no-merges`; implementer.md never commits/pushes.
- verify: `for p in 'Task:' 'Attempts:' 'Review:' 'Plan:' 'Session:' 'git push -u' 'gh pr create' 'no-merges' 'a<k>'; do grep -qF "$p" skills/feature-workflow/SKILL.md || { echo "missing $p"; exit 1; }; done && grep -qi 'pr create' CLAUDE.md && grep -qi 'never.*\(commit\|push\)' agents/implementer.md && echo OK`
- attempts: 0/2
- evidence: verify → OK; reviewer(opus) verified; minor finding (parent step 4 PR relay) fixed by Main in SKILL.md

### T2 — git-guard blocks bulk staging/commit (optional, A3)
- owner: implementer (user declined the learning task) · status: verified
- depends_on: []
- files: [hooks/git-guard.sh, tests/git-guard.sh]
- risk: high (runs on every Bash call; false positive blocks work) → review: reviewer
- acceptance: AC3. Exit 2: `git add -A`, `git add --all`, `git add -u`, `git add .`, `git commit -a -m x`, `git commit -am x`, `git commit --all`, `git -C d add -A`, `cd x && git add -A`. Exit 0: `git add -- a b`, `git add a.sh`, `git add ./a.sh`, `git add .gitignore`, `git add src/.hidden`, `git add src/`, `git commit -m "add -A later"`, heredoc commit message containing `git add .`, `git commit --amend`, `git commit --allow-empty -m x`, `git commit --author="a <b>" -m x`, `git stash -a`. Accepted limit (documented in the hook): `echo "git add -A"` is blocked. Existing: push main / merge on main / `gh pr merge` → 2; push feature branch → 0. Payloads use `cwd` = temp repo with main + feature branch.
- verify: `./tests/git-guard.sh`
- attempts: 0/2
- evidence: `./tests/git-guard.sh` → all passed (nested `bash` blocked by lean-ctx allowlist); reviewer(opus) verified. Follow-ups (minor, outside AC3): 2nd `git add`/`commit` in a compound cmd not checked; `add --update`/`-fA` not blocked; `commit -m"..-a.."` false positive.

### T3 — Report: run attempt/verdict + Outcomes by workflow version
- owner: implementer · status: verified
- depends_on: []
- files: [bin/cost-report.sh, lib/pricing.jq, lib/report.jq, tests/cost-report.sh]
- risk: high (metric decisions rely on it) → review: reviewer
- acceptance: AC4, AC5, with the fixture and edge cases listed in feature-plan Test Strategy. Task commits come from `git -C <project_dir> log --all --no-merges` (not the workflow repo); join by `Session:` trailer, fallback by time; footer notes squash-merge loss, abandoned-task FPA bias, indicative verdict. `tests/cost-report.sh` runs with `HOME=$tmp` only.
- verify: `./tests/cost-report.sh`
- attempts: 1/2 (a1 rejected: Verdict read only from text blocks, but subagents report via SubagentHandback tool_use → `-` on real data; plus untested E branch, empty `Fixes:` ref, fixture git under real HOME)
- evidence: `./tests/cost-report.sh` → PASS: 29 assertions; reviewer(opus) verified a2; real-repo report shows real verdicts. Follow-up: prefer a `status:`/`verdict:` line over first keyword in prose.

### T4 — Benchmark script + 3 fixture tasks
- owner: implementer · status: completed (unit test passed via ./tests/benchmark.sh; paid run deferred until T3 is committed so the workflow tree is stable)
- depends_on: []
- files: [bin/benchmark.sh, bench/tasks/small/**, bench/tasks/medium/**, bench/tasks/bugfix/**, tests/benchmark.sh]
- risk: low (new standalone script) → review: self
- acceptance: AC6, design per feature-plan Benchmark (fresh child session, bare origin, simulated approval, abort on workflow change, loud failure without `total_cost_usd`, default 3 reps). Reference solutions live only in `tests/`.
- verify: `./tests/benchmark.sh`; then, with the user's go-ahead (A5), `bin/benchmark.sh run --reps 1 small && tail -1 ~/.claude/logs/bench.tsv | awk -F'\t' '$5 > 0 && $9 >= 1 {ok=1} END {exit !ok}'` (cols: time, wf, task, rep, $, turns, duration, pass, task commits, pushed)
- attempts: 0/2
- evidence: —

## Phase 2

### T5 — Docs
- owner: implementer · status: pending
- depends_on: [T1, T2, T3, T4]
- files: [skills/cost-review/SKILL.md, README.md, docs/changes/14-metrics-benchmark-commits.md]
- risk: low → review: self
- acceptance: AC7. cost-review reads the Outcomes table, applies the rule, says the in-report verdict is indicative and suggests `benchmark.sh` to confirm; README lists `bin/benchmark.sh`, `bench/`, `tests/`, the commit flow; change doc uses the 5 headings of `12-*.md`.
- verify: `grep -q benchmark README.md && grep -q FPA skills/cost-review/SKILL.md && for h in 'Vấn đề' 'Nguyên nhân' 'Cách sửa' 'Bằng chứng' 'Chưa làm'; do grep -q "## $h" docs/changes/14-metrics-benchmark-commits.md || exit 1; done && echo OK`
- attempts: 0/2
- evidence: —

## Phase gate log
- Phase 1: `for t in tests/*.sh; do "./$t" || exit 1; done` → —
- Phase 2: same → —
