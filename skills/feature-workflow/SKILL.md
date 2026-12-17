---
name: feature-workflow
description: Plan and then execute a substantial feature in an existing codebase. Stage 1 investigates the repo and writes an approved feature plan plus implementation-plan.md; Stage 2 executes it with dependency-aware parallel subagents and independent review. Use for meaningful feature work in an established project. Replaces feature-init.
---

# Feature Workflow

Two stages separated by an approval gate. The Main Agent (you) coordinates, owns every plan file, and makes final decisions. Subagents cannot spawn subagents, so all delegation happens from you.

Small tasks (localized fix, typo, minor refactor, simple config) skip this skill.

---

## Stage 1 — Plan

Stage 1 asks the user only two things: the PROTOCOL's single no-deliverable question, and the prototype review of step 3 (Prototype). Follow `~/.claude/skills/planning-team/PROTOCOL.md` (profile `feature`); record missing information as assumptions. Reuse known context.

### 1. Clarify intent
Business problem, actors, expected behavior, business rules, acceptance criteria, in/out of scope, constraints, compatibility requirements. Derive these from the prompt instead of asking. Separate what the user stated from your interpretation. Record the original request verbatim; it is the baseline for scope checks.

### 2. Explore
Read relevant `CLAUDE.md` (including its `## Known pitfalls`), `AGENTS.md`, README, architecture and contribution docs. **Map first:** if `docs/architecture.md` or `plan.md` has a code map, use it to pick the containers/paths the request touches and read those directly; send `Explore` only for what the map does not cover (or to check a map you suspect is stale). No map yet → do not wait: `Explore` maps only the affected area into `feature-plan.md`, and you suggest `/code-map` (one-time map of the whole repo) in the final report. Delegate broad sweeps (locating files, call sites, conventions, test commands) to the built-in `Explore` agent with `model: haiku`; do not run that search yourself. Treat its findings as locations, not conclusions: before a design decision, read the critical-path files it pointed to yourself:
- Entry points (routes, controllers, handlers, commands, consumers)
- Application/domain services and models
- Persistence: repositories, schema, migrations, indexes
- Events, jobs, integrations, APIs, configuration
- Existing tests, fixtures, factories, and the real test/build commands

Follow the dependency path from entry point to persistence. Record evidence and gaps. Never invent paths or claim to have run something you did not run.

Read `Profile:` from `plan.md`, else `docs/architecture.md`, else infer it per `PROTOCOL §2a`; count git authors per `PROTOCOL §2a`; an inferred Profile is recorded as assumption `A<n>` impact large; apply the code-map rule of the scale matrix in `PROTOCOL §2a`.

### 3. Prototype (optional)
Trigger: user-visible UI/visual output, or a requirement with ≥ 2 readings that lead to different UX. Otherwise the plan says `Prototype: skipped (<reason>)`.
- Main spawns `prototyper` (agent, sonnet, no Bash) with a packet: goal, screens/states, sample data, constraints. It writes one self-contained `docs/plans/features/feature-<slug>/prototype.html` (no network, no deps) and returns ≤ 10 lines.
- The user reviews it (an allowed mid-planning question), ≤ 3 feedback rounds. Each round's feedback goes batched in one `SendMessage` to the same prototyper (fallback: a fresh prototyper with the file path + the batched feedback). Main never edits the prototype; no reviewer runs on it.
- While rounds are open, Main may write `feature-plan.md` once with only *What This Feature Does* and *Existing System Context* (so a `/clear` loses nothing). Design, tasks and `implementation-plan.md` start after the prototype is agreed.
- Agreed → acceptance criteria cite it (`matches prototype.html: <section>`) and Execute packets list it as a file to read. Still disagreeing after round 3 → the remaining differences go to `Assumptions to confirm` (impact large) and the approval gate.

### 4. Assumptions after Explore
Record under `Assumptions to confirm` (see PROTOCOL) if any of these hold:
- The codebase contradicts the request or an initial assumption
- An unusual convention that affects the design
- The area to change has no tests, or there is no runnable test command
- A requirement has two or more readings that lead to different designs

Otherwise continue.

