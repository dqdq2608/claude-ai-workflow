# Cost & Resource Management — Feature Plan

## What This Feature Does

**Problem.** The workflow measures only LLM token cost, after the fact. It has no notion of the machine's resources or of other costs, so:
- subagents ran a Docker deploy without knowing the local disk could not hold it (`ai-dev:latest`, CUDA, 21.5G on a 139G disk → disk full);
- some commands of a subagent batch sat waiting on other commands (cause not diagnosed, see A12);
- a rollback removed the container but left the image (no record of what was created);
- a tech-stack change in the middle of a plan has no flow and no cost evaluation;
- the user cannot ask free-form cost questions (stack switch Δ, is this agent/model right for this task class, what would a project of this size cost).

**Actors.** User; the session acting as Main (planning chat; in Execute: the direct-mode session, or parent + headless child); subagents (`implementer`, `runner`, reviewers).

**Cost types** (the doc labels each as input or output):
- Input costs (what the project consumes to be built and run): D1–D3 disk, D4 RAM, D5 GPU/VRAM, D6 network/download time, D7 money (cloud, paid APIs, licences), quotas, switching cost D9, operations (qualitative).
- Output costs (what was actually spent, measured after work): D8 LLM tokens/$ per task and per plan, wall time, resources left behind (ledger), D10 `k` actual vs estimate.

**Behavior (in scope).**
1. `bin/machine-profile.sh`: measure disk, RAM, GPU/VRAM, CPU, Docker usage → markdown table. `--procs` lists processes waiting (state D, or long-running children of `claude` in state S with their `wchan`) to diagnose "commands waiting on other commands".
2. Hook `resource-guard` (PreToolUse Bash), backstop only (the planning-time Resource budget is the primary control):
   - build-class commands (`docker build|buildx build|pull|compose … up --build|compose … build`, `docker-compose up --build`, pip/uv install of torch/tensorflow/jax, `huggingface-cli download`, `hf download`, `git lfs pull`) are blocked when free < warn (30G);
   - run-class commands (`docker run`, `docker compose … up`, `docker-compose up`) are blocked when free < reserve (`max(10% of disk, 10G)`);
   - the block message carries `df -h` + `docker system df` and tells the agent to stop and report `blocked`.
   - Thresholds come from the hook's environment (`RG_WARN_GB`, `RG_RESERVE_GB`, set by the user in `settings.json` `env`); a prefix in the agent's command does not change them.
3. Hook `stack-change-detect` (PreToolUse Edit|Write|MultiEdit|Bash): while a plan is `Approved` or `In Progress`, editing a manifest/Dockerfile/compose file (including via Bash `>`, `>>`, `tee`, `sed -i`) or running a package-add command is blocked unless that path is in the `files:` of a task whose `status: in_progress`. The block leads to Checkpoint C with a **Change impact** sheet → user re-approves; an ADR is written when Δ > 50%, money or GPU is involved.
4. Resource ledger: hook `resource-ledger` (PostToolUse Bash) appends what heavy commands created to `~/.claude/logs/resources.tsv`, keyed by full project path. `bin/resource-cleanup.sh` is run **by the user only**:
   - it lists entries with sizes (dry-run by default);
   - `--apply` removes images the project built and compose stacks whose `working_dir` label is this project;
   - pulled/run images are listed as `pulled` and removed only with `--include-pulled`;
   - refs that appear in another project's rows are never removed;
   - shared caches are listed only.
5. Docker build/pull/compose and large downloads are a shared resource → always sequential (policy + `feature-workflow` parallelism + `implementer`/`runner`).
6. `~/.claude/logs/tasks.tsv`: one row per task, built by `bin/task-stats.sh` at query time from `~/.claude/logs/agents.log` (does not expire) + the project's `git log` trailers (`Task`, `Attempts`, `Review`, `Session`) and `--numstat`. Tokens stored, `$` computed at query time from `lib/pricing.jq`.
7. `bin/task-stats.sh` prints n, FPA, p25/p50/p75 $ per verified task per class × model. Skill `/cost-estimate <free-form question>` applies the judgment, in 4 modes:
   - budget (D1–D8);
   - stack change (D9 + Change impact);
   - agent/model fit (rule a);
   - project estimate (rule b, p25–p75).
