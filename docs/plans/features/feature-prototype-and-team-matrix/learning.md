# Prototype stage + team matrix — What to learn

## Key decisions
- New `prototyper` agent (sonnet, no Bash) · frontmatter pins the model, so prototyping never runs on Opus · rejected: `general-purpose` + per-spawn `model` (relies on Main remembering).
- Prototype review = 2nd allowed mid-planning question, ≤ 3 rounds · UX agreed before the plan is written, avoiding the 67-Edit plan loop · rejected: show prototype only at approval gate.
- One team matrix in SKILL Stage 1 step 6; PROTOCOL defers to it · single source of truth for triggers · rejected: per-file trigger lists.
- `--since` overlap warning on stderr · no stdout/golden contract change · rejected: `--since auto` (new flag, more docs).
- active-plan reads only the header `Status:` line · Done plans quoting statuses in their body were reported as active.

## Concepts used
- Agent frontmatter as policy enforcement · `agents/prototyper.md:1-6` · `model:`/`tools:` limit what the role can do regardless of the caller.
- Single-writer + matrix-by-reference · `skills/feature-workflow/SKILL.md` step 6 and `### Checkpoint C` · rules live once; other places point to them.
- Header-only parsing · `hooks/active-plan.sh:25-26` · `grep -m1` takes the first match, so body text cannot change the result.
- stderr for diagnostics · `bin/cost-report.sh:20-32` · warnings never pollute a file built by `> report.md`; a file without `Generated` (the redirect target) is skipped.
- Negative greps in policy tests · `tests/planning-policy.sh` · assert superseded wording is gone, not only that new wording exists.

## What review caught
- No rejections. Reviewer follow-ups (minor): Execute packet step does not repeat "+ prototype.html"; feature-plan structure does not name the section for `Prototype: skipped`; CLAUDE.md `project` line names a `/feature-workflow`-only exception; PROTOCOL §3 heading still says "No mid-planning questions".

## Read next
1. `skills/feature-workflow/SKILL.md` — step 3 Prototype, step 6 matrix, `### Checkpoint C`
2. `skills/planning-team/PROTOCOL.md` — §1, §3
3. `agents/prototyper.md`
4. `bin/cost-report.sh` — overlap block after `dir=`
5. `tests/planning-policy.sh`
