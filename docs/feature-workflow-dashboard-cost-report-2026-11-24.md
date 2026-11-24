# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-11-24T09:45:41Z · Sessions: 6 · Period: 2026-11-23T04:11:33.752Z → 2026-11-24T09:44:43.803Z

**Total: $16.6295** · Main agent: $8.1712 · Subagents: $8.4583 (25 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 6 | <synthetic>, claude-opus-5-5, claude-sonnet-5-5 | 132 | 340 | 529.32k | 13.93M | 142.41k | $8.1712 | $1.3619 | 49.14% |
| implementer | 9 | claude-opus-5-5, claude-sonnet-5-5 | 111 | 222 | 521.67k | 5.88M | 133.28k | $4.1527 | $0.4614 | 24.97% |
| reviewer | 9 | <synthetic>, claude-opus-5-5 | 55 | 108 | 248.91k | 1.11M | 41.51k | $2.2961 | $0.2551 | 13.81% |
| architect-reviewer | 1 | claude-opus-5-5 | 15 | 34 | 120.65k | 514.97k | 13.84k | $0.9831 | $0.9831 | 5.91% |
| security-reviewer | 3 | <synthetic>, claude-opus-5-5 | 11 | 20 | 73.98k | 124.01k | 11.12k | $0.6172 | $0.2057 | 3.71% |
| test-strategist | 1 | claude-sonnet-5-5 | 9 | 24 | 77.29k | 210.16k | 8.24k | $0.2967 | $0.2967 | 1.78% |
| requirements-critic | 1 | claude-sonnet-5-5 | 4 | 10 | 28.27k | 60.33k | 2.6k | $0.1027 | $0.1027 | 0.62% |
| Explore | 1 | claude-haiku-5-5 | 5 | 10 | 46.7k | 128.8k | 5.21k | $0.0097 | $0.0097 | 0.06% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 20 | 201 | 13.53M | 204.4k | $12.2218 | 73.49% |
| claude-sonnet-5-5 | 10 | 136 | 8.3M | 148.59k | $4.3979 | 26.45% |
| claude-haiku-5-5 | 1 | 5 | 128.8k | 5.21k | $0.0097 | 0.06% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| implementer | T6 a2: fix review findings | 2 | completed | claude-opus-5-5 | 25 | 1.55M | 26.47k | $1.2269 | 475s |
| architect-reviewer | Architecture review dashboard plan | 1 | rejected | claude-opus-5-5 | 15 | 514.97k | 13.84k | $0.9831 | 868s |
| implementer | T6 a1: dashboard --serve live | 1 | completed | claude-sonnet-5-5 | 16 | 984.3k | 30.41k | $0.5922 | 330s |
| implementer | T5 a1: static HTML dashboard | 1 | completed | claude-sonnet-5-5 | 13 | 846.29k | 29.09k | $0.5672 | 229s |
| implementer | T2 a1: time-versioned price_at | 1 | completed | claude-sonnet-5-5 | 21 | 1.22M | 12.61k | $0.429 | 165s |
| implementer | T1 a2: fix review findings | 2 | completed | claude-opus-5-5 | 6 | 195.26k | 5.24k | $0.3645 | 55s |
| reviewer | T6 a2 re-review | 2 | verified | claude-opus-5-5 | 6 | 127.83k | 7.13k | $0.3574 | 107s |
| reviewer | T6 review: serve | 1 | rejected | claude-opus-5-5 | 7 | 167.78k | 6.64k | $0.3441 | 89s |
| reviewer | T1 review: update-prices | 1 | rejected | claude-opus-5-5 | 8 | 167.26k | 7.11k | $0.3361 | 79s |
| implementer | T1 a1: prices.json + update-prices.sh | 1 | completed | claude-sonnet-5-5 | 11 | 439.33k | 14.71k | $0.3229 | 113s |

## Signals
- Cache hit ratio (cache read / all input): 93.02%
- Output share of cost: 33.53%
- Cache write share of input tokens: 6.98%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): implementer “T1 a2: fix review findings” ×2; implementer “T6 a2: fix review findings” ×2; reviewer “T1 a2 re-review” ×2; reviewer “T6 a2 re-review” ×3; security-reviewer “T6 security review” ×3

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 217013b+dirty → 0ad3985+dirty | 1 | $0.1067 | 0 | - | 8 | - | 87.19k | 7 | 0 | 0 | - |
| 217013b+dirty | 1 | $0.2358 | 0 | - | 8 | - | 67.13k | 4 | 0 | 0 | - |
| 86db1d6+dirty | 2 | $6.8824 | 0 | - | 66 | - | 134.92k | 27 | 0 | 7 | 1437 |
| 88a64f0+dirty | 1 | $0.7453 | 0 | - | 9 | - | 45.4k | 4 | 0 | 0 | - |
| 88a64f0+dirty → c644887+dirty | 1 | $8.6592 | 9 | $0.9621 | 41 | 5 | 82.59k | 19 | 0 | 20 | 92 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 217013b+dirty → 0ad3985+dirty | 1 | $0.1067 | 5 | 618 | $0.0213 | $0.0173 | 40% | 0% | $0.0213 | 0% | 76s |
| 217013b+dirty | 1 | $0.2358 | 0 | 0 | - | - | - | 0% | - | - | - |
| 86db1d6+dirty | 2 | $6.8824 | 0 | 0 | - | - | - | 0% | - | - | - |
| 88a64f0+dirty | 1 | $0.7453 | 0 | 0 | - | - | - | 0% | - | - | - |
| 88a64f0+dirty → c644887+dirty | 1 | $8.6592 | 6 | 1271 | $1.4432 | $0.6813 | 66.67% | 33.94% | $0.2655 | 0% | 2278s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 88a64f0+dirty → 88a64f0+dirty → c644887+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| 772cbcde | 2026-11-23T04:11 | 217013b+dirty → 0ad3985+dirty | $0.1067 | $0 | 0 | 8 | 7 | 0 |
| 2a0df5c6 | 2026-11-23T04:11 | 217013b+dirty | $0.2358 | $0 | 0 | 8 | 4 | 0 |
| 4e71b31b | 2026-11-23T04:28 | 86db1d6+dirty | $0.5126 | $0 | 0 | 8 | 7 | 0 |
| 5f18ef21 | 2026-11-24T05:08 | 86db1d6+dirty | $4.9776 | $1.3923 | 4 | 58 | 20 | 0 |
| 9b4fa3bc | 2026-11-24T05:57 | 88a64f0+dirty | $0.7453 | $0 | 0 | 9 | 4 | 0 |
| 0c183dd9 | 2026-11-24T05:57 | 88a64f0+dirty → c644887+dirty | $1.5931 | $7.0661 | 21 | 41 | 19 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-11-23T04:11:31Z · until -_
