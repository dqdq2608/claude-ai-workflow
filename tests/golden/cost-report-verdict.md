# Cost report — /proj

Generated T · Sessions: 2 · Period: 2026-01-01T00:00:00Z → 2026-01-02T00:00:00Z

**Total: $19** · Main agent: $19 · Subagents: $0 (0 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 2 | claude-sonnet-5-5 | 4 | 0 | 0 | 0 | 1.9M | $19 | $9.5 | 100% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-sonnet-5-5 | 2 | 4 | 0 | 1.9M | $19 | 100% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|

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
| A1 | 1 | $10 | 0 | - | 2 | - | 0 | 0 | 0 | 0 | - |
| B1 | 1 | $9 | 0 | - | 2 | - | 0 | 0 | 0 | 0 | - |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| A1 | 1 | $10 | 20 | 200 | $0.5 | $5 | 100% | 0% | $0.5 | 0% | 180s |
| B1 | 1 | $9 | 20 | 200 | $0.45 | $4.5 | 95% | 0% | $0.45 | 0% | 180s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** A1 → B1: better

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| sA | 2026-01-01T00:00 | A1 | $10 | $0 | 0 | 2 | 0 | 0 |
| sB | 2026-01-02T00:00 | B1 | $9 | $0 | 0 | 2 | 0 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._
