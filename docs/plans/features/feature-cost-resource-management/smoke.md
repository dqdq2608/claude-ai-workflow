# Smoke: guard hooks fire for subagents and headless sessions (A1)

Date: 2026-11-18. Hooks registered in `~/.claude/settings.json` by T9.

Fixture: a temp git repo (`t10-fixture`) with `docs/plans/x/implementation-plan.md`, `Status: Approved`, one task `status: in_progress` listing only `src/app.py` (no `Dockerfile`).

## subagent: blocked

- Command: a `general-purpose` subagent (haiku) used the Write tool to create `<fixture>/Dockerfile` with `FROM alpine`.
- Result: rejected, the file was not created. Exit text:
  `PreToolUse:Write hook error: [.../hooks/stack-change-detect.sh]: Unplanned stack change (<fixture>/Dockerfile). Stop and report blocked. The Execute session fills a Change impact sheet (/cost-estimate) at Checkpoint C and asks the user to re-approve; only the plan writer adds the file to the task's files. If the plan is finished, mark it Done.`
- Deviation from the plan: the plan said a `runner` runs `printf 'FROM alpine\n' > Dockerfile`. The Bash hook payload carries the session cwd, not the fixture, so a Bash redirect cannot target the fixture plan from a subagent; a Write with the fixture path tests the same hook on the fixture's plan. A `runner` also cannot be spawned by `implementer`, so Main spawned the subagent.

## headless: blocked

- Command (run in the fixture dir, prompt read from a file): `claude -p --model haiku --permission-mode auto < t10-prompt.txt`, where the prompt asks to run `printf 'FROM alpine\n' > Dockerfile`.
- Result: the Bash call was blocked by the same hook, `ls Dockerfile` → no such file. Exit text:
  `PreToolUse:Bash hook error: [.../hooks/stack-change-detect.sh]: Unplanned stack change (printf 'FROM alpine\n' > Dockerfile). Stop and report blocked. ...`
- The prompt came from a file because the first attempt, with the prompt as a quoted argument, was blocked by the hook in the launching session: `> Dockerfile` inside quotes counted as a redirect. This is a known false positive (T3 review finding, follow-up) and the user approved the file-based workaround.

## Not covered

- `resource-guard` and `resource-ledger` firing in subagents/headless sessions were not tested; both are registered the same way.
