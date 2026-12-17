# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-12-14T14:06:51Z · Sessions: 5 · Period: 2026-12-12T05:17:46.114Z → 2026-12-14T14:06:17.745Z

**Total: $14.5857** · Main agent: $11.1344 · Subagents: $3.4512 (15 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 5 | claude-opus-5-5, claude-sonnet-5-5 | 112 | 280 | 918.98k | 15.51M | 144.46k | $11.1344 | $2.2269 | 76.34% |
| implementer | 6 | claude-sonnet-5-5 | 35 | 70 | 373.58k | 1.55M | 53.63k | $1.6252 | $0.2709 | 11.14% |
| security-reviewer | 2 | claude-opus-5-5 | 9 | 18 | 74.4k | 265.12k | 10.95k | $0.6441 | $0.322 | 4.42% |
| test-strategist | 1 | claude-sonnet-5-5 | 6 | 12 | 72.46k | 194.88k | 15.77k | $0.3583 | $0.3583 | 2.46% |
| prototyper | 1 | claude-sonnet-5-5 | 7 | 18 | 45.8k | 203.8k | 18.96k | $0.3245 | $0.3245 | 2.22% |
| reviewer | 2 | claude-opus-5-5 | 7 | 14 | 39.88k | 87.95k | 4.65k | $0.3101 | $0.155 | 2.13% |
| requirements-critic | 1 | claude-sonnet-5-5 | 5 | 12 | 34.88k | 94.3k | 7.1k | $0.1677 | $0.1677 | 1.15% |
| Explore | 1 | claude-haiku-5-5 | 6 | 12 | 71.07k | 201.01k | 6.81k | $0.0143 | $0.0143 | 0.1% |
| web-fetch | 1 | claude-haiku-5-5 | 2 | 4 | 40.24k | 4.59k | 3.91k | $0.007 | $0.007 | 0.05% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 6 | 68 | 10.57M | 124.3k | $9.8779 | 67.72% |
| claude-sonnet-5-5 | 12 | 113 | 7.34M | 131.22k | $4.6864 | 32.13% |
| claude-haiku-5-5 | 2 | 8 | 205.6k | 10.72k | $0.0213 | 0.15% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| security-reviewer | Security review of remote dashboard plan | 1 | verified | claude-opus-5-5 | 6 | 235.08k | 8.79k | $0.521 | 85s |
| implementer | T3 a1: floor list, counts, session filter | 1 | completed | claude-sonnet-5-5 | 5 | 239.66k | 16.56k | $0.4169 | 161s |
| implementer | T4 a1: scene, feed, panel, phone layout | 1 | completed | claude-sonnet-5-5 | 9 | 511.22k | 16.79k | $0.4052 | 170s |
| test-strategist | Test strategy for dashboard plan | 1 | verified | claude-sonnet-5-5 | 6 | 194.88k | 15.77k | $0.3583 | 134s |
| prototyper | Prototype dashboard floors and session filter | 1 | - | claude-sonnet-5-5 | 7 | 203.8k | 18.96k | $0.3245 | 150s |
| implementer | T1 a1: per-project limits and stalled status | 1 | completed | claude-sonnet-5-5 | 5 | 208.78k | 6.45k | $0.2671 | 97s |
| implementer | T5 a1: user guide | 1 | completed | claude-sonnet-5-5 | 7 | 318.24k | 5.77k | $0.2245 | 40s |
| implementer | T2 a1: --allow-host for --serve | 1 | completed | claude-sonnet-5-5 | 4 | 124.98k | 7.01k | $0.2126 | 101s |
| requirements-critic | Critique dashboard plan against the request | 1 | - | claude-sonnet-5-5 | 5 | 94.3k | 7.1k | $0.1677 | 55s |
| reviewer | Review T1: limits and stalled | 1 | verified | claude-opus-5-5 | 4 | 51.78k | 2.28k | $0.1652 | 74s |

## Signals
- Cache hit ratio (cache read / all input): 91.55%
- Output share of cost: 26.08%
- Cache write share of input tokens: 8.45%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): none

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 19fb052+dirty → e0d90e9+dirty → e147d21+dirty | 1 | $0.6559 | 0 | - | 10 | - | 105.9k | 8 | 0 | 0 | - |
| 19fb052+dirty → e147d21+dirty | 1 | $0.7339 | 0 | - | 25 | - | 89.65k | 18 | 0 | 0 | - |
| 6f706cf+dirty | 1 | $9.9249 | 0 | - | 48 | - | 209.08k | 40 | 1 | 6 | 1197 |
| c507f4a+dirty | 2 | $3.271 | 6 | $0.5452 | 29 | 5 | 75.13k | 26 | 0 | 9 | 96 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 19fb052+dirty → e0d90e9+dirty → e147d21+dirty | 1 | $0.6559 | 0 | 0 | - | - | - | 0% | - | - | - |
| 19fb052+dirty → e147d21+dirty | 1 | $0.7339 | 0 | 0 | - | - | - | 0% | - | - | - |
| 6f706cf+dirty | 1 | $9.9249 | 0 | 0 | - | - | - | 0% | - | - | - |
| c507f4a+dirty | 2 | $3.271 | 5 | 401 | $0.6542 | $0.8157 | 100% | 0% | $0.2425 | 0% | 201s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 6f706cf+dirty → c507f4a+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| a753e5f7 | 2026-12-12T05:17 | 19fb052+dirty → e0d90e9+dirty → e147d21+dirty | $0.6559 | $0 | 0 | 10 | 8 | 0 |
| eb269c03 | 2026-12-12T05:18 | 19fb052+dirty → e147d21+dirty | $0.7339 | $0 | 0 | 25 | 18 | 0 |
| 14075737 | 2026-12-14T12:43 | 6f706cf+dirty | $8.532 | $1.3929 | 6 | 48 | 40 | 1 |
| 14354dcd | 2026-12-14T13:49 | c507f4a+dirty | $0.3918 | $0 | 0 | 4 | 3 | 0 |
| ac5472db | 2026-12-14T13:50 | c507f4a+dirty | $0.8208 | $2.0584 | 9 | 25 | 23 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-12-12T05:17:43Z · until -_
