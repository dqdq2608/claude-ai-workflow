# Workflow metrics + benchmark + per-task commits — What to learn

## Key decisions
- Commit/push by role (child commits per verified task, pushes after phase gate, PR only on user yes) · keeps a single writer and a small parent context · rejected: parent commits.
- Task outcomes come from the project's git log (trailers) · git is the only durable per-task record · rejected: inferring from transcripts.
- Verdict in the report is indicative; the benchmark confirms · natural workloads differ · rejected: a single in-report verdict.
- Benchmark simulates the real flow exactly (parent prompt, approval, declined learning task) · otherwise it measures the simulation · rejected: paraphrased prompts.

## Concepts used
- Trailer join (Session → run) · `lib/report.jq` (parse_git, outcomes) · fallback by time window.
- Handback extraction · `lib/pricing.jq` (verdict) · subagents report through a `SubagentHandback` tool call, not text.
- Mechanical guard vs. prose rule · `hooks/git-guard.sh` (bulk staging) · blocks `git add -A|.`, `git commit -a`.
- Controlled benchmark · `bin/benchmark.sh` (run/compare, noise Nz, abort on workflow change).

## What review caught
- T3 a1 verdict always `-` on real data (read text blocks only) · AC5 would have been met literally but useless.
- T3 empty `Fixes:` ref counted every commit as reverted · inflates E to 100%.
- T2 minor gaps (second `git add` in a compound command, `-fA`, `-m"..-a.."`) · logged as follow-ups.
- Paid runs 1–3 exposed benchmark flaws (prompt paraphrase, Status regex, learning task) that unit tests with a fake `claude` could not.

## Read next
1. `skills/feature-workflow/SKILL.md` (Git roles table, commit trailers)
2. `lib/report.jq` (outcomes + verdict)
3. `lib/pricing.jq` (run_summary verdict/attempt)
4. `bin/benchmark.sh`
5. `hooks/git-guard.sh`
