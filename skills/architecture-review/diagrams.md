# Architecture diagrams (Mermaid)

Read this only when drawing or reviewing a diagram. Adapted from softaworks/agent-toolkit `c4-architecture` (MIT, © 2026 Leonardo Flores).

Diagrams have two jobs: explain the design, and act as the **code map** every agent reads first to select context instead of exploring. A diagram without its map, or out of date with the code, fails the second job.

## What to draw, where
| Diagram | When | Where |
|---|---|---|
| `C4Context` + `C4Container` | Once per project | `plan.md` → "Architecture diagrams" |
| `C4Component` | Only for a container whose internals the plan argues about | same |
| `sequenceDiagram` | A feature flow crossing ≥ 3 components, or with async, transactions, retries | `feature-plan.md` → "Proposed Design" |
| Code-level, deployment | No (code is the truth; add deployment only for real infra work) | — |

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

## Keeping it true
- A task that adds, removes or renames a container/component, or changes a relationship, lists the diagram + code map in its `files` and updates them.
- `architect-reviewer` checks diagram ↔ plan ↔ code; a stale map is a finding.
