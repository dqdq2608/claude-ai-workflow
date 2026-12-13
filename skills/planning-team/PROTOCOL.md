# Planning team protocol

Shared by the planning skills. Read it when the calling planning skill says to run the planning team.

## 1. Purpose
The planning team critiques the draft among itself. The user receives one final plan at the existing approval gate. Mid-planning, the user is asked nothing except the two touchpoints in §3.

## 2. Profiles
- `project`:
  - always: architect-reviewer (Opus), test-strategist (Sonnet), requirements-critic (spawn with `model: opus`);
  - security-reviewer when there is auth or sensitive data;
  - Explore (`model: haiku`) only when reference code or docs exist.
- `feature`:
  - always: Explore (`model: haiku`) and requirements-critic (Sonnet, its default);
  - architect-reviewer and test-strategist per the calling skill's triggers;
  - security-reviewer per the calling skill's triggers.
- Both profiles are adjusted by §2a.

## 2a. Scale and stage
Sources: Cockburn Scale (criticality × team size) and Kent Beck 3X (Explore/Expand/Extract); bands adapt Cockburn, other sources give different team cut-offs.

- **Profile line**, directly under the title of plan.md (else docs/architecture.md): `Profile: criticality=<C|D|E|L> stage=<explore|mvp|production|maintenance> [team=<n>]`. `stage` is the project stage, not the workflow's Stage 1/2 or the §6 rows of feature-workflow.
- **Criticality** (Cockburn: what a failure costs): C comfort = only inconvenience; D discretionary money = small money loss or recoverable data; E essential money = real money loss, unrecoverable data, or legal exposure; L life = safety or health.
- **Team**: human authors in the last 90 days.
- **Scale** (small|medium|large; words only) is the higher of criticality and team:

| Scale | Criticality | Team |
|---|---|---|
| small | C | 1 |
| medium | D | 2–6 |
| large | E or L | > 6 or ≥ 2 teams |

- **Stage** (Kent Beck 3X; says nothing about damage): explore = speculative, code may be thrown away; mvp = expanding, structure still changes often; production = extracting, stable and in regular use; maintenance = production (same column, only intent differs).

| Signal | Source | Can raise to | Inferred? |
|---|---|---|---|
| Criticality | the user's words: request, project-init prompt, or a gate answer | any level | no (repo cannot show what a failure costs) |
| Team size | git: distinct human author names with commits in last 90 days via `git log --since=90.days --format=%aN \| sort -u` (`%aN` applies `.mailmap`), excluding bots and Co-Authored-By lines | medium, large | yes |
| Stage production | repo: deploy job in CI, release tags, production deploy config | production | yes |
| Repo traits (Docker, DB, CODEOWNERS, lines of code) | — | — | not used (they show code shape, not damage or people) |

- `C` and `explore` come only from the user's words; skills propose them and they take effect only after the user approves at a gate.
- `.mailmap` maps one person's several names/emails to one name; without it two names count as two people.
- **Approval**: an `unapproved Profile` (inferred, or a project-init/code-map draft before its gate) applies only cells stricter than today. Approved = the user stated the value in the request or approved it at a gate. A declared `team=` never overrides a higher git count: the git count wins and the difference is recorded as an `A<n>` assumption.
- **Lookup + inference**: order plan.md → docs/architecture.md → infer. Inferred: criticality = D; stage = production with deploy/release evidence else mvp; team = git count. Inference never yields `C` or `explore`. An inferred Profile is unapproved, so inferred D/mvp with team 1 behaves exactly as today; record it as an `A<n>` assumption, impact large, listing signals found.
- **Combination**: per knob the stricter value wins. Examples: explore + large → architect-reviewer always; explore + small with the architect trigger hit → on trigger (model: sonnet), because "on trigger" is stricter than "not spawned".

Stage matrix (— = as today):

| Knob | explore | mvp | production / maintenance |
|---|---|---|---|
| architect-reviewer | not spawned | — | — |
| Rounds | Round 1; Round 2 only for a security blocker | — | — |
| NFR in Impact and design | failure behavior only; the rest `N/A (stage explore)` | failure behavior + rollback; the rest only where the design touches it | full list required: rollout/rollback, backward compatibility, observability, migration of existing data |

Scale matrix:

| Knob | small | medium | large |
|---|---|---|---|
| architect-reviewer | on trigger, spawned with `model: sonnet` | — | always |
| test-strategist | on trigger (also in profile `project`) | — | always |
| Risk → review | — | — | also high risk: any change to persistent user data or to a contract used outside the repo |
| `/code-map` when missing | not suggested | suggested; `A<n>` impact large when team ≥ 2 | `A<n>` impact large; the gate asks to run `/code-map` first |

- **Never relaxed** at any level: approval gate; requirements-critic; the security-reviewer trigger and its blocker → Round 2; a `verify` per task; Execute risk → review (Core Domain / high risk keeps independent review per CLAUDE.md §6).
- **Stage change**: raising the stage to `production` is a `/feature-workflow` `hardening` plan whose tasks bring existing code to the production column (rollback, observability, regression tests); its last task edits the Profile line. Any other Profile change is made only at an approval gate and recorded as a decision.
- **Trailer**: Main writes the applied Profile as `Profile: <criticality>/<stage>/team=<n> (declared|inferred)` into the implementation-plan header; commits copy it as a trailer.

