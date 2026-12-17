---
name: code-map
description: Map an existing codebase once — Mermaid C4 Context + Container diagrams and a code map (element → paths → entry points/tests) in docs/architecture.md — so later agents select context from the map instead of exploring. Use when joining an existing repo, when the user asks to "map", "scan" or "draw the architecture of" a codebase, or before the first /feature-workflow in a repo that has no map. Writes only docs/architecture.md, after user review.
---

# Code Map

Goal: a small, verified map at Container level. Not documentation of every module.

## 1. Check what exists
If `docs/architecture.md`, `plan.md` or another architecture doc already has diagrams or a module→path table, read it and **update** it instead of starting over (stale entries are the main thing to fix). Inspect before overwriting; never discard user-written content.

## 2. Cheap overview (you)
Read: README, `CLAUDE.md`/`AGENTS.md`, manifests and run config (`package.json`, `pyproject.toml`, `go.mod`, `Cargo.toml`, `pom.xml`, `Dockerfile`, `docker-compose*`, CI files), and the directory tree 2 levels deep (`git ls-files | cut -d/ -f1-2 | sort -u`). No source files yet.

## 3. Sweep (delegate)
Spawn `Explore` with `model: haiku`, thoroughness "medium", asking for a table only, no prose:
- each runnable/deployable unit (app, service, worker, CLI, DB, queue, cron) → its paths, entry point file, tests location, technology;
- relationships between units and to external systems (DBs, queues, third-party APIs, model/data hosts), with protocol;
- the real build/test commands;
- schema, migration and model files, and status enums (with their values).
Tell it to cite a file for every row and mark guesses `?`. For a monorepo, one `Explore` per top-level unit, in parallel.

## 4. Verify (you)
Open every entry point and the config files the rows rely on; confirm each relationship from code or config. Remove or fix rows you cannot confirm, or keep them marked **Assumption**. Never present an unverified row as fact.

## 5. Write `docs/architecture.md`
Follow `~/.claude/skills/architecture-review/diagrams.md`:
```markdown
# Architecture — <repo>
Profile: criticality=<C|D|E|L> stage=<explore|mvp|production|maintenance>  <!-- assumption: the user confirms it at the §6 review gate -->
_Mapped <YYYY-MM-DD> at commit <short sha> by /code-map. Update when containers or relationships change._

## System context
<C4Context>
## Containers
<C4Container>
## Code map
| Element | Path(s) | Entry point / tests |
## Data model
<erDiagram, optional>
## Lifecycles
<stateDiagram-v2, optional>
## Build & test
<commands, verified or marked ?>
## Assumptions / not mapped
```
Include `## Data model` and `## Lifecycles` only when the thresholds in `~/.claude/skills/architecture-review/diagrams.md` are met. Every entity, field, relation, state and transition is backed by a cited file or marked **Assumption**. In an existing map (including one in `plan.md`), add or update them in place; do not move the map.

Container level only. Add a `C4Component` only for the 1–2 containers that are large and central, and only if the user asks.

## 6. Review gate
Show the user the diagrams, the code map and the assumptions list. Ask them to correct it. Write the file only after they accept (writing a doc is allowed; do not change code). Suggest committing it so every session and subagent can use it.

## Afterwards
Agents read this map first (`CLAUDE.md` map-first rule). `/feature-workflow` updates it when a task adds, removes or renames a container or relationship. Re-run `/code-map` when the map and code have drifted widely.