8. `/cost-review` extension: estimate vs actual, `k = actual / estimate`, flag |k − 1| > 0.3.
9. `architect-reviewer` rule on cost/resources; `Resource budget` section in `project-init` and `feature-workflow` plans.
10. `docs/cost-model.md`: part 1 user journey (Gates 0–4 below, Change impact checklist), part 2 formulas + input/output classification + limitations; Mermaid flows; linked from README.

**User journey (Gates 0–4, to be written into cost-model.md part 1).**

| Gate | When | Who measures / what | User checks | Criterion |
|---|---|---|---|---|
| 0 | Before starting | User runs `bin/machine-profile.sh` | Free disk/RAM/GPU | Free disk < 30G → clean up first (`resource-cleanup.sh`, `docker system df`) |
| 1 | Plan approval | `/cost-estimate` budget mode fills `Resource budget` | Estimate vs budget per cost type | Approve when every row has `peak ≤ free − reserve`. "Cannot estimate" rows: the user sets a limit or accepts the risk |
| 2 | During Execute | resource-guard / stack-change-detect block → Checkpoint C | Change impact sheet | Δ < 10% and no new service → quick approve; 10–50% or new service → compare with keep-as-is; > 50%, money or GPU → careful, ADR, optional research |
| 3 | Feature done | User runs `/cost-review` (+ `task-stats.sh`) | Estimate vs actual | |k − 1| ≤ 0.3 OK; otherwise record k |
| 4 | Cleanup | User runs `resource-cleanup.sh` (dry-run, then `--apply`) | What will be removed | Remove what no project still needs |

**Change impact sheet** (5 questions): what changes (from → to); why (evidence); Δ cost per type (D1–D9 table); cost of keeping as is; rollback and its cost.

**Limitations (to be written into cost-model.md part 2).** The 9 discussed in chat, plus #10 added by architecture review:
1. `docker manifest` gives compressed sizes; on disk 2–3× (more for CUDA/ML).
2. Layer sharing with existing images is unknown ahead of time.
3. Build peak (D2 factor 1.5–2) is a rule of thumb.
4. pip/npm sizes are unknown before resolve.
5. Hooks match by regex: wrappers (`make`, scripts, `npm i` aliases not covered) bypass them; `df` is re-checked by every later heavy command.
6. Parallel agents race on free space (both see enough); mitigated by the sequential Docker rule.
7. Prices and quotas change; D7 is entered with a date, never hard-coded.
8. Tokens/time vary widely; D8/D9/rule b need ≥ ~10 tasks per class, else "cannot estimate" (bench fixtures as a rough prior).
9. Learning cost and long-term operations cannot be measured by script; qualitative only in the Change impact sheet.
10. resource-guard cannot know an image's size: a 21.5G build with free ≥ 30G passes even if peak exceeds free; the Resource budget at Gate 1 is the real control.

**Non-goals.** Cloud bill APIs; live price fetching; RAM/GPU guards at command time; estimating package sizes before resolve; deleting shared caches; a lock/queue hook for Docker (would be waiting inside a hook).