### 5. Impact and design
Map the flow, e.g. `[Actor] --(request)--> [Entry] --(call)--> [Logic] --(read/write)--> [Data owner]`. When it crosses ≥ 3 components or has async/transaction/retry behavior, draw it as a Mermaid `sequenceDiagram` using the code-map aliases (`~/.claude/skills/architecture-review/diagrams.md`). If the design adds, removes or renames a container/component or relationship, include updating the diagram + code map (`docs/architecture.md` if it exists, else `plan.md`) in a task's `files`. If the feature adds or changes an entity, relationship or lifecycle, draw the ER (`erDiagram`) / state (`stateDiagram-v2`) delta in Proposed Design (changed entities + direct neighbours, linking the standing diagram in `docs/architecture.md` if it exists, else `plan.md`); the task that changes them lists that file in `files`.
Identify affected modules/files, responsibilities, coupling, schema/migration changes, API/event contracts, authorization, transaction/concurrency/idempotency, failure behavior, backward compatibility, rollout and rollback.
Present the recommended design and meaningful alternatives in the PROTOCOL §10 Options format. Prefer existing conventions and the simplest design that meets requirements. NFR depth follows `PROTOCOL §2a`.
Before step 6, and on every re-plan that changes the stack: if the design adds, removes or replaces runtime/infra (Docker, system packages, DB, web server, GPU, deps, deploy target, paid services), Main invokes `/cost-estimate` (mode: budget, or stack change for a re-plan) itself and rewrites the `Resource budget` section; else write "no new resources" for D1–D7. Always fill D8 tokens with rule b (`cannot estimate` if < ~10 tasks per class). Reviewers check that section.

### 6. Reviews
Who runs, per stage (the only team matrix):

| Stage | Always | On trigger | Never |
|---|---|---|---|
| Prototype | user feedback | — | any reviewer |
| Planning | Explore (haiku), requirements-critic | architect-reviewer (boundaries, dependency direction, data ownership, new abstraction, reliability/perf); test-strategist (rules, persistence, API, integration, async, regression); **security-reviewer** (serves HTTP/opens a port, runs commands built from untrusted input, takes untrusted input at a trust boundary, handles secrets/auth, exposes data such as logs/transcripts) | — |
| Execute | unchanged: see `## Risk → review` | | |
| Amendment (Checkpoint C plan change) | requirements-critic on the amended task | security-reviewer if the amended task meets the planning security trigger | the full planning team |

The planning row is adjusted by the project's Profile (`PROTOCOL §2a`).

Rounds, stop rule and lessons follow PROTOCOL (profile `feature`). Reviewers are independent and run in parallel. Integrate findings; do not accept them blindly. Record disagreements under `Unresolved disagreements`.

### 7. Build the task list
Split the work into tasks using the schema below. For each task set `files` (write-set), `depends_on`, `risk`, `acceptance`, `verify`. Group into phases: a phase contains tasks whose dependencies are all in earlier phases. With ≥ 2 phases or ≥ 5 tasks, write `## Task graph` above Phase 1 in `implementation-plan.md` (rules: `~/.claude/skills/architecture-review/diagrams.md`).
Every accepted security-reviewer planning finding of severity ≥ medium appears in a task's `acceptance` (cite `S<n>`) or in `Unresolved disagreements`.
A UI task covers one view/component; page + list + panel work is split into separate tasks. A task implementing prototyped UI lists `prototype.html` in its packet's files to read.

Pick the plan's `Suite:` (test-strategist proposes it): the exact literal command(s) running every test runner of the project except live-stack E2E, chained with `&&`, checked against the shell allowlist.

Environment readiness: check every `verify` command against the shell allowlist now. If a `verify` needs a live stack (servers, web server, browser E2E), add a Phase-0 task that creates one project script: start the stack, wait with ONE timeout-bounded check, run the test, stop everything on exit (`trap`). A check that stays blocked by the allowlist gets its own `owner: human` task, so no task is marked `verified` without it. Record `web UI: yes|no (<signal>)` in the feature plan's Test Strategy. Web-UI project: acceptance criteria observable only in the browser use `@playwright/test` (≥ 1.59, devDependency) run by the literal `./tests/e2e.sh`; the Phase-0 task writes that script, provides and documents a separate start command for interactive `playwright cli` sessions (e.g. `./tests/e2e.sh serve`; its timeout-bounded wait lives inside the script), and gitignores `test-results/`, `playwright-report/`, `.playwright-cli/`.

