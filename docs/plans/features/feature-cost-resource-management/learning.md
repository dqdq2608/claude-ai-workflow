# Cost & Resource Management — What to learn

## Key decisions
- **Hooks plus one skill, no agent team** · cost checks are mechanical (df, regex, logs), so a hook is cheaper and more reliable than an agent · rejected: a "cost manager" agent team.
- **resource-guard is only a backstop** · it cannot know an image's size, so the real control is the Resource budget at plan approval (`skills/cost-estimate/SKILL.md`, limit 10 in `docs/cost-model.md`) · rejected: guarding RAM/GPU at command time.
- **stack-change-detect gates on the plan itself** · a manifest edit is allowed only if the path is in `files:` of a task with `status: in_progress`, so the plan stays the single source of truth · rejected: a free-form allowlist of packages.
- **Ledger plus user-only cleanup** · `hooks/resource-ledger.sh` records what was created, `bin/resource-cleanup.sh` removes only this project's unshared rows, dry-run by default, never run by agents · rejected: auto-removal at rollback.
- **tasks.tsv stores tokens, never $** · `$` is priced at query time with `lib/pricing.jq`, so a price change needs no rebuild (`bin/task-stats.sh`).

## Concepts used
- PreToolUse exit 2 blocks a tool call and returns stderr to the agent · `hooks/resource-guard.sh`, `hooks/stack-change-detect.sh` · the agent must report `blocked`, not retry.
- Match by position, not by presence · compose subcommand parsing in `hooks/resource-guard.sh` (`$sub`) · a service named `build` must not trigger a build check.
- Nearest-rank percentiles and `low data` below n = 10 · `bin/task-stats.sh` · avoids false precision on small samples.
- Fail-open on parse errors · all three hooks · a guard that errors must not stall every agent.
- Hook payload `cwd` is the session cwd · `docs/plans/features/feature-cost-resource-management/smoke.md` · fixture checks must use a path-based tool (Write), not a Bash redirect.

## What review caught
- T2 (3 attempts): quoted pip packages (`pip install "torch>=2"`) slipped through because quotes were blanked before matching; then compose `build` matched anywhere (`docker compose logs build`). Why it mattered: a false positive blocks every agent's Bash, a false negative defeats the disk guard.
- T3: quoted `echo 'a > Cargo.toml'` false-blocks; `status: in_progress` regex not anchored. Seen live: the hook blocked Main's own `claude -p "... > Dockerfile"` command.
- T4: ledger records `docker` text inside `echo`/`grep` strings and mis-reads `docker volume create -d local data`, which matter for `--apply`. Compose `working_dir` (not git root) was judged correct.

## Read next
1. `hooks/git-guard.sh` (the stripping pattern the new hooks reuse)
2. `hooks/resource-guard.sh` and `tests/resource-guard.sh`
3. `hooks/stack-change-detect.sh`
4. `bin/resource-cleanup.sh` (the `--apply` safety rules)
5. `docs/cost-model.md` (Gates 0–4 and the limits)
