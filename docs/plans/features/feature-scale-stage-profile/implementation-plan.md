# Project scale + stage profile — Implementation Plan
Plan: ./feature-plan.md · Status: Approved

Contracts: feature-plan.md AC1–AC8 and Proposed Design (Profile line, criticality/team bands, scale rule, stage definitions, signal sources, approval rule, lookup/inference, combination, both matrices, never-relaxed list, stage change, trailer, sources). Paste the needed parts into each task packet.

Exact shared strings (T1–T4 write them, T5 greps them):
- heading `## 2a. Scale and stage`;
- line format `Profile: criticality=`;
- matrix headers `| Knob | explore | mvp | production / maintenance |` and `| Knob | small | medium | large |`;
- phrases `higher of criticality and team`, `unapproved Profile`, `never yields`, `stricter value wins`, `maintenance = production`, `Never relaxed`, `hardening`, `model: sonnet`, `.mailmap`, `Cockburn`, `3X`;
- pointer `PROTOCOL §2a`;
- header/trailer value `Profile: <criticality>/<stage>/team=<n> (declared|inferred)`.

Scale values are the words `small|medium|large`; there is no `scale=` key (task-stats uses S/M/L for task size).

## Phase 1
### T1 — PROTOCOL §2a Scale and stage
- owner: implementer · status: verified
- depends_on: []
- files: [skills/planning-team/PROTOCOL.md]
- risk: high (workflow core: sets review for every future plan) → review: reviewer
- model: sonnet
- acceptance: AC1. New `## 2a. Scale and stage` right after §2 and before `## 3.`, carrying the meaning of the feature-plan Proposed Design:
  - the Profile line ("project stage", not workflow Stage);
  - criticality and team definitions, and the scale table with the rule `higher of criticality and team`;
  - stage definitions (3X), with `maintenance = production`;
  - the signal-source table: distinct author names (`git log --since=90.days --format=%aN`, which applies `.mailmap`), excluding bots and Co-Authored-By;
  - the approval rule (a git count beats a lower declared team);
  - lookup + inference (`never yields` `C` or `explore`);
  - combination;
  - both matrices, which are the only `| Knob |` tables;
  - the `Never relaxed` list: approval gate; requirements-critic; security-reviewer trigger and its blocker → Round 2; a `verify` per task; Execute risk → review;
  - the stage change;
  - a one-line source note naming Cockburn and Kent Beck 3X.

  §2 gets one line: "Both profiles are adjusted by §2a." No other section changes.
- verify: `grep -qF '## 2a. Scale and stage' skills/planning-team/PROTOCOL.md && grep -qF 'Profile: criticality=' skills/planning-team/PROTOCOL.md && grep -qF '| Knob | explore | mvp | production / maintenance |' skills/planning-team/PROTOCOL.md && grep -qF '| Knob | small | medium | large |' skills/planning-team/PROTOCOL.md && grep -qF 'higher of criticality and team' skills/planning-team/PROTOCOL.md && grep -qF 'unapproved Profile' skills/planning-team/PROTOCOL.md && grep -qF 'never yields' skills/planning-team/PROTOCOL.md && grep -qF 'stricter value wins' skills/planning-team/PROTOCOL.md && grep -qF 'Never relaxed' skills/planning-team/PROTOCOL.md && grep -qF '.mailmap' skills/planning-team/PROTOCOL.md && ./tests/planning-policy.sh`
- attempts: 1/3
- findings: F1 [minor] PROTOCOL.md:53 — explore Rounds cell drops Round 2 for non-security blockers, §6 has no pointer to §2a · class: cross-reference · status: follow-up
- evidence: reviewer (opus) verified; verify grep chain + ./tests/planning-policy.sh → OK, exit 0; 2 `| Knob |` lines, 0 `scale=`