Learning task: propose one task as `owner: human` — preferably a Core Domain or high-risk task small enough to finish in one sitting (≤ ~3 files), so the user learns the core logic. Its review is at least `reviewer`. The user can decline or pick another task at approval; then set it back to `implementer`.

### 8. Assumptions after Plan
Record under `Assumptions to confirm` (see PROTOCOL) if any of these hold:
- The plan contains work not in the original request (module, task, endpoint, migration outside the request)
- A new dependency, schema change/migration, or breaking API change is needed
- Architecture, dependency direction, or data ownership changes
- `architect-reviewer` returned `disagree`, or a disagreement remains unresolved

### 9. Write plan files and request approval
Write, unless the repository has its own planning convention (inspect existing targets before overwriting):
- `docs/plans/features/feature-<slug>/feature-plan.md`
- `docs/plans/features/feature-<slug>/implementation-plan.md`

Main writes the `Profile:` header line of `implementation-plan.md` once at planning, with the Profile actually applied (team = the git count when higher than declared).

Feedback at the approval gate → one edit pass per round.

Idle cache: a reply after > 1h rewrites the whole planning context. Whenever Stage 1 stops to wait for the user (prototype review, approval gate), first save what is agreed to the plan files, then end the message with: "Replying after more than 1 hour? Send `/clear` first, then your feedback with the plan path."

Then report: plan paths, scope, key design decisions, risks, open questions, which reviews ran. In the chat response also list everything PROTOCOL requires: former-stop triggers, large-impact assumptions, unresolved disagreements; plus the `/code-map` suggestion when there was no map. State that implementation has not started. Ask for explicit approval. Silence is not approval.

Do not edit application code, run migrations, or install dependencies before approval.

---

## Stage 2 — Execute

Start only when `feature-plan.md` approval status is `Approved` by the user. Approval covers only the reviewed scope.

### Hand-off
**Default after approval: parent + child.** Do step 0 of the parent steps (branch + commit the plan docs), then tell the user to send `/clear` and `tiếp tục` (no `/model` switch). That cleared session is the parent: it launches the headless Sonnet child and, at each `HANDOFF:`, relays a short summary of the question and resumes the child with the answer. The relay cost came from the planning context, which `/clear` removes. **Direct mode** (`/model sonnet` + `tiếp tục — headless Execute`; that session acts as the child and asks the user directly) is the fallback when `claude` is blocked.

**Role.** The child's launch prompt contains `headless Execute`.
- Your prompt contains `headless Execute` → you are the **child**: skip the parent steps; follow **Resume** (a `PR follow-up` prompt skips it: go to `### PR follow-up`), then the rest of Stage 2, plus the child rules below.
- Otherwise you are the **parent** (the chat session). Whenever Execute would start or continue (after approval, or when the user says `tiếp tục`, even though the `SessionStart` hook says "follow Resume"), do the parent steps instead. Never run Resume or the Per-task loop yourself; those belong to the child.

**Git roles** (subagents never commit or push):

| Step | Who | Asks user? |
|---|---|---|
| Create `feat/<slug>` (`git switch -c`) if on main/master; commit the approved plan docs | parent, before launch | no |
| Commit each task after `verified` | child | no |
| `git push -u origin <branch>` after each phase gate (skip if `git remote` is empty; never main) | child | no |
| Finish docs commit `docs(<slug>): finish sync` | child | no |
| PR follow-up (CI/conflict fixes, see `### PR follow-up`) and PR-fix commits | child | no |
| At Finish: end with `HANDOFF: done` + question "Open a PR?"; parent relays | child | yes |
| `gh pr create` on yes | child, resumed with the answer | - |
| Merge | user | - |
| Fallback mode (no parent) | the session does both roles, asks the user directly | PR only |

Commit message: Conventional Commits (`<type>(<scope>): <subject>`) unless the project documents another (check CONTRIBUTING, CLAUDE.md, `git log --no-merges`). Body: one line what/why. Trailers: `Task: T3`, `Attempts: <plan attempts + 1>`, `Review: self|reviewer|reviewer+security`, `Plan: <slug>`, `Profile: <value of that header line of implementation-plan.md>`, `Session: <uuid>` (direct mode: the uuid in the scratchpad path of the system prompt, not a task-output directory name, which can belong to another session), then the Co-Authored-By trailer from the system attribution. Stage that task's `files` + `implementation-plan.md` by name, never `-A`/`.`/`-a`.

