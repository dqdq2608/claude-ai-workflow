---
name: cost-review
description: Analyze a Claude Code cost report for a project (main agent + subagents) and recommend concrete ways to cut cost without lowering quality. Use when the user asks to review cost, "why is this expensive", "how to reduce cost", after finishing a project/feature, or hands over a cost-report.md. Read-only; proposes changes, applies none without approval.
---

# Cost Review

## 1. Get the report
- If the user gave a report file or pasted one, use it.
- Otherwise generate it for the project directory (default: current directory):
  `~/claude-ai-workflow/bin/cost-report.sh <project_dir> > <project_dir>/docs/cost-report-<YYYY-MM-DD>.md`
  For one milestone, add `--since <T>` (and `--until <T>`): only sessions starting in [since, until) and task commits in that range. The user names the range, or take `since` from the `Generated` line of the previous milestone report. Write it to `docs/<milestone slug>-cost-report-<YYYY-MM-DD>.md`.
  If the shell refuses to run the script (e.g. a lean-ctx allowlist), tell the user to run it themselves or `lean-ctx allow cost-report.sh`; do not work around the block.
- Prices are estimates from `~/claude-ai-workflow/lib/prices.json`. Say so when quoting dollars.
- Previous report: the newest other `docs/*cost-report-*.md` of the same kind (milestone vs whole project) in the project. If one exists, compare first: total, main share, $/subagent run, cache read per call, calls > 50, rejections. For each workflow change made since then (`git -C ~/claude-ai-workflow log --since=<previous report date>`), say whether the numbers moved the way it predicted. A whole-project report covers all sessions, so compare the per-session table for the new sessions, not the cumulative total. Milestone reports (made with `--since`) do not overlap, so compare their totals and per-unit numbers directly.
- Workflow versions: use the report's **By workflow version** table. Compare per-unit numbers ($/task, main calls/task, main cache read/call, main Bash, compacts, avg hand-back tok), never totals: workloads differ. A plain hash is stamped by the `SessionStart` hook; `≈hash` is inferred from the commit at session start (misses uncommitted edits and branch switches) — say which kind each comparison relies on. A `+dirty` stamp means uncommitted workflow edits were live. With fewer than ~3 tasks in a version, call the comparison anecdotal.
- Outcomes: read the report's **Outcomes by workflow version** table (N, L, C, Cn, FPA, R, M, E, T per version, from task commits with `Task:`/`Session:` trailers). Rule: a change is `better` only if Cn fell ≥ 10% with FPA not lower by more than 0.05 and E not higher; if the FPA or E rule fails it is `worse`. Quote the in-report verdict as indicative only (workloads differ, squash-merge drops trailers, abandoned tasks inflate FPA) and suggest `~/claude-ai-workflow/bin/benchmark.sh run` on each version then `compare <A> <B>` to confirm; it costs money, so ask first.
- **Project mode** (argument is the project dir, or the user asks to review the whole project): read every milestone report `docs/*-cost-report-*.md` (not `project-cost-report-*`) in milestone order, plus the newest `docs/project-cost-report-*.md` (none → generate the whole-project report as above).
  - Missing reports, before the trend table. Milestones = `docs/plans/milestone-*-implementation-plan.md` and `docs/plans/features/*/implementation-plan.md` with `Status: Done` or every task `verified`, ordered by the first commit of the plan file (`git log --reverse --format=%cI -- <plan> | head -1`). A milestone has a report when `docs/<slug>-cost-report-*.md` exists (slug = plan file name without `-implementation-plan.md`; `-` and `_` count as equal).
    - Missing and older than an existing milestone report → do not generate: that later report started from the boundary before the gap, so it already holds these sessions; say which report covers it.
    - Missing and newer than every milestone report → generate it, oldest first: `since` = the previous report's `_Range:` until, else its `Generated`, else none; `until` = the first commit of the next milestone's plan file, none for the last one. Name it `docs/<slug>-cost-report-<YYYY-MM-DD>.md` and list it as backfilled (its planning sessions before that commit fall into the earlier milestone).
  - Trend table, one row per milestone: total $, $/task, main share, FPA, rework share R, runs > 50 calls, workflow version(s). Per-unit columns decide; totals only show scale.
  - Between consecutive milestones: list the workflow commits in that range (`git -C ~/claude-ai-workflow log --since=<previous Generated> --until=<next Generated>`) and say which per-unit moves each one explains; no matching move → "no visible effect".
  - Take numbers for old milestones from their report files: transcripts may be gone (retention), and the files keep the manual notes. Check that the milestone totals add up to the project total (±5%); a gap means sessions outside every milestone range or deleted transcripts, so say which.
  - Recommendations target the trend: a lever that already worked (keep), one that did not (revert or rework), and the costliest signal still present in the latest milestone.
- Estimate vs actual: if the plan has a Resource budget/estimate, compare it with actuals (`~/claude-ai-workflow/bin/task-stats.sh`): `k = actual / estimate`; flag |k − 1| > 0.3 and name the estimate input that was off.

## 2. Read the evidence before judging
For the top 3 most expensive runs (in project mode: top 3 of the whole project, from milestones whose transcripts still exist), open the transcript (`~/.claude/projects/<encoded path>/<session>/subagents/agent-*.jsonl`, or the session `.jsonl` for main) and find *why*: which tool calls repeat, which files were read in full, how long the context grew. Cite what you saw. Never guess a cause the transcript does not show.

## 3. Check these levers, in order of usual savings

| Signal in the report | Likely cause | Lever |
|---|---|---|
| Subagent run with many API calls (> 50) | Polling, retry loops, wandering exploration | Fix the loop (no-poll rule), tighter task packet, smaller task |
| Main agent is the largest share | Main agent reads/explores itself on Opus | Delegate broad reading to `Explore`; keep main for coordination; pass file paths not contents |
| High cache read with many calls | Long agent loop re-reading a large context each turn | Fewer turns: narrower `files`, give exact paths and acceptance up front, split huge tasks |
| High cache write share, many short runs | Cold-start cost per subagent outweighs work done | Merge tiny tasks into one run; skip review for genuinely low-risk tasks |
| High output share | Verbose reports, whole-file rewrites, long thinking | Enforce the terse return formats; prefer Edit over full rewrites |
| Repeated agent+task | Rejected attempts | Clearer acceptance criteria / verify commands in the plan |
| Opus where Sonnet would do (or Sonnet where Haiku would do) | Model over-provisioned for routine work | Downgrade that agent or that task's `model`, only if quality held (check review verdicts) |
| Reviewer runs on low-risk tasks | Risk classification too broad | Tighten risk rules in `feature-workflow` |

Do not recommend a cheaper model or skipping review for Core Domain / high-risk work.

## 4. Report back
1. Headline: total, biggest cost driver, change vs the previous report (if any; in project mode the milestone trend table), and the 1–3 changes with the largest expected saving.
2. Ranked recommendations: evidence (report row + transcript finding) → change → where to change it (exact file in `~/claude-ai-workflow/`, e.g. `agents/implementer.md`, `skills/feature-workflow/SKILL.md`) → estimated saving ($ or % of total, labeled as estimate) → quality risk.
3. What you did not check.

Propose diffs; edit workflow files only after the user approves.
