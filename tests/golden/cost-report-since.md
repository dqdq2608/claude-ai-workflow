# Cost report — /proj

Generated T · Sessions: 1 · Period: 2026-01-02T00:00:00Z → 2026-01-02T00:10:00Z

**Total: $3** · Main agent: $2 · Subagents: $1 (2 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 1 | claude-sonnet-5-5 | 2 | 0 | 0 | 0 | 200k | $2 | $2 | 66.67% |
| implementer | 2 | claude-sonnet-5-5 | 2 | 0 | 0 | 0 | 100k | $1 | $0.5 | 33.33% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-sonnet-5-5 | 3 | 4 | 0 | 300k | $3 | 100% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| implementer | T1: y | 1 | - | claude-sonnet-5-5 | 1 | 0 | 50k | $0.5 | 0s |
| implementer | T2 attempt 2: z | 2 | blocked | claude-sonnet-5-5 | 1 | 0 | 50k | $0.5 | 0s |

## Signals
- Cache hit ratio (cache read / all input): -
- Output share of cost: 100%
- Cache write share of input tokens: -
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): none

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| B1 | 1 | $3 | 2 | $1.5 | 2 | 1 | 0 | 0 | 0 | 0 | - |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| B1 | 1 | $3 | 4 | 200 | $0.75 | $1.5 | 100% | 0% | $0.5 | 0% | 450s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** no verdict (needs two workflow versions)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| sB | 2026-01-02T00:00 | B1 | $2 | $1 | 2 | 2 | 0 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-01-02T00:00:00Z · until -_
