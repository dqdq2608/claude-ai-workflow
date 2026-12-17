---
name: project-init
description: Plan a new software project from product intent through requirements, domain boundaries, architecture, data model, risks, testing strategy, and an approved implementation roadmap. Use for a new repository, product, application, or standalone system.
---

# Project Initialization

## Purpose

Create a decision-ready `plan.md` for a new project. This is a planning workflow, not implementation authorization.

## Workflow

Do not ask the user during planning; derive everything from the prompt. Follow `~/.claude/skills/planning-team/PROTOCOL.md` (profile `project`). Record unknowns as assumptions with a labeled default.

### 1. Project intent and constraints

Establish:
- Project name (working name is fine).
- Problem, target users, stakeholders, and main use cases.
- Desired outcomes and measurable success criteria.
- In-scope, out-of-scope, and likely future scope.
- Constraints: deadline, budget, team capability, hosting, compliance, integrations, and operational limits.
- Preferred stack versus hard technical constraints.
- Machine limits: run `~/claude-ai-workflow/bin/machine-profile.sh` (disk, RAM, GPU) and size the stack to it.

The user's prompt should state the goal, users and constraints (stack, deadline, budget). A one-line prompt produces a long `Assumptions to confirm` list.

Profile (`PROTOCOL §2a`): derive criticality (C/D/E/L) from the prompt's users, stakes and constraints, and stage from its intent. `C` and `explore` only from the user's own words; team from git if a repo exists, else 1. Write `Profile: criticality=… stage=…` directly under the plan.md title, plus an `A<n>` assumption in `Assumptions to confirm`.

### 2. Domain boundaries

Identify:
- Core business capabilities and subdomains.
- Bounded contexts where useful.
- Actors, external systems, workflows, and business rules.
- Candidate entities, value objects, aggregates, and relationships.
- Data ownership and consistency needs.

Do not force DDD terminology onto a simple domain.

### 3. Architecture proposal

Propose a high-level architecture appropriate to the scale. Evaluate relevant deployment topology, module boundaries, dependency direction, APIs/events, authentication/authorization, asynchronous work, failure handling, idempotency, observability, and operations.

Draw it in `docs/architecture.md`, in the `/code-map` skill's layout: Mermaid `C4Context` + `C4Container` with a code map (planned paths), plus an `erDiagram` under `## Data model` and `stateDiagram-v2` diagrams under `## Lifecycles` when the thresholds in `~/.claude/skills/architecture-review/diagrams.md` are met. Follow that file for the diagrams. This map is what every later agent reads first to select context.

Explain meaningful alternatives in the PROTOCOL §10 Options format (`~/.claude/skills/planning-team/PROTOCOL.md`). Avoid speculative microservices or abstractions without a concrete reason.

Before §4, Main invokes `/cost-estimate` (mode: project estimate) itself and writes the `Resource budget` section, so `architect-reviewer` checks real numbers.

### 4. Architecture review

When a meaningful architecture proposal exists, run this as Round 1 of PROTOCOL profile `project`, in parallel with `test-strategist` (§7) and `requirements-critic` (spawn with `model: opus`). Spawn the `architect-reviewer` subagent (it applies the `architecture-review` skill independently). Ask it to challenge:
- Boundary and responsibility allocation.
- Coupling, cohesion, dependency direction.
- Data ownership and consistency.
- Security and trust boundaries.
- Failure modes, scaling assumptions, and operational complexity.
- Simpler alternatives and likely overengineering.

The planning team follows `PROTOCOL §2a`; an unapproved draft Profile applies only stricter cells.

Integrate findings into the plan. Record unresolved disagreements under `Unresolved disagreements`; do not treat reviewer output as automatically correct.

If the subagent is unavailable, invoke `/architecture-review` directly, or perform a clearly labeled lightweight review.

A `disagree`, a blocker or a conflict goes to PROTOCOL Round 2; anything still open goes to `Unresolved disagreements`; anything the user did not ask for (extra service, datastore, external dependency) goes to `Assumptions to confirm`.

### 5. Data store and conceptual model

For each datastore, define purpose, data ownership, core entities/collections, relationships, access patterns, consistency/transaction needs, retention, backup, and migration concerns. Keep schema detail proportional to certainty.

### 6. Modules and responsibilities

For each module, state responsibility, inputs/outputs, dependencies, data ownership, failure cases, and public contract. Prefer cohesive modules with explicit dependencies.

### 7. Test strategy

Once core requirements and boundaries are clear, run this as Round 1 of PROTOCOL profile `project`, in parallel with `architect-reviewer` and `requirements-critic` (spawned with `model: opus`). Spawn the `test-strategist` subagent (or invoke `/test-strategy` directly if unavailable). Ask it to propose:
- Test levels and what each level proves.
- Critical business scenarios and acceptance tests.
- Unit/integration/feature/API test boundaries.
- Test data, fixtures, fakes, and external dependency strategy.
- Negative, boundary, authorization, failure, and regression cases.
- CI quality gates proportionate to project risk.

