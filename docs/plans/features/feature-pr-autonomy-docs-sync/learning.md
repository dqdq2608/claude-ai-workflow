# PR autonomy + milestone docs sync — What to learn

## Key decisions
- Watch loops until checks resolve or a deadline, never trusting one `gh pr checks --watch` exit · gh can exit at once with "no checks reported" · rejected: single call (T1 review 3 caught it).
- Pass is a whitelist, everything unknown is `pending` or exit 3 · a false `ok` defeats the feature · rejected: a failure blacklist.
- Explicit `<pr>` always counts as "has workflows" · a local `origin/<head>` ref can be stale or a same-name fork branch · rejected: resolving the head locally.
- Docs gate is structural (`bin/docs-check.sh`) · proves docs match the tree and roadmap, not that prose is right · rejected: judging prose.
- Hand-off default = parent + child after `/clear` (no model switch) · the relay cost came from the planning context · rejected: direct mode as default.

## Concepts used
- Bounded waits with time budgets · `bin/pr-status.sh` (deadline D=start+S+3, per-call `timeout -k 1`, reserve for the final `gh pr view`) · every call clamps to the remaining time.
- Seams for tests · `PRS_SLEEP`, `PRS_GRACE`, strict stub `gh` in `tests/pr-status.sh` · stub rejects `--json` fields gh 2.45 lacks.
- Fail-closed gates · `bin/docs-check.sh` · a failed `git diff` or a bad `--base` becomes a problem line, not a pass.
- Additive hook change · `hooks/active-plan.sh` · plan line first and unchanged, PR lines after, skipped on `source=compact`.

## What review caught
- docs-check: bad `--base` gave a silent `ok` (swallowed git failure) · a false pass defeats the gate.
- pr-status (4 rounds): blacklist classification, cwd instead of PR head, early give-up while checks run, starved final `gh pr view`, tab-IFS field shifting · each could print a false `ok`/`no-checks` or a wrong exit 3.
- SKILL.md: Models rule contradicted the opus docs-sync; Finish asked "Open a PR?" before artifacts were written and committed.

## Read next
1. `bin/pr-status.sh` (watch loop and jq filter)
2. `tests/pr-status.sh` (stub gh, timing tests)
3. `bin/docs-check.sh`
4. `skills/feature-workflow/SKILL.md` (Finish, `### PR follow-up`)
5. `hooks/active-plan.sh`