**Acceptance criteria.**
- AC1: `machine-profile.sh` prints disk (root + Docker root), RAM, CPU count, GPU name/VRAM or `none`, `docker system df` or `docker: unavailable`; exits 0 without Docker/GPU; Docker calls time out at 3s. `--procs` lists waiting processes (state, wchan, elapsed, command) or "none waiting".
- AC2: resource-guard: build-class + free < warn → exit 2 with df lines and "report blocked"; run-class + free < reserve → exit 2; otherwise and for non-heavy commands → exit 0 with no output. Thresholds from the hook's env. Fail-open (exit 0) when `df` fails.
- AC3: stack-change-detect: with an `Approved`/`In Progress` plan under the git root, a manifest edit (Edit/Write/MultiEdit path, or Bash `>`/`>>`/`tee`/`sed -i` on a manifest) or a package-add command → exit 2 with the Change impact instruction and "if the plan is finished, mark it Done", unless the path (relative to the git root; for commands, a manifest of that ecosystem) is in the `files:` of a task with `status: in_progress`. No active plan / no git repo / bad input → exit 0.
- AC4: resource-ledger records `build` (from `-t/--tag`), `pulled` (pull/run), `compose` (with working_dir), `volume`, keyed by full project path; never blocks. `resource-cleanup.sh [project_dir] [--apply] [--include-pulled]` has dry-run by default, the removal rules of behavior 4, skips images in use, and appends `removed` rows.
- AC5: `task-stats.sh <project_dir>... [--wf V]` upserts tasks.tsv (key project path + session + task; models of all attempts kept) and prints n, FPA, p25/p50/p75 (nearest-rank) $ per verified task per class (size S ≤ 3 files, M 4–8, L > 8 × risk low = `Review: self`, high otherwise) × model, `low data` when n < 10; no history → "no task history yet", exit 0.
- AC6: `/cost-estimate` documents the 4 modes, the Resource budget and Change impact templates, the ADR condition, formulas D1–D10 + a/b, which script feeds each mode, and "cannot estimate" instead of guessing.
- AC7: `/cost-review` compares the plan's estimate with actuals, `k = actual / estimate`, flags |k − 1| > 0.3, uses `task-stats.sh`.
- AC8: Policy/skill/agent text:
  - Docker sequential rule;
  - `Resource budget` section in both planning skills, plus `project-init` runs `machine-profile.sh`;
  - feature-workflow Checkpoint C trigger: "guard hook blocked → Change impact via `/cost-estimate` → re-approval";
  - a "who acts" rule: the session acting as Main fills the sheet; in parent+child mode the child writes it and ends with `HANDOFF: checkpoint`; only the plan writer adds the manifest to `files:`;
  - implementer/runner report `blocked` with the hook message and never work around it, and never run `resource-cleanup.sh --apply`;
  - architect-reviewer checks cost/resources against the Resource budget.
- AC9: `docs/cost-model.md` has parts 1 and 2 as above (Gates 0–4, thresholds, 5 questions, D1–D10, a/b/c, input/output labels, 10 limitations, ≥ 2 Mermaid blocks); README layout + Tài liệu + Bắt đầu nhanh rows; `docs/hooks-sandbox.md` documents installing the 3 hooks and the `RG_*` env; `docs/cost.md` covers tasks.tsv, task-stats, resource-cleanup; `docs/changes/15-*.md` with the 5 headings + index row.
- AC10: the 3 hooks are registered in `~/.claude/settings.json` (backup first), existing hooks unchanged.
- AC11: smoke check recorded: the hooks fire for a subagent and for a headless `claude -p` session (A1).

**Original request (verbatim, condensed from the conversation, Vietnamese):**
> "workflow của tôi hiện tại đang bị 1 vấn đề là nếu có deploy bằng docker thì subagent sẽ không hề biết là dung lượng của máy tính local tôi sẽ không chứa nổi, và tôi thấy khi subagent chạy 1 loạt lệnh thì sẽ có 1 vài lệnh ở trạng thái sleep để chờ lệnh khác … vậy hướng giải quyết cho workflow bây giờ là như nào"
> "hiện tại thì chưa có flow và đánh giá chi phí cho trường hợp tech stack trong plan bị đổi giữa chừng. Và dung lượng ổ đĩa chỉ là 1 trong những chi phí đầu vào … còn có những chi phí khác nữa"
> "chi phí đầu vào và chi phí đầu ra … tôi có nên làm 1 đội ngũ để quản lý không hay là dùng hook hay skill" → agreed: hooks + skill, no agent team.
> "vẽ cho tôi 1 cái flow để chỉ cách tính toán đo đạc, có thể bao gồm cả công thức, hay hạn chế"
> "có flow hướng dẫn cho user là đến bước nào thì đo và đánh giá như nào không, nếu chưa thì bổ sung luôn"
> "tôi có thể đo chi phí tự do trong nhiều trường hợp không, giống như chi phí khi chuyển đổi công nghệ, đánh giá từng agent ứng với từng task có phù hợp không, quy mô project như này thì cost có thể là bao nhiêu"
> "đồng ý, chạy /feature-workflow cho toàn bộ đợt này"

