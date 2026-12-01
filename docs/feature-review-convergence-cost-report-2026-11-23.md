# Cost report — /home/dqdq/claude-ai-workflow

Generated 2026-11-23T04:11:31Z · Sessions: 14 · Period: 2026-11-18T14:31:28.479Z → 2026-11-23T04:10:42.878Z

**Total: $35.0349** · Main agent: $26.4452 · Subagents: $8.5897 (36 runs)

## By agent
| Agent | Runs | Model(s) | API calls | in | cache write | cache read | out | $ | $/run | % of total |
|---|---|---|---|---|---|---|---|---|---|---|
| main | 14 | <synthetic>, claude-opus-5-5, claude-sonnet-5-5 | 526 | 1.24k | 1.4M | 52.69M | 406.47k | $26.4452 | $1.8889 | 75.48% |
| implementer | 16 | claude-opus-5-5, claude-sonnet-5-5 | 82 | 164 | 666.39k | 2.43M | 105.45k | $4.3869 | $0.2742 | 12.52% |
| reviewer | 12 | claude-opus-5-5 | 76 | 152 | 275.19k | 1.51M | 65.6k | $2.9899 | $0.2492 | 8.53% |
| architect-reviewer | 2 | claude-opus-5-5 | 12 | 24 | 81.76k | 236.98k | 18.57k | $0.8277 | $0.4139 | 2.36% |
| test-strategist | 2 | claude-sonnet-5-5 | 7 | 14 | 53.94k | 96.5k | 8.07k | $0.2252 | $0.1126 | 0.64% |
| requirements-critic | 2 | claude-sonnet-5-5 | 4 | 8 | 43.32k | 22.55k | 3.43k | $0.1449 | $0.0724 | 0.41% |
| Explore | 1 | claude-haiku-5-5 | 5 | 10 | 39.58k | 123.05k | 5.75k | $0.0091 | $0.0091 | 0.03% |
| general-purpose | 1 | claude-haiku-5-5 | 2 | 4 | 41.36k | 36.38k | 758 | $0.0059 | $0.0059 | 0.02% |

## By model
| Model | Runs | API calls | cache read | out | $ | % of total |
|---|---|---|---|---|---|---|
| claude-opus-5-5 | 30 | 518 | 41.75M | 468.23k | $29.6499 | 84.63% |
| claude-sonnet-5-5 | 18 | 189 | 15.23M | 139.36k | $5.37 | 15.33% |
| claude-haiku-5-5 | 2 | 7 | 159.43k | 6.51k | $0.015 | 0.04% |

## Top 10 subagent runs
| Agent | Task | Attempt | Verdict | Model | API calls | cache read | out | $ | Duration |
|---|---|---|---|---|---|---|---|---|---|
| implementer | T1 a3: pr-status.sh fixes | 3 | completed | claude-opus-5-5 | 7 | 285.46k | 22.86k | $0.8152 | 232s |
| reviewer | T1 review 2: pr-status.sh | 1 | rejected | claude-opus-5-5 | 16 | 475.35k | 15.68k | $0.5894 | 187s |
| implementer | T1 a2: fix pr-status findings | 2 | completed | claude-opus-5-5 | 5 | 159.51k | 14.68k | $0.5885 | 151s |
| implementer | T1 a4: fix 4 findings | 4 | completed | claude-opus-5-5 | 6 | 209.92k | 12.69k | $0.5535 | 136s |
| architect-reviewer | Architecture review of PR/docs plan | 1 | verified | claude-opus-5-5 | 6 | 118.42k | 10.56k | $0.4288 | 116s |
| reviewer | T1 review 3: pr-status.sh | 1 | rejected | claude-opus-5-5 | 11 | 249.72k | 10.34k | $0.4091 | 183s |
| architect-reviewer | Architect: review-convergence plan | 1 | verified | claude-opus-5-5 | 6 | 118.56k | 8.01k | $0.399 | 89s |
| reviewer | T3 review: docs-check.sh | 1 | rejected | claude-opus-5-5 | 9 | 193.66k | 8.64k | $0.364 | 102s |
| implementer | T3 a2: fix docs-check findings | 2 | completed | claude-opus-5-5 | 6 | 177.24k | 5.88k | $0.3587 | 70s |
| implementer | T4 a2: fix SKILL.md findings | 2 | completed | claude-opus-5-5 | 5 | 153.87k | 5.01k | $0.3237 | 44s |