**Parent steps** (a fresh headless Sonnet session runs Execute, so the chat context stays small):
0. Before launching: branch and commit the approved plan docs as above.
1. From the project root, Bash with `run_in_background: true` (put `Session: <uuid>` literally in the launch prompt, so the child can write the trailer):
   ```bash
   u=$(cat /proc/sys/kernel/random/uuid)   # macOS: uuidgen
   d=~/.claude/logs/exec; mkdir -p $d
   claude -p --model sonnet --permission-mode auto --session-id $u --output-format stream-json --verbose "tiếp tục — headless Execute (Hand-off rule for the child). Session: $u" < /dev/null > $d/$u.jsonl 2> $d/$u.err
   ```
   Shell variables do not persist between Bash calls: write the literal uuid in your reply to the user and reuse it (and `d=~/.claude/logs/exec`) in every later command.
2. Wait for the completion notification; do not poll. Then read only the newest output file (`$d/$u.jsonl`, or `$d/$u-<n>.jsonl` after the n-th resume):
   - `tail -1 <newest> | jq -r '.is_error, .subtype, .result'`
   - `grep -c 'Sandbox disabled' $d/$u.err` — if > 0, tell the user the child ran without the sandbox and point them to the "Sandbox" section of `~/claude-ai-workflow/docs/hooks-sandbox.md`.

   Tell the user 3–5 lines. Read the stream file earlier only if the user asks for progress.
3. The child's last line is `HANDOFF: done | checkpoint | blocked | failed`. If `is_error` is true, the subtype is not `success`, or the status is missing or unknown, treat it as `checkpoint`.
4. On `checkpoint`/`blocked`: relay the question to the user. When the user answers (e.g. "done" for a human task), resume the child with that answer, in the background from the same cwd (sessions are stored per project): `claude -p --resume $u --model sonnet --permission-mode auto --output-format stream-json --verbose "<user's answer>" < /dev/null > $d/$u-<n>.jsonl 2>> $d/$u.err` (n = 2, 3, …). On `done`: report the result; if the child asked "Open a PR?", relay it and, on yes, resume the child with the answer (it runs `gh pr create`, then PR follow-up); for the next milestone or plan, start a new child with a new uuid.

While the child runs, the parent writes no repo file and runs no git command; the child owns the working tree and the plan files (single writer). If closing the chat kills the child, the user says `tiếp tục` and the parent launches a new child (new uuid), which resumes from the plan files.

**Child rules** (headless): ending a turn ends the process. Run subagents in the foreground: parallel tasks are several Agent calls in one message, never `run_in_background`. This overrides "just end the turn" in **No polling**. End only at Finish, at the end of PR follow-up, or at a Checkpoint C stop, with the `HANDOFF:` line last. Any need to ask the user — a task with `owner: human`, the Resume question "which plan?", or anything else — also ends the run with `HANDOFF: checkpoint` and the question; the parent relays it and resumes you with the answer.

Fallback when headless is unavailable (e.g. `claude` is blocked): direct mode above; for the next milestone send `tiếp tục — headless Execute` again.

### Rules
- **Division of work.** Everything you read or run stays in your context and is re-read on every later call, so you only decide; others do the work:

  | Work | Who |
  |---|---|
  | Decide, talk to the user, update `implementation-plan.md`, read critical-path files before a decision | you |
  | Search: locate files, call sites, conventions | `Explore` (`model: haiku`) |
  | Write code and tests, run the task's `verify` and report it | `implementer` |
  | Batches of routine commands or ones with long output (Resume git checks across tasks, env/data checks) | `runner` (haiku) |
  | Review | `reviewer` / `security-reviewer` |

  Run a single command with short output yourself (e.g. `git status --short`, `git diff --stat -- <files>`, the phase gate with `-q` or `| tail -5`): delegating it costs you two calls (spawn + notification) instead of one. Update plan files with `Edit` on the changed lines, never `Write`, `sed -i` or heredoc rewrites. Read files with `Read` (use `offset`/`limit` for long ones), not `cat`/`sed -n`.