## Phase 2
### T2 — feature-workflow points to §2a + Profile trailer
- owner: implementer · status: verified
- depends_on: [T1]
- files: [skills/feature-workflow/SKILL.md]
- risk: high (workflow core) → review: reviewer
- model: sonnet
- acceptance: AC2. One short sentence each, with no matrix copy:
  - §2 Explore reads `Profile:` from `plan.md`, else `docs/architecture.md`, else infers per `PROTOCOL §2a`. It counts git authors per §2a. Inferred → `A<n>` impact large. The code-map rule per the scale matrix.
  - §5 NFR depth per `PROTOCOL §2a`.
  - §6: one line under the table, "The planning row is adjusted by the project's Profile (`PROTOCOL §2a`)". The table header stays exactly once.
  - `## Risk → review` adds "plus the large-scale additions in `PROTOCOL §2a`".
  - `implementation-plan.md` template: a new header line after `Steps:`, `Profile: <criticality>/<stage>/team=<n> (declared|inferred)`. Main writes it once at planning with the Profile actually applied (team = the git count when it is higher). `Status:` stays on line 2 and `Steps:` on line 3.
  - Commit message rule (Stage 2, after Git roles): the trailer list gains `Profile:` right after `Plan: <slug>`, with the value copied from that header line.

  No change to the Phase gate, Prototype or the rest of Execute. Keep every line that `tests/planning-policy.sh` and `tests/model-policy.sh` grep.
- verify: `grep -qF 'PROTOCOL §2a' skills/feature-workflow/SKILL.md && grep -qF 'Profile: <criticality>/<stage>/team=<n> (declared|inferred)' skills/feature-workflow/SKILL.md && ! grep -qF '| Knob |' skills/feature-workflow/SKILL.md && ./tests/planning-policy.sh && ./tests/model-policy.sh && ./tests/docs-check.sh`
- attempts: 1/3
- findings: F2 [minor] SKILL.md:22,94 — older lines still say always suggest `/code-map` when no map; line 31 defers to the scale matrix · class: cross-reference · status: follow-up
- evidence: reviewer (opus) verified; verify chain → pass, exit 0

### T3 — project-init and code-map write the Profile
- owner: implementer · status: verified
- depends_on: [T1]
- files: [skills/project-init/SKILL.md, skills/code-map/SKILL.md]
- risk: low (pointer text) → review: self
- model: sonnet
- acceptance: AC3, AC4.
  - project-init §1 derives criticality from the prompt's users, stakes and constraints, and stage from its intent, per `PROTOCOL §2a`: `C`/`explore` only from the user's words; team from git if a repo exists, else 1. It writes `Profile: criticality=… stage=…` under the `plan.md` title, plus an `A<n>` assumption.
  - Its review steps (§4, §7) say the team follows `PROTOCOL §2a`, with an unapproved draft applying only stricter cells.
  - `## Required plan.md structure` shows the line under the title.
  - code-map §5 template gets the `Profile:` line under its title, marked as an assumption the user confirms at its §6 review gate.
- verify: `grep -qF 'Profile: criticality=' skills/project-init/SKILL.md && grep -qF 'PROTOCOL §2a' skills/project-init/SKILL.md && grep -qF 'Profile: criticality=' skills/code-map/SKILL.md`
- attempts: 1/3
- findings: —
- evidence: self (Main read the diff); implementer verify → pass

### T4 — CLAUDE.md line and user guide to scale and stage
- owner: implementer · status: verified
- depends_on: [T1]
- files: [CLAUDE.md, docs/usage.md]
- risk: low (docs; CLAUDE.md is global) → review: self
- model: sonnet
- acceptance: AC5.
  - CLAUDE.md §6: the profile `project` and profile `feature` lines each gain "adjusted by the project's Profile (PROTOCOL §2a)". Their prototype exception stays on the same lines (planning-policy greps it).
  - docs/usage.md: a Vietnamese section `## Quy mô và giai đoạn (Profile)`, placed before `## Phân bổ model`, written for someone who has never read PROTOCOL. Plain words, short; the rules stay in PROTOCOL §2a (link it, do not copy the knob matrices). It covers:
    - why it exists, in 1–2 sentences;
    - the line format `Profile: criticality=… stage=… [team=…]`;
    - what each axis means (criticality = thiệt hại khi hỏng, team = số người, from git; stage = code đã ổn định đến đâu);
    - a table for choosing criticality (C/D/E/L) and one for choosing stage (explore/mvp/production/maintenance), each row with a concrete project example, plus how criticality and team give small/medium/large;
    - what the user will notice: which reviews are added or dropped at small vs large and explore vs production, and what is never relaxed;
    - 2–3 complete sample `Profile:` lines (e.g. personal script, internal team tool, product handling payments);
    - what happens when nothing is declared, and when a second person joins;
    - where to declare it;
    - that only an approved Profile relaxes;
    - raising to production = a hardening plan;
    - the commit trailer (applied Profile, marked declared/inferred);
    - `.mailmap` for one person with several emails.
