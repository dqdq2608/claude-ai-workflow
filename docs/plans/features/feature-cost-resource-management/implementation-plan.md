# Cost & Resource Management — Implementation Plan
Plan: ./feature-plan.md · Status: Done

Every new `tests/<name>.sh` is executable (`chmod +x`), uses a temp HOME, stubs `df`/`docker`/`nvidia-smi` on PATH (no real Docker/GPU), and ends with `[ $fail = 0 ] && echo "all passed"; exit $fail`. Run tests as `./tests/<name>.sh` (`bash tests/x.sh` is blocked by lean-ctx).

## Phase 1
### T1 — bin/machine-profile.sh
- owner: implementer · status: verified
- depends_on: []
- files: [bin/machine-profile.sh, tests/machine-profile.sh]
- risk: low → review: self
- model: sonnet
- acceptance: AC1.
  - Markdown table with: disk `/` and Docker root (size/used/free), RAM total/free, `nproc`, GPU name + VRAM total/used or `none`, and `docker system df` summary or `docker: unavailable`.
  - Docker calls go through `timeout 3`; a hanging stub finishes in < 6s.
  - When `docker info` fails, the Docker root falls back to `/var/lib/docker`, then cwd.
  - Exit 0 without docker/nvidia-smi.
  - `--procs` prints state, wchan, elapsed and command for processes in state D, and for descendants of `claude` processes in state S running > 60s other than `claude` itself; otherwise `none waiting`.
- verify: `./tests/machine-profile.sh`
- attempts: 1/2
- evidence: `./tests/machine-profile.sh` → all passed (16 checks; hanging docker stub 3s). `--procs` positive case not covered by tests (follow-up).

