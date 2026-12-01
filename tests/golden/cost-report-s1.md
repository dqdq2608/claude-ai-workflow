# Cost report — /proj

Generated T · Sessions: 2 · Period: 2026-01-01T00:00:00Z → 2026-01-02T00:10:00Z

**Total: $9** · Main agent: $6 · Subagents: $3 (4 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 2 | claude-sonnet-5-5 | 4 | 0 | 0 | 0 | 600k | $6 | $3 | 66.67% |
| implementer | 4 | claude-sonnet-5-5 | 4 | 0 | 0 | 0 | 300k | $3 | $0.75 | 33.33% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-sonnet-5-5 | 6 | 8 | 0 | 900k | $9 | 100% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| implementer | T1 a1: x | 1 | rejected | claude-sonnet-5-5 | 1 | 0 | 100k | $1 | 0s |
| implementer | T1 a2: x | 2 | completed | claude-sonnet-5-5 | 1 | 0 | 100k | $1 | 0s |
| implementer | T1: y | 1 | - | claude-sonnet-5-5 | 1 | 0 | 50k | $0.5 | 0s |
| implementer | T2 attempt 2: z | 2 | blocked | claude-sonnet-5-5 | 1 | 0 | 50k | $0.5 | 0s |

## Signals
- Cache hit ratio (cache read / all input): -
- Output share of cost: 100%
- Cache write share of input tokens: -
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): implementer “T1 a1: x” ×2

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| A1 | 1 | $6 | 2 | $3 | 2 | 1 | 0 | 0 | 0 | 0 | - |
| B1 | 1 | $3 | 2 | $1.5 | 2 | 1 | 0 | 0 | 0 | 0 | - |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| A1 | 1 | $6 | 4 | 200 | $1.5 | $3 | 75% | 16.67% | $1 | 25% | 900s |
| B1 | 1 | $3 | 4 | 200 | $0.75 | $1.5 | 100% | 0% | $0.5 | 0% | 450s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** A1 → B1: better

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| sA | 2026-01-01T00:00 | A1 | $4 | $2 | 2 | 2 | 0 | 0 |
| sB | 2026-01-02T00:00 | B1 | $2 | $1 | 2 | 2 | 0 | 0 |

_Prices: lib/prices.json (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._