## Existing System Context (verified)

- Repo is a bash + jq toolkit; skills/agents are symlinked into `~/.claude/` (verified `ls -la ~/.claude/skills`).
- Hooks:
  - `hooks/block-sleep-polling.sh` (PreToolUse Bash, exit 2 + stderr);
  - `hooks/git-guard.sh` (regex, heredoc/`-m` stripping, `shortcut:` comments);
  - `hooks/active-plan.sh` (matches `Approved|In Progress`);
  - `hooks/log-subagent.sh` (SubagentStop → `~/.claude/logs/agents.log`: time, project basename, agent, models, in/cw/cr/out, $, duration, description `T<n> a<k>: …`).
- `skills/feature-workflow/SKILL.md` sets task `status: in_progress` before spawning (Per-task loop step 1). It never sets plan `Status: In Progress`: past plans go Approved → Done (architect-reviewer, `git log -S`).
- `~/.claude/settings.json`: PreToolUse (lean-ctx rewrite-enforce, block-sleep, git-guard), PostToolUse (lean-ctx govern). No `cleanupPeriodDays`.
- `lib/report.jq` `parse_git` keeps only `task: bool`, `attempts`, session; it does not keep the Task id or `Review` (lines 23–29). `lib/pricing.jq` has `price`.
- Tests: executable `tests/*.sh`, temp HOME, run as `./tests/<name>.sh` (`bash tests/x.sh` is blocked by the lean-ctx allowlist, observed). `./tests/git-guard.sh` → `all passed`; `./tests/cost-report.sh` → `PASS: 31 assertions` (run during planning).
- `docs/changes/NN-*.md` 5 headings + index row.
- Machine (2026-11-18): `/` 139G, 20G free, Docker root on the same filesystem; `ai-dev:latest` 21.5G.
- README was just split into `docs/usage.md`, `rules.md`, `hooks-sandbox.md`, `cost.md` (uncommitted, on `main`).
- No code map for this repo.

## Domain and Boundaries

| Component | Responsibility | Data it owns | Who runs it |
|---|---|---|---|
| `bin/machine-profile.sh` | Measure the machine now | none | user (Gate 0), `/cost-estimate` |
| `hooks/resource-guard.sh` | Backstop on free disk | none | harness, for every agent's Bash |
| `hooks/stack-change-detect.sh` | Gate unplanned stack changes | none (reads plan) | harness, every agent |
| `hooks/resource-ledger.sh` | Record created resources | `~/.claude/logs/resources.tsv` | harness |
| `bin/resource-cleanup.sh` | Remove recorded resources | appends `removed` rows | **user only** |
| `bin/task-stats.sh` | Task history + statistics | `~/.claude/logs/tasks.tsv` | user, `/cost-estimate`, `/cost-review` |
| `skills/cost-estimate` | Budgets, Change impact, fit, estimates | plan sections | the session acting as Main |
| `skills/cost-review` | Actual vs estimate, `k` | none | user-invoked |

Invariants: hooks never write the repo; cleanup never deletes without `--apply` and never another project's refs; `tasks.tsv` stores tokens, never $; only the plan writer edits plan files.

**Who acts when a guard blocks.**

| Mode | Blocked agent | Fills Change impact / handles resource block | Approves | Adds manifest to `files:` |
|---|---|---|---|---|
| Direct (default) | subagent → `blocked` with hook text | the Execute session (`/cost-estimate`) | user | the Execute session |
| Parent + child | subagent → `blocked` | child writes the sheet into the plan, ends `HANDOFF: checkpoint`; parent relays | user (via parent) | child, after resume |
| Planning chat / small task | Main itself | Main | user | Main |

## Impact Analysis

| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| PreToolUse Bash | sleep + git guards | + resource-guard, + stack-change-detect | A false positive blocks every agent → narrow regexes, per-regex tests, fail-open on parse errors |
| PreToolUse Edit/Write | lean-ctx only | stack-change-detect | Blocks manifest edits while a plan is Approved; a forgotten Approved plan → message says "mark it Done" |
| PostToolUse Bash | lean-ctx govern | + resource-ledger | Never blocks; tolerates lean-ctx command prefix |
| cost-report.sh / report.jq | — | unchanged | none (tasks.tsv moved to task-stats.sh) |
| Planning skills | no resource section | Resource budget, Change impact flow, who-acts rule | Longer plans; "no new resources" one-liner when n/a |
| Policy/agents | shared-files rule | + Docker sequential, guard → `blocked`, cleanup user-only | Prose |

## Proposed Design

```mermaid
sequenceDiagram
  participant A as Agent (subagent / Main)
  participant RG as resource-guard
  participant SC as stack-change-detect
  participant P as implementation-plan.md
  participant L as resource-ledger
  participant M as Execute session (Main)
  participant U as User
  A->>RG: Bash "docker build ..."
  RG->>RG: df free vs warn (build) / reserve (run)
  alt below threshold
    RG-->>A: exit 2 + df + docker system df
    A-->>M: blocked (resource)
    M->>U: Checkpoint C (budget via /cost-estimate)
  else enough
    RG-->>A: allow
    A->>L: PostToolUse: record build/pulled/compose/volume
  end
  A->>SC: Edit "pyproject.toml"
  SC->>P: plan Approved|In Progress? path in files: of a status: in_progress task?
  alt not planned
    SC-->>A: exit 2 "unplanned stack change"
    A-->>M: blocked (stack change)
    M->>U: Change impact sheet → re-approve
    U-->>M: approve / reject / alternative
    M->>P: add manifest to task files (plan writer only)
  else planned or no active plan
    SC-->>A: allow
  end
```

Code map of the diagram:

| Element | Path(s) | Entry point / tests |
|---|---|---|
| resource-guard | `hooks/resource-guard.sh` | PreToolUse Bash · `tests/resource-guard.sh` |
| stack-change-detect | `hooks/stack-change-detect.sh` | PreToolUse Bash/Edit/Write/MultiEdit · `tests/stack-change-detect.sh` |
| implementation-plan.md | `docs/plans/**/implementation-plan.md` (project) | read by the hook |
| resource-ledger | `hooks/resource-ledger.sh` → `~/.claude/logs/resources.tsv` | PostToolUse Bash · `tests/resource-ledger.sh` |
| cleanup | `bin/resource-cleanup.sh` | user CLI · `tests/resource-ledger.sh` |
| Execute session / Main | `skills/feature-workflow/SKILL.md`, `skills/cost-estimate/SKILL.md` | Checkpoint C |

**Formulas.**
- D1 disk final `Σ image_uncompressed + volumes + dep_cache + model/dataset`.
- D2 peak `≈ need + build cache ≈ 1.5–2 × final image`.
- D3 allow if `free − peak ≥ reserve`, with `reserve = max(10% disk, 10G)`.
- D4 RAM `Σ mem_limit × 1.2 ≤ free RAM`.
- D5 VRAM `params × bytes/param × 1.2`.
- D6 download `Σ compressed − layers present`, `t = size / bandwidth`.
- D7 money `Σ unit_price × usage`.
- D8 tokens `Σ in·p_in + out·p_out + cr·p_cr + cw·p_cw`.
- D9 `Δ = cost(new) − cost(old) + switching`, with `switching = tasks redone × median $/task (same class) + re-plan cost + Δ D1–D7`.
- D10 `k = actual / estimate`.
- Rule a (in `/cost-estimate`, not scripted):
  - over-provisioned = low-risk class where a cheaper model has FPA ≥ (this FPA − 0.10) and lower $/verified;
  - under-powered = high-risk class with FPA < 0.8, or runs > 50 API calls.
- Rule b: `Σ_class n_tasks × median $/task + median Main $/plan`, reported p25–p75.

