# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-12-01T05:22:49Z · Sessions: 6 · Period: 2026-12-01T02:21:06.601Z → 2026-12-01T05:22:16.461Z

**Total: $9.4761** · Main agent: $7.2935 · Subagents: $2.1826 (14 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 6 | claude-opus-5-5, claude-sonnet-5-5 | 167 | 378 | 658.05k | 15.92M | 134.68k | $7.2935 | $1.2156 | 76.97% |
| implementer | 9 | claude-sonnet-5-5 | 50 | 100 | 330.43k | 1.58M | 24.86k | $1.2329 | $0.137 | 13.01% |
| architect-reviewer | 1 | claude-opus-5-5 | 8 | 16 | 43.78k | 192.87k | 7.83k | $0.4141 | $0.4141 | 4.37% |
| reviewer | 2 | claude-opus-5-5 | 7 | 14 | 45.38k | 84.77k | 3.75k | $0.319 | $0.1595 | 3.37% |
| test-strategist | 1 | claude-sonnet-5-5 | 6 | 12 | 34.49k | 128.97k | 5.2k | $0.1512 | $0.1512 | 1.6% |
| requirements-critic | 1 | claude-sonnet-5-5 | 2 | 4 | 19.8k | 11.4k | 1.47k | $0.0654 | $0.0654 | 0.69% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-sonnet-5-5 | 16 | 183 | 12.35M | 107.77k | $5.2984 | 55.91% |
| claude-opus-5-5 | 4 | 57 | 5.57M | 70.02k | $4.1777 | 44.09% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| architect-reviewer | Architecture review prototype plan | 1 | agree-with-changes | claude-opus-5-5 | 8 | 192.87k | 7.83k | $0.4141 | 79s |
| implementer | T5 a1: cost-report --since overlap warning | 1 | completed | claude-sonnet-5-5 | 10 | 429.54k | 7.03k | $0.2486 | 65s |
| implementer | T2 a1: feature-workflow prototype+matrix | 1 | completed | claude-sonnet-5-5 | 9 | 336.8k | 4.73k | $0.2035 | 34s |
| reviewer | Review T2 SKILL prototype+matrix | 1 | verified | claude-opus-5-5 | 4 | 55.63k | 2.2k | $0.1901 | 21s |
| test-strategist | Test strategy prototype plan | 1 | verified | claude-sonnet-5-5 | 6 | 128.97k | 5.2k | $0.1512 | 40s |
| reviewer | Review T3 PROTOCOL + policy | 1 | verified | claude-opus-5-5 | 3 | 29.14k | 1.55k | $0.1288 | 14s |
| implementer | T3 a1: PROTOCOL + policy prototype exception | 1 | completed | claude-sonnet-5-5 | 5 | 133.56k | 2.27k | $0.1288 | 15s |
| implementer | T8 a1: active-plan header Status only | 1 | completed | claude-sonnet-5-5 | 4 | 102.66k | 1.81k | $0.1243 | 16s |
| implementer | T7 a1: planning-policy regression test | 1 | completed | claude-sonnet-5-5 | 5 | 144.96k | 2.96k | $0.1155 | 20s |
| implementer | T1 a1: prototyper agent + README row | 1 | completed | claude-sonnet-5-5 | 4 | 96.57k | 1.58k | $0.1135 | 12s |

## Signals
- Cache hit ratio (cache read / all input): 94.05%
- Output share of cost: 26.15%
- Cache write share of input tokens: 5.94%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): none

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 60042e3+dirty → ba39399+dirty → 2ca7447+dirty → 10a2551+dirty → cbc1c59+dirty | 1 | $1.0087 | 0 | - | 12 | - | 156.06k | 10 | 0 | 0 | - |
| 60042e3+dirty | 1 | $0.8987 | 0 | - | 38 | - | 88.43k | 24 | 0 | 0 | - |
| 36ca872+dirty → d597e4b+dirty | 1 | $0.914 | 0 | - | 43 | - | 69.99k | 36 | 0 | 0 | - |
| d06da8d+dirty | 1 | $4.0752 | 0 | - | 42 | - | 125.95k | 25 | 0 | 0 | - |
| a955e69+dirty | 2 | $2.5795 | 9 | $0.2866 | 32 | 4 | 74.45k | 20 | 0 | 11 | 96 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 60042e3+dirty → ba39399+dirty → 2ca7447+dirty → 10a2551+dirty → cbc1c59+dirty | 1 | $1.0087 | 1 | 141 | $1.0087 | $0.7154 | 100% | 0% | $1.0087 | 0% | 6561s |
| 60042e3+dirty | 1 | $0.8987 | 0 | 0 | - | - | - | 0% | - | - | - |
| 36ca872+dirty → d597e4b+dirty | 1 | $0.914 | 0 | 0 | - | - | - | 0% | - | - | - |
| d06da8d+dirty | 1 | $4.0752 | 0 | 0 | - | - | - | 0% | - | - | - |
| a955e69+dirty | 2 | $2.5795 | 8 | 239 | $0.3224 | $1.0793 | 100% | 0% | $0.1284 | 0% | 50s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** d06da8d+dirty → a955e69+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| f0650a15 | 2026-12-01T02:21 | 60042e3+dirty → ba39399+dirty → 2ca7447+dirty → 10a2551+dirty → cbc1c59+dirty | $1.0087 | $0 | 0 | 12 | 10 | 0 |
| 690a2247 | 2026-12-01T02:22 | 60042e3+dirty | $0.8987 | $0 | 0 | 38 | 24 | 0 |
| 27225ce7 | 2026-12-01T04:21 | 36ca872+dirty → d597e4b+dirty | $0.914 | $0 | 0 | 43 | 36 | 0 |
| bd6864c7 | 2026-12-01T04:46 | d06da8d+dirty | $3.4446 | $0.6306 | 3 | 42 | 25 | 0 |
| 2b34e044 | 2026-12-01T05:15 | a955e69+dirty | $0.1895 | $0 | 0 | 5 | 2 | 0 |
| 24eb1c9a | 2026-12-01T05:16 | a955e69+dirty | $0.8381 | $1.5519 | 11 | 27 | 18 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-12-01T02:21:00Z · until -_
