# PR autonomy + milestone docs sync — Feature Plan

## What This Feature Does
**Problem.** (1) After `gh pr create` the Execute session ends; CI failures and merge conflicts wait until the user notices and asks. (2) At milestone Finish nothing makes sure the code map, README and `plan.md` roadmap are ready for the next milestone; the roadmap is only "proposed".

**Actors.** User; **Main = the session acting as Main in Execute** (the child in parent+child mode, or the direct/fallback session) — not the chat parent, which must not write the repo while a child runs (SKILL.md:119); `implementer`/`reviewer`; SessionStart hook.

**Behavior.**
1. **Finish (Main):** set plan `Status: Done` → docs sync, written by an Opus `implementer` spawned by Main (KD6), with no manual model switch (code map in `docs/architecture.md` else `plan.md`, README, `plan.md` roadmap: tick delivered steps, add follow-ups, adjust later steps when the milestone changed them) → commit `docs(<slug>): finish sync` → `bin/docs-check.sh` gate → ask "Open a PR?".
2. **PR follow-up (Main, same run as `gh pr create`):** `bin/pr-status.sh watch` (one Bash call, `timeout: 600000`, script default 540 s). `ci-failed` → read failed log, fix inside the PR write-set, phase gate, push, watch again. `conflict` → rebase onto `origin/<base>`, resolve inside the PR write-set, phase gate, `git push --force-with-lease`. ≤ 2 fix attempts, then Checkpoint C. `pending` → `HANDOFF: checkpoint` (later picked up by item 3). Never merges.
3. **SessionStart (information only):** `hooks/active-plan.sh` prints one line per open PR of the user in the cwd repo with failing CI or conflicts. A session acts on it only when it is not mid-Execute and the working tree is clean: it switches to the PR's head branch and runs PR follow-up. A parent in parent+child mode tells the user and, on yes, launches a child `headless Execute PR follow-up #<n>`.

**Original request (verbatim).**
> và hiện tại đnag có 1 vấn đề đó là sau khi tạo PR nếu có conflict hay CI fail thì agen sẽ không viết và tôi pahir kêu nó làm, thế thì hướng giải quyết như nào để tự chủ hơn đay, và sau khi xong toàn bộ milestone thì làm sao đảm bảo agent đã cập nhật lại docs để sẵn sàn snag milestone tiếp theo rồi

> thế thì đưa lại cho thông tin main agent để doc sync và cập nhật roadmap luôn đi, như vậy thì sẽ yên tâm hơn

**In scope.** `bin/pr-status.sh`, `bin/docs-check.sh`, PR line in `hooks/active-plan.sh`, Finish / PR follow-up / Git-roles / Checkpoint C text in `skills/feature-workflow/SKILL.md`, `Steps:` header in `skills/project-init/SKILL.md`, policy lines in `CLAUDE.md`, user docs, tests.

**Non-goals.** Cloud GitHub Action; periodic polling (`/loop`, `/schedule`); auto-merge; judging docs prose quality (README is synced but not checked); creating CI for this repo.

**Acceptance criteria.**
- AC1 `pr-status.sh watch [<pr>] [--timeout S]` prints one line `status=<ok|no-checks|ci-failed|conflict|pending> pr=<n> base=<b> failed=<run ids>`; exit 0 ok/no-checks, 1 ci-failed/conflict, 2 pending, 3 gh error or unparsable JSON (never a false `ok`). Finishes within S + 5 s. `no-checks` only after ≥ 60 s with zero checks when the head has `.github/workflows/*`, immediately otherwise.
- AC2 `pr-status.sh list` prints `#<n> <branch> <ci-failed|conflict>` per open PR needing action; nothing (exit 0) when none, no github.com remote, gh fails, or `mergeable` is UNKNOWN; returns within 3 s.
- AC3 `active-plan.sh` prints the existing active-plan line first and unchanged, then the PR line, also in repos without `docs/plans`; skips the gh call on `source=compact`; always exits 0.
- AC4 `docs-check.sh <implementation-plan.md> [--base <ref>]` fails (exit 1, one `docs-check: <problem>` line each) on: Status not `Done`; code-map path that does not exist; file added on the branch (`--no-renames --diff-filter=A`) not covered by a map path; a step in `Steps:` not ticked `[x]`; `milestone-*` plan without `Steps:`. Passes with `docs-check: ok (steps ticked: …; next: Step K | roadmap complete)`. No code map → map rules skipped with a note. It is a structural proxy: it proves the docs are consistent with the tree and the roadmap, not that their prose is right.
- AC5 SKILL.md has the Finish sequence, `### PR follow-up` (who acts, write-set, attempt limit, non-interactive rebase, commit trailer, review level, Checkpoint C triggers) and the SessionStart acting rule.
- AC6 CLAUDE.md, project-init, README and user docs agree with AC5.

