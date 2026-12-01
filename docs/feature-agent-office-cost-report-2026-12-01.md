# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-12-01T02:21:00Z · Sessions: 5 · Period: 2026-11-26T14:11:13.681Z → 2026-12-01T02:19:53.772Z

**Total: $23.7658** · Main agent: $14.0523 · Subagents: $9.7135 (27 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 5 | <synthetic>, claude-opus-5-5, claude-sonnet-5-5 | 170 | 410 | 976.85k | 23.46M | 289.55k | $14.0523 | $2.8105 | 59.13% |
| implementer | 10 | claude-sonnet-5-5 | 166 | 332 | 769.99k | 13.66M | 215.37k | $5.4456 | $0.5446 | 22.91% |
| reviewer | 8 | <synthetic>, claude-opus-5-5 | 58 | 114 | 270.14k | 1.52M | 39.85k | $2.4514 | $0.3064 | 10.31% |
| security-reviewer | 5 | <synthetic>, claude-opus-5-5 | 29 | 56 | 156.31k | 570.73k | 18.7k | $1.2699 | $0.254 | 5.34% |
| architect-reviewer | 1 | claude-opus-5-5 | 6 | 12 | 39.95k | 118.63k | 5.68k | $0.337 | $0.337 | 1.42% |
| test-strategist | 1 | claude-sonnet-5-5 | 3 | 6 | 26.19k | 35.29k | 4.81k | $0.1171 | $0.1171 | 0.49% |
| requirements-critic | 1 | claude-sonnet-5-5 | 3 | 8 | 24.21k | 33.65k | 2.17k | $0.0856 | $0.0856 | 0.36% |
| web-fetch | 1 | claude-haiku-5-5 | 4 | 10 | 35.78k | 62.92k | 3.46k | $0.0068 | $0.0068 | 0.03% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 16 | 174 | 16.52M | 281.91k | $13.8639 | 58.34% |
| claude-sonnet-5-5 | 15 | 261 | 22.88M | 294.21k | $9.8951 | 41.64% |
| claude-haiku-5-5 | 1 | 4 | 62.92k | 3.46k | $0.0068 | 0.03% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| implementer | T4a a1: office page, list, panel | 1 | completed | claude-sonnet-5-5 | 38 | 4.9M | 67.85k | $1.5994 | 632s |
| implementer | T4b a1: 3D scene with three.js | 1 | blocked | claude-sonnet-5-5 | 24 | 2.6M | 54.94k | $1.151 | 453s |
| implementer | T3 a1: office data in dashboard.sh | 1 | completed | claude-sonnet-5-5 | 41 | 3.65M | 43.97k | $1.1418 | 780s |
| reviewer | T4b review: 3D scene | 1 | rejected | claude-opus-5-5 | 20 | 808.25k | 15.35k | $0.76 | 228s |
| reviewer | T3 review: office data | 1 | rejected | claude-opus-5-5 | 9 | 254.01k | 10.08k | $0.4543 | 147s |
| reviewer | T4a review: office page | 1 | rejected | claude-opus-5-5 | 6 | 148.32k | 5.6k | $0.4362 | 125s |
| implementer | T3 a2: fix office data findings | 2 | completed | claude-sonnet-5-5 | 13 | 732.9k | 19.65k | $0.4339 | 264s |
| security-reviewer | T4a security review | 1 | verified | claude-opus-5-5 | 10 | 275.06k | 5.6k | $0.374 | 58s |
| architect-reviewer | Architecture review agent-office | 1 | rejected | claude-opus-5-5 | 6 | 118.63k | 5.68k | $0.337 | 58s |
| security-reviewer | T4a security re-review a2 | 2 | verified | claude-opus-5-5 | 6 | 132.84k | 3.19k | $0.2628 | 35s |

## Signals
- Cache hit ratio (cache read / all input): 94.49%
- Output share of cost: 36.11%
- Cache write share of input tokens: 5.51%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): implementer “T3 a2: fix office data findings” ×2; reviewer “T3 review: office data” ×2; reviewer “T4a review: office page” ×2; security-reviewer “T3 security review: office data” ×2; security-reviewer “T4a security review” ×2

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2b7dabc+dirty → dfaf4d7+dirty → d3f1af6+dirty → b26d5b5+dirty → 1ab1477+dirty → 1c58c7f+dirty | 1 | $0.2497 | 0 | - | 9 | - | 178.3k | 8 | 0 | 0 | - |
| 2b7dabc+dirty | 1 | $0.1101 | 0 | - | 2 | - | 170.21k | 1 | 0 | 0 | - |
| b3ccc6e+dirty | 1 | $10.2421 | 0 | - | 79 | - | 176.86k | 40 | 0 | 1 | 205 |
| 60042e3+dirty | 1 | $1.0396 | 0 | - | 18 | - | 56.66k | 10 | 0 | 0 | - |
| 60042e3+dirty → ba39399+dirty → 2ca7447+dirty → 10a2551+dirty | 1 | $12.1243 | 10 | $1.2124 | 62 | 6 | 105.19k | 33 | 0 | 23 | 106 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 2b7dabc+dirty → dfaf4d7+dirty → d3f1af6+dirty → b26d5b5+dirty → 1ab1477+dirty → 1c58c7f+dirty | 1 | $0.2497 | 0 | 0 | - | - | - | 0% | - | - | - |
| 2b7dabc+dirty | 1 | $0.1101 | 0 | 0 | - | - | - | 0% | - | - | - |
| b3ccc6e+dirty | 1 | $10.2421 | 0 | 0 | - | - | - | 0% | - | - | - |
| 60042e3+dirty | 1 | $1.0396 | 0 | 0 | - | - | - | 0% | - | - | - |
| 60042e3+dirty → ba39399+dirty → 2ca7447+dirty → 10a2551+dirty | 1 | $12.1243 | 5 | 1147 | $2.4249 | $1.057 | 40% | 13.87% | $0.5915 | 0% | 5957s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 60042e3+dirty → 60042e3+dirty → ba39399+dirty → 2ca7447+dirty → 10a2551+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| f1c3b015 | 2026-11-26T14:11 | 2b7dabc+dirty → dfaf4d7+dirty → d3f1af6+dirty → b26d5b5+dirty → 1ab1477+dirty → 1c58c7f+dirty | $0.2497 | $0 | 0 | 9 | 8 | 0 |
| 153a1daf | 2026-11-26T14:12 | 2b7dabc+dirty | $0.1101 | $0 | 0 | 2 | 1 | 0 |
| 0f9f49a2 | 2026-11-30T16:47 | b3ccc6e+dirty | $9.6955 | $0.5466 | 4 | 79 | 40 | 0 |
| 690a2247 | 2026-11-30T18:03 | 60042e3+dirty | $1.0396 | $0 | 0 | 18 | 10 | 0 |
| f0650a15 | 2026-11-30T18:04 | 60042e3+dirty → ba39399+dirty → 2ca7447+dirty → 10a2551+dirty | $2.9574 | $9.1669 | 23 | 62 | 33 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-11-26T14:11:11Z · until -_