The planning team follows `PROTOCOL §2a`; an unapproved draft Profile applies only stricter cells.

Integrate the strategy into `plan.md`. Avoid treating coverage percentage as proof of correctness.

### 8. Risks and roadmap

Record material product, technical, security, dependency, data, performance, cost, and operational risks with mitigation and validation methods.

Create incremental build steps using:

`[ ] Step N — <deliverable> --problem "<problem/outcome>" --type "<category>"`

For each step include dependencies and verifiable completion criteria. Use categories such as `discovery`, `domain`, `database`, `backend`, `api`, `frontend`, `infrastructure`, `security`, `testing`, and `documentation`.

Order work to reduce uncertainty early. Include a thin end-to-end path where appropriate.

## Required `plan.md` structure

# <Project Name> — Project Plan
Profile: criticality=<C|D|E|L> stage=<explore|mvp|production|maintenance>

## What This Is
Problem, users, outcomes, success criteria, scope, and non-goals.

## Stack
Table: Layer/Concern | Choice | Rationale | Status (confirmed/proposed/open).

## Data Store
Datastore purpose, ownership, conceptual model, relationships, consistency, and unresolved schema questions.

## Domain Boundaries
Capabilities, bounded contexts where relevant, actors, workflows, and business rules.

## Architecture Diagrams
See [docs/architecture.md](docs/architecture.md): diagrams and code map.
Update `docs/architecture.md` when a milestone adds, removes or renames a container or relationship.

## Modules
Table: Module | Responsibility | Inputs/Outputs | Dependencies | Data Ownership.

## Key Design Decisions
One entry per decision in the PROTOCOL §10 Options format, plus status.

## Architecture Review
Review scope, findings, risks, accepted recommendations, and unresolved disagreements. State if not performed.

## Resource budget
Disk, RAM, GPU and money the stack needs vs `machine-profile.sh`; `/cost-estimate` project estimate.

## Test Strategy
Test levels, critical scenarios, test data/dependency strategy, regression coverage, and CI gates. State if not performed.

## Open Questions / Risks
Unanswered questions, assumptions to validate, material risks, and mitigations.

## Build Steps
Ordered checklist with `--problem`, `--type`, dependencies, and completion criteria.

## Assumptions to confirm
Per the format in `~/.claude/skills/planning-team/PROTOCOL.md`.

## Unresolved disagreements
PROTOCOL §10 Options format (A vs B, Main's recommendation).

## Facts, Assumptions, Recommendations, and Decisions
Keep these categories distinct.

## Approval
Status (`Draft`, `Ready for Review`, `Approved`), approved scope, date, and explicit approval record. Never mark approved without explicit user approval.

## Approval gate

After creating `plan.md`, report its path and summarize the scope, architecture, reviews, risks, and open questions. Ask for approval or revisions. Do not scaffold application code, install dependencies, initialize infrastructure, or execute build steps before explicit approval.

Once approved, approval covers only the reviewed scope. Confirm the first milestone before implementation if the roadmap contains materially different workstreams.

## Execution

After approval:
1. **Sandbox.** Propose `<project>/.claude/settings.json` with only the project-specific network domains the stack needs (dataset/model hosts, package registries not in the global list, APIs), e.g. `{"sandbox": {"network": {"allowedDomains": ["huggingface.co"]}}}`. The global `~/.claude/settings.json` holds `enabled`, shared domains and `denyRead`. Write it only after the user approves; note hardware access (GPU, USB) the sandbox may block. On Linux the sandbox silently turns off (`⚠ Sandbox disabled` at startup) unless `bubblewrap` and `socat` are installed and AppArmor allows `bwrap` user namespaces; if that warning appears, point the user to the "Sandbox" section of `~/claude-ai-workflow/docs/hooks-sandbox.md` instead of assuming it is enforced.
2. Break the first milestone into `docs/plans/milestone-<N>-implementation-plan.md` using the task schema, risk rules and template from `~/.claude/skills/feature-workflow/SKILL.md` (header gains a required `Steps: <roadmap step numbers>`, used by `bin/docs-check.sh`), confirm it with the user, then hand it off per that skill's Stage 2 `### Hand-off` (a headless Sonnet session runs **Stage 2 — Execute**: single writer, parallel only on disjoint write-sets, independent review for high risk, phase gate, checkpoints, Finish incl. lessons).
3. Repeat per milestone: when the user says `tiếp tục`, start a new headless session for the next milestone via Hand-off; the `SessionStart` hook points it at the active plan.