## Existing System Context
Verified (read or run this session):
- `skills/feature-workflow/SKILL.md:88-98` Git roles (no row for Finish docs commits); `:95-96,117,189` PR asked at Finish, `gh pr create` on yes, then the child ends; `:119` parent writes nothing while a child runs; `:141` one timeout-bounded wait allowed, ~10 min max; `:166` "Propose (do not make) any roadmap update"; `:210` template allows `Status: Done`, no step sets it.
- `hooks/stack-change-detect.sh:82-95` blocks manifest edits unless an `in_progress` task lists them → a post-PR fix on a manifest after `Done` is blocked.
- `hooks/git-guard.sh:99` already tells the agent to rebase and `push --force-with-lease` before `gh pr create`, and blocks PRs behind base → conflicts at creation are rare; later conflicts are the SessionStart case.
- `CLAUDE.md:87` Git policy; `CLAUDE.md:118` roadmap only with user agreement; `~/.claude/CLAUDE.md` is a symlink to it.
- `skills/project-init/SKILL.md:92,135` roadmap `## Build Steps` with `[ ] Step N — …`; `:160` milestone plans `docs/plans/milestone-<N>-implementation-plan.md`.
- `skills/code-map/SKILL.md:37` table `| Element | Path(s) | Entry point / tests |`, path format unspecified. This repo has no `docs/architecture.md`, no `plan.md`, no `.github/workflows`.
- `hooks/active-plan.sh` exits early at `[ -d docs/plans ]` and when no plan is active; SessionStart budget 5 s (`~/.claude/settings.json`); no test exists.
- gh 2.45 (run here): `gh pr checks` has `--watch --fail-fast --required`, **no `--json`**; `gh pr view --json` offers `mergeable, mergeStateStatus, statusCheckRollup, baseRefName, headRefName, number`; `gh run view --log-failed` exists.
Gaps: real `--watch` exit codes with no/pending checks and real `statusCheckRollup` items are not exercised (no CI, no PR here); tests stub `gh` with fixtures restricted to the field names above.

## Domain and Boundaries
| Unit | Responsibility | Writes |
|---|---|---|
| `bin/pr-status.sh` | Read PR state, classify | nothing |
| `bin/docs-check.sh` | Structural docs gate | nothing |
| `hooks/active-plan.sh` | Session-start context | `workflow-version.log` (unchanged) |
| Main (Execute session) | Status Done, docs sync, roadmap, fix loop, commits, push | plan files, docs, `plan.md`, PR write-set |
| implementer | edits conflicted/failing files | files in its packet only; never `git add`/`rebase`/commit |
Invariants: nobody merges; subagents never commit/push; single plan writer; parent writes nothing while a child runs.
**Data ownership change:** `plan.md` roadmap moves from user-approved to Main-edited at Finish (user decision); every roadmap change is listed in the Finish report and visible in the PR diff, where the user reviews it before merge.

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Finish | report, cost, learning, lessons, ask PR | + Status Done, docs sync, commit, docs-check gate | longer Finish; gate false failures → exemptions + fix map or checkpoint |
| After PR | session ends | watch ≤ 540 s, fix ≤ 2 attempts | tokens only when CI fails; force-with-lease on own branch |
| SessionStart | plan line | + PR line, gh ≤ 2 s, skipped on compact | slower start in GitHub repos; silent on failure |
| Roadmap | proposed only | Main edits, reports changes | wrong edit visible in PR diff |
| Policy | CLAUDE.md §8, Git line | updated | all projects (symlink) |
| stack-change-detect | blocks manifests outside in_progress tasks | unchanged; post-PR manifest fix → Checkpoint C | explicit, no hook change |

