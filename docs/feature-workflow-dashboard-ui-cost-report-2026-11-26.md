# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-11-26T14:11:11Z · Sessions: 4 · Period: 2026-11-24T09:45:43.282Z → 2026-11-26T14:10:35.513Z

**Total: $19.126** · Main agent: $12.5011 · Subagents: $6.6249 (19 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 4 | claude-opus-5-5, claude-sonnet-5-5 | 177 | 426 | 1.14M | 19.4M | 137.83k | $12.5011 | $3.1253 | 65.36% |
| implementer | 6 | claude-opus-5-5, claude-sonnet-5-5 | 76 | 152 | 347.41k | 3.84M | 79.4k | $3.0365 | $0.5061 | 15.88% |
| security-reviewer | 5 | claude-opus-5-5 | 49 | 100 | 156.55k | 977.39k | 45.98k | $1.8983 | $0.3797 | 9.93% |
| reviewer | 4 | claude-opus-5-5 | 30 | 60 | 111.52k | 576.6k | 24.04k | $1.154 | $0.2885 | 6.03% |
| test-strategist | 2 | claude-sonnet-5-5 | 11 | 26 | 74.86k | 223.4k | 16.68k | $0.3763 | $0.1882 | 1.97% |
| requirements-critic | 2 | claude-sonnet-5-5 | 7 | 14 | 41.7k | 72.96k | 4.82k | $0.1597 | $0.0799 | 0.84% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 15 | 227 | 14.79M | 188.13k | $14.2856 | 74.69% |
| claude-sonnet-5-5 | 8 | 123 | 10.3M | 120.63k | $4.8405 | 25.31% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| implementer | T3 a4: C′ Logs view hardening | 4 | completed | claude-opus-5-5 | 20 | 1.07M | 14.95k | $0.8585 | 240s |
| implementer | T3 a1: Logs view in dashboard | 1 | completed | claude-sonnet-5-5 | 22 | 1.55M | 29.09k | $0.6773 | 257s |
| implementer | T3 a3: fix S4+S5 redaction | 3 | completed | claude-opus-5-5 | 13 | 493.06k | 8.86k | $0.5092 | 177s |
| security-reviewer | T3 a3 security re-review | 3 | verified | claude-opus-5-5 | 13 | 269.43k | 11.8k | $0.4467 | 216s |
| security-reviewer | T3 security review | 1 | verified | claude-opus-5-5 | 10 | 210.6k | 9.86k | $0.3909 | 102s |
| security-reviewer | Security review: logs view plan | 1 | verified | claude-opus-5-5 | 7 | 130.36k | 8.35k | $0.3834 | 192s |
| implementer | T1 a1: dashboard sidebar UI | 1 | completed | claude-sonnet-5-5 | 8 | 350.5k | 19k | $0.3805 | 132s |
| implementer | T3 a2: fix quoted-key redaction | 2 | completed | claude-opus-5-5 | 8 | 256.37k | 5.99k | $0.3805 | 126s |
| security-reviewer | T3 a2 security re-review | 2 | verified | claude-opus-5-5 | 12 | 246.08k | 7.98k | $0.3562 | 135s |
| reviewer | T3 a4 review (acceptance) | 4 | verified | claude-opus-5-5 | 8 | 176.02k | 6.94k | $0.3324 | 124s |

## Signals
- Cache hit ratio (cache read / all input): 93.06%
- Output share of cost: 25.98%
- Cache write share of input tokens: 6.94%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): implementer “T3 a3: fix S4+S5 redaction” ×4; reviewer “T3 a4 review (acceptance)” ×4; security-reviewer “T3 a2 security re-review” ×4

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 88a64f0+dirty → c644887+dirty | 1 | $0.0745 | 0 | - | 3 | - | 134.1k | 2 | 0 | 0 | - |
| 88a64f0+dirty | 1 | $2.8845 | 0 | - | 41 | - | 105.15k | 18 | 0 | 3 | 1283 |
| 2b7dabc+dirty | 1 | $7.2894 | 0 | - | 61 | - | 114.45k | 28 | 0 | 5 | 1313 |
| 2b7dabc+dirty → dfaf4d7+dirty → d3f1af6+dirty → b26d5b5+dirty → 1ab1477+dirty → 1c58c7f+dirty | 1 | $8.8775 | 6 | $1.4796 | 72 | 12 | 106.95k | 30 | 0 | 7 | 201 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 88a64f0+dirty → c644887+dirty | 1 | $0.0745 | 0 | 0 | - | - | - | 0% | - | - | - |
| 88a64f0+dirty | 1 | $2.8845 | 0 | 0 | - | - | - | 0% | - | - | - |
| 2b7dabc+dirty | 1 | $7.2894 | 0 | 0 | - | - | - | 0% | - | - | - |
| 2b7dabc+dirty → dfaf4d7+dirty → d3f1af6+dirty → b26d5b5+dirty → 1ab1477+dirty → 1c58c7f+dirty | 1 | $8.8775 | 4 | 314 | $2.2194 | $2.8272 | 0% | 41.87% | $0.793 | 0% | 45736s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 2b7dabc+dirty → 2b7dabc+dirty → dfaf4d7+dirty → d3f1af6+dirty → b26d5b5+dirty → 1ab1477+dirty → 1c58c7f+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| 0c183dd9 | 2026-11-24T09:45 | 88a64f0+dirty → c644887+dirty | $0.0745 | $0 | 0 | 3 | 2 | 0 |
| 9b4fa3bc | 2026-11-24T09:46 | 88a64f0+dirty | $2.6768 | $0.2077 | 2 | 41 | 18 | 0 |
| 153a1daf | 2026-11-24T11:21 | 2b7dabc+dirty | $6.5777 | $0.7117 | 3 | 61 | 28 | 0 |
| f1c3b015 | 2026-11-24T11:21 | 2b7dabc+dirty → dfaf4d7+dirty → d3f1af6+dirty → b26d5b5+dirty → 1ab1477+dirty → 1c58c7f+dirty | $3.1721 | $5.7055 | 14 | 72 | 30 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-11-24T09:45:41Z · until -_
