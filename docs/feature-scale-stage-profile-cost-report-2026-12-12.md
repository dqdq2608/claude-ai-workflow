# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-12-12T05:17:43Z · Sessions: 7 · Period: 2026-12-01T05:22:50.921Z → 2026-12-12T05:16:37.580Z

**Total: $11.6798** · Main agent: $9.7727 · Subagents: $1.9071 (15 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 7 | <synthetic>, claude-opus-5-5, claude-sonnet-5-5 | 119 | 304 | 891.39k | 11.55M | 134.3k | $9.7727 | $1.3961 | 83.67% |
| implementer | 8 | claude-sonnet-5-5 | 36 | 74 | 255.32k | 1.02M | 19.11k | $0.9317 | $0.1165 | 7.98% |
| architect-reviewer | 1 | claude-opus-5-5 | 7 | 14 | 37.3k | 145.93k | 5.54k | $0.3265 | $0.3265 | 2.8% |
| reviewer | 2 | claude-opus-5-5 | 7 | 14 | 36.87k | 82.73k | 4.13k | $0.2836 | $0.1418 | 2.43% |
| requirements-critic | 1 | claude-sonnet-5-5 | 7 | 14 | 68.81k | 129.79k | 4.53k | $0.2303 | $0.2303 | 1.97% |
| test-strategist | 1 | claude-sonnet-5-5 | 4 | 8 | 30.18k | 66.58k | 3.79k | $0.1201 | $0.1201 | 1.03% |
| Explore | 1 | claude-haiku-5-5 | 5 | 10 | 52.01k | 154.45k | 7.69k | $0.0119 | $0.0119 | 0.1% |
| web-fetch | 1 | claude-haiku-5-5 | 2 | 4 | 16.77k | 4.3k | 1.86k | $0.0031 | $0.0031 | 0.03% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 5 | 77 | 7.51M | 108.04k | $8.0271 | 68.73% |
| claude-sonnet-5-5 | 15 | 103 | 5.48M | 63.36k | $3.6378 | 31.15% |
| claude-haiku-5-5 | 2 | 7 | 158.75k | 9.55k | $0.015 | 0.13% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| architect-reviewer | Review scale-stage design | 1 | agree-with-changes | claude-opus-5-5 | 7 | 145.93k | 5.54k | $0.3265 | 54s |
| requirements-critic | Critique scale-stage plan | 1 | agree-with-changes | claude-sonnet-5-5 | 7 | 129.79k | 4.53k | $0.2303 | 19564s |
| implementer | T2 a1: feature-workflow §2a pointers | 1 | completed | claude-sonnet-5-5 | 7 | 233.34k | 3.99k | $0.1481 | 27s |
| implementer | T5 a1: policy test, README, .mailmap | 1 | blocked | claude-sonnet-5-5 | 6 | 178.46k | 3.09k | $0.1462 | 26s |
| reviewer | T1 review: PROTOCOL §2a | 1 | verified | claude-opus-5-5 | 3 | 29.49k | 1.97k | $0.1422 | 17s |
| reviewer | T2 review: feature-workflow pointers | 1 | verified | claude-opus-5-5 | 4 | 53.25k | 2.16k | $0.1413 | 24s |
| implementer | T1 a1: PROTOCOL §2a Scale and stage | 1 | completed | claude-sonnet-5-5 | 5 | 137.86k | 3.04k | $0.1388 | 20s |
| implementer | T3 a1: project-init and code-map Profile | 1 | completed | claude-sonnet-5-5 | 6 | 182.7k | 2.74k | $0.1204 | 19s |
| test-strategist | Test strategy scale-stage plan | 1 | verified | claude-sonnet-5-5 | 4 | 66.58k | 3.79k | $0.1201 | 30s |
| implementer | T4 a1: CLAUDE.md line and usage guide | 1 | completed | claude-sonnet-5-5 | 4 | 110.62k | 2.53k | $0.1136 | 22s |

## Signals
- Cache hit ratio (cache read / all input): 90.45%
- Output share of cost: 23.97%
- Cache write share of input tokens: 9.55%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): implementer “T1 a1: PROTOCOL §2a Scale and stage” ×2; implementer “T5 a1: policy test, README, .mailmap” ×3

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| a955e69+dirty → 4049bd4+dirty | 1 | $0.5895 | 0 | - | 8 | - | 95.36k | 6 | 0 | 0 | - |
| a955e69+dirty | 1 | $0.3504 | 0 | - | 6 | - | 57.93k | 3 | 0 | 0 | - |
| 4049bd4+dirty | 3 | $8.328 | 0 | - | 64 | - | 113.81k | 29 | 0 | 6 | 1408 |
| 19fb052+dirty | 1 | $0.245 | 0 | - | 9 | - | 53.14k | 4 | 0 | 0 | - |
| 19fb052+dirty → e0d90e9+dirty | 1 | $2.167 | 6 | $0.3612 | 32 | 5 | 83.69k | 20 | 0 | 9 | 96 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| a955e69+dirty → 4049bd4+dirty | 1 | $0.5895 | 0 | 0 | - | - | - | 0% | - | - | - |
| a955e69+dirty | 1 | $0.3504 | 0 | 0 | - | - | - | 0% | - | - | - |
| 4049bd4+dirty | 3 | $8.328 | 0 | 0 | - | - | - | 0% | - | - | - |
| 19fb052+dirty | 1 | $0.245 | 0 | 0 | - | - | - | 0% | - | - | - |
| 19fb052+dirty → e0d90e9+dirty | 1 | $2.167 | 5 | 198 | $0.4334 | $1.0944 | 100% | 17.23% | $0.1903 | 0% | 147s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 19fb052+dirty → 19fb052+dirty → e0d90e9+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| 24eb1c9a | 2026-12-01T05:22 | a955e69+dirty → 4049bd4+dirty | $0.5895 | $0 | 0 | 8 | 6 | 0 |
| 2b34e044 | 2026-12-01T05:23 | a955e69+dirty | $0.3504 | $0 | 0 | 6 | 3 | 0 |
| 1c394b2a | 2026-12-01T16:35 | 4049bd4+dirty | $0.2191 | $0 | 0 | 1 | 0 | 0 |
| e8fc3edc | 2026-12-11T03:46 | 4049bd4+dirty | $6.5434 | $0.6919 | 5 | 52 | 15 | 0 |
| 4fe86e3d | 2026-12-12T04:58 | 4049bd4+dirty | $0.8736 | $0 | 0 | 11 | 14 | 0 |
| eb269c03 | 2026-12-12T05:04 | 19fb052+dirty | $0.245 | $0 | 0 | 9 | 4 | 0 |
| a753e5f7 | 2026-12-12T05:05 | 19fb052+dirty → e0d90e9+dirty | $0.9517 | $1.2152 | 10 | 32 | 20 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-12-01T05:22:49Z · until -_