## Proposed Design
```mermaid
sequenceDiagram
  participant M as Main (Execute session)
  participant D as bin/docs-check.sh
  participant P as bin/pr-status.sh
  participant G as GitHub (gh)
  participant I as implementer
  M->>M: Status Done, docs sync, commit docs(<slug>)
  M->>D: docs-check <plan>
  D-->>M: ok (steps ticked, next step) | problems
  M->>G: gh pr create (after user yes)
  loop ≤ 2 fix attempts
    M->>P: watch <pr> (Bash timeout 600000)
    P->>G: gh pr checks --watch --fail-fast (timeout -k 1)
    P->>G: gh pr view --json mergeable,statusCheckRollup,...
    P-->>M: ok | no-checks | ci-failed ids | conflict | pending
    alt ci-failed
      M->>G: gh run view <id> --log-failed | tail -80
      M->>I: fix packet (PR write-set, no test/CI weakening)
    else conflict
      M->>M: git rebase origin/<base>
      M->>I: resolve conflicted files
      M->>M: git add <files>; git -c core.editor=true rebase --continue
    end
    M->>M: phase gate, commit (Task: PR-fix), push (--force-with-lease after rebase)
  end
  Note over M: pending → HANDOFF checkpoint; SessionStart PR line picks it up later
```
**Contracts.**
- `pr-status.sh watch`: loops until checks resolve or the deadline (start+S+3), never trusting an early exit of gh (user-approved change, T1 attempt 3): each round runs `timeout -k 1 <remaining> gh pr checks <pr> --watch --fail-fast` (exit code ignored; only bounds the wait), then reads `gh pr view <pr> --json number,baseRefName,headRefName,mergeable,statusCheckRollup`; sleeps `${PRS_SLEEP:-5}` s between rounds; stops early on conflict, ci-failed or all-pass; keeps going while any item is pending, `mergeable=UNKNOWN`, or zero checks (up to `PRS_GRACE`=60 s) when the head has `.github/workflows/*`. An unresolvable PR head (not fetched, fork, outside a repo) counts as "has workflows": never an immediate `no-checks`. `<pr>` must be all digits. Classification: CheckRun `conclusion` ∈ FAILURE, CANCELLED, TIMED_OUT, STARTUP_FAILURE, ACTION_REQUIRED, or StatusContext `state` ∈ FAILURE, ERROR → failed; any not COMPLETED / PENDING → pending; SKIPPED/NEUTRAL/SUCCESS → pass. Precedence: conflict > ci-failed > pending > ok; `failed=` always lists run ids (from `detailsUrl` `/actions/runs/<id>`). Field parsing lives in one jq filter.
- `pr-status.sh list`: skip unless a remote URL contains `github.com`; `timeout -k 1 2 gh pr list --author @me --state open --json number,headRefName,mergeable,statusCheckRollup`; UNKNOWN → no line; any failure → no output, exit 0.
- `docs-check.sh`: base = `--base`, else `origin/HEAD`, else `main`, else `master`. Map = first table with a `Path(s)` header in `docs/architecture.md`, else `plan.md`; path tokens = backticked tokens in that column containing `/` or `.`, `:N` suffix stripped; globs via `compgen -G`; covered = equal to or under a map path on a `/` boundary (`src/foo` does not cover `src/foobar/x`). Exempt added files: `docs/**`, `tests/**`, `*.md`, root files, dotfiles/dot-dirs (shortcut comment). Steps rule matches `[x] Step <N> ` exactly (Step 12 ≠ Step 1).
- Implementation-plan header gains `Steps: 3, 4` (roadmap steps the plan delivers); required for `milestone-*` plans; Finish runs per implementation plan, so a milestone split across plans ticks its steps per plan.
**PR write-set** = `git diff --name-only origin/<base>...HEAD` (covers Finish docs). Outside it, or a manifest (stack-change-detect), or a design change, or a 2nd failed attempt, or `watch` exit 3 → Checkpoint C.
**Commits.** Finish docs: `docs(<slug>): finish sync`. PR fixes: `fix(<scope>): <subject>` with trailers `Task: PR-fix`, `Attempts`, `Review`, `Plan`, `Session`; review `reviewer` when the fix touches a high-risk task's files, else `self`.
**Rollback.** Revert the commits; the hook change is additive.

