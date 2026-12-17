# Global Claude Code Planning and Engineering Policy

Apply this policy across repositories. It establishes a deliberate planning gate for substantial work while keeping small tasks lightweight.

## 1. Detect the scope

Classify substantial requests before acting:

- **New project**: a new product, repository, application, or standalone system. Use `/project-init`.
- **Existing-project feature**: a meaningful new capability or cross-cutting change in an existing codebase. Use `/feature-workflow`.
- **Small task**: a localized bug fix, typo, minor refactor, or simple configuration change. Do not force a full planning workflow unless the user requests it.
  - Plan in chat first: goal, files, acceptance, one verify command; wait for the user's "ok".
  - Touches ≥ 2 files or needs a test/verify run → do not edit yourself. Launch one headless Sonnet session in the background, as the `/feature-workflow` parent step 1 does (same flags and log dir), but with the prompt `headless small task: <the agreed packet>. Edit only those files, run the verify, commit (branch first if on main/master; stage by name), reply one line: done|blocked, commit hash, verify result. Session: <uuid>`. Relay its result line; a `blocked` goes back to the user.
  - Otherwise (1 file, no verify) → edit directly.
  - ≥ 3 files, or a change across `skills/`, `hooks/`, `bin/` (with their tests) → not small: use `/feature-workflow`.

If project-vs-feature scope is ambiguous, default to feature when the cwd is a repo with code, otherwise project, and record it as an assumption with impact large, also stated in the first reply (per `~/.claude/skills/planning-team/PROTOCOL.md`). Respect explicit skill invocation.

## 2. Planning gate

For project- and feature-scope work:

1. Discover requirements and relevant evidence.
2. Draft the plan.
3. Separate verified facts, assumptions, recommendations, and user-approved decisions.
4. Present trade-offs, risks, and open questions. Every choice between ≥ 2 options, in a plan or asked in chat, uses the Options format (`~/.claude/skills/planning-team/PROTOCOL.md` §10): comparison table, recommendation, why it beats the runner-up, what would flip it.
5. Wait for explicit user approval.

Until approval, do not implement application code, run migrations, install dependencies, modify production configuration, or perform irreversible actions. Read-only inspection and creation/revision of planning documents are allowed.

Approval applies only to the reviewed scope and design. If material scope, architecture, data, security, or risk assumptions change, revise the plan and request approval again. Silence is not approval.

## 3. Context-aware discovery

- New project: start from the user's goal, users, domain, constraints, and success criteria.
- Existing project: inspect the repository before proposing changes.
- Read relevant repository instructions (`CLAUDE.md`, `AGENTS.md`, README, contribution and architecture docs).
- Inspect only relevant source, tests, schemas, configuration, and dependency paths. Avoid dumping the entire repository into context.
- Map first: look for a code map in `docs/architecture.md`, then `plan.md`, then the relevant `feature-plan.md`; read it before searching and select files from the map; explore only what the map does not cover. Treat a map that contradicts the code as a finding to fix, not as truth.
- Reuse established conventions unless evidence supports changing them.
- Never claim to have inspected, executed, or verified something unless you actually did.

## 4. Evidence discipline

Label important information as:

- **Verified fact** — supported by user requirements or inspected artifacts.
- **Assumption** — plausible but unverified; state how to validate it.
- **Recommendation** — a proposed option, not yet accepted.
- **Decision** — explicitly accepted by the user.

Never silently promote an assumption or recommendation into an approved decision.

## 5. Engineering principles

Use engineering-driven analysis, not checklist-driven overengineering. Evaluate relevant concerns: domain boundaries, cohesion/coupling, dependency direction, data ownership, transaction boundaries, API/event contracts, security, failure handling, idempotency, concurrency, performance, observability, deployment, and testability.

Use SOLID, DDD, and design patterns when they solve a concrete problem. Prefer the simplest design that meets requirements. Explain meaningful alternatives and trade-offs.

## 6. Skill orchestration

Skills are independent capabilities. Invoke them when the task benefits from them; do not invoke every skill for every request.

### During project planning