- **Single writer.** Only you edit `implementation-plan.md`. Subagents report status in their final message; you record it.
- **Parallelism.** Within a phase, run tasks in parallel only if their `files` sets are disjoint and none depends on another. Always run sequentially any task touching shared files: lockfiles, dependency manifests, migrations, route/DI registries, shared config. Docker build/pull/compose and large downloads are shared resources → sequential. Finish such long jobs in the foreground before spawning the tasks that depend on them: never hand a subagent a dependency on your own background job (the harness notifies only its owner, so the subagent ends up polling). Spawn parallel implementers in one message. Use `isolation: worktree` only when you judge it necessary.
- **Models.** Never use a model above Opus. `implementer` always runs on sonnet, on every attempt and in the Finish docs sync; never override it to a stronger model. `reviewer` and `security-reviewer` get `model: opus` for Core Domain or high-risk tasks (cheap checker strength where it matters); otherwise their defaults.
- **Terse progress.** When a subagent finishes, tell the user 1–2 lines (task, verdict). Save details for the phase gate and Finish.
- **No polling.** Never wait with `sleep` loops or repeated status checks — background agents and commands notify you automatically when done; just end the turn. Subagents must not leave background work running when they hand back. If a finished agent keeps re-notifying with the same report, stop it with `TaskStop`. Only exception: waiting on something the harness cannot track (server startup, CI, deploy) — use ONE command with a stop condition and a timeout, e.g. `timeout 120 bash -c 'until curl -sf localhost:8000/health; do sleep 2; done'`, max ~10 minutes. A `PreToolUse` hook blocks bare `sleep` over 30s.

### Resume (new session after the previous one ended)
The `SessionStart` hook (`hooks/active-plan.sh`) injects one line naming any plan with `Status: Approved` or `In Progress`; if absent, ask the user which plan. Read that `implementation-plan.md` first (and `CLAUDE.md` Known pitfalls). Subagents of the old session are gone, so for every task not `verified` (the plan is written only at `verified`): `attempts: 2/3` without `triage: done` → triage first; a reviewer spawned with `attempts > 0` gets the prior findings. Have one `runner` report `git status`/`git diff --stat` of its `files` and `git log` for its `Task:` trailer commit; a trailer commit means verified but unrecorded (record it); else if the work looks complete, spawn `reviewer` (it runs `verify`), otherwise reset the task to `pending`. Tell the user what you found before spawning anything.

### Suite
Before Phase 1, and on Resume when the `Suite baseline:` value is missing, have a `runner` run `Suite` twice on the unchanged base and record `Suite baseline: pass | <failing or flaky scripts>` in the plan header, SKIPs recorded separately. Implementers and reviewers ignore baseline failures. A flaky test outside a task's write-set that passed the implementer's single Suite run is caught by the reviewer's run or the phase gate's two runs: record it as a `follow-up` finding, or the gate fails → Checkpoint C.
Legacy: a plan without `Suite:` (drafted before this rule), found at Resume or Finish → add `Suite: legacy` to its header, skip the baseline, run the phase gate command as before and record evidence `suite: legacy`.

### Per-task loop
1. Write no plan status yet (exception: set `in_progress` first when `files` include a dependency manifest/lockfile; the stack-change hook only allows those of an `in_progress` task). Spawn `implementer` (description `T<n> a<k>: <deliverable>`, k = attempt number) with a self-contained task packet: ID, deliverable, `files`, the 1–5 existing files/functions to read first (picked from the code map; include the map rows and any sequence diagram the task implements), `acceptance`, `verify`, `Suite` + `Suite baseline`, constraints, the Known pitfalls that apply, and the previous review findings if this is a retry. End it with "Everything you need is here; do not read the plan files." Paste the plan text it needs (decisions, formulas, test cases) into the packet; never cite plan paths or line ranges, or the implementer reads the whole plan.
   - `owner: human` → do not spawn and do not write its files. Give the user the same task packet plus pointers: the existing files/functions to read first and the concepts involved (no solution code). Keep running independent tasks of the phase, then end the turn and wait. When the user says done, continue at step 2 with `review: reviewer` (or stricter). On `rejected`, give the user the findings; the user may retry or hand the task to `implementer`.
