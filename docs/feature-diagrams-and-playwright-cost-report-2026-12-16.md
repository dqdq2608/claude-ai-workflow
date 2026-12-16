# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-12-16T07:23:43Z · Sessions: 10 · Period: 2026-12-12T05:17:46.114Z → 2026-12-16T07:23:17.933Z

**Total: $23.1837** · Main agent: $18.1196 · Subagents: $5.0641 (32 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 10 | <synthetic>, claude-opus-5-5, claude-sonnet-5-5 | 227 | 564 | 1.35M | 26.32M | 256.91k | $18.1196 | $1.812 | 78.16% |
| implementer | 15 | claude-sonnet-5-5 | 74 | 148 | 713k | 2.68M | 76.54k | $2.8166 | $0.1878 | 12.15% |
| security-reviewer | 2 | claude-opus-5-5 | 9 | 18 | 74.4k | 265.12k | 10.95k | $0.6441 | $0.322 | 2.78% |
| test-strategist | 2 | claude-sonnet-5-5 | 10 | 20 | 105.01k | 266.51k | 20.29k | $0.4921 | $0.2461 | 2.12% |
| prototyper | 1 | claude-sonnet-5-5 | 7 | 18 | 45.8k | 203.8k | 18.96k | $0.3245 | $0.3245 | 1.4% |
| reviewer | 2 | claude-opus-5-5 | 7 | 14 | 39.88k | 87.95k | 4.65k | $0.3101 | $0.155 | 1.34% |
| requirements-critic | 2 | claude-sonnet-5-5 | 7 | 16 | 61.76k | 105.91k | 8.75k | $0.2525 | $0.1262 | 1.09% |
| architect-reviewer | 1 | claude-sonnet-5-5 | 8 | 16 | 37.54k | 216.53k | 5.05k | $0.1661 | $0.1661 | 0.72% |
| web-fetch | 6 | claude-haiku-5-5 | 18 | 40 | 214.14k | 212.14k | 30.01k | $0.0439 | $0.0073 | 0.19% |
| Explore | 1 | claude-haiku-5-5 | 6 | 12 | 71.07k | 201.01k | 6.81k | $0.0143 | $0.0143 | 0.06% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 10 | 161 | 19.26M | 215.19k | $15.9888 | 68.97% |
| claude-sonnet-5-5 | 25 | 188 | 10.89M | 186.91k | $7.1367 | 30.78% |
| claude-haiku-5-5 | 7 | 24 | 413.15k | 36.82k | $0.0582 | 0.25% |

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
| implementer | T7 a1: usage, README, change report | 1 | completed | claude-sonnet-5-5 | 7 | 263.06k | 6.91k | $0.203 | 49s |
| implementer | T4 a1: feature-workflow deltas + Playwright | 1 | completed | claude-sonnet-5-5 | 6 | 213.24k | 3.51k | $0.1803 | 23s |

## Signals
- Cache hit ratio (cache read / all input): 91.85%
- Output share of cost: 26.71%
- Cache write share of input tokens: 8.15%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): none

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 19fb052+dirty → e0d90e9+dirty → e147d21+dirty | 1 | $0.6559 | 0 | - | 10 | - | 105.9k | 8 | 0 | 0 | - |
| 19fb052+dirty → e147d21+dirty | 1 | $0.7339 | 0 | - | 25 | - | 89.65k | 18 | 0 | 0 | - |
| 6f706cf+dirty | 1 | $9.9249 | 0 | - | 48 | - | 209.08k | 40 | 1 | 6 | 1197 |
| c507f4a+dirty → 897fed9+dirty → 2fb06e0+dirty | 1 | $0.5367 | 0 | - | 10 | - | 55.58k | 6 | 0 | 0 | - |
| c507f4a+dirty → e3992ec+dirty | 1 | $3.102 | 6 | $0.517 | 36 | 6 | 93.55k | 34 | 0 | 9 | 96 |
| 897fed9+dirty | 1 | $0.8601 | 0 | - | 16 | - | 58.77k | 10 | 0 | 0 | - |
| 2fb06e0+dirty | 2 | $5.1461 | 0 | - | 67 | - | 107.34k | 39 | 0 | 8 | 780 |
| 00c15d7+dirty | 2 | $2.2241 | 9 | $0.2471 | 15 | 2 | 62.05k | 26 | 0 | 9 | 96 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 19fb052+dirty → e0d90e9+dirty → e147d21+dirty | 1 | $0.6559 | 0 | 0 | - | - | - | 0% | - | - | - |
| 19fb052+dirty → e147d21+dirty | 1 | $0.7339 | 0 | 0 | - | - | - | 0% | - | - | - |
| 6f706cf+dirty | 1 | $9.9249 | 0 | 0 | - | - | - | 0% | - | - | - |
| c507f4a+dirty → 897fed9+dirty → 2fb06e0+dirty | 1 | $0.5367 | 0 | 0 | - | - | - | 0% | - | - | - |
| c507f4a+dirty → e3992ec+dirty | 1 | $3.102 | 5 | 401 | $0.6204 | $0.7736 | 100% | 0% | $0.2087 | 0% | 354s |
| 897fed9+dirty | 1 | $0.8601 | 0 | 0 | - | - | - | 0% | - | - | - |
| 2fb06e0+dirty | 2 | $5.1461 | 0 | 0 | - | - | - | 0% | - | - | - |
| 00c15d7+dirty | 2 | $2.2241 | 8 | 214 | $0.278 | $1.0393 | 100% | 0% | $0.1291 | 0% | 27s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 2fb06e0+dirty → 00c15d7+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| a753e5f7 | 2026-12-12T05:17 | 19fb052+dirty → e0d90e9+dirty → e147d21+dirty | $0.6559 | $0 | 0 | 10 | 8 | 0 |
| eb269c03 | 2026-12-12T05:18 | 19fb052+dirty → e147d21+dirty | $0.7339 | $0 | 0 | 25 | 18 | 0 |
| 14075737 | 2026-12-14T12:43 | 6f706cf+dirty | $8.532 | $1.3929 | 6 | 48 | 40 | 1 |
| 14354dcd | 2026-12-14T13:49 | c507f4a+dirty → 897fed9+dirty → 2fb06e0+dirty | $0.5367 | $0 | 0 | 10 | 6 | 0 |
| ac5472db | 2026-12-14T13:50 | c507f4a+dirty → e3992ec+dirty | $1.0437 | $2.0584 | 9 | 36 | 34 | 0 |
| 31e6ceff | 2026-12-15T04:22 | 897fed9+dirty | $0.8601 | $0 | 0 | 16 | 10 | 0 |
| da2504f4 | 2026-12-16T02:58 | 2fb06e0+dirty | $0.714 | $0 | 0 | 10 | 8 | 0 |
| 194469bf | 2026-12-16T06:39 | 2fb06e0+dirty | $4.0106 | $0.4215 | 8 | 57 | 31 | 0 |
| 0627699f | 2026-12-16T07:19 | 00c15d7+dirty | $0.3813 | $0 | 0 | 4 | 1 | 0 |
| 1b1a7aca | 2026-12-16T07:19 | 00c15d7+dirty | $0.6515 | $1.1913 | 9 | 11 | 25 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-12-12T05:17:43Z · until -_