**Hook mechanics.** stdin JSON via `jq`; strip heredoc bodies and `-m` args like `git-guard.sh`; `shortcut:` comments for regex limits; fail-open on parse errors. resource-guard measures `df -BG` on the Docker root (`timeout 3 docker info -f {{.DockerRootDir}}`, fallback `/var/lib/docker`, then cwd) for Docker, `$HOME` for pip/HF.

## Architecture Review
Round 1: `agree-with-changes`. Accepted:
- CRITICAL: match `Approved|In Progress` plus a stale-plan hint;
- only tasks with `status: in_progress` count, paths relative to the git root;
- cleanup safety: full-path key, compose `working_dir` label, `pulled` not removed by default, shared refs skipped, user-only `--apply`;
- who-acts table (lesson `plan-role-ambiguity-shared-skill`);
- the `ask` band replaced by deterministic build/run thresholds (A2 removed);
- guard limitation stated, budget is the primary control;
- tasks.tsv moved out of cost-report/report.jq into `task-stats.sh` from `agents.log` (no report.jq risk, no transcript expiry);
- rule a judged in the skill, not scripted;
- code map under the diagram;
- Bash redirect/`sed -i` edits of manifests covered, other aliases documented;
- PostToolUse records even without an exit status (cleanup shows `gone`).

Kept: T3 `owner: human` (the learning task); the user can decline at approval (A13).

## Data Store
Under `~/.claude/logs/` (outside any repo):
- `resources.tsv`: `time project_path kind ref extra status`;
- `tasks.tsv`: `project_path session task date files lines review agent models attempts verdict in cw cr out dur wf`.

Headers are written on create. No migration.

## Test Strategy
Round 1 (test-strategist): every AC has a test.
- **One fixture test per script/hook.** Each lives in `tests/<name>.sh`, is executable, uses a temp HOME, stubs `df`, `docker` and `nvidia-smi` on PATH, and ends with `[ $fail = 0 ] && echo "all passed"; exit $fail`.
- **Hook tests cover the regex edge cases.**
  - False positives: `docker ps/images/build --help`, `echo "docker build"`, `git commit -m "docker run x"`, heredocs, `pip install -r`, `npm ci`, `cat Dockerfile`, `package.json.bak`.
  - False negatives: `sudo`/`time`/`VAR=1`/`cd x &&` prefixes, `buildx`, `compose -f a.yml up --build`, `pip3`/`python -m pip`, `npm i x`, `Dockerfile.dev`, `compose.yaml`.
  - Nested paths relative to the git root.
- **Ledger tests.** `docker run --rm -v a:/b img`, `-t=foo`, `compose -f x -p n up`.
- **Cleanup tests.** A stub call log proves dry-run removes nothing. `--apply` touches only its own project. Shared caches remain.
- **task-stats tests.** Nearest-rank percentiles hand-checked at n = 1, 2, 9, 10.
- **Prose tasks.** Verified by greps that fail on the current files.
- **AC11.** A smoke run recorded as evidence.
- **Phase gate.** Executable check, then all `tests/*.sh` with output shown on failure (benchmark test included: self-contained per its header), plus the phase's static verifies.

## Key Design Decisions

| # | Recommendation | Alternatives | Rationale | Status |
|---|---|---|---|---|
| K1 | Hooks for measure/block, one skill for judgment; no agent team | Cost agents | Deterministic, covers subagents, no tokens | Decision (user) |
| K2 | Two thresholds by command class, block only; no `ask` | `ask` band | `ask` is undefined in headless `-p` and would prompt on every `docker run` at 20G free | Recommendation |
| K3 | Planned = manifest in `files:` of a task with `status: in_progress`, plan Approved/In Progress | Any task / any plan status | Matches how Execute actually sets status | Recommendation |
| K4 | tasks.tsv built by `task-stats.sh` from `agents.log` + git trailers | Inside cost-report.sh | agents.log persists; no change to report.jq (31 assertions) | Recommendation (changes the earlier "ghép từ trailer + agents.log" only in *where*) |
| K5 | Store tokens, price at query time | Store $ | Prices change | Decision (user) |
| K6 | One `/cost-estimate` skill | Separate skills | One entry point | Decision (user) |
| K7 | Cleanup is user-only; pulled images opt-in | Auto cleanup | Avoids deleting another project's images | Recommendation |
| K8 | Waiting commands: diagnose tool (`--procs`) + sequential Docker rule, no lock hook | flock hook | A lock in a hook is waiting inside a hook | Recommendation |