2. On `completed` (no plan write), by `review`:
   - `self` → take the `verify` result and the `suite:` line from the implementer's report as evidence (do not re-run them; the phase gate re-tests everything); check files changed outside the write-set with `git status --short`; you read `git diff` of the write-set (that is the review); pass → `verified`.
   - `reviewer` → spawn `reviewer` (it runs `Suite` once in addition to `verify`; `verified` needs both) with ID, `acceptance`, `verify`, `Suite` + `Suite baseline`, write-set, changed files, the task packet's constraints, plan decisions and applicable Known pitfalls, and `prior findings` (F<n> + text + status) on every re-review, including a Resume re-review. Never pass the implementer's reasoning or notes. A security-reviewer re-review stays a full review.
   - `reviewer+security` → spawn `reviewer` and `security-reviewer` in parallel; both must return `verified`.
   - UI task, only if the feature plan's Test Strategy records `web UI: yes` and the project has `@playwright/test` (e.g. after its Phase-0 `./tests/e2e.sh` task) → the reviewer packet adds the interactive app start command + URL and asks for a browser check of the acceptance (and `prototype.html` if any) with `npx --no-install playwright cli`. Otherwise no browser check in the packet.
3. On `rejected`: ONE Edit: increment `attempts` and append the findings (status unchanged), keeping the cumulative record. Main assigns IDs `F<n>` (security-reviewer: `S<n>`), one line each: `F<n> [sev] <path:line> — <problem> · class: <class> · status: open|resolved|follow-up|<label>`. The retry packet carries ALL findings with status, names the *class* of each (not only the reviewed examples) and tells the implementer to audit every similar branch/case for it. Record the root cause of every rejection for the lessons step in Finish.
   - After the 2nd rejection of a `review: reviewer…` task (not `self`, not `owner: human`): triage per PROTOCOL §11. Main spawns `requirements-critic` (always; packet says `triage`) with the verbatim request, acceptance/constraints/decisions, all findings with path:line and diff hunks. ONE Edit writes its labels (`packet | out-of-acceptance | plan-change | real-defect`) into the statuses plus a `triage: done` line. `packet` → add the text to the a3 packet; `real-defect` → keep in the a3 packet with its class; `out-of-acceptance` → status `follow-up`, tell the a3 reviewer; `plan-change` → Checkpoint C with an Options-format proposal (`/cost-estimate` only if resources change). On yes, Main edits the plan and runs a3; on no, the user labels each such finding `follow-up` or `real-defect`, then a3.
   - a3 is attempt 3 on sonnet; the counter is never reset (no a4). An a3 rejection → Checkpoint C; if its findings repeat a class the triage packet addressed, present it as a `plan-change` proposal. For `review: self` and `owner: human` tasks: no triage; after the a3 rejection ask the user.
4. On `blocked`: stop and ask the user (often: a file outside the write-set is needed).
5. On `verified`: ONE Edit writes status + evidence (one line: `- evidence: verify: … → pass ×2; suite: … → pass`) + `attempts` + that round's `follow-up` findings (plus the phase-gate log line if it is the phase's last task), then commit the task (Git roles).

### Phase gate
A phase is done when every task is `verified` and, on the combined result, the project build passes, `Suite` passes twice and any live-stack E2E scripts pass (baseline failures excepted; run it yourself with quiet output, e.g. `pytest -q | tail -5`). No part is ever skipped as "not re-run". If the gate fails, stop and ask the user with your diagnosis. When it passes, `git push -u origin <branch>` (skip without a remote; never main).

### Checkpoint C — during Execute
Stop and ask the user when: a task is rejected a 3rd time, or triage returns `plan-change`, a task is blocked, a file outside the write-set is needed, a new task not in the approved plan is needed, a phase gate fails, or a guard hook (resource-guard / stack-change-detect) blocked → Change impact via `/cost-estimate` → re-approval. A hook block stops whoever hit it, you included; never skip the change as "minor". Before you edit a task's files yourself (user-approved fix), set that task `in_progress`: the hook only counts `in_progress` tasks' `files`. Any material change to scope or design → revise the plan and request approval again. In PR follow-up also stop for: a fix outside the PR write-set, a manifest fix (stack-change-detect blocks manifests after Done), a 2nd failed fix, `watch` exit 3.

Amendment (plan change): Main drafts the change → requirements-critic (+ security-reviewer if the amended task meets the planning security trigger; team per the Stage 1 step 6 matrix, `Amendment` row) runs on the *proposed* change → Main integrates → asks the user once, so the user approves a critiqued change once → edit the plan (the `## Task graph` together with `depends_on`) → resume.

