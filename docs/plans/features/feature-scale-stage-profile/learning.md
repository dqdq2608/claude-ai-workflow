# Project scale + stage profile — What to learn

## Key decisions
- One rule file, many pointers: all rules live in `skills/planning-team/PROTOCOL.md` §2a; skills only say `PROTOCOL §2a` · avoids drift between project-init and feature-workflow · rejected: copying columns into the SKILL §6 matrix.
- Two axes: scale = higher of criticality (Cockburn) and team (from git); stage (Kent Beck 3X) is separate · damage and code maturity are different questions · rejected: repo traits (Docker, DB) as a scale signal.
- Relax only on approval: an unapproved (inferred) Profile applies only stricter cells; inference never yields `C` or `explore` · no repo gets cheaper without the user's say.
- `Never relaxed` list (approval gate, requirements-critic, security trigger, verify per task, Execute risk → review) · CLAUDE.md §6 requires independent review of high-risk work.
- The applied Profile is written into the implementation-plan header and copied into every commit trailer · starts before/after cost data even for undeclared repos.

## Concepts used
- Stricter-value-wins combination of two matrices · `skills/planning-team/PROTOCOL.md` §2a · per knob, the more demanding cell applies.
- Git as a signal source · §2a signal table, `.mailmap` · `%aN` counts names, so one person with two names counts twice.
- Doc-policy tests · `tests/scale-stage-policy.sh` · grep-based guards that the rules stay written; they do not prove agents follow them.

## What review caught
- Explore drops Round 2 for non-security blockers; §6 has no pointer to §2a (follow-up F1) · the stage matrix and §6 can read as conflicting.
- SKILL.md:22,94 still say to always suggest `/code-map`, while line 31 defers to the scale matrix (follow-up F2).
- T5's assertion expected a literal that T2 never wrote (F3) · cross-task string checks must come from the finished files.

## Read next
1. `skills/planning-team/PROTOCOL.md` §2a
2. `skills/feature-workflow/SKILL.md` §2 Explore (Profile lookup) and the template header
3. `docs/usage.md` `## Quy mô và giai đoạn (Profile)`
4. `tests/scale-stage-policy.sh`
