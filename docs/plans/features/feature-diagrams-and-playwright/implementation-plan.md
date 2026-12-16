# Diagrams for reviewers + Playwright E2E — Implementation Plan
Plan: ./feature-plan.md · Status: Approved
Profile: D/mvp/team=1 (inferred)

Contracts: feature-plan.md AC1–AC10, Proposed Design ("Where diagrams live" table, thresholds, Playwright bullets), D1–D3. Paste the needed parts into each task packet.

Exact shared strings (T1–T6 write them, T8 pins them with `has`; checked absent at HEAD except `Mermaid`):
- `skills/architecture-review/diagrams.md`: `## Where diagrams live`; `erDiagram`; `stateDiagram-v2`; `flowchart`; `## Task graph` (a heading name the rule prescribes for implementation plans, written in backticks, not a real section of diagrams.md); `## Data model`; `## Lifecycles`; `docs/architecture.md`; `feature-plan.md`; `implementation-plan.md`; `Mermaid`. Removed: `## What to draw, where`.
- `skills/project-init/SKILL.md`: `docs/architecture.md`; `erDiagram`.
- `skills/code-map/SKILL.md`: `## Data model`; `## Lifecycles`.
- `skills/feature-workflow/SKILL.md`: `## Task graph`; `stateDiagram-v2`; `@playwright/test`; `./tests/e2e.sh`; `.playwright-cli/`; `npx --no-install playwright cli`.
- `skills/test-strategy/SKILL.md`: `@playwright/test`; `./tests/e2e.sh`; `web UI`.
- `agents/test-strategist.md`: `@playwright/test`; `./tests/e2e.sh`.
- `agents/implementer.md`, `agents/reviewer.md`: `npx --no-install playwright cli`; `playwright cli close`; `.playwright-cli/`.
- `agents/architect-reviewer.md`: `Task graph`; `erDiagram`.
- `docs/usage.md` (T7, not pinned by T8): `erDiagram`; `npx --no-install playwright cli`.

Regression constraint: keep every string asserted by `tests/planning-policy.sh`, `tests/scale-stage-policy.sh`, `tests/model-policy.sh` in the files they read (feature-workflow, project-init, code-map, implementer, usage, README, rules).

## Task graph
```mermaid
flowchart LR
  subgraph P1[Phase 1]
    T1[T1 diagrams.md]
    T2[T2 project-init]
    T3[T3 code-map]
    T4[T4 feature-workflow]
    T5[T5 test-strategy]
    T6[T6 agents]
  end
  subgraph P2[Phase 2]
    T7[T7 usage + README]
    T8[T8 policy test]
  end
  T1 & T4 & T5 & T6 --> T7
  T1 & T2 & T3 & T4 & T5 & T6 --> T8
```

## Phase 1

### T1 — diagrams.md: three new diagram types and one placement section
- owner: implementer · status: verified (task verify pass + Main diff read, a1)
- depends_on: []
- files: [skills/architecture-review/diagrams.md]
- risk: low → review: self
- model: sonnet
- acceptance: replaces the "What to draw, where" section with `## Where diagrams live`: the 3-file table from Proposed Design (standing → `docs/architecture.md` with sections `## Data model` and `## Lifecycles`; delta → `feature-plan.md` Proposed Design, changed entities + direct neighbours only, linking the standing diagram, never the truth; task graph → `implementation-plan.md` under `## Task graph`); one row per diagram type with its threshold (C4 rows unchanged; `erDiagram` ≥ 3 persisted entities with relationships, feature delta on any added/changed entity or relationship; `stateDiagram-v2` ≥ 3 states or a guarded/cancel/retry transition; `flowchart` task graph ≥ 2 phases or ≥ 5 tasks, one `subgraph` per phase, edges = `depends_on`, updated on every amendment); existing `plan.md` maps stay and are updated in place; a short syntax example per new type using code-map aliases; the "No separate `docs/architecture/` files" line stays; the code-map and "Keeping it true" sections stay.
- verify: `grep -qF '## Where diagrams live' skills/architecture-review/diagrams.md && grep -qF 'stateDiagram-v2' skills/architecture-review/diagrams.md && grep -qF 'erDiagram' skills/architecture-review/diagrams.md && grep -qF '## Task graph' skills/architecture-review/diagrams.md && grep -qF '## Lifecycles' skills/architecture-review/diagrams.md && grep -qF 'implementation-plan.md' skills/architecture-review/diagrams.md`
- attempts: 0/3
- findings: —
- evidence: —