Who acts: the session acting as Main (the Execute session) fills the Change impact sheet; in parent+child mode the child writes it into the plan and ends with `HANDOFF: checkpoint`. Only the plan writer adds the manifest to the task's `files:`.

### Finish
Run in this order; ask the user nothing before step 9:
1. Set the plan `Status: Done`.
2. Docs sync: Main spawns an `implementer` (sonnet). Packet: `git diff --stat origin/<base>...HEAD`, the plan's `Steps:`, the code-map and roadmap sections, the task deliverables. It edits the code map, README and roadmap (full edit authority) and returns the list of roadmap changes for the report.
3. Cost report, 4. `learning.md`, 5. Lessons (incl. the `## Known pitfalls` edit) — each detailed below.
6. Main commits all of it (repo files staged by name) as `docs(<slug>): finish sync`.
7. Run `~/claude-ai-workflow/bin/docs-check.sh <plan>`. Fail → fix, commit, re-run once; still failing → Checkpoint C.
8. Push (Git roles).
9. Report: tasks verified, evidence, deviations from plan, follow-ups (every `follow-up` / `out-of-acceptance` finding), the ticked steps + next step, the roadmap changes from step 2. Last, ask "Open a PR?" exactly once: the child ends with `HANDOFF: done` and the question; the parent relays it and on yes resumes the child, which runs `gh pr create`, then `### PR follow-up`. In direct/fallback mode the session asks the user directly.

**Cost report** for this milestone/feature (free: reads transcripts, no API calls). `since` = the `until` of the `_Range:` line in the newest `docs/*-cost-report-*.md` (not `project-cost-report-*`), else its `Generated` time; none → omit `--since`, so the first milestone starts at the project start. Run `~/claude-ai-workflow/bin/cost-report.sh . --since <that time> > docs/<slug>-cost-report-<YYYY-MM-DD>.md` (slug = the plan file name without `-implementation-plan.md`, e.g. `milestone-2`; for a feature plan, `feature-<slug>`). Give the user the path and suggest `/cost-review <path>`; do not run it yourself (it costs tokens). The whole-project report is the same command without `--since`; at the Finish of the last milestone (none left in the `plan.md` roadmap) also write it to `docs/project-cost-report-<YYYY-MM-DD>.md` and suggest `/cost-review .` (project mode).

**learning.md**: write `docs/plans/features/feature-<slug>/learning.md` (≤ 1 page, from the plan, review findings and diffs — cite files, do not paste code):

```markdown
# <Feature> — What to learn
## Key decisions — decision · why · alternative rejected
## Concepts used — concept · where in code (path:line) · 1-line explanation
## What review caught — finding · why it mattered (including the human task's review)
## Read next — 3–5 files/functions in reading order
```

**Lessons** (from rejections, user corrections, Checkpoint C stops; count by root cause, not symptom):
Lessons also come from planning, with keys prefixed `plan-`; sources and use are in PROTOCOL §Lessons.
1. Append one line per lesson to `~/.claude/lessons.md`: `date | project | key | root cause | fix`. `key` is a short kebab-case name of the root cause; reuse an existing key when it is the same cause.
2. Same key ≥ 2 times in this project → add/keep one line in the project `CLAUDE.md` under `## Known pitfalls` (max ~10 lines; drop lines no longer relevant). Tell the user.
3. Same key in ≥ 2 projects, or the cause is the workflow itself → propose (do not apply) a diff to `~/claude-ai-workflow/`. Prefer a mechanical check (hook, test, lint) over a prose rule; when a check enforces it, delete the prose rule.
4. A one-off that a clearer `acceptance`/task packet would have prevented → no rule; say so in the report.

**Next milestone / plan:** the parent starts a new headless session (Hand-off) when the user says `tiếp tục`.