## Architecture Review
Round 1, `architect-reviewer`: `agree-with-changes`. Accepted all: watch default 540 s + Bash `timeout: 600000`; delayed `no-checks` when workflows exist; SessionStart line information-only with an acting rule per role; Finish sets `Status: Done` and stack-change-detect interaction → Checkpoint C; PR write-set from the branch diff; Finish/PR-fix commit rows and trailers; non-interactive rebase with Main owning git; A3 reworded to match git-guard; plan line before gh, `timeout 2`, skip on compact, github.com only, UNKNOWN → no line; docs-check `--no-renames`, token filter, root/dotfile exemptions, base fallback, Steps listed in the report; distinct greps in verify; "Main" = session acting as Main. Rejected as default (kept as alternatives): parent-side background `--watch` (mode-specific path); thinner docs-check with warnings (offered in KD5). No Round 2: no `disagree`, no blocker.

## Data Store
None identified.

## Resource budget
D1–D7: no new resources (`gh` 2.45, `jq`, `timeout` present; no package, service or paid API). D8 tokens: cannot estimate (task-stats classes not checked for ≥ 10 tasks); fix loops add implementer runs only when CI fails.

## Test Strategy
Round 1, `test-strategist`; all ACs mapped, none without a test. Shell tests in `tests/git-guard.sh` style; stub `gh` in `$t/bin` prepended to PATH, fixture chosen by env var, call counter in a file, strict: exits 1 on a `--json` field not in the gh 2.45 list above.
| AC | Tests |
|---|---|
| AC1 | pass → ok/0; empty checks, no workflows → no-checks/0; empty then failing with workflows → ci-failed (PRS_SLEEP=0); failed + passed → `failed=<ids>`/1; cancelled/timed_out/startup_failure count as failed, skipped/neutral do not; CONFLICTING → conflict/1, conflict + failed → conflict with ids; UNKNOWN×2 → MERGEABLE → ok; UNKNOWN forever → pending, bounded; empty→running→pass → ok; running→failed → ci-failed; never resolving → pending at the deadline; unresolvable head / outside repo → grace, not immediate no-checks; null `number` → 3; invalid `<pr>` → 3; `--watch` stub `exec sleep 30` with `--timeout 1` → pending/2 in < 3 s; gh exit 1 / non-JSON → 3 |
| AC2 | mixed PRs → only failing + conflict printed; no PRs, no remote, gh failing, UNKNOWN → empty/0; stub sleep 30 → < 5 s, empty |
| AC3 | remote + failing PR → plan line then PR line, exit 0; no `docs/plans` → PR line still printed; no remote / gh failing → no PR line; `source=compact` → gh not called |
| AC4 | one case per fail rule (exactly one line each); two problems → two lines; `Steps: 3, 4` with only 3 ticked → only 4 flagged; `[x] Step 12` vs `Steps: 1`; `src/foo` vs `src/foobar/x`; renamed file counted; backticks outside `Path(s)` and `x.py:12` tokens; exempt docs/tests/md/root/dotfiles; glob covers; no map → skip note; no `origin/HEAD` → falls back to `main`; all good → ok with steps and next step |
| AC5, AC6 | literal grep chains (one grep per term per file) + reviewer; greps prove text exists, not behaviour (Risk R4) |
Timing assertions use 2× margins; no network, no real gh.

## Key Design Decisions
**KD1 — PR autonomy mechanism** (pending confirmation, A1)
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A+B: watch after create + SessionStart PR line | bounded wait in session; hook flags later breakage | covers immediate CI fail and later conflicts; no service | later breakage needs a session to be opened; adds ≤ 2 s at start | 2 scripts + text | low |
| Cloud GitHub Action | Claude runs on CI-failure events | no local session needed | API cost, secrets per repo | per-repo setup | medium |
| `/loop` / `/schedule` | periodic check | autonomous | tokens every tick, mostly idle | ongoing | low |
- **Recommendation:** A+B.
- **Beats the runner-up because:** both failure times covered at ~0 idle cost; the Action needs per-repo secrets and paid runs (fact: none set up).
- **Would flip if:** fixes are needed while no local session is open.

