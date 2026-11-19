# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-11-19T04:04:59Z · Sessions: 5 · Period: 2026-11-18T14:44:05.782Z → 2026-11-19T04:03:34.565Z

**Total: $20.5866** · Main agent: $13.6793 · Subagents: $6.9073 (24 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 5 | claude-opus-5-5, claude-sonnet-5-5 | 289 | 686 | 579.31k | 30.37M | 228.64k | $13.6793 | $2.7359 | 66.45% |
| implementer | 11 | claude-opus-5-5, claude-sonnet-5-5 | 63 | 126 | 485.78k | 1.95M | 95.14k | $3.681 | $0.3346 | 17.88% |
| reviewer | 9 | claude-opus-5-5 | 67 | 134 | 227.08k | 1.41M | 59.31k | $2.6035 | $0.2893 | 12.65% |
| architect-reviewer | 1 | claude-opus-5-5 | 6 | 12 | 38.77k | 118.42k | 10.56k | $0.4288 | $0.4288 | 2.08% |
| test-strategist | 1 | claude-sonnet-5-5 | 3 | 6 | 26.54k | 36.21k | 4.21k | $0.1121 | $0.1121 | 0.54% |
| requirements-critic | 1 | claude-sonnet-5-5 | 2 | 4 | 22.12k | 10.91k | 1.64k | $0.0728 | $0.0728 | 0.35% |
| Explore | 1 | claude-haiku-5-5 | 5 | 10 | 39.58k | 123.05k | 5.75k | $0.0091 | $0.0091 | 0.04% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 19 | 328 | 26.54M | 323.35k | $17.7454 | 86.2% |
| claude-sonnet-5-5 | 9 | 102 | 7.36M | 76.16k | $2.8321 | 13.76% |
| claude-haiku-5-5 | 1 | 5 | 123.05k | 5.75k | $0.0091 | 0.04% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| implementer | T1 a3: pr-status.sh fixes | 3 | completed | claude-opus-5-5 | 7 | 285.46k | 22.86k | $0.8152 | 232s |
| reviewer | T1 review 2: pr-status.sh | 1 | rejected | claude-opus-5-5 | 16 | 475.35k | 15.68k | $0.5894 | 187s |
| implementer | T1 a2: fix pr-status findings | 2 | completed | claude-opus-5-5 | 5 | 159.51k | 14.68k | $0.5885 | 151s |
| implementer | T1 a4: fix 4 findings | 4 | completed | claude-opus-5-5 | 6 | 209.92k | 12.69k | $0.5535 | 136s |
| architect-reviewer | Architecture review of PR/docs plan | 1 | verified | claude-opus-5-5 | 6 | 118.42k | 10.56k | $0.4288 | 116s |
| reviewer | T1 review 3: pr-status.sh | 1 | rejected | claude-opus-5-5 | 11 | 249.72k | 10.34k | $0.4091 | 183s |
| reviewer | T3 review: docs-check.sh | 1 | rejected | claude-opus-5-5 | 9 | 193.66k | 8.64k | $0.364 | 102s |
| implementer | T3 a2: fix docs-check findings | 2 | completed | claude-opus-5-5 | 6 | 177.24k | 5.88k | $0.3587 | 70s |
| implementer | T4 a2: fix SKILL.md findings | 2 | completed | claude-opus-5-5 | 5 | 153.87k | 5.01k | $0.3237 | 44s |
| reviewer | T1 review: pr-status.sh | 1 | rejected | claude-opus-5-5 | 7 | 127.36k | 7.68k | $0.2879 | 90s |

## Signals
- Cache hit ratio (cache read / all input): 95.99%
- Output share of cost: 35.13%
- Cache write share of input tokens: 4%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): implementer “T1 a4: fix 4 findings” ×5; implementer “T3 a2: fix docs-check findings” ×2; implementer “T4 a1: feature-workflow SKILL.md” ×2; reviewer “T1 review: pr-status.sh” ×4; reviewer “T3 review: docs-check.sh” ×2; reviewer “T4 review: SKILL.md” ×2

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 4b5db81+dirty | 1 | $2.5246 | 0 | - | 64 | - | 86.07k | 43 | 0 | 0 | - |
| 21c3287+dirty | 1 | $4.9107 | 0 | - | 87 | - | 126.84k | 58 | 0 | 0 | - |
| 3fe2e22+dirty | 1 | $4.5385 | 0 | - | 58 | - | 110.43k | 33 | 0 | 3 | 2027 |
| 115748b+dirty | 1 | $0.7225 | 0 | - | 17 | - | 63.25k | 8 | 0 | 0 | - |
| 115748b+dirty → 91a63c9+dirty | 1 | $7.8902 | 11 | $0.7173 | 63 | 6 | 100.81k | 23 | 0 | 2 | 892 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 4b5db81+dirty | 1 | $2.5246 | 0 | 0 | - | - | - | 0% | - | - | - |
| 21c3287+dirty | 1 | $4.9107 | 0 | 0 | - | - | - | 0% | - | - | - |
| 3fe2e22+dirty | 1 | $4.5385 | 0 | 0 | - | - | - | 0% | - | - | - |
| 115748b+dirty | 1 | $0.7225 | 0 | 0 | - | - | - | 0% | - | - | - |
| 115748b+dirty → 91a63c9+dirty | 1 | $7.8902 | 5 | 544 | $1.578 | $1.4504 | 40% | 55.81% | $0.3211 | 0% | 686s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 115748b+dirty → 115748b+dirty → 91a63c9+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| 569f8177 | 2026-11-18T14:44 | 4b5db81+dirty | $2.5246 | $0 | 0 | 64 | 43 | 0 |
| 236fd880 | 2026-11-18T16:39 | 21c3287+dirty | $4.9107 | $0 | 0 | 87 | 58 | 0 |
| e71c8da8 | 2026-11-19T02:26 | 3fe2e22+dirty | $3.9157 | $0.6228 | 4 | 58 | 33 | 0 |
| bc7ae2fc | 2026-11-19T03:07 | 115748b+dirty | $0.7225 | $0 | 0 | 17 | 8 | 0 |
| 9c7e8223 | 2026-11-19T03:07 | 115748b+dirty → 91a63c9+dirty | $1.6057 | $6.2845 | 20 | 63 | 23 | 0 |

_Prices: lib/pricing.jq (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-11-18T14:31:28Z · until -_
