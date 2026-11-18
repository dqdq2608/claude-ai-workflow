---
name: cost-estimate
description: Estimate cost and resources before committing to a plan or change. Use for "cost estimate", "budget" (disk/RAM/VRAM/download/money/tokens), stack change: any request or plan that adds, removes or replaces runtime/infra (e.g. "đổi stack/tech", "chuyển sang X", "bỏ Docker/deploy", "chỉ chạy local", a new DB/web server/package), "model có hợp không" (agent/model fit), "project tốn bao nhiêu" (project estimate). Read-only except the plan section the caller asks it to write. Never guesses: no data means `cannot estimate`.
---

# Cost Estimate

Usage: `/cost-estimate <free-form question>`. Pick the mode that matches the question. Every number needs a `basis` (measured, manifest, price list with date, or past tasks). No basis → `cannot estimate`.

## Mode: budget
1. Run `~/claude-ai-workflow/bin/machine-profile.sh` (free disk, RAM, VRAM, docker).
2. Fill a `Resource budget` table in the plan section the caller names. Rows D1–D8, quotas, operations (`n/a` allowed; no data → `cannot estimate`):

| type | estimate | budget | free − reserve | basis |
|---|---|---|---|---|

3. Gate 1: approve when every row has `peak ≤ free − reserve`. For `cannot estimate` rows the user sets a limit or accepts the risk.

## Mode: stack change
Fill a `Change impact` sheet with 5 questions:
1. What changes (from → to).
2. Why (evidence).
3. Δ cost per type (D1–D9 table).
4. Cost of keeping as is.
5. Rollback and its cost.

Write an ADR when Δ > 50%, or money or GPU is involved.

Gate 2 bands (default):
- Δ < 10% and no new service → quick approve.
- 10–50% or new service → compare with keep-as-is.
- > 50%, money or GPU → careful: ADR, optional research.

Who acts:

| Mode | Blocked agent | Fills Change impact / handles resource block | Approves | Adds manifest to `files:` |
|---|---|---|---|---|
| Direct (default) | subagent → `blocked` with hook text | the Execute session (`/cost-estimate`) | user | the Execute session |
| Parent + child | subagent → `blocked` | child writes the sheet into the plan, ends `HANDOFF: checkpoint`; parent relays | user (via parent) | child, after resume |
| Planning chat / small task | Main itself | Main | user | Main |

## Mode: agent fit
Run `~/claude-ai-workflow/bin/task-stats.sh <project_dir>...` and apply rule a per agent/model class. Judged here, not scripted.

## Mode: project estimate
Apply rule b and report p25–p75, never a single number.

## Formulas
Thresholds marked "default". reserve = max(10% disk, 10G) (default); warn at 30G free (default).
- D1 disk final = Σ image_uncompressed + volumes + dep_cache + model/dataset.
- D2 peak ≈ need + build cache ≈ 1.5–2 × final image.
- D3 allow if free − peak ≥ reserve.
- D4 RAM: Σ mem_limit × 1.2 ≤ free RAM.
- D5 VRAM = params × bytes/param × 1.2.
- D6 download = Σ compressed − layers present; t = size / bandwidth.
- D7 money = Σ unit_price × usage (enter with a date, never hard-coded).
- D8 tokens = Σ in·p_in + out·p_out + cr·p_cr + cw·p_cw.
- D9 Δ = cost(new) − cost(old) + switching; switching = tasks redone × median $/task (same class) + re-plan cost + Δ D1–D7.
- D10 k = actual / estimate; flag |k − 1| > 0.3.
- Rule a: over-provisioned = low-risk class where a cheaper model has FPA ≥ (this FPA − 0.10) and lower $/verified; under-powered = high-risk class with FPA < 0.8, or runs > 50 API calls.
- Rule b: Σ_class n_tasks × median $/task + median Main $/plan, reported p25–p75. Needs ≥ ~10 tasks per class, else `cannot estimate` (bench fixtures only as a rough prior).

## Limits
- Read-only except the plan section the caller asks for.
- Docker manifests give compressed sizes; on disk 2–3× larger, more for CUDA/ML.
- Layer sharing is unknown; pip/npm sizes are unknown before resolve.
- resource-guard cannot know an image's size, so the Resource budget is the real control.
- Full model: `~/claude-ai-workflow/docs/cost-model.md`.
