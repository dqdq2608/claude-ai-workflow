# Workflow metrics + benchmark + per-task commits — Feature Plan

**Answer to the user's question ("commit/push có cần hỏi không?"):** No. After this change, commit and push of a feature branch are pre-authorized in the policy; only opening a PR is asked. Merging stays the user's.

## What This Feature Does

### Original request (verbatim)
> ok lên kế hoạch thêm vào report và script benchmark. Và hiện tại đang có vấn đề là agent đang bị bulk commit mà không commit nhỏ nhỏ và để ứng với git commit convention và vẫn phải hỏi tôi về vấn đề commit và push, tạo PR thì có thể hỏi tôi nhưng những vấn đề nhỏ như commit và push thì có cần thiết để hỏi không

"thêm vào report" refers to the previous answer in this chat: add to the cost report (1) attempt + verdict per run, (2) lines changed per task, (3) per-workflow-version metrics `C`, `Cn`, `FPA`, `R`, `M`, `E`, `T`, (4) the decision rule; plus a benchmark script (fixed task set, headless runs, noise measurement, median comparison).

### Problem
1. The cost report shows where money goes but not **cost per accepted unit of work** or **quality**, so a workflow change cannot be judged "cheaper and not worse".
2. Natural workloads differ between sessions; there is no fixed benchmark to separate real gains from noise.
3. Execute ends with one bulk commit (e.g. `fc8e965` holds a whole feature). The workflow has **no commit rule**, so Claude Code's default ("commit or push only when the user asks") applies and the agent asks every time.

### Behavior after the change
Role split (lesson `plan-role-ambiguity-shared-skill`):

| Step | Who | Asks user? |
|---|---|---|
| Create feature branch (`git switch -c feat/<slug>`) if on main/master; commit the approved plan docs | **parent**, before launching the child | no |
| Commit each task after it is `verified` | **child** (single writer) | no |
| Push the branch after each phase gate (skip if `git remote` is empty) | **child** | no |
| Ask "open a PR?" | **child** ends with `HANDOFF: done` + the question; parent relays | **yes** |
| `gh pr create` on yes | **child**, resumed by the parent with the answer (it has the summary) | — |
| Merge | user | — |
| Fallback mode (no parent, `tiếp tục — headless Execute` typed in chat) | the session does both roles and asks the user directly | PR only |
| Small task outside the workflow | the session: commit one logical change, push; branch first if on main | PR only |

Subagents never commit or push.

**Commit message:** Conventional Commits (`<type>(<scope>): <subject>`, types feat/fix/docs/refactor/test/chore) unless the project documents another convention (CONTRIBUTING, CLAUDE.md). Body: one line of what/why. Trailers:
```
Task: T3
Attempts: 1            # = plan attempts + 1 (plan counts rejections, starts at 0)
Review: self | reviewer | reviewer+security
Plan: <slug>
Session: <uuid>        # the child's session id, passed literally in the parent's launch prompt
```
Each task commit stages that task's `files` + `implementation-plan.md` by name. With parallel tasks the plan file in the first commit also carries the others' status lines; accepted.

**Anti-bulk check (optional, A3):** `git-guard.sh` blocks `git add -A|--all|-u|.` and `git commit -a|-am|--all`; message: stage the task's files by name.

**Report:** new section **Outcomes by workflow version** + an indicative verdict line; subagent run table gains `Attempt` and `Verdict`. Until task commits with trailers exist, the section shows `-` (all history before this change).

**Benchmark:** `bin/benchmark.sh run` / `compare` (below).

### Acceptance criteria
- AC1: `CLAUDE.md` Git bullet pre-authorizes commit (per verified task / logical change, Conventional Commits by default, files staged by name) and push of non-main branches (skip without remote); asks before `gh pr create`; keeps "never merge/push into main"; subagents never commit.
- AC2: `feature-workflow` states every row of the role table above: parent branch + plan-doc commit before launch and `Session: <uuid>` in the launch prompt; child commit per verified task with the 5 trailers; push after phase gate; PR question at Finish via HANDOFF and child resumed to run `gh pr create`; fallback mode line; spawn description `T<n> a<k>: <deliverable>`; convention check uses `git log --no-merges`. `agents/implementer.md`: never commit/push.
- AC3: `git-guard.sh` blocks and allows exactly the cases in T2; existing guard behavior unchanged.
- AC4: `cost-report.sh <project_dir>` reads the **project's** `git log --all --no-merges` for task commits, joins them to sessions by `Session:` trailer (fallback: the session whose window contains the commit time, else the latest session started before; commits before any session dropped), and prints N, L, C, Cn, FPA, R, M, E, T per version plus the verdict line, matching a hand-checked fixture; no git repo / no trailers / N=0 / L=0 → `-`, exit 0.
- AC5: Subagent runs show attempt (`a<k>` or `attempt <k>` in description, else 1) and verdict (first of `verified|rejected|completed|blocked` in the last assistant text, else `-`); `log-subagent.sh` still writes its line.
- AC6: `benchmark.sh compare` prints per-task medians, noise and the right verdict on synthetic data for better / worse / within noise / inconclusive; edge cases (1 rep, task in one version only, even count) don't crash. `run` fails loudly when `claude` is missing or `total_cost_usd` is absent; one real `run --reps 1 small` passes end to end (paid, A5).
- AC7: `cost-review` skill, README and `docs/changes/14-*.md` describe metrics, rule, benchmark and commit flow.