## Signals
- Cache hit ratio (cache read / all input): 95.64%
- Output share of cost: 30.72%
- Cache write share of input tokens: 4.36%
- Subagent runs with > 50 API calls (possible looping/polling): 0
- Repeated agent+task (possible rejected attempts): implementer “T1 a2: fix verified-requires consistency” ×2; reviewer “T1 re-review a2” ×2; implementer “T1 a4: fix 4 findings” ×5; implementer “T3 a2: fix docs-check findings” ×2; implementer “T4 a1: feature-workflow SKILL.md” ×2; reviewer “T1 review: pr-status.sh” ×4; reviewer “T3 review: docs-check.sh” ×2; reviewer “T4 review: SKILL.md” ×2

## By workflow version
Compare versions on these per-unit numbers, not totals (workload differs). `≈hash` = inferred from the workflow commit at session start; a plain hash = stamped by the SessionStart hook.

| Workflow | Sessions | $ | Implementer tasks | $/task | Main calls | Main calls/task | Main cache read/call | Main Bash | Compacts | Hand-backs | Avg hand-back tok |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 6397c83+dirty | 1 | $0.783 | 0 | - | 21 | - | 199.96k | 11 | 0 | 1 | 486 |
| 4b5db81+dirty | 1 | $2.5246 | 0 | - | 64 | - | 86.07k | 43 | 0 | 0 | - |
| 21c3287+dirty | 1 | $4.9107 | 0 | - | 87 | - | 126.84k | 58 | 0 | 0 | - |
| 3fe2e22+dirty | 1 | $4.5385 | 0 | - | 58 | - | 110.43k | 33 | 0 | 3 | 2027 |
| 115748b+dirty | 1 | $0.7982 | 0 | - | 19 | - | 64.48k | 9 | 0 | 0 | - |
| 115748b+dirty → 91a63c9+dirty | 1 | $8.0354 | 11 | $0.7305 | 69 | 6 | 105.43k | 28 | 0 | 2 | 892 |
| d832f8d+dirty | 1 | $2.2549 | 0 | - | 50 | - | 93.43k | 39 | 0 | 0 | - |
| 83c8ca0+dirty | 3 | $5.8343 | 0 | - | 96 | - | 77.1k | 80 | 0 | 0 | - |
| 1dd992f+dirty | 2 | $3.2698 | 0 | - | 31 | - | 97.06k | 16 | 0 | 3 | 1810 |
| 217013b+dirty | 2 | $2.0855 | 5 | $0.4171 | 31 | 6 | 63.16k | 17 | 0 | 6 | 96 |

## Outcomes by workflow version
Task commits (`Task:` trailer) from the project's `git log --all --no-merges`, joined to sessions by `Session:` trailer (fallback: commit time). `-` = not computable.

| Workflow | Sessions | $ | N | L | C | Cn | FPA | R | M | E | T |
|---|---|---|---|---|---|---|---|---|---|---|---|
| 6397c83+dirty | 1 | $0.783 | 2 | 2384 | $0.3915 | $0.0328 | 100% | 0% | $0.3885 | 0% | 240s |
| 4b5db81+dirty | 1 | $2.5246 | 0 | 0 | - | - | - | 0% | - | - | - |
| 21c3287+dirty | 1 | $4.9107 | 0 | 0 | - | - | - | 0% | - | - | - |
| 3fe2e22+dirty | 1 | $4.5385 | 0 | 0 | - | - | - | 0% | - | - | - |
| 115748b+dirty | 1 | $0.7982 | 0 | 0 | - | - | - | 0% | - | - | - |
| 115748b+dirty → 91a63c9+dirty | 1 | $8.0354 | 1 | 993 | $8.0354 | $0.8092 | 0% | 54.8% | $1.7509 | 0% | 3527s |
| d832f8d+dirty | 1 | $2.2549 | 0 | 0 | - | - | - | 0% | - | - | - |
| 83c8ca0+dirty | 3 | $5.8343 | 0 | 0 | - | - | - | 0% | - | - | - |
| 1dd992f+dirty | 2 | $3.2698 | 0 | 0 | - | - | - | 0% | - | - | - |
| 217013b+dirty | 2 | $2.0855 | 4 | 104 | $0.5214 | $2.0053 | 25% | 14.3% | $0.2483 | 0% | 285s |