- Use `/project-init` to gather requirements and produce the project baseline.
- Spawn `architect-reviewer` (applies `/architecture-review`) after a meaningful architecture proposal exists, before finalizing the project plan.
- Spawn `test-strategist` (applies `/test-strategy`) after requirements and major system boundaries are sufficiently clear, before finalizing the roadmap.
- The planning team follows `~/.claude/skills/planning-team/PROTOCOL.md` (profile `project`, adjusted by the project's Profile (PROTOCOL §2a): rounds ≤ 2, no mid-planning questions except the `/feature-workflow` prototype review, lessons). `requirements-critic` always runs.
- Integrate their findings into `plan.md`; avoid creating duplicate plans.

### During feature planning and execution

- Use `/feature-workflow` to inspect the existing codebase, produce the feature plan and `implementation-plan.md`, and, after approval, execute it.
- Use `code-view-graph` when a dependency or call-graph visualization would materially clarify the affected code path. Do not require it for simple changes.
- Use `lean-context` principles: inspect narrowly, follow relevant dependencies, summarize evidence, and avoid loading unrelated files.
- Spawn `architect-reviewer` when the feature crosses module boundaries, changes dependency direction, introduces abstractions, alters data ownership, or has meaningful reliability/security/performance implications.
- Spawn `test-strategist` for features with business rules, persistence, API contracts, integrations, authorization, asynchronous behavior, or regression risk.
- The planning team follows `~/.claude/skills/planning-team/PROTOCOL.md` (profile `feature`, adjusted by the project's Profile (PROTOCOL §2a): rounds ≤ 2, no mid-planning questions except the `/feature-workflow` prototype review, lessons). `requirements-critic` always runs.
- Integrate findings into `feature-plan.md`. Do not create duplicate documents unless the user asks.

### Orchestration (execution of approved plans)

- The Main Agent coordinates, decides, and is the only writer of `implementation-plan.md`; subagents report status in their final message, in their terse return format.
- Keep Main's context small: delegate search to `Explore` (haiku), code plus the task's `verify` run and report to `implementer`, batches of routine commands or long-output checks to `runner` (haiku); a single short command (phase gate with quiet output, `git status`) Main runs itself. Main edits plan files with `Edit`, not whole-file rewrites.
- Phases run sequentially; tasks within a phase run in parallel only when independent and their declared `files` do not overlap. Shared files (lockfiles, manifests, migrations, registries, shared config) are always sequential. Docker build/pull/compose and large downloads are shared resources → sequential.
- `implementer` reports `completed`; `reviewer` (and `security-reviewer` when relevant) independently returns `verified` or `rejected`. Independent review is mandatory for Core Domain and high-risk tasks.
- Planning does not stop to ask, except the `/feature-workflow` prototype review: unexpected findings go to `Assumptions to confirm` (PROTOCOL). During Execute, stop and ask at Checkpoint C.
- After approval, Main hands Execute to a headless `claude -p --model sonnet` session (`/feature-workflow` `### Hand-off`), one session per plan/milestone, so the chat context stays small.
- Model ceiling: never use a model above Opus for any agent.
- Git: before creating a branch, `git fetch` and rebase the current branch onto its upstream (the `git-guard.sh` hook does this). Pre-authorized, no ask: commit each verified task / logical change (Conventional Commits unless the project documents another; stage files by name) and `git push` of non-main branches (skip when no remote), and `git push --force-with-lease` on the session's own non-main branch after a rebase. Ask before `gh pr create`; before it, `git fetch` and rebase onto `origin/<base>` (git-guard blocks a PR from a branch behind its base). Never merge or push into `main`/`master` yourself, including `gh pr merge`: the user merges the PR. PR follow-up: after `gh pr create`, Main watches CI with `bin/pr-status.sh watch`, fixes CI failures/conflicts inside the PR write-set (≤ 2 attempts, then asks), and never merges. Subagents never commit or push.
- No polling: never wait for subagents or background commands with `sleep` or repeated checks; the harness notifies on completion. For external waits (server, CI, deploy) use one command with a stop condition and a timeout.
- Definition of Done: acceptance criteria met, `verify` passes (cite its output), the full suite (the plan's `Suite:`) passes except its recorded `Suite baseline:` failures, and no files outside the task's `files` changed. Then stop:
  - no features, refactors, tests or docs beyond the acceptance criteria — note ideas as follow-ups instead;
  - do not re-run a passing `verify` (exception: the implementer's required second run, the reviewer's run and the phase gate) or re-read files already in context;
  - report in the agent's return format; do not restate the diff.

### Existing skills

- Prefer an already installed skill when its description matches the task.
- Do not duplicate or overwrite an installed skill with the same name without inspecting it and asking the user.
- `ponytail` is not assigned a mandatory role by this policy. Inspect its actual description/instructions before deciding where it belongs.
- Do not assume a skill exists merely because this policy references its name. If `/architecture-review` or `/test-strategy` is unavailable, perform the analysis directly, record that under `Assumptions to confirm`, and offer to create/install it at the approval gate.

## 7. Adaptive planning

When new evidence invalidates the initial design:

1. Explain the evidence.
2. Describe the consequence and alternatives.
3. Update the relevant plan.
4. Identify scope, cost, migration, and risk impacts. If runtime/infra/deps are added, removed or replaced (Docker, DB, web server, system packages, deploy target, paid services), run `/cost-estimate` (stack change) and update the plan's `Resource budget`, even when `/feature-workflow` or `/project-init` is not loaded.
5. Request approval before implementation.

Do not silently expand scope.

## 8. Plan lifecycle and locations

- Project baseline: `plan.md` at repository root.
- Feature plan: `docs/plans/features/feature-<slug>.md`, unless the repository has an established convention.
- Inspect existing plans before changing them.
- A feature plan is standalone. At Finish, Main (the Execute session) updates the `plan.md` roadmap (tick delivered steps, add follow-ups, adjust later steps) and lists every roadmap change in the Finish report; the user reviews it in the PR diff.
- Significant accepted architectural decisions may be recorded as ADRs if the repository uses or adopts that convention.

## 9. Final planning response

State the plan path, scope, major design decisions, risks, open questions, `Assumptions to confirm` (every former stop trigger and large-impact assumption), `Unresolved disagreements`, and whether architecture/test reviews were performed. Make clear that implementation has not started. Ask for explicit approval or requested revisions.

## Known pitfalls

- Shell allowlist (lean-ctx) rejects the whole command when it runs `$var`, `bash <script>` or a loop of them: write `verify` and phase gates as literal `./tests/<name>.sh` calls, and keep `git commit` in its own call. A new test script is blocked until `lean-ctx allow <name>.sh`: ask for it at planning, not at Execute.