### Non-goals
No dashboard, database or CI. No automatic PR. No change to models or review rules. No retroactive metrics for old sessions.

## Existing System Context (verified by reading)
- `bin/cost-report.sh`: run records via `run_summary` (`lib/pricing.jq`); stamps from `~/.claude/logs/workflow-version.log` keyed by session_id; workflow commits from `git -C $lib/..` (the workflow repo, not the project); output by `lib/report.jq`.
- `lib/report.jq`: sessions table with `wf`; "Repeated agent+task" signal groups runs by `T<n>` desc prefix.
- `hooks/git-guard.sh`: regex; strips heredoc bodies and quoted `-m` messages only; exits 0 outside a git repo; blocks merge/push to main and `gh pr merge`; fetch+rebase before new branch.
- `hooks/log-subagent.sh` calls `run_summary(false)`.
- `skills/feature-workflow/SKILL.md`: parent launches child with `--session-id $u`; parent runs no git while the child runs; child resume relay exists; fallback no-parent mode exists. No commit/push rule anywhere in `CLAUDE.md`, `skills/`, `agents/`.
- This repo's non-merge subjects are imperative sentences (not Conventional Commits); 4 of the last 8 subjects are PR merges.
- No test suite. No `claude -p` exec logs yet, so JSON result fields are not observed.
- No code map; repo ≈320 lines of scripts, all relevant files read directly.

## Domain and Boundaries
| Area | Responsibility | Data |
|---|---|---|
| Policy (`CLAUDE.md`, `feature-workflow`) | when to commit/push/ask, by role | — |
| `git-guard.sh` | mechanical git safety | — |
| Project git history | source of truth for task outcomes (trailers + numstat) | target project |
| Transcripts + `workflow-version.log` | cost per run/session, version per session | Claude Code / hook |
| `cost-report.sh` / `report.jq` | join cost × outcomes per version | read-only |
| `benchmark.sh` + `bench/tasks/` | controlled comparison | `~/.claude/logs/bench.tsv` |

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Commits | none defined → bulk, agent asks | child commits per verified task | more, smaller commits; parallel tasks committed sequentially by the child |
| Push | asks | child after each phase gate | feature branch only; guard blocks main |
| PR | ad hoc | asked at Finish, child creates on yes | unchanged risk |
| Bulk `git add` | allowed | blocked (optional T2) | false positives possible; `echo "git add -A"` gets blocked (accepted limit) |
| Report | cost only | + outcomes from project git log | squash merge / deleted branch loses trailers (`--all` mitigates; footer note) |
| `run_summary` | tokens/cost | + `verdict` | must keep `log-subagent.sh` working |
| Benchmark | none | new | spends money; checking out another workflow version affects every live session |

## Proposed Design

### Execute flow
```mermaid
sequenceDiagram
  participant P as Parent (chat)
  participant C as Child (headless)
  participant I as implementer
  participant R as reviewer
  participant G as git
  P->>G: switch -c feat/<slug> (if on main); commit plan docs
  P->>C: claude -p --session-id <uuid> "... Session: <uuid> ..."
  C->>I: "T3 a1: ..." task packet
  I-->>C: completed + verify
  C->>R: review (if not self)
  R-->>C: verified | rejected
  C->>G: add -- <files> <plan>; commit (5 trailers)
  Note over C,G: phase gate passes
  C->>G: push -u origin <branch> (skip if no remote)
  C-->>P: HANDOFF: done + "Open a PR?"
  P->>C: --resume with user's answer
  C->>G: gh pr create (on yes)
```