N = task commits · L = added+deleted lines · C = $/N · Cn = $ per 100 lines · FPA = first-pass accuracy (Attempts = 1) · R = rework $ share (reruns of the same agent+task) · M = main-agent $/N · E = share of commits reverted or `Fixes:`-referenced · T = session wall time/N.

**Verdict (indicative):** 1dd992f+dirty → 217013b+dirty: inconclusive (N<3)

_Squash-merge loses trailers (`--all` only helps while branches exist). Abandoned tasks (no commit) inflate FPA; R still counts their cost. Natural workloads differ: confirm with the benchmark._

## Sessions
| Session | Start | Workflow | Main $ | Subagent $ | Subagent runs | Main calls | Main Bash | Compacts |
|---|---|---|---|---|---|---|---|---|
| 7a4f9600 | 2026-11-18T14:31 | 6397c83+dirty | $0.777 | $0.0059 | 1 | 21 | 11 | 0 |
| 569f8177 | 2026-11-18T14:44 | 4b5db81+dirty | $2.5246 | $0 | 0 | 64 | 43 | 0 |
| 236fd880 | 2026-11-18T16:39 | 21c3287+dirty | $4.9107 | $0 | 0 | 87 | 58 | 0 |
| e71c8da8 | 2026-11-19T02:26 | 3fe2e22+dirty | $3.9157 | $0.6228 | 4 | 58 | 33 | 0 |
| bc7ae2fc | 2026-11-19T03:07 | 115748b+dirty | $0.7982 | $0 | 0 | 19 | 9 | 0 |
| 9c7e8223 | 2026-11-19T03:07 | 115748b+dirty → 91a63c9+dirty | $1.7509 | $6.2845 | 20 | 69 | 28 | 0 |
| 6e41a347 | 2026-11-19T04:11 | d832f8d+dirty | $2.2549 | $0 | 0 | 50 | 39 | 0 |
| 2c5a7c5e | 2026-11-22T04:48 | 83c8ca0+dirty | $2.8419 | $0 | 0 | 46 | 38 | 0 |
| 31bdde9c | 2026-11-22T04:53 | 83c8ca0+dirty | $2.6901 | $0 | 0 | 38 | 31 | 0 |
| ed6bd5f4 | 2026-11-22T05:13 | 83c8ca0+dirty | $0.3023 | $0 | 0 | 12 | 11 | 0 |
| 930f4584 | 2026-11-23T03:16 | 1dd992f+dirty | $0.3055 | $0 | 0 | 3 | 2 | 0 |
| 9425d6b1 | 2026-11-23T03:19 | 1dd992f+dirty | $2.3802 | $0.5841 | 3 | 28 | 14 | 0 |
| 2a0df5c6 | 2026-11-23T03:52 | 217013b+dirty | $0.3652 | $0 | 0 | 5 | 2 | 0 |
| 772cbcde | 2026-11-23T04:06 | 217013b+dirty | $0.628 | $1.0924 | 8 | 26 | 15 | 0 |

_Prices: lib/pricing.jq (estimate, Anthropic first-party rates). Main agent duration is session wall time, not shown. Hand-back tokens are chars/4 estimates._

_Range: since 2026-11-18T14:31:28Z · until -_

## Manual note

Range của report này chồng lên milestone `feature-pr-autonomy-docs-sync`: $20.59 trong tổng $35.03 thuộc về milestone đó. Since đúng là `2026-11-19T04:04:59Z`; phần chi phí riêng của feature này ≈ $14.4.