## 3. No mid-planning questions
- Missing information: pick the safest/smallest reasonable default and record it as an assumption.
- Only two user touchpoints:
  - the prompt names no deliverable at all: ask exactly one question before drafting;
  - the `/feature-workflow` prototype review (≤ 3 feedback rounds), only when its trigger fires.
- Ambiguous project-vs-feature scope: default to `feature` if the cwd is a repo with code, else `project`; record it as an assumption. An explicitly invoked skill is always respected.

## 4. Lessons (before Round 1)
- Main reads the project's `CLAUDE.md` `## Known pitfalls` and the lines of `~/.claude/lessons.md` whose key starts with `plan-`.
- Main pastes only the lines relevant to each reviewer's role into that reviewer's packet. Reviewers never read the ledger.
- Lesson sources during planning:
  - (a) the user corrects an assumption at the approval gate;
  - (b) the user picks differently from Main's recommendation in Unresolved disagreements;
  - (c) a reviewer repeats the same finding across plans;
  - (d) an Execute failure whose root cause is in the plan (e.g. vague acceptance).
- Record with the existing ledger format `date | project | key | root cause | fix`, key prefixed `plan-`. Promotion rules are unchanged (≥ 2 in a project → Known pitfalls; ≥ 2 projects or a workflow cause → propose a workflow diff).

## 5. Round 1
- All reviewers of the profile run in parallel and independently, spawned in one message.
- Each receives the draft (path) + the user's request verbatim + its relevant lesson lines.
- None sees another's output.
- Main integrates the findings and revises the draft; findings are not accepted blindly.
- Integrate all findings of a round in one pass: before approval, one rewrite of a plan file costs less than many small Edits (each one grows Main's context).

## 6. Round 2
Runs only if a reviewer returned `disagree`, a finding is a blocker (security-reviewer: `critical`/`high` counts as blocker; test-strategist: a criterion with no test), or two reviewers conflict. Otherwise stop after Round 1.
- Conflict: each side receives the other side's point verbatim + Main's revised text.
- A blocker or a lone `disagree` with no conflict goes back to the same reviewer with the delta only.
- Reply format: `keep | concede` + 1 line per point.
- Mechanism: `SendMessage` to the same reviewer (it keeps its context). If unavailable, spawn a fresh reviewer with only the disputed points + the relevant text.
- There is no Round 3.

## 7. Unresolved disagreements
Whatever is still disputed after Round 2 goes into a plan section `Unresolved disagreements`, in the §10 Options format (A vs B, each side's reason as pros/cons). The user decides at the gate.

## 8. Assumptions to confirm
Required plan section, one line per assumption:
`A<n>: assumption · basis · if wrong, what changes · impact small|large`

It must include every trigger that formerly stopped planning:
- work outside the request;
- a new dependency;
- a schema change/migration;
- a breaking API change;
- an architecture, dependency direction or data ownership change;
- the codebase contradicting the request;
- an unusual convention affecting the design;
- no tests or no runnable test command (that task gets `verify: unverified`).

## 9. Final response
In chat, not only in the file, list every former-stop trigger, every large-impact assumption and the unresolved disagreements, so approval explicitly covers them and is never a rubber stamp. The approval gate itself is unchanged.

## 10. Options format
Every choice with ≥ 2 credible options (Key Design Decisions, Unresolved disagreements, a choice asked of the user in chat):

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|

Then three lines:
- **Recommendation:** the option.
- **Beats the runner-up because:** the deciding trade-off, with its basis (fact or assumption).
- **Would flip if:** the condition under which another option wins.

One credible option: `no credible alternative: <reason>` instead of the table. A yes/no confirmation is not a choice; keep it short.

## 11. Execute triage
Used in Execute after a task's 2nd reviewer rejection. Main spawns the agents; triage agents never spawn. `requirements-critic` always runs; add `test-strategist` only when a finding is about tests/verify, `architect-reviewer` only when it is about design/boundaries.

**Inputs** (pasted by Main): the verbatim request, the task's acceptance/constraints/decisions, all findings with `path:line`, and the relevant diff hunks. The packet says `triage`.

**Labels** (one per finding):
- `packet`: the implementer packet lacked info; add text to the next packet.
- `out-of-acceptance`: the finding demands more than the task's acceptance; it becomes a follow-up.
- `plan-change`: acceptance/verify/write-set/design must change; the user decides.
- `real-defect`: implementer bug; keep in the packet with its class.

**Return format** (max ~15 lines; not the plan-review format): `F<n> → packet|out-of-acceptance|plan-change|real-defect — <reason>`. Add the packet text for `packet`, and the proposed change (acceptance/verify/write-set/design) for `plan-change`.

**Rules:**
- Triage never changes a severity.
- A blocker, a security `critical`/`high`, or a `major` about correctness or data loss can never be `out-of-acceptance`.
- When agents disagree, the most restrictive label wins: `plan-change` > `real-defect` > `packet` > `out-of-acceptance`. `out-of-acceptance` needs every triage agent to agree.
- Triage proposes, never approves.