### Report formulas (per workflow version)
- `N` = task commits · `L` = added+deleted lines of those commits
- `C = $ / N` · `Cn = $ / (L/100)`
- `FPA = count(Attempts == 1) / N`
- `R = $ of runs after the first per (agent, T<n>) in a session / $`
- `M = main $ / N` · `E = (task commits later reverted or referenced by a `Fixes: <sha>` trailer) / N` · `T = session wall time / N`
- Indicative verdict (two most recent versions, both N ≥ 3): `better` if `Cn_new ≤ 0.9·Cn_old` and `FPA_new ≥ FPA_old − 0.05` and `E_new ≤ E_old`; `worse` if the FPA or E rule fails; else `no clear change`; otherwise `inconclusive (N<3)`. Footer: natural workloads differ — confirm with the benchmark. Abandoned tasks (2 rejections, no commit) inflate FPA; R still counts their cost. E is usually 0 unless reverts/`Fixes:` are used.

### Benchmark
```
bench/tasks/<name>/
  repo/        # tiny Python stdlib project
  prompt.txt   # the /feature-workflow request
  check.sh     # hidden acceptance tests (python3 -m unittest) run against the result
```
Tasks: `small` (add one option), `medium` (feature over 2–3 files), `bugfix`.

`benchmark.sh run [--reps 3] [--plan-model opus] [task…]`, per task × rep:
1. temp dir ← `repo/`; `git init -b main`, initial commit; a bare repo as `origin` (exercises push).
2. Stage 1: `claude -p --model <plan-model> --permission-mode auto --output-format json "/feature-workflow <prompt>"`.
3. Approve: set `Status: Approved` in both plan files (simulated user approval).
4. Stage 2: a **fresh** session with the parent-step command: `claude -p --model sonnet --permission-mode auto --session-id <uuid> --output-format json "tiếp tục — headless Execute … Session: <uuid>"`.
5. `check.sh <dir>` → pass/fail; count commits with `Task:` trailer; pushed (origin has the branch) yes/no.
6. Append TSV: time, workflow hash(+dirty), task, rep, $ (stage 1 + stage 2 `total_cost_usd`), turns, duration, pass, task commits, pushed.
Aborts if workflow HEAD or dirty state changes during the run; prints "do not use other Claude sessions while benchmarking". Fails loudly if `total_cost_usd` is missing.

`benchmark.sh compare <A> <B>`: per task median $ and pass rate; noise `Nz` = median over tasks of `(max−min)/mean` within A (undefined with 1 rep → `inconclusive`); verdict `better` if median-$ drop > max(10%, 2·Nz) and pass rate not lower; `worse` if pass rate lower by more than one run; `inconclusive` if lower by exactly one run; else `within noise`.

Version under test = the checked-out workflow behind the `~/.claude` symlinks; baseline = check out the old commit and `run` again.

## Architecture Review
Round 1: `agree-with-changes`, all 11 findings accepted:
1 fresh child session in benchmark; 2 bare origin + "skip push without remote"; 3 role table (parent branch/plan commit, child PR via resume, fallback line); 4 `Session:` trailer join, time as fallback; 5 `git log --all` + footer; 6 `Attempts` = plan attempts + 1; 7 hook cases `-am`, `--amend/--author/--allow-empty`, `-u`, `<dir>/`, `echo` limit; 8 3 reps + one-run drop = inconclusive; 9 abort on workflow change; 10 plan file in task commits accepted; 11 `--no-merges`. Suggestion "drop the in-report verdict" partly taken: kept, labeled indicative, benchmark is the deciding check.

## Data Store
New append-only `~/.claude/logs/bench.tsv`. Git trailers in target projects. No schema/migration.

## Test Strategy
Round 1 (`test-strategist`): every AC has a test; verify commands fixed. Each `tests/*.sh` is self-contained (`mktemp -d`, `HOME=$tmp`, trap cleanup), never writes the real `~/.claude`.

| AC | Test |
|---|---|
| AC1, AC2 | grep for each required phrase/trailer + reviewer reads the text (static, weak by nature) |
| AC3 | `tests/git-guard.sh`: payloads with `cwd` = temp repo (main + feature branch + upstream); block/allow lists in T2; existing push/merge/`gh pr merge` cases |
| AC4 | `tests/cost-report.sh`: temp project repo with 4 trailer commits (round numbers; one `Attempts: 2`, one reverted, one via time fallback) + fake `$HOME/.claude/projects/<encoded>/` transcript with known tokens + `workflow-version.log`; asserts every metric; edge cases: no git, no trailers, commit before any session, N=0/L=0, N<3, verdict boundaries (exactly 0.9× and −0.05 → better), single version → no verdict |
| AC5 | jq unit cases: `T3 a2: x`, `attempt 2`, none → 2,2,1; last text verified/rejected/none/empty → value/value/-/-; both words → first; `log-subagent.sh` under fake HOME appends a line |
| AC6 | `tests/benchmark.sh`: synthetic TSV cases + edge cases; every `check.sh` fails on untouched `repo/` and passes on a reference patch kept in `tests/`; `run` with no `claude` on PATH fails cleanly |
| AC7 | `grep -q` per doc; change doc has the 5 headings |