### T2 — project-init: standing diagrams go to docs/architecture.md
- owner: implementer · status: verified (task verify pass + Main diff read, a1)
- depends_on: []
- files: [skills/project-init/SKILL.md]
- risk: low → review: self
- model: sonnet
- acceptance: §3 draws C4 + code map (+ `erDiagram` / `stateDiagram-v2` when the `diagrams.md` thresholds are met) into `docs/architecture.md`, using the code-map skill's layout; the `plan.md` template's `## Architecture Diagrams` section becomes a one-line link to `docs/architecture.md`; the Profile line and roadmap stay in `plan.md`; strings asserted by `tests/scale-stage-policy.sh` (`Profile: criticality=`, `PROTOCOL §2a`) remain.
- verify: `./tests/scale-stage-policy.sh && grep -qF 'docs/architecture.md' skills/project-init/SKILL.md && grep -qF 'erDiagram' skills/project-init/SKILL.md`
- attempts: 0/3
- findings: —
- evidence: —

### T3 — code-map: optional data model and lifecycles
- owner: implementer · status: verified (task verify pass + Main diff read, a1)
- depends_on: []
- files: [skills/code-map/SKILL.md]
- risk: low → review: self
- model: sonnet
- acceptance: §3 also asks Explore for schema/migration/model files and status enums; §5 template adds optional `## Data model` (`erDiagram`) and `## Lifecycles` (`stateDiagram-v2`) after `## Code map`, drawn only when the thresholds in `diagrams.md` are met, every element backed by a cited file or marked Assumption; existing maps (also in `plan.md`) are still updated in place, no move; `Profile: criticality=` remains.
- verify: `./tests/scale-stage-policy.sh && grep -qF '## Data model' skills/code-map/SKILL.md && grep -qF '## Lifecycles' skills/code-map/SKILL.md`
- attempts: 0/3
- findings: —
- evidence: —

### T4 — feature-workflow: deltas, task graph, Playwright E2E + reviewer browser check
- owner: implementer · status: verified (task verify pass + Main diff read, a1)
- depends_on: []
- files: [skills/feature-workflow/SKILL.md]
- risk: low → review: self
- model: sonnet
- acceptance: step 5: draw ER (`erDiagram`) / state (`stateDiagram-v2`) deltas in Proposed Design when the feature adds/changes an entity, relationship or lifecycle, and the task that changes them lists `docs/architecture.md` in `files`; step 7: write `## Task graph` (rules in `diagrams.md`) above Phase 1 when ≥ 2 phases or ≥ 5 tasks; Checkpoint C Amendment updates it together with `depends_on`; Environment readiness: record `web UI: yes|no (<signal>)` in Test Strategy; for a web-UI project, browser-only criteria use `@playwright/test` (≥ 1.59, devDependency) run by `./tests/e2e.sh`, and the Phase-0 task gitignores `test-results/`, `playwright-report/`, `.playwright-cli/`; Per-task loop step 2: for a UI task the reviewer packet adds the app start command + URL and asks for a browser check of the acceptance (and `prototype.html` if any) with `npx --no-install playwright cli`; the `implementation-plan.md` template shows an optional `## Task graph` block; the feature-plan structure's Proposed Design line names the ER/state delta; all strings asserted by the three policy tests remain (incl. `| Stage | Always | On trigger | Never |` exactly once, `PROTOCOL §2a` ≥ 4 times, the Profile template line right after `Steps:`).
- verify: `./tests/planning-policy.sh && ./tests/scale-stage-policy.sh && ./tests/model-policy.sh && grep -qF '## Task graph' skills/feature-workflow/SKILL.md && grep -qF 'stateDiagram-v2' skills/feature-workflow/SKILL.md && grep -qF '@playwright/test' skills/feature-workflow/SKILL.md && grep -qF './tests/e2e.sh' skills/feature-workflow/SKILL.md && grep -qF '.playwright-cli/' skills/feature-workflow/SKILL.md && grep -qF 'npx --no-install playwright cli' skills/feature-workflow/SKILL.md`
- attempts: 0/3
- findings: —
- evidence: —

### T5 — test-strategy + test-strategist: browser E2E level
- owner: implementer · status: verified (task verify pass + Main diff read, a1)
- depends_on: []
- files: [skills/test-strategy/SKILL.md, agents/test-strategist.md]
- risk: low → review: self
- model: sonnet
- acceptance: test-strategy §2 adds a "Browser E2E (web UI projects)" level: the web-UI signals from AC7 (frontend framework or dev server in `package.json`, server-rendered templates, existing `playwright.config.*`); `@playwright/test` ≥ 1.59, only for criteria observable only in the browser, run by the literal `./tests/e2e.sh`, stable selectors (role/label/test id), deterministic data; logic stays at unit/API level; test-strategist Rules gain one line pointing to it and suggesting the Phase-0 `./tests/e2e.sh` task when the project has none.
- verify: `grep -qF '@playwright/test' skills/test-strategy/SKILL.md && grep -qF './tests/e2e.sh' skills/test-strategy/SKILL.md && grep -qF 'web UI' skills/test-strategy/SKILL.md && grep -qF '@playwright/test' agents/test-strategist.md && grep -qF './tests/e2e.sh' agents/test-strategist.md`
- attempts: 0/3
- findings: —
- evidence: —