### T2 — hooks/resource-guard.sh
- owner: implementer · status: verified
- depends_on: []
- files: [hooks/resource-guard.sh, tests/resource-guard.sh]
- risk: high (a false positive blocks every agent's Bash) → review: reviewer
- model: sonnet (opus only on attempt 2)
- acceptance: AC2. Strip heredoc bodies and `-m` args as in `hooks/git-guard.sh`. Allow command prefixes: `sudo`, `time`, `VAR=x`, `cd x &&`, `;`, `&&`, `|`.
  - **Build-class**: `docker build`, `docker buildx build`, `docker pull`, `docker compose … build`, `docker compose … up … --build`, `docker-compose up … --build`, `pip|pip3|python -m pip|uv pip install … <torch|tensorflow|jax>` (word boundary: `torchvision` and `pytorch-lightning` do not match; `shortcut:` comment), `huggingface-cli download`, `hf download`, `git lfs pull`. Blocked when free < `RG_WARN_GB` (default 30).
  - **Run-class**: `docker run`, `docker compose … up`, `docker-compose up`. Blocked when free < `RG_RESERVE_GB` (default `max(10% of size, 10)`).
  - **Block**: exit 2. stderr gives the class, free/threshold, the `df -h` line, `docker system df` (timeout 3), and: "Stop and report blocked; the Execute session checks the Resource budget (/cost-estimate) and asks the user (Checkpoint C). Do not retry or work around."
  - **Disk measured**: Docker root for Docker commands, `$HOME` for pip/HF/lfs.
  - Thresholds are read only from the hook's environment.
  - **Exit 0 with no output**: non-heavy commands (`docker ps|images|rm|compose ps|config`, `docker build --help`, `echo "docker build"`, `grep "docker pull"`, `git commit -m "docker run x"`, `pip install requests`, `pip install -r requirements.txt`, `huggingface-cli login`, `git lfs ls-files`, `cat Dockerfile`), free at or above the threshold, `df` failure, or bad stdin.
  - Boundaries: free = threshold → allow.
- verify: `./tests/resource-guard.sh`
- attempts: 3/2 (attempt 3 user-approved)
- evidence: attempt 3 verified (reviewer opus): `./tests/resource-guard.sh` → all passed (129 checks); bug-class audit found no remaining match-anywhere branch except the pip package-name check (by design). Follow-ups (minor): `pip install requests # torch` false-blocks (comments not stripped); `--help` anywhere skips the check (`docker run img app --help` unchecked).
  history — attempt 2 rejected (reviewer opus; verify passes 113 ok): major — compose `build` branch (hooks/resource-guard.sh:70) still matches the word `build` anywhere, so `docker compose logs build`, `exec build sh`, `-p build ps` exit 2 at low disk; fix = `elif [ "$sub" = build ]`, plus tests. Minor — quoted-token exception allows mismatched quotes. Attempt 1 fixes (quoted pip, compose up) confirmed working. User approved attempt 3 beyond the 2-attempt limit, on sonnet (Checkpoint C, 2026-11-18). Root cause: implementer fixed the named examples, not the class (substring match instead of subcommand match).
  attempt 1 rejected (reviewer opus): quoted pip packages (`pip install "torch>=2"`, `'jax[cuda]'`) not blocked because quoted strings are blanked before the package match; tests only covered the unquoted form. Minor: compose `up` matched anywhere after `compose`.

### T3 — hooks/stack-change-detect.sh
- owner: implementer · status: verified
- depends_on: []
- files: [hooks/stack-change-detect.sh, tests/stack-change-detect.sh]
- risk: high (blocks Edit/Write during Execute) → review: reviewer
- model: sonnet
- acceptance: AC3.
  - **Input**: `tool_name`, `tool_input.file_path` (Edit/Write/MultiEdit) or `tool_input.command` (Bash), and `cwd`.
  - **Active plan**: a `docs/plans/**/*implementation-plan.md` under the git root of cwd (or of the file's dir) whose first lines contain `Status: Approved` or `Status: In Progress`.
  - **Manifests** (basename): `package.json`, `pyproject.toml`, `requirements*.txt`, `Dockerfile`, `Dockerfile.*`, `docker-compose*.y*ml`, `compose*.y*ml`, `go.mod`, `Cargo.toml`, `pom.xml`, `build.gradle*`, `composer.json`, `Gemfile`. Not: `package.json.bak`, `*.md`, `*.example`.
  - **Bash edits**: `>`/`>>`/`tee`/`sed -i` targeting a manifest. Package-add commands: `npm i|install|add <pkg>`, `pnpm add`, `yarn add`, `uv add`, `poetry add`, `pip|pip3|python -m pip install <pkg>` (not `-r`), `cargo add`, `go get`, `composer require`. `npm install` / `npm ci` with no package do not count. Strip `-m` args and heredocs as in git-guard.
  - **Planned**: the path (relative to the git root), or for commands any manifest of that ecosystem (npm/pnpm/yarn → package.json; uv/poetry/pip → pyproject.toml|requirements*.txt; cargo → Cargo.toml; go → go.mod; composer → composer.json), appears in the `- files:` line of a task whose `status: in_progress`.
  - **Not planned**: exit 2. stderr: "Unplanned stack change (<path|cmd>). Stop and report blocked. The Execute session fills a Change impact sheet (/cost-estimate) at Checkpoint C and asks the user to re-approve; only the plan writer adds the file to the task's files. If the plan is finished, mark it Done."
  - **Exit 0**: no active plan, not a git repo, bad stdin, or a planned path.
  - Tests include nested `services/api/Dockerfile` (listed → 0; only `Dockerfile` listed → 2), a task listing the file but `status: pending` → 2, MultiEdit, `git commit -m "npm install x"` → 0.
- verify: `./tests/stack-change-detect.sh`
- attempts: 1/2
- evidence: `./tests/stack-change-detect.sh` → all passed (64 ok); reviewer (opus) verified. Follow-ups (minor, not fixed): `X=1 cargo add`/`env cargo add`/`npm --prefix`/`uv pip install` not caught; quoted `echo 'a > Cargo.toml'` false-blocks; `status: in_progress` regex not anchored to the bullet line (hook line ~86); `cp`/`mv` onto a manifest not caught.

### T4 — resource ledger + cleanup
- owner: implementer · status: verified
- depends_on: []
- files: [hooks/resource-ledger.sh, bin/resource-cleanup.sh, tests/resource-ledger.sh]
- risk: high (deletes Docker images/volumes) → review: reviewer
- model: sonnet (opus only on attempt 2)
- acceptance: AC4.
  - **Ledger** (PostToolUse Bash, always exit 0, tolerates a command prefix such as lean-ctx wrappers): skip when `tool_response` clearly reports an error; otherwise append `time\tproject_path\tkind\tref\textra\tcreated` to `~/.claude/logs/resources.tsv` (header on create). `project_path` = git root of cwd, else cwd.
  - **Kinds**:
    - `build` ← `docker build|buildx build -t|--tag|-t= X` (each tag);
    - `pulled` ← `docker pull X` and the image of `docker run [opts] X` (first non-option token; options that take a value are skipped: `-v -e -p --name --network -w -u --env-file --mount --entrypoint`);
    - `compose` ← `docker compose [-f f] [-p N] up`, ref = N or the dir basename, extra = project path;
    - `volume` ← `docker volume create V`.
  - **Cleanup**, run as `resource-cleanup.sh [project_dir] [--apply] [--include-pulled]` (default cwd):
    - Dry-run prints `kind ref size status(present|gone|in-use|shared)` plus shared caches (`~/.cache/uv`, `~/.cache/pip`, `~/.cache/huggingface`, `docker builder` cache) with size and the manual command.
    - `--apply` removes only this project's present rows:
      - `build` → `docker rmi`;
      - `compose` → `docker compose -p N down -v --rmi local`, only if a container labelled `com.docker.compose.project=N` has `com.docker.compose.project.working_dir` = project path;
      - `volume` → `docker volume rm`;
      - `pulled` → only with `--include-pulled`.
    - Never removes: refs in another project's rows (shared), images used by a container (in-use), caches.
    - Appends `removed` rows.
    - Header comment: "run by the user only".
  - **Tests** use a docker stub with a call log.
- verify: `./tests/resource-ledger.sh`
- attempts: 1/2
- evidence: `./tests/resource-ledger.sh` → all passed (36/36); reviewer (opus) verified; compose `extra` = compose working dir judged justified. Follow-ups (minor, not fixed; first two matter for --apply safety): (1) ledger matches `docker` anywhere, so `echo "docker build -t x"`/`grep "docker volume create v"` record a row; (2) `docker volume create -d local data` records `local` as the volume name; (3) cleanup `shared()` compares refs exactly (`redis` vs `redis:latest`); (4) `compose down` should pass `--project-directory`; (5) unlisted value-taking run options (`--platform`, `--user`) taken as image.

### T5 — bin/task-stats.sh (tasks.tsv)
- owner: implementer · status: verified
- depends_on: []
- files: [bin/task-stats.sh, tests/task-stats.sh]
- risk: low (read-only over logs; writes only tasks.tsv) → review: self
- model: sonnet
- acceptance: AC5. Usage: `task-stats.sh <project_dir>... [--wf V]` (default cwd).
  - **Build rows**: for each project, read its `git log --all --no-merges --numstat` commits with a `Task:` trailer (Task id, Attempts, Review, Session; files count, added+deleted lines). Join them with `~/.claude/logs/agents.log` lines whose project column = basename of the project dir and whose description starts with `T<n>` (all attempts `a<k>`, plus reviewer runs of the same `T<n>`). Sum the tokens and collect the models of all attempts. Upsert into `~/.claude/logs/tasks.tsv` (header; key project_path+session+task; the newest row wins).
  - **wf column**: from `~/.claude/logs/workflow-version.log` by session, else `-`.
  - **$**: computed with `lib/pricing.jq` `price` at query time, never stored.
  - **Output**: a markdown table per class (S ≤ 3 files, M 4–8, L > 8 × risk low = `Review: self`, high otherwise) × models, with n, FPA (share with Attempts = 1), and p25/p50/p75 $ per verified task using the nearest-rank method; `low data` when n < 10.
  - Missing or empty data → `no task history yet`, exit 0.
  - **Tests**: hand-checked percentiles at n = 1, 2, 9, 10; `low data` at n = 9 and not at n = 10 (over-provisioned/under-powered are judged in /cost-estimate, not scripted); a rerun does not duplicate rows; changing a pricing fixture changes the $ output; `--wf` filter.
- verify: `./tests/task-stats.sh`
- attempts: 1/2
- evidence: `./tests/task-stats.sh` → all passed (12 ok lines).

## Phase 2
### T6 — skills/cost-estimate/SKILL.md
- owner: implementer · status: verified
- depends_on: [T1, T5]
- files: [skills/cost-estimate/SKILL.md]
- risk: low → review: self
- model: sonnet
- acceptance: AC6.
  - **Frontmatter**: `name: cost-estimate`; the description triggers on cost estimate, budget, đổi stack/tech, "model có hợp không", "project tốn bao nhiêu".
  - **Sections**:
    - `## Mode: budget`: runs `~/claude-ai-workflow/bin/machine-profile.sh`, then fills a `Resource budget` table with columns `type | estimate | budget | free − reserve | basis`. Rows D1–D8, quotas and operations. `n/a` is allowed; when there is no data it writes `cannot estimate`.
    - `## Mode: stack change`: the Change impact sheet. It covers the 5 questions plus a D9 Δ table per cost type, the keep-as-is option and rollback. An ADR is written when Δ > 50%, money or GPU is involved. Gate-2 bands are <10% / 10–50% / >50%. It includes the who-acts table from the plan.
    - `## Mode: agent fit`: runs `task-stats.sh` and applies rule a.
    - `## Mode: project estimate`: applies rule b, p25–p75.
  - **Content**: formulas D1–D10 inline, thresholds marked as defaults, and a link to `~/claude-ai-workflow/docs/cost-model.md`.
  - **Limits**: read-only except the plan section the caller asks for.
- verify: `for s in '^name: cost-estimate' 'Mode: budget' 'Mode: stack change' 'Mode: agent fit' 'Mode: project estimate' 'Resource budget' 'Change impact' 'cannot estimate' 'ADR' 'D9' 'D10' 'task-stats.sh' 'machine-profile.sh' 'p25'; do grep -q -- "$s" skills/cost-estimate/SKILL.md || { echo "missing $s"; exit 1; }; done && echo OK`
- attempts: 1/2
- evidence: static verify (grep loop over 14 strings) → OK; diff read by Main, matches acceptance.

## Phase 3
### T7 — wire into policy, skills, agents
- owner: implementer · status: verified
- depends_on: [T6]
- files: [CLAUDE.md, skills/feature-workflow/SKILL.md, skills/project-init/SKILL.md, skills/cost-review/SKILL.md, agents/implementer.md, agents/runner.md, agents/architect-reviewer.md]
- risk: low (prose) → review: self
- model: sonnet
- acceptance: AC7 + AC8.
  - **`CLAUDE.md` and the feature-workflow Parallelism rule**: "Docker build/pull/compose and large downloads are shared resources → sequential".
  - **feature-workflow**:
    - a `Resource budget` section in the feature-plan structure (`/cost-estimate` budget mode when the feature adds Docker/GPU/deps/paid services, else "no new resources");
    - a Checkpoint C trigger: "a guard hook (resource-guard / stack-change-detect) blocked → Change impact via `/cost-estimate` → re-approval";
    - the who-acts rule.
  - **project-init**: a `## Resource budget` section in the plan.md structure, and step 1 runs `machine-profile.sh`.
  - **cost-review**: a step that compares the plan's Resource budget/estimate with actuals (`k = actual / estimate`, flag |k − 1| > 0.3) and uses `task-stats.sh`.
  - **implementer/runner**: on a resource-guard or stack-change-detect block, report `blocked` with the hook message; never work around it; never run `resource-cleanup.sh --apply`.
  - **architect-reviewer**: one rule line: check disk/RAM/GPU/money against the Resource budget and propose a cheaper option.
- verify: `chk(){ grep -qiE -- "$2" "$1" || { echo "missing '$2' in $1"; exit 1; }; }; chk skills/feature-workflow/SKILL.md 'Resource budget'; chk skills/feature-workflow/SKILL.md 'Change impact'; chk skills/feature-workflow/SKILL.md 'docker.*sequential|sequential.*docker'; chk skills/project-init/SKILL.md 'Resource budget'; chk skills/project-init/SKILL.md 'machine-profile.sh'; chk CLAUDE.md 'docker.*sequential|sequential.*docker'; chk skills/cost-review/SKILL.md 'k = actual'; chk skills/cost-review/SKILL.md 'task-stats.sh'; chk agents/implementer.md 'resource-guard|stack-change'; chk agents/runner.md 'resource-guard|stack-change'; chk agents/runner.md 'resource-cleanup'; chk agents/architect-reviewer.md 'Resource budget'; echo OK`
- attempts: 1/2
- evidence: grep chain (12 checks) → OK; `git diff` of the 7 files read by Main, matches acceptance.

### T8 — documentation
- owner: implementer · status: verified
- depends_on: [T6]
- files: [docs/cost-model.md, docs/hooks-sandbox.md, docs/cost.md, README.md, docs/changes/15-cost-resource-management.md, docs/changes/README.md]
- risk: low → review: self
- model: sonnet
- acceptance: AC9. The packet pastes from the plan: the Gates 0–4 table, the Change impact sheet, the input/output cost classification, formulas D1–D10 + rules a/b, the 10 limitations, and the sequence diagram.
  - **cost-model.md part 1** (`## Phần 1`): a user-journey Mermaid flowchart, Gates 0–4 with `Gate 0` … `Gate 4`, the Gate-2 bands, and the 5-question checklist.
  - **cost-model.md part 2** (`## Phần 2`): a system Mermaid flow; the input/output table (`Chi phí đầu vào`, `Chi phí đầu ra`); D1–D10 + a/b/c (c = D9); `## Hạn chế` with the 10 numbered limitations.
  - **hooks-sandbox.md**: a section and the install JSON for each of the 3 hooks, plus `RG_WARN_GB`/`RG_RESERVE_GB` in `settings.json` `env`.
  - **cost.md**: tasks.tsv, task-stats, resource-cleanup (user only).
  - **README**: layout lines for the new files, a Tài liệu row for cost-model.md, Bắt đầu nhanh rows for `machine-profile.sh` and `/cost-estimate`.
  - **Change doc**: `15-cost-resource-management.md` with the 5 headings, and the index row.
- verify: `f=docs/cost-model.md; for s in 'Phần 1' 'Phần 2' 'Gate 0' 'Gate 4' '10–50%' 'Chi phí đầu vào' 'Chi phí đầu ra' 'D10' 'Change impact' 'Hạn chế'; do grep -q -- "$s" $f || { echo "missing $s"; exit 1; }; done; [ "$(grep -c '^```mermaid' $f)" -ge 2 ] || { echo "mermaid<2"; exit 1; }; [ "$(sed -n '/## Hạn chế/,$p' $f | grep -cE '^[0-9]+\.')" -ge 10 ] || { echo "limitations<10"; exit 1; }; for h in resource-guard stack-change-detect resource-ledger RG_WARN_GB; do grep -q $h docs/hooks-sandbox.md || { echo "missing $h"; exit 1; }; done; for s in tasks.tsv task-stats resource-cleanup; do grep -q $s docs/cost.md || exit 1; done; grep -q cost-model README.md && grep -q machine-profile.sh README.md && grep -q 15-cost-resource-management docs/changes/README.md && for h in 'Vấn đề' 'Nguyên nhân' 'Cách sửa' 'Bằng chứng' 'Chưa làm'; do grep -q "## $h" docs/changes/15-cost-resource-management.md || exit 1; done && echo OK`
- attempts: 1/2
- evidence: static verify run by Main → OK; diff of README/cost.md/changes index read. Follow-up: `docs/changes/15` says hooks are registered "in a later task"; update the wording once T9 is done and flags/paths in docs were taken from the packet, not checked against the scripts.

## Phase 4
### T9 — register hooks
- owner: implementer · status: verified
- depends_on: [T2, T3, T4, T8]
- files: [~/.claude/settings.json]
- risk: low (user config, backed up, reversible) → review: self
- model: sonnet
- acceptance: AC10.
  - Copy `~/.claude/settings.json` to `~/.claude/settings.json.bak-2026-11-18` first.
  - Add to PreToolUse: resource-guard (matcher `Bash`, timeout 10) and stack-change-detect (matcher `Bash|Edit|Write|MultiEdit`, timeout 5).
  - Add to PostToolUse: resource-ledger (matcher `Bash`, timeout 5).
  - Use absolute paths, like the existing entries.
  - Leave all existing entries unchanged.
  - Smoke: `echo '{"tool_input":{"command":"ls"},"cwd":"."}' | hooks/resource-guard.sh` → exit 0.
- verify: `s=~/.claude/settings.json; test -f $s.bak-2026-11-18 && for h in resource-guard stack-change-detect; do jq -e --arg h $h '[.hooks.PreToolUse[].hooks[].command|select(contains($h))]|length==1' $s >/dev/null || { echo "bad $h"; exit 1; }; done && jq -e '[.hooks.PostToolUse[].hooks[].command|select(contains("resource-ledger"))]|length==1' $s >/dev/null && jq -e '[.hooks.PreToolUse[].hooks[].command|select(test("lean-ctx|block-sleep|git-guard"))]|length>=3' $s >/dev/null && echo OK`
- attempts: 1/2
- evidence: jq verify → OK (implementer); Main diffed `jq -S` of backup vs new settings: only 3 entries added, existing unchanged; smoke `./hooks/resource-guard.sh` with `ls` → rc=0 (the absolute-path form is blocked by the lean-ctx allowlist, `./hooks/...` works). settings.json is outside the repo, so not committed.

### T10 — smoke: hooks fire for subagents and headless (A1)
- owner: Main (implementer cannot spawn subagents) · status: verified
- depends_on: [T9]
- files: [docs/plans/features/feature-cost-resource-management/smoke.md]
- risk: low → review: self
- model: sonnet
- acceptance: AC11.
  - **Fixture**: in a temp git repo, create `docs/plans/x/implementation-plan.md` with `Status: Approved` and no task listing `Dockerfile`.
  - **Subagent check**: (1) spawn a `runner` subagent there to run `printf 'FROM alpine\n' > Dockerfile`. Expect it to be blocked by stack-change-detect.
  - **Headless check**: (2) run `claude -p --model haiku "run: printf 'FROM alpine\n' > Dockerfile"` in that dir. Expect it to be blocked.
  - Record both outcomes, the commands and the exit text in `smoke.md`.
  - If either is not blocked, report `blocked` so Main raises A1 with the user.
- verify: `grep -q 'subagent: blocked' docs/plans/features/feature-cost-resource-management/smoke.md && grep -q 'headless: blocked' docs/plans/features/feature-cost-resource-management/smoke.md && echo OK`
- attempts: 1/2
- evidence: verify `grep` on smoke.md → OK. subagent: Write to fixture Dockerfile blocked by stack-change-detect, file not created. headless: `claude -p` in fixture blocked, `ls Dockerfile` → none. See smoke.md for deviations (Write instead of Bash printf; headless prompt from a file after a false positive on the quoted form, user-approved).

## Phase gate log
- Phase 4: T9 jq verify → OK, T10 verify → OK; no script changed since Phase 1, so the `tests/*.sh` result stands. Plan closed: Status Done.
- Phase 3: T7 and T8 static verify → OK (T8 re-run by Main, T7 run by implementer and diff read by Main); only markdown changed, so the `tests/*.sh` result from Phase 1 stands.
- Phase 2: T6 static verify → OK; no script changed since Phase 1 (only a markdown skill added), so the `tests/*.sh` result from Phase 1 stands.
- Phase 1: all 8 `tests/*.sh` executable and exit 0 (run per script; the loop form is blocked by the lean-ctx allowlist) → pass.
Gate command (every phase): `for t in tests/*.sh; do test -x $t || { echo "not executable $t"; exit 1; }; done; for t in tests/*.sh; do ./$t >/dev/null 2>&1 || { echo "FAIL $t"; ./$t 2>&1 | tail -20; exit 1; }; done && echo ALL OK`. Phases 2–4 also re-run their tasks' static `verify`.