Not testable automatically: the LLM actually committing per task — the benchmark's `task commits` and `pushed` columns expose it.

## Key Design Decisions
| # | Recommendation | Alternatives | Why | Status |
|---|---|---|---|---|
| D1 | Child (single writer) commits per verified task | implementer commits; per phase | parallel implementers would race on the index; per task = small commits | Recommendation (architect agrees) |
| D2 | Git trailers incl. `Session:` as outcome record | separate outcome TSV; parse plan file | numstat for free, exact session join, no extra file | Recommendation (architect agrees) |
| D3 | Push after each phase gate | every commit; only Finish | pushes tested code, few pushes | Recommendation |
| D4 | Hook blocks bulk staging (optional) | prose rule only; drop | mechanical > prose; but extra scope | Recommendation, user decides (A3) |
| D5 | Benchmark cost from `total_cost_usd`, fresh child session | `--resume` Stage 1; cost-report on temp dir | measures the real Execute flow; one number per run | Recommendation |
| D6 | Guard-rail verdict, not a composite score | single score | a score hides trading quality for price | Recommendation |
| D7 | Conventional Commits default | infer from project history | user said "commit convention"; history inference picks merge/imperative style here | Recommendation |

## Assumptions to confirm
- A1: Commit + push pre-authorized in **all** Claude sessions (Execute and small tasks), PR asks · user's question is general · if Execute-only: drop the small-task row, T1 text shorter, ~no rework · impact large
- A2: Conventional Commits by default, project-documented convention overrides · "git commit convention" read as Conventional Commits · if the user wants "follow the repo's history" instead: one sentence in T1 changes; this repo's future subjects change style either way · impact large
- A3: T2 (anti-bulk hook) is optional extra scope, applies to every Claude session; known false positive `echo "git add -A"` · if declined: drop T2 and its test, policy prose alone · impact small
- A4: `claude -p --output-format json` has `total_cost_usd` including subagents · not observed · if missing/partial: `run` fails loudly; fall back to `cost-report.sh` on the temp dir (+1 small change in T4) · impact small
- A5: Paid runs: est. $1–5 per task·rep; default 3 tasks × 3 reps ≈ $9–45 per version; T4 verify includes **one** paid `run --reps 1 small` · if refused: `run` stays `verify: unverified` · impact small
- A6: `--permission-mode auto` lets the child run `git commit`/`git push`/`gh pr create` without a prompt, and the CLAUDE.md authorization overrides the harness default in headless runs · not observed · if not: benchmark exposes it (`task commits`=0); fix via permission allowlist · impact small
- A7: New branch for this work from `main` (current `planning-team` holds the previous feature) · git status · if not merged yet, branch from `planning-team` · impact small
- A8: No test suite; new `tests/*.sh` fixture scripts · former-stop "no tests" · impact small
- A9: Outside the request: `agents/implementer.md` "never commit/push"; `tests/` dir · former-stop "work outside the request" · impact small
- A10: `Explore` not spawned (≈320-line repo, all relevant files read) · PROTOCOL deviation · impact small
- A11: `isolation: worktree` tasks: the child commits after the worktree's changes are in the main tree; no new merge step · rarely used · impact small
- A12: Untracked `docs/cost-report-2026-11-17.md` stays out of this feature · impact small
- A13: Real Stage 1 runs on the chat model; benchmark uses `--plan-model opus` by default · if the user plans on another model, pass the flag · impact small

## Unresolved disagreements
None. (Requirements-critic: T2 is scope creep → handled as optional A3. Architect: drop in-report verdict → kept as indicative; low stakes.)

## Open Questions / Risks
- Commit → session fallback by time can mis-assign sessions resumed over days.
- 3 reps still rough near the threshold; rerun when the verdict is `inconclusive`.
- The LLM may skip committing; only the benchmark's commit count catches it.
- Benchmarking with other live sessions open mixes workflow versions (the script aborts only if HEAD/dirty changes).

## Facts, Assumptions, Recommendations, Decisions
- Facts: Existing System Context.
- Assumptions: A1–A13.
- Recommendations: D1–D7, formulas, thresholds (10%, 5 points, 2·noise, N ≥ 3, 3 reps) — starting values.
- Decisions: none yet.

## Approval
Status: Approved · Scope: T1–T5 · Date: 2026-11-17 · Approval record: user 2026-11-17 "ok làm plan đi và cứ giao cho implemeter làm hết đi khỏi giao cho tôi" — plan approved as recommended (A1 all sessions, A2 Conventional Commits, A3 T2 included, A5 one paid `run --reps 1 small`); T2 reassigned to implementer.
