# Diagrams for reviewers + Playwright E2E — Feature Plan

## What This Feature Does

**Original request (verbatim, 2026-12-16):**
> ok, them erDiagram, stateDiagram va flowchart vao diagrams.md. Va phai cho viec ve cac diagram nay duoc to chuc thanh cac file sao cho hop li va tien cho nguoi doc (nguoi review) nhat. Viec nay mo kem voi feature-workflow cua playwright cli luon di

Context from the same chat (the "playwright cli" feature it refers to): use `@playwright/test` as the `verify` for UI acceptance criteria (test-strategist → implementer) and Playwright CLI, not Playwright MCP (snapshots stay on disk, fewer tokens), for browser checks by reviewer/implementer, only for projects with a web UI. The user rejected TestSprite (cloud, unknown data handling) and the diagram-design skill (HTML/SVG, not agent-readable).

**Problem.**
(A) The workflow draws only C4 + sequence diagrams. Data model, entity lifecycles and task dependencies exist only as prose, and diagrams are spread over `plan.md`, `docs/architecture.md` and `feature-plan.md`, so a reviewer has no single place to look.
(B) The workflow has no default for browser E2E: UI acceptance criteria get no runnable `verify`, and agents have no cheap way to look at a running page.

**Actors.** Human reader/PR reviewer; Main (planning); test-strategist, implementer, reviewer, architect-reviewer.

**Behavior / acceptance criteria.**
- AC1 `diagrams.md` defines `erDiagram`, `stateDiagram-v2` and `flowchart`, each with a "when to draw" threshold, a short syntax example, and a placement.
- AC2 `diagrams.md` replaces "What to draw, where" with `## Where diagrams live`, which puts every diagram in one of three files: standing diagrams in `docs/architecture.md`; the proposed change of one feature in its `feature-plan.md` (changed entities + direct neighbours only, linking the standing diagram; the feature plan never owns the truth); the task graph in its `implementation-plan.md`. Mermaid only, so diagrams render on GitHub and diff in PRs.
- AC3 `project-init` writes the C4 diagrams, code map, data model and lifecycles to `docs/architecture.md`; `plan.md` keeps the Profile line, the roadmap and a one-line link instead of the diagrams. The Profile lookup order (plan.md → docs/architecture.md) is unchanged.
- AC4 `code-map` template has optional `## Data model` and `## Lifecycles` sections, drawn only when the threshold is met and backed by schema/code evidence. Existing maps in `plan.md` are updated where they are (no move).
- AC5 `feature-workflow`: Proposed Design shows ER/state deltas when the feature changes an entity, relationship or lifecycle; the task that changes them lists `docs/architecture.md` in `files`; `implementation-plan.md` gets a `## Task graph` flowchart when the threshold is met, updated with `depends_on` on every plan amendment; for a UI task the reviewer packet carries the app start command and URL, and the reviewer checks the acceptance (and `prototype.html` if any) in the browser with Playwright CLI.
- AC6 `architect-reviewer` checks ER/state diagrams against schema/code and the task graph against `depends_on`.
- AC7 test-strategy + test-strategist: a project has a web UI when it serves HTML to a browser (signals: a frontend framework or dev server in `package.json`, server-rendered templates, or an existing `playwright.config.*`); Main records `web UI: yes|no (<signal>)` in the feature plan's Test Strategy. For such a project, an acceptance criterion observable only in the browser maps to a `@playwright/test` E2E test run by the literal `./tests/e2e.sh` (Phase-0 task per Environment readiness); everything else stays at a lower level.
- AC8 implementer + reviewer: on a UI task they may inspect the running local app with `npx --no-install playwright cli` (headless; never `npx` a package the project does not depend on); start the app only via `./tests/e2e.sh` or the start command in the packet, with ONE timeout-bounded wait; output stays under the gitignored `.playwright-cli/` (if `git status` shows it untracked, stop and report); `npx --no-install playwright cli close` and stop any server they started before returning.
- AC9 `docs/usage.md` and `README.md` describe the new diagram placement and Playwright usage; `docs/changes/18-diagrams-and-playwright.md` reports the change and is indexed in `docs/changes/README.md`.
- AC10 `tests/planning-policy.sh` pins the new wording; the existing policy tests and `tests/docs-check.sh` still pass.