### PR follow-up
Main = the child resumed with "yes", or the direct/fallback session; the parent only relays.
1. After `gh pr create`: `~/claude-ai-workflow/bin/pr-status.sh watch <pr>` as ONE Bash call with `timeout: 600000`. Exit 0 → done; 2 (`pending`) → `HANDOFF: checkpoint` (direct/fallback: ask the user); 3 → Checkpoint C.
2. PR write-set = `git diff --name-only origin/<base>...HEAD`.
3. `ci-failed`: `gh run view <id> --log-failed | tail -80` → `implementer` packet (write-set only; do not weaken tests/CI config unless the failure is in them). `conflict`: `git rebase origin/<base>`, `implementer` edits the conflicted files, Main runs `git add <files>` and `git -c core.editor=true rebase --continue`.
4. Phase gate, then commit with trailers `Task: PR-fix` (+ Attempts, Review, Plan, Session); review `reviewer` if a high-risk task's files are touched, else self. Push (`git push --force-with-lease` after a rebase). ≤ 2 attempts, then Checkpoint C.
5. The SessionStart PR line (`hooks/active-plan.sh`) is information only: act when not mid-Execute and the tree is clean (switch to the PR head branch). Parent+child: tell the user; on yes launch child `headless Execute PR follow-up #<n>`, which skips Resume (the plan is Done) and goes straight to `### PR follow-up`.

---

## Task lifecycle

`pending → verified | rejected` plus `blocked`; one plan write per transition (`in_progress` only for a manifest/lockfile task or before Main edits its files).
`rejected` (max 3 attempts, 1 triage, retry needs no plan write) → then ask the user.

## Risk → review (Core Domain / high risk requires independent review)

High risk if the task touches any of: auth/authz, money/payments, migrations or data deletion, public API/event contracts, concurrency/transactions, security-sensitive input or data, or modules the project's `CLAUDE.md` labels Core Domain.
- High risk → `review: reviewer` (add `+security` for auth/authz, secrets, user input at trust boundaries, data exposure)
- Otherwise → `review: self`
- Plus the large-scale additions in `PROTOCOL §2a`.

## `implementation-plan.md` template

````markdown
# <Feature> — Implementation Plan
Plan: ./feature-plan.md · Status: Draft | Approved | In Progress | Done
Steps: <roadmap step numbers this plan delivers, e.g. 3, 4; required for milestone plans>
Profile: <criticality>/<stage>/team=<n> (declared|inferred)
Suite: <literal command(s), every test runner except live-stack E2E, chained with &&>
Suite baseline: <pass | failing or flaky scripts; SKIPs separate>

## Task graph
<!-- optional: only with ≥ 2 phases or ≥ 5 tasks -->
```mermaid
flowchart LR
  T1 --> T2
```

## Phase 1
### T1 — <deliverable>
- owner: implementer | human · status: pending
- depends_on: []
- files: [path/a, path/b]
- risk: low | high (<reason>) → review: self | reviewer | reviewer+security
- model: sonnet
- acceptance: <verifiable criteria>
- verify: `<exact test command>`
- attempts: 0/3
- findings: —
- evidence: —

## Phase gate log
- Phase 1: <build/test command> → <result>
````

## `feature-plan.md` structure

# <Feature Name> — Feature Plan
- **What This Feature Does** — problem, actors, behavior, scope, non-goals, acceptance criteria, original request
- **Existing System Context** — verified architecture, conventions, inspected paths, evidence gaps
- **Domain and Boundaries** — affected modules, responsibilities, invariants, data ownership
- **Impact Analysis** — table: Area | Current | Proposed | Impact/Risk
- **Proposed Design** — flow (sequenceDiagram when ≥ 3 components or async/tx), ER/state delta when an entity, relationship or lifecycle changes, code map of the affected area if `plan.md` has none, responsibilities, contracts, transaction and failure behavior
- **Architecture Review** — findings, accepted, disagreements; or "not performed" and why
- **Data Store** — schema/migration/index implications, or "none identified"
- **Resource budget** — `/cost-estimate` budget mode when the feature adds Docker/GPU/deps/paid services, else "no new resources"
- **Test Strategy** — levels, criterion→test mapping, test data, regression; or "not performed"
- **Key Design Decisions** — one entry per decision in the PROTOCOL §10 Options format, plus status
- **Assumptions to confirm** — per PROTOCOL format
- **Unresolved disagreements** — PROTOCOL §10 Options format (A vs B, Main's recommendation)
- **Open Questions / Risks**
- **Facts, Assumptions, Recommendations, Decisions** — kept distinct
- **Approval** — Draft / Ready for Review / Approved, scope, date, explicit approval record