- verify: `grep -qF 'PROTOCOL §2a' CLAUDE.md && grep -qF '## Quy mô và giai đoạn (Profile)' docs/usage.md && grep -qF 'Profile: criticality=' docs/usage.md && ./tests/planning-policy.sh && ./tests/docs-check.sh`
- attempts: 1/3
- findings: —
- evidence: self (Main read the diff); implementer verify → pass

## Phase 3
### T5 — policy test guard + README + .mailmap
- owner: implementer · status: verified
- depends_on: [T1, T2, T3, T4]
- files: [tests/scale-stage-policy.sh, README.md, .mailmap]
- risk: low (test, two README lines, .mailmap) → review: self
- model: sonnet
- acceptance: AC6, AC7, AC8. New executable `tests/scale-stage-policy.sh` in the style of `tests/planning-policy.sh`: `has`/`lacks` helpers, one `OK:` line, exit 1 on any FAIL, counts done with grep inside the script. It asserts:
  - PROTOCOL: all shared strings; the §2a heading after `## 2.` and before `## 3.`; `| Knob |` exactly 2 in PROTOCOL and 0 in SKILL; §2a contains `model: sonnet`, `Cockburn` and `3X`.
  - No `scale=` in skills/ or CLAUDE.md (docs/plans excluded).
  - SKILL: ≥ 4 `PROTOCOL §2a`; the team matrix header exactly once; `Profile: <criticality>/<stage>/team=<n> (declared|inferred)` in the template, on the line after the template's `Steps:` line, and in the commit-message rule.
  - README.md contains `scale-stage-policy.sh`.
  - project-init has `Profile: criticality=` and `PROTOCOL §2a`; code-map has `Profile: criticality=`.
  - CLAUDE.md has `PROTOCOL §2a`; usage.md has `Profile: criticality=` and `## Quy mô và giai đoạn (Profile)`.

  README.md:61 adds `scale-stage-policy.sh (Profile quy mô/giai đoạn)` to the policy-test list. The `docs/usage.md` row of README's docs table adds "quy mô và giai đoạn (Profile)".

  New `.mailmap`, one name-only line: `dqdq <148328743+dqdq2608@users.noreply.github.com>` (no other email is needed, since §2a counts names). The test script does not assert the author count.
- verify: `git log --since=90.days --format=%aN | sort -u | wc -l | grep -qx 1 && ./tests/scale-stage-policy.sh && ./tests/planning-policy.sh && ./tests/model-policy.sh && ./tests/docs-check.sh && ./tests/active-plan.sh && ./tests/stack-change-detect.sh`
- attempts: 1/3
- findings: F3 [minor] tests/scale-stage-policy.sh:22 — packet asked ≥ 2 occurrences of the Profile template string, but T2's trailer rule says `Profile: <value of that header line…>`; assertion changed to template once + that literal in the rule · class: packet-mismatch · status: resolved (in attempt 1, an implementer continuation after a failed verify, not a rejection)
- evidence: self (Main read the diff); verify as literal calls → author count 1; scale-stage-policy, planning-policy, model-policy, docs-check, active-plan, stack-change-detect all pass

## Phase gate log
- Phase 1: ./tests/planning-policy.sh → OK (T1 verify)
- Phase 2: planning-policy, model-policy, docs-check, active-plan, stack-change-detect → all pass
- Phase 3: scale-stage-policy, planning-policy, model-policy, docs-check, active-plan, stack-change-detect → all pass; authors in 90 days = 1
