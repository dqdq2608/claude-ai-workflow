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