## Assumptions to confirm
- A1: PreToolUse/PostToolUse hooks fire for subagent and headless `claude -p` tool calls · `log-subagent` works for subagents, unverified for PreToolUse · if wrong, subagents bypass the guards; only the prose rule remains · impact large (T10 smoke checks it)
- A3: Beyond the narrowest reading: tasks.tsv, task-stats, agent-fit/project-estimate modes, cost-review `k` · the user asked for them · if unwanted, drop T5 and 2 modes of T6 · impact large
- A4: T9 edits `~/.claude/settings.json` (user config outside the repo) · needed for hooks to run · else the user registers them by hand · impact small
- A5: No new dependency (bash, jq, coreutils; docker/nvidia-smi optional) · impact small
- A6: Thresholds (reserve max(10%,10G), warn 30G, FPA 0.10 / 0.8, n ≥ 10, |k−1| > 0.3, Gate-2 bands, size 3/8 files, factors 1.5–2 / 2–3 / 1.2) are proposals · adjustable via env/constants · impact small
- A7: Risk proxy = `Review` trailer, size = `--numstat` file count · good enough to classify · else add `Risk:`/`Size:` trailers later · impact small
- A9: The uncommitted README split goes on the feature branch as its own `docs:` commit before the plan docs · requirements-critic prefers a separate PR · impact small
- A10: Regex hooks miss wrapped commands (`make`, scripts) · documented limitation 5 · impact small
- A11: Cleanup deletes Docker images/volumes (data deletion) → high risk, reviewed, user-only · impact large
- A12: The cause of "commands sleeping while waiting for other commands" was **not diagnosed**: the processes are gone, and `ps` on 2026-11-18 showed none waiting. Likely candidates: Docker daemon or lock contention between parallel agents, a full disk stalling I/O, apt/pip locks. The plan only mitigates it (sequential Docker rule, guards before the disk fills) and adds `machine-profile.sh --procs` to diagnose next time · if the cause is elsewhere (e.g. lean-ctx, a hook), it stays open · impact large
- A13: T3 (stack-change-detect) is the learning task `owner: human`; in Execute it pauses for you while the other Phase 1 tasks continue · decline at approval → implementer · impact small
- A14: The `stack` column was dropped from tasks.tsv. A stack read from today's manifest would mislabel history after a stack change. D9 compares task classes instead of stacks · add a `Stack:` trailer later if needed · impact small

## Unresolved disagreements
None. The architect's simpler alternatives were accepted (K2, K4, rule a in the skill). The requirements-critic blocker (waiting commands) is answered by A12 + K8 + AC1 `--procs`.

## Open Questions / Risks
- A false positive blocks every agent: narrow regexes, tests, fail-open, `.bak` of settings.
- A forgotten Approved plan blocks manifest edits in that repo: the message says "mark it Done".
- At 20G free (today), every build-class command is blocked until cleanup or `RG_WARN_GB` is lowered. This is intended.

## Facts, Assumptions, Recommendations, Decisions
- Facts: "Existing System Context".
- Assumptions: A1, A3–A14.
- Recommendations: K2–K4, K7, K8, task split, thresholds.
- Decisions (user): K1, K5, K6, user journey + formulas + limitations doc, run the whole batch.

## Approval
Status: Approved · Scope: AC1–AC11 · Date: 2026-11-18 · Approval record: user, 2026-11-18: "ok tạm thời cứ duyệt plan này đi rồi tôi sẽ đánh giá sau" (assumptions A1–A14 as listed; T3 stays owner: human; user may revisit later)