**KD2 — Where the PR line lives**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| Extend `active-plan.sh` | plan line, then `pr-status.sh list` | no new install step | shares the 5 s budget | small | low |
| New SessionStart hook | separate script, own timeout | isolated budget | user edits settings.json | small + install | low |
- **Recommendation:** extend `active-plan.sh`.
- **Beats the runner-up because:** works wherever the hook is installed (fact: `~/.claude/settings.json`); plan line printed first and gh capped at 2 s keeps the budget.
- **Would flip if:** the PR line must be turned off on its own.

**KD3 — Linking a plan to roadmap steps**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| `Steps: N, M` header | explicit list checked `[x]` | exact, cheap | Main writes it, so omitting a step passes | small | low |
| Heuristic text match | match deliverable names | no format change | brittle | medium | high |
| No roadmap check | rely on Main | nothing to build | the user's worry | none | high |
- **Recommendation:** `Steps:` header; Finish report lists ticked steps and the next step.
- **Beats the runner-up because:** deterministic; the heuristic gives false passes.
- **Would flip if:** milestones stop mapping to discrete steps.

**KD4 — Authority to fix CI/conflicts without asking**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| Auto within PR write-set, ≤ 2 attempts | outside → Checkpoint C | autonomous, bounded | rewrites own branch (force-with-lease) | text | low |
| Always ask | checkpoint on every failure | full control | the current pain | none | low |
- **Recommendation:** auto within PR write-set.
- **Beats the runner-up because:** the user asked for autonomy; write-set, attempt limit and reviewer on high-risk files keep it in scope.
- **Would flip if:** the user wants to see every CI fix before it is pushed.

**KD5 — Uncovered added file in docs-check**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| Fail | exit 1 | catches map drift | false failures on loose maps | exemptions | medium |
| Warn only | printed, exit 0 | no false blocks | drift slips through | less code | medium |
- **Recommendation:** fail, with the exemptions.
- **Beats the runner-up because:** a stale map is what makes the next milestone's Explore expensive; exemptions remove the common false failures.
- **Would flip if:** first real milestones hit frequent false failures.

**KD6 — Who writes the Finish docs sync (model)** (user concern: having to switch to Opus by hand after each milestone, or the Opus chat drifting into planning the next one)
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| Sonnet Execute session writes it | Main (Sonnet) edits docs itself | cheapest, no extra spawn | roadmap judgment (adjusting later steps) on Sonnet | none | medium |
| Opus `implementer` subagent spawned by the Sonnet Execute session | packet: diff stat, plan, `Steps:`, map/roadmap sections; it edits docs; Main commits and runs docs-check | Opus judgment, no manual `/model` switch, small packet context, Execute session ends after the PR | one Opus run per milestone | small | low |
| User switches the chat to Opus | manual `/model opus` at Finish | full control | manual step each milestone; the big chat context drifts into planning | manual | medium |
| Parent chat (Opus) does it after the child ends | parent writes docs | Opus | parent context is large and expensive; same drift | high tokens | medium |
- **Recommendation:** Opus `implementer` subagent spawned by the Execute session.
- **Beats the runner-up because:** it keeps Opus quality for the roadmap without a manual switch, and the Opus run sees only a packet, not the planning history (cost one bounded run, exact tokens: cannot estimate).
- **Would flip if:** Opus docs runs prove no better than Sonnet in the first milestones → drop to Sonnet.

**KD7 — Hand-off after approval** (user: "sau khi lập plan thì chỉ cần clear thôi không cần chuyển model, giữ session main agent để những subagent có thể hỏi tôi thông qua đó, main agent chỉ cần tổng kết câu cần hỏi và truyền thẳng cho tôi thôi")
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| R2: `/clear` → `tiếp tục`; cleared Opus session is parent of a headless Sonnet child | existing parent+child mode made default | no model switch; relay context tiny; orchestration on Sonnet | one relay hop | SKILL text | low |
| R1: `/clear` → Opus session runs Execute itself (direct) | Opus Main orchestrates subagents | simplest; Opus judgment; KD6 unnecessary | every orchestration turn on Opus, context grows | none | low |
| Direct on Sonnet (current default) | user `/clear` + `/model sonnet` | cheapest | manual switch | none | low |
| Auto-open tmux window (`bin/exec-launch.sh`) | launcher opens interactive Sonnet session | no relay | new script, terminal-dependent | script + test | medium |
- **Recommendation:** R2.
- **Beats the runner-up because:** the relay cost that made direct mode the default came from the planning context; `/clear` removes it, so only a few small Opus turns remain while the many orchestration turns run on Sonnet.
- **Would flip if:** checkpoints often need hard judgment Sonnet handles badly → R1.