### T6 — agents: Playwright CLI on UI tasks, diagram checks
- owner: implementer · status: verified (task verify pass + Main diff read, a1)
- depends_on: []
- files: [agents/implementer.md, agents/reviewer.md, agents/architect-reviewer.md]
- risk: low → review: self
- model: sonnet
- acceptance: implementer and reviewer each gain one rule: on a UI task they may inspect the running local app with `npx --no-install playwright cli` (headless; `open`, `goto`, `snapshot`, `click`, `fill`, `screenshot`; never `npx` a package the project does not depend on); start the app only via `./tests/e2e.sh` or the start command in the packet, with ONE timeout-bounded wait (reuse the implementer's existing wording); read snapshot files by path instead of printing them, view screenshots with Read; output stays under the gitignored `.playwright-cli/` — if `git status` shows it untracked, stop and report; run `npx --no-install playwright cli close` (the string `playwright cli close` must appear) and stop any server they started before returning; reviewer still never modifies the working tree otherwise. architect-reviewer line 19 also checks `erDiagram`/`stateDiagram-v2` against schema/code and the `Task graph` against `depends_on`. Strings asserted by `tests/planning-policy.sh` (implementer: `grep -n`, `offset`, `150 lines`) and `tests/model-policy.sh` remain.
- verify: `./tests/planning-policy.sh && ./tests/model-policy.sh && grep -qF 'npx --no-install playwright cli' agents/implementer.md && grep -qF 'playwright cli close' agents/implementer.md && grep -qF '.playwright-cli/' agents/implementer.md && grep -qF 'npx --no-install playwright cli' agents/reviewer.md && grep -qF 'playwright cli close' agents/reviewer.md && grep -qF '.playwright-cli/' agents/reviewer.md && grep -qF 'Task graph' agents/architect-reviewer.md && grep -qF 'erDiagram' agents/architect-reviewer.md`
- attempts: 0/3
- findings: —
- evidence: —

## Phase 2

### T7 — docs: usage + README
- owner: implementer · status: verified (task verify pass + Main diff read, a1)
- depends_on: [T1, T4, T5, T6]
- files: [docs/usage.md, README.md, docs/changes/18-diagrams-and-playwright.md, docs/changes/README.md]
- risk: low → review: self
- model: sonnet
- acceptance: new change report `docs/changes/18-diagrams-and-playwright.md` (Vietnamese, ≤ ~45 lines, template `## Vấn đề` · `## Nguyên nhân` · `## Cách sửa` (table Thay đổi | File) · `## Bằng chứng / kiểm tra` · `## Chưa làm / rủi ro`, sources: feature-plan problem, D1–D3, out-of-scope list) and its index row `| 18 | 2026-12-16 | [Sơ đồ cho người review, Playwright E2E](18-diagrams-and-playwright.md) | xem git log |` in `docs/changes/README.md`; `README.md` `code-map/` line also names data model/lifecycles; `docs/usage.md` "## Diagram và code map" (Vietnamese, matching the file) lists the three homes and the five diagram types (C4, sequence, `erDiagram`, state, task graph) with one line each and links `skills/architecture-review/diagrams.md` for thresholds (no copied thresholds); line 31/155 wording that says project-init writes C4 into `plan.md` is updated to `docs/architecture.md`; a short Playwright subsection explains `./tests/e2e.sh`, `npx --no-install playwright cli`, the gitignored output dirs and that it applies only to web-UI projects; `README.md` line for `diagrams.md` names C4/sequence/ER/state/task graph; all strings asserted by the three policy tests remain.
- verify: `./tests/planning-policy.sh && ./tests/scale-stage-policy.sh && ./tests/model-policy.sh && grep -qF 'npx --no-install playwright cli' docs/usage.md && grep -qF 'erDiagram' docs/usage.md && grep -qF '## Cách sửa' docs/changes/18-diagrams-and-playwright.md && grep -qF '18-diagrams-and-playwright.md' docs/changes/README.md`
- attempts: 0/3
- findings: —
- evidence: —

### T8 — policy test pins the new wording
- owner: implementer · status: verified (`./tests/planning-policy.sh` pass, pins all "Exact shared strings" except docs/usage.md + lacks old heading; a1)
- depends_on: [T1, T2, T3, T4, T5, T6]
- files: [tests/planning-policy.sh]
- risk: low → review: self
- model: sonnet
- acceptance: appends one `has <file> '<string>'` line per literal in "Exact shared strings" above (docs/usage.md excluded) and `lacks skills/architecture-review/diagrams.md '## What to draw, where'`, using the script's existing `has`/`lacks` helpers; updates the header comment and the final OK message to name diagrams + Playwright; the script passes on the finished files; `evidence` lists the pinned file:string pairs.
- verify: `./tests/planning-policy.sh`
- attempts: 0/3
- findings: —
- evidence: —

## Phase gate log
- Phase 1: `./tests/planning-policy.sh && ./tests/scale-stage-policy.sh && ./tests/model-policy.sh && ./tests/docs-check.sh` → pass (4/4)
- Phase 2: same → pass (4/4)
