# Architecture diagrams (Mermaid)

Read this only when drawing or reviewing a diagram. Adapted from softaworks/agent-toolkit `c4-architecture` (MIT, © 2026 Leonardo Flores).

Diagrams have two jobs: explain the design, and act as the **code map** every agent reads first to select context instead of exploring. A diagram without its map, or out of date with the code, fails the second job.

## Where diagrams live
Mermaid only, so diagrams render on GitHub and diff in PRs.

| File | Holds | Why it suits a reviewer |
|---|---|---|
| `docs/architecture.md` (one per project) | Standing truth: `C4Context`, `C4Container`, optional `C4Component`, code map, `## Data model` (`erDiagram`), `## Lifecycles` (`stateDiagram-v2`) | One file to open; GitHub renders it with a heading outline; a PR that changes architecture shows the diff here |
| `feature-plan.md` → Proposed Design | Only what this feature changes: `sequenceDiagram`, ER/state of the changed entities and their direct neighbours, with a link to the standing diagram (the feature plan never owns the truth) | The reviewer sees the delta next to the reasoning, not the whole model |
| `implementation-plan.md` → `## Task graph` | `flowchart` of tasks: one `subgraph` per phase, edges = `depends_on` | Order and parallelism at a glance before reading tasks |

| Diagram | When | Where |
|---|---|---|
| `C4Context` + `C4Container` | Once per project | `docs/architecture.md` |
| `C4Component` | Only for a container whose internals the plan argues about | same |
| `sequenceDiagram` | A feature flow crossing ≥ 3 components, or with async, transactions, retries | `feature-plan.md` → "Proposed Design" |
| `erDiagram` | ≥ 3 persisted entities with relationships; feature delta: any added/changed entity or relationship | `docs/architecture.md` → `## Data model`; delta in `feature-plan.md` |
| `stateDiagram-v2` | An entity has ≥ 3 states, or a transition with a guard, cancel or retry | `docs/architecture.md` → `## Lifecycles`; delta in `feature-plan.md` |
| `flowchart` task graph | ≥ 2 phases or ≥ 5 tasks; one `subgraph` per phase, edges = `depends_on`; updated on every plan amendment | `implementation-plan.md` → `## Task graph` |
| Code-level, deployment | No (code is the truth; add deployment only for real infra work) | — |

All diagrams: ≤ 20 elements, same aliases as the code map, a title or heading.

Existing maps already in a `plan.md` stay there and are updated in place (no move).

No separate `docs/architecture/` files unless the repo already has them.

## Code map (required under every diagram)
```markdown
| Element | Path(s) | Entry point / tests |
|---|---|---|
| api | src/api/ | src/api/main.py · tests/api/ |
```
Every container/component alias in the diagram has a row. Keep paths at directory or file level, not functions.

## Rules
1. Each element: alias, label, technology (where applicable), description ≤ ~50 chars.
2. Unidirectional arrows, labelled with an action verb + technology: `Rel(api, db, "Reads orders", "SQL")`.
3. ≤ 20 elements per diagram; split instead of cramming.
4. Container = separately deployable/runnable (app, service, DB, queue). A library or module is not a container.
5. Message brokers: one element per topic/queue, not one "Kafka" box.
6. External systems: show the box only, never their internals.
7. Always a `title`. Meaningful aliases (`orderApi`, not `s1`).

## Minimal syntax
```mermaid
C4Context
  title System Context — <System>
  Person(user, "User", "<role>")
  System(sys, "<System>", "<purpose>")
  System_Ext(ext, "<External>", "<purpose>")
  Rel(user, sys, "Uses", "HTTPS")
  Rel(sys, ext, "Fetches X from", "REST")
```
```mermaid
C4Container
  title Containers — <System>
  Person(user, "User", "<role>")
  System_Boundary(b, "<System>") {
    Container(app, "App", "<tech>", "<purpose>")
    ContainerDb(db, "DB", "<tech>", "<data>")
  }
  Rel(user, app, "Uses", "HTTPS")
  Rel(app, db, "Reads/writes", "SQL")
```
Elements: `Person`, `System[_Ext]`, `SystemDb`, `Container[_Ext]`, `ContainerDb`, `ContainerQueue`, `Component`, `System_Boundary`, `Container_Boundary`. Layout fixes: `UpdateLayoutConfig($c4ShapeInRow="3")`, `UpdateRelStyle(a, b, $offsetY="-20")`.

```mermaid
sequenceDiagram
  autonumber
  actor U as User
  participant A as api
  participant D as db
  U->>A: POST /orders
  A->>D: INSERT order (tx)
  alt conflict
    D-->>A: unique violation
    A-->>U: 409
  else ok
    A-->>U: 201
  end
```
Participants use the same aliases as the C4 diagram and the code map.

```mermaid
erDiagram
  user ||--o{ order : places
  order ||--|{ orderLine : contains
  order {
    uuid id PK
    string status
  }
```
```mermaid
stateDiagram-v2
  [*] --> pending
  pending --> paid: payment ok
  pending --> cancelled: cancel
  paid --> shipped: [in stock]
  shipped --> [*]
```
```mermaid
flowchart TD
  subgraph P1["Phase 1"]
    T1["T1 schema"]
    T2["T2 api"]
  end
  subgraph P2["Phase 2"]
    T3["T3 ui"]
  end
  T1 --> T2
  T2 --> T3
```

## Keeping it true
- A task that adds, removes or renames a container/component, or changes a relationship, lists the diagram + code map in its `files` and updates them.
- `architect-reviewer` checks diagram ↔ plan ↔ code; a stale map is a finding.