## Assumptions to confirm
- A1: user accepts KD1 A+B (incl. the SessionStart half, which the assistant proposed) · the user replied only about docs, so this is inferred, not confirmed · else redesign the PR part · impact large
- A2: Main has full roadmap authority at Finish (tick, follow-ups, adjust/add/remove later steps), and lists every roadmap change in the Finish report · "cập nhật roadmap luôn" · if only status ticks wanted, add that limit to SKILL/CLAUDE.md · impact large
- A3: `git push --force-with-lease` on the session's own non-main branch after a rebase is pre-authorized in CLAUDE.md:87 · matches what git-guard.sh:99 already instructs · else conflicts always checkpoint · impact large
- A4: the CLAUDE.md changes (§8 roadmap, Git line, PR follow-up) apply to all projects · verified symlink `~/.claude/CLAUDE.md → repo` · impact large
- A5: CI longer than 540 s → `pending` → `HANDOFF: checkpoint`; the SessionStart line or the user resumes later · impact small
- A6: lean-ctx allows `~/claude-ai-workflow/bin/*.sh` and `gh run view … | tail` (`./tests/*.sh`, `gh`, `jq` ran this session; bin paths untested) · else the user runs `lean-ctx allow pr-status.sh docs-check.sh`; checked once on first real use · impact small
- A7: no tests exist for `active-plan.sh` (former trigger) → T2 adds `tests/active-plan.sh` · impact small
- A8: real `gh pr checks --watch` behaviour and `statusCheckRollup` item shape match the fixtures; field names verified on gh 2.45, item content not · first real PR is the smoke test (follow-up) · impact large
- A9: work beyond the literal request: SessionStart hook, `Steps:` header, new tests, user-doc edits · needed for mechanical gates · impact small
- A10: base = `main`; the feature branch starts from `main`, independent of unmerged `feat/secret-scan` (both touch README and hooks-sandbox.md → likely conflict, the first real case for this flow) · impact small
- A11: Finish runs per implementation plan; a milestone split across plans ticks its steps per plan · project-init uses one `milestone-<N>` plan per milestone · impact small
- A12: architecture change — new data owner for the `plan.md` roadmap (Main) and new post-PR responsibility in Execute (former trigger) · user decision + KD4 · impact large

## Unresolved disagreements
None. Requirements-critic preferred full roadmap authority over the draft's tick-only limit → adopted as A2.

## Open Questions / Risks
- R1 docs-check false failures on loose code maps → exemptions, clear messages, KD5 flip condition.
- R2 SessionStart latency (≤ 2 s gh) in GitHub repos.
- R3 the fix loop may "fix" CI by weakening tests → packet forbids editing tests/CI config to make them pass unless the failure is in them; reviewer when high-risk files are touched.
- R4 the Finish and fix-loop behaviour is SKILL prose; tests prove scripts and text, not that a session follows them. First real milestone and PR are the end-to-end check.
- R5 docs-check is structural: it cannot prove README prose or the next step's readiness; the Finish report states ticked steps and the next step for the user to glance at.

## Facts, Assumptions, Recommendations, Decisions
- Facts: Existing System Context.
- Assumptions: A1–A12.
- Recommendations: KD1–KD5.
- Decisions (user): Main does docs sync and updates the roadmap directly ("đưa lại cho … main agent để doc sync và cập nhật roadmap luôn đi").

## Approval
Status: Approved · scope: this plan (T1–T5, KD1–KD7, A1–A12) · date: 2026-11-19 · approval record: user "ok duyệt, làm đi" after being told approval covers A1–A4, KD6, KD7