**Out of scope / non-goals.** Moving diagrams of existing projects (`plan.md` maps keep working: lookup order is unchanged); a script that generates the task graph from `depends_on`; adding Playwright to this repo's own dashboard; Playwright MCP; installing anything in this repo (incl. a `.gitignore` entry).

## Existing System Context

Verified by reading or running (2026-12-16):
- `skills/architecture-review/diagrams.md` — table "What to draw, where": C4Context+C4Container → `plan.md`; C4Component on demand; sequenceDiagram → `feature-plan.md` Proposed Design. Says "No separate `docs/architecture/` files unless the repo already has them." Code map required under every diagram.
- `skills/code-map/SKILL.md` §5 writes `docs/architecture.md` (C4 + code map + build & test); §1 updates an existing map in place.
- `skills/project-init/SKILL.md` §3 and the `## Architecture Diagrams` section of the `plan.md` template put C4 + code map in `plan.md`.
- `skills/feature-workflow/SKILL.md` step 5 (sequence diagram; update diagram + code map in `docs/architecture.md` else `plan.md`), step 7 Environment readiness (Phase-0 live-stack script), Per-task loop step 2 (reviewer packet), templates at the end.
- `agents/architect-reviewer.md:19` checks diagrams against `diagrams.md` and code.
- `bin/docs-check.sh` reads the first `Path(s)` table in `docs/architecture.md`, else `plan.md`, and the roadmap from `plan.md` → compatible with AC3. Its added-files rule exempts `docs/*`, so a missed `architecture.md` update is not caught mechanically.
- `hooks/stack-change-detect.sh` parses only `### T<n>` blocks, `status:` and `files:` lines of implementation plans; a Mermaid block does not collide (architect-reviewer).
- Tests: `tests/planning-policy.sh` (greps feature-workflow, implementer, usage, README; has `has`/`lacks` helpers), `tests/scale-stage-policy.sh` (feature-workflow, project-init, code-map, PROTOCOL, README, usage), `tests/model-policy.sh` (feature-workflow, README, rules.md), `tests/docs-check.sh` — all pass at HEAD 2fb06e0.
- New grep strings checked against HEAD: all absent except `Mermaid` in `diagrams.md` (pre-existing, kept only as a regression pin).
- Shell allowlist: `e2e.sh` and `npx` pass; the `./tests/*.sh` above run.
- Playwright CLI: `npx --no-install playwright cli --help` runs in a local project with Playwright 1.65.0 (`/home/dqdq/Desktop/portfolio`); lists `open`, `goto`, `click`, `fill`, `snapshot`, `close`; ships its own agent skill at `node_modules/playwright-core/lib/tools/skills/playwright-cli/SKILL.md`. Docs (playwright.dev/agent-cli): headless by default, snapshots as YAML under `.playwright-cli/` in the cwd.
- No `docs/architecture.md` or `plan.md` in this repo → no code map (scale small: `/code-map` not suggested).

## Domain and Boundaries
Docs-only change to the workflow's instruction files. Ownership: `diagrams.md` is the single source of drawing and placement rules; the other skills reference it and do not restate thresholds. `docs/architecture.md` owns the standing truth; feature plans hold frozen proposed deltas. No runtime code changes.

## Impact Analysis

| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Diagram rules | C4 + sequence | + ER, state, flowchart, one placement section | Low; thresholds limit how many diagrams must be kept true |
| Standing diagrams of a new project | `plan.md` | `docs/architecture.md`, `plan.md` links to it | Low; docs-check and map-first lookup already prefer it |
| Existing projects | maps in `plan.md` | unchanged, updated in place | None |
| Feature delta vs standing diagram | — | delta in feature-plan, truth in architecture.md | Missed update is silent (docs-check exempts docs/*) → `files` rule + Main's diff read |
| implementation-plan | no graph | `## Task graph` above Phase 1 when threshold met | Drift vs `depends_on` → amendment rule + architect-reviewer check |
| UI verify | none by default | `@playwright/test` via `./tests/e2e.sh` | New devDependency in future web-UI projects (see Resource budget) |
| Agent browser access | none | `npx --no-install playwright cli` on UI tasks | Stray server/browser or files → start/stop rules, gitignore, stop-and-report |
| Policy tests | 4 pass | grep strings must survive edits; new asserts | Each task's verify runs every test that greps its files |

## Proposed Design

**Where diagrams live** (goes into `diagrams.md`):

| File | Holds | Why it suits a reviewer |
|---|---|---|
| `docs/architecture.md` (one per project) | Standing truth: `C4Context`, `C4Container`, optional `C4Component`, code map, `## Data model` (`erDiagram`), `## Lifecycles` (`stateDiagram-v2`) | One file to open; GitHub renders it with a heading outline; a PR that changes architecture shows the diff here |
| `feature-plan.md` → Proposed Design | Only what this feature changes: `sequenceDiagram`, ER/state of the changed entities and their direct neighbours, with a link to the standing diagram | The reviewer sees the delta next to the reasoning, not the whole model |
| `implementation-plan.md` → `## Task graph` | `flowchart` of tasks: one `subgraph` per phase, edges = `depends_on` | Order and parallelism at a glance before reading tasks |

Thresholds (default): `erDiagram` when ≥ 3 persisted entities with relationships (feature delta: any added/changed entity or relationship); `stateDiagram-v2` when an entity has ≥ 3 states or a transition with a guard, cancel or retry; `flowchart` task graph when ≥ 2 phases or ≥ 5 tasks. All: ≤ 20 elements, same aliases as the code map, a title or heading, short examples.

**Playwright** (web-UI projects only, signal per AC7):
- Test: `@playwright/test` ≥ 1.59 as a devDependency (also provides `npx --no-install playwright cli`, so no global install, version pinned by the lockfile). The Phase-0 Environment-readiness task writes `./tests/e2e.sh` (start stack, ONE timeout-bounded wait, `npx playwright test`, `trap` stop) and gitignores `test-results/`, `playwright-report/`, `.playwright-cli/`.
- Level choice: E2E only for criteria observable only in the browser (layout, navigation, client-side state); logic stays unit/API.
- Agents: per AC8. Execute: for a UI task Main's reviewer packet adds the start command + URL and asks for a browser check of the acceptance and `prototype.html`.

## Architecture Review
Round 1, architect-reviewer (sonnet, scale small): agree-with-changes. Accepted: Profile/map lookup unchanged and `./tests/docs-check.sh` added to the phase gate; feature delta links the standing diagram and does not own the truth, and the changing task lists `docs/architecture.md` in `files`; reviewer output only under `.playwright-cli/`, stop-and-report on untracked output; reuse the implementer's ONE-timeout-wait wording for starting servers; `npx --no-install` so no unpinned download; A6 checked by running the CLI (done, Playwright 1.65.0). Noted, no change: D2 drift risk small (amendment rule + planning check, generator stays a follow-up); option C stays a valid fallback if the user rejects A3. Not taken: adding `PROTOCOL.md` to a write-set (its wording does not change).

## Data Store
None identified (docs only).

## Resource budget
Basis: `bin/machine-profile.sh` and `du`, 2026-12-16. This repo adds no runtime dependency; rows D1–D6 describe one future web-UI project that adopts the policy.

| type | estimate | budget | free − reserve | basis |
|---|---|---|---|---|
| D1 disk final | ~0.7 GiB per Chromium revision (+ project `node_modules` for `@playwright/test`: cannot estimate before npm resolve) | 1 GiB | 20.5 − 13.9 = 6.6 GiB | measured: `~/.cache/ms-playwright` = 1.4 G holding 2 Chromium revisions + headless shells; already present on this machine |
| D2 peak | ≈ D1 (no build cache) | 1 GiB | 6.6 GiB | as D1 |
| D3 allow | yes: 6.6 − 1 ≥ 0 | — | — | D3 formula |
| D4 RAM | one headless Chromium + app under test: cannot estimate | — | 29.3 GiB free | no measurement |
| D5 VRAM | n/a | — | — | headless, no GPU need |
| D6 download | 0 if the cached Chromium revision matches; else one revision (size cannot estimate) | — | — | cache present |
| D7 money | $0 (Apache-2.0, local) | — | — | no paid service |
| D8 tokens | 8 tasks, class S/low risk: p25 $20 · p50 $27 · p75 $59 (tasks only; Main $/plan not included) | — | — | `bin/task-stats.sh .`, n = 12 (opus+sonnet) |

Gate 1: every measured row fits; D4/D6 are `cannot estimate` → the user accepts the risk or sets a limit. Warn: disk free (20.5 GiB) is below the 30 GiB warn level (pre-existing).

## Test Strategy
Round 1, test-strategist: every AC maps to a check; all checks are string greps on markdown, which prove wording exists, not that a rule is right — accepted for a docs-only change (review: self + Main's diff read). Accepted changes: stronger greps per AC (paths, `stateDiagram-v2`/`erDiagram` in feature-workflow, `Task graph`/`erDiagram` in architect-reviewer instead of the pre-existing-prone `depends_on`, `playwright cli close` + `.playwright-cli/` in both agents); every task runs every policy test that greps its files (T6 + planning-policy; T7 all three); new greps checked absent at HEAD (done); T8 replaces the manual removal check with `lacks` on the old heading plus listing each pinned literal in `evidence`; Phase gate adds `./tests/docs-check.sh`. web UI for this repo's change: no (docs only).

| AC | Check | Task |
|---|---|---|
| AC1–AC2 | greps in diagrams.md: `## Where diagrams live`, `erDiagram`, `stateDiagram-v2`, `flowchart`, `## Task graph`, `## Data model`, `## Lifecycles`, the three file names; `lacks '## What to draw, where'` (T8) | T1, T8 |
| AC3 | greps `docs/architecture.md`, `erDiagram` in project-init; scale-stage-policy still passes | T2, T8 |
| AC4 | greps `## Data model`, `## Lifecycles` in code-map | T3, T8 |
| AC5 | greps `## Task graph`, `stateDiagram-v2`, `@playwright/test`, `./tests/e2e.sh`, `.playwright-cli/`, `playwright cli` in feature-workflow; three policy tests | T4, T8 |
| AC6 | greps `Task graph`, `erDiagram` in architect-reviewer | T6, T8 |
| AC7 | greps `@playwright/test`, `./tests/e2e.sh`, `web UI` in test-strategy and test-strategist | T5, T8 |
| AC8 | greps `npx --no-install playwright cli`, `playwright cli close`, `.playwright-cli/` in implementer and reviewer | T6, T8 |
| AC9 | greps `erDiagram`, `npx --no-install playwright cli` in usage; three policy tests | T7 |
| AC10 | `./tests/planning-policy.sh` + phase gate (four tests) | T8 |

## Key Design Decisions

**D1 — Where diagrams live**

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Three homes by lifetime (architecture.md / feature-plan.md / implementation-plan.md) | All standing diagrams in one project file; per-feature deltas in the plan; task graph in the implementation plan | One file for the whole system; deltas sit next to their reasoning; PR diff shows architecture changes; matches existing lookup + docs-check | `plan.md` no longer self-contained for new projects; new projects differ from existing `plan.md`-map projects until their next `/code-map` | 8 small doc tasks | Low |
| B. One file per diagram (`docs/diagrams/<name>.md`) | Every diagram its own file | Small files | Reviewer jumps between many files; agents need more reads; `diagrams.md` forbids it | Same + more links | Drift between files |
| C. Everything in `plan.md` for new projects | Add ER/state sections to `plan.md`; code-map projects keep `docs/architecture.md` | No change of default home for project-init | `plan.md` grows (roadmap + Profile + all diagrams); two homes stay by project origin | Least (T2 smaller) | Low |
| D. Split: C4 + map stay in `plan.md`, ER/state in `docs/architecture.md` | New types get the new file | Smallest change to project-init | Standing diagrams of one project in two files — exactly what a reviewer should not need | Small | Confusing split |

- **Recommendation:** A.
- **Beats the runner-up (C) because:** a reviewer opens one file for every standing diagram, whether the project came from project-init or code-map; C keeps two homes by origin and grows `plan.md` (fact: code-map already writes `docs/architecture.md`; docs-check and map-first lookup read it first).
- **Would flip if:** you want `plan.md` to stay self-contained for new projects (→ C), or a project's architecture doc outgrows one page (→ split that project per container, B).

**D2 — Task graph: hand-written vs generated**

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Main writes the Mermaid flowchart | Written with the task list; updated on each amendment | No new code or allowlist entry | Can drift from `depends_on` | Rule + review check | Drift (checked by architect-reviewer at planning only) |
| B. Script generates it from `depends_on` | `bin/plan-graph.sh` prints the block | Never drifts | New script + test + `lean-ctx allow`; more scope than asked | ~2 extra tasks | Low |

- **Recommendation:** A.
- **Beats the runner-up because:** `depends_on` changes only at planning or via an amendment, both written by Main; B adds code the request did not ask for.
- **Would flip if:** a drifted graph is found in review — then B as a follow-up.

**D3 — Agent browser access**

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. `npx --no-install playwright cli` from the project's `@playwright/test` ≥ 1.59 | One dependency serves tests and agent checks | No global install; pinned by the lockfile; `--no-install` refuses unpinned downloads; snapshots on disk | Needs ≥ 1.59 | None extra | Low |
| B. Global `@playwright/cli@latest` | `npm i -g` | Works without project deps | Unpinned `@latest`, global state | Small | Supply chain |
| C. Playwright MCP | MCP server | Structured tools | Page snapshots and tool schemas in context (you chose CLI for tokens) | Small | Context cost |

- **Recommendation:** A.
- **Beats the runner-up because:** the project needs `@playwright/test` for `verify` anyway, so the CLI comes pinned for free (fact: ran `npx --no-install playwright cli --help` with 1.65.0).
- **Would flip if:** a UI project cannot use Node tooling — then B for that project.

## Prototype
Prototype: skipped (no user-visible UI; docs-only change).

## Assumptions to confirm
- A1: Profile inferred `criticality=D stage=mvp team=1` (no plan.md/architecture.md; git authors in 90 days: 1; no deploy/release evidence) · basis: PROTOCOL §2a inference · if wrong, review strictness changes · impact large.
- A2: New dependency (policy level): future web-UI projects add `@playwright/test` ≥ 1.59 + one Chromium download (~0.7 GiB) · basis: AC7/D3 · if wrong (you want no new deps), drop AC7/AC8 · impact large.
- A3: Work beyond the literal request: new projects' C4 + code map move from `plan.md` to `docs/architecture.md` (AC3, D1-A) · basis: "tổ chức thành các file ... tiện cho người review" · if wrong, D1-C: T2 only adds ER/state to `plan.md` · impact large.
- A4: The web-UI signals in AC7 are enough for Main to decide; Main records the decision and its signal · basis: no single repo marker exists · if wrong, E2E is planned for a non-UI project or missed; you correct it at that plan's gate · impact small.
- A5: No learning task (`owner: human`) proposed · basis: lesson `plan-human-task-declined` · if wrong, pick one task at approval · impact small.

## Unresolved disagreements
None. Round 2 not needed: no `disagree`, no blocker, no conflict between reviewers.

## Open Questions / Risks
- Task-graph drift (D2).
- A missed `docs/architecture.md` update after a feature changes an entity is not caught by `docs-check.sh` (docs/* exempt) → relies on the `files` rule and Main's diff read.
- Agents leaving a dev server running → AC8 stop rule; reviewer already forbids background work.

## Facts, Assumptions, Recommendations, Decisions
- Facts: Existing System Context section.
- Assumptions: A1–A5.
- Recommendations: D1-A, D2-A, D3-A.
- Decisions: you chose Playwright CLI over MCP and over TestSprite, and Mermaid over diagram-design (chat, 2026-12-16).

## Approval
Approved — 2026-12-16 by the user ("duyet, va nho cap nhat lai cac docs can thiet cho dot thay doi nay luon"). Scope: AC1–AC10 with D1-A, D2-A, D3-A; A1, A2, A3 accepted; D4/D6 `cannot estimate` accepted. Added at approval: T7 also writes the change report `docs/changes/18-diagrams-and-playwright.md` + its index row (repo convention).
