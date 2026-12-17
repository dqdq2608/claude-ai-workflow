# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-12-17T10:56:02Z · Sessions: 7 · Period: 2026-12-16T07:23:44.773Z → 2026-12-17T10:55:20.816Z

**Total: $14.3412** · Main agent: $10.0275 · Subagents: $4.3137 (20 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 7 | claude-opus-5-5, claude-sonnet-5-5 | 156 | 388 | 921.27k | 12.66M | 125.04k | $10.0275 | $1.4325 | 69.92% |
| general-purpose | 2 | claude-opus-5-5 | 25 | 54 | 213.84k | 1.88M | 25.7k | $1.9595 | $0.9797 | 13.66% |
| implementer | 8 | claude-sonnet-5-5 | 45 | 90 | 383.68k | 1.77M | 34.04k | $1.4768 | $0.1846 | 10.3% |
| reviewer | 4 | claude-opus-5-5, claude-sonnet-5-5 | 17 | 34 | 114.28k | 307.81k | 14.9k | $0.6177 | $0.1544 | 4.31% |
| test-strategist | 1 | claude-sonnet-5-5 | 5 | 10 | 32.57k | 99.01k | 5.1k | $0.1424 | $0.1424 | 0.99% |
| requirements-critic | 1 | claude-sonnet-5-5 | 4 | 8 | 24.87k | 59.73k | 2.79k | $0.096 | $0.096 | 0.67% |
| runner | 3 | claude-haiku-5-5 | 9 | 18 | 67.39k | 88.72k | 4.01k | $0.0113 | $0.0038 | 0.08% |
| Explore | 1 | claude-haiku-5-5 | 7 | 14 | 43.1k | 196.5k | 5.04k | $0.0099 | $0.0099 | 0.07% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 7 | 145 | 11.81M | 126.55k | $9.9143 | 69.13% |
| claude-sonnet-5-5 | 16 | 107 | 4.97M | 81.03k | $4.4057 | 30.72% |
| claude-haiku-5-5 | 4 | 16 | 285.22k | 9.05k | $0.0212 | 0.15% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| general-purpose |  | 1 | - | claude-opus-5-5 | 16 | 1.27M | 15.47k | $1.1331 | 157s |
| general-purpose | /code-review medium 20 | 1 | rejected | claude-opus-5-5 | 9 | 612.4k | 10.23k | $0.8264 | 91s |
| implementer | Fix 3 PR #19 review findings | 1 | completed | claude-sonnet-5-5 | 11 | 598.66k | 12.78k | $0.359 | 271s |
| reviewer | T1 review | 1 | verified | claude-opus-5-5 | 6 | 135.47k | 4.67k | $0.3043 | 203s |
| implementer | T1 a1: suite rules in prose | 1 | completed | claude-sonnet-5-5 | 8 | 417k | 7.29k | $0.2844 | 352s |
| implementer | T2 a1: docs-check rule (f) | 1 | completed | claude-sonnet-5-5 | 7 | 245.64k | 3.71k | $0.1924 | 337s |
| reviewer | Review PR #19 fixes | 1 | rejected | claude-sonnet-5-5 | 5 | 97.85k | 6.4k | $0.1585 | 117s |
| implementer | PR-fix a1: code-review findings F1–F5 | 1 | completed | claude-sonnet-5-5 | 5 | 147.91k | 3.3k | $0.1528 | 27s |
| implementer | Close two remaining token log leaks | 1 | completed | claude-sonnet-5-5 | 4 | 122.23k | 3.87k | $0.149 | 54s |
| implementer | T3 a1: change record 19 | 1 | completed | claude-sonnet-5-5 | 5 | 144.37k | 2.3k | $0.147 | 179s |

## Signals
- Cache hit ratio (cache read / all input): 90.45%
- Output share of cost: 23.33%
- Cache write share of input tokens: 9.55%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): implementer “T3 a1: change record” ×2

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 00c15d7+dirty → 7cd5005+dirty | 2 | $5.2046 | 1 | $5.2046 | 48 | 48 | 79.6k | 34 | 0 | 1 | 96 |
| df18c3d+dirty | 1 | $1.0024 | 2 | $0.5012 | 11 | 6 | 43.6k | 7 | 0 | 4 | 96 |
| 6a1dc78+dirty | 2 | $5.0789 | 0 | - | 72 | - | 95.67k | 48 | 0 | 0 | - |
| 688ccce+dirty | 1 | $0.8516 | 0 | - | 8 | - | 49.2k | 4 | 0 | 0 | - |
| 688ccce+dirty → 9e59266+dirty | 1 | $2.2036 | 5 | $0.4407 | 17 | 3 | 63.43k | 13 | 0 | 10 | 96 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 00c15d7+dirty → 7cd5005+dirty | 2 | $5.2046 | 2 | 650 | $2.6023 | $0.8007 | 100% | 0% | $1.5462 | 0% | 74572s |
| df18c3d+dirty | 1 | $1.0024 | 2 | 1223 | $0.5012 | $0.082 | 50% | 0% | $0.1303 | 0% | 323s |
| 6a1dc78+dirty | 2 | $5.0789 | 0 | 0 | - | - | - | 0% | - | - | - |
| 688ccce+dirty | 1 | $0.8516 | 0 | 0 | - | - | - | 0% | - | - | - |
| 688ccce+dirty → 9e59266+dirty | 1 | $2.2036 | 3 | 168 | $0.7345 | $1.3117 | 100% | 6.67% | $0.3308 | 0% | 6675s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 688ccce+dirty → 688ccce+dirty → 9e59266+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| 1b1a7aca | 2026-12-16T07:23 | 00c15d7+dirty → 7cd5005+dirty | $1.1242 | $0.1528 | 1 | 14 | 15 | 0 |
| 0627699f | 2026-12-16T07:24 | 00c15d7+dirty → 7cd5005+dirty | $1.9682 | $1.9595 | 2 | 34 | 19 | 0 |
| f9f0a0e0 | 2026-12-17T03:51 | df18c3d+dirty | $0.2605 | $0.7419 | 4 | 11 | 7 | 0 |
| 54456bf6 | 2026-12-17T04:32 | 6a1dc78+dirty | $1.6471 | $0 | 0 | 23 | 16 | 0 |
| 92eff4ba | 2026-12-17T04:48 | 6a1dc78+dirty | $3.1835 | $0.2483 | 3 | 49 | 32 | 0 |
| a82ca675 | 2026-12-17T05:21 | 688ccce+dirty | $0.8516 | $0 | 0 | 8 | 4 | 0 |
| 7699be78 | 2026-12-17T05:21 | 688ccce+dirty → 9e59266+dirty | $0.9924 | $1.2112 | 10 | 17 | 13 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-12-16T07:23:43Z · until -_
