# Project scale + stage profile — Feature Plan

## What This Feature Does

**Original request (verbatim):**
1. "hay liet ke thu xem workflow hien tai log co anh huong boi quy mo cua project hay la giai doan cuar project hay khong, neu toi lam them quy mo cua project va giai doan thi nen bo sung nhu nao"
2. "chay feature workflow de lap plan cho viec them quy mo va giai doan nay di" — scope = option A from the analysis: a Profile line in the plan.md header (project-init fills it as an assumption, the user approves; feature-workflow reads it in Explore; when it is missing, infer the stricter level and record a large-impact assumption), one set of rules in PROTOCOL §2 that adjusts reviewers, rounds, NFR, risk→review and code-map; never relax the approval gate, requirements-critic, the security trigger or verify; changing stage = a hardening feature plan.

Gate feedback (2026-12-11), all decided by the user:
- "D4 thi bo phase gate va prototype di, viec ghi so lieu thi them trailer vao" → no phase-gate/prototype rows; a `Profile:` commit trailer.
- "vay scale S|M|L nay thi hien tai ban chi xet theo tinh chat code project ... khong co nguon nao de thong nhat het a" → base scale on a published model, not on repo traits.
- "thay vi chon B voi C thi lam sao de co tinh mo rong doi voi viec lam 1 minh hoac la khi sau nay co them nguoi tham gia vao" → "dong y, sua plan theo huong nay di": scale = criticality (Cockburn), plus an optional `team` axis inferred from git; stage separated from criticality (Kent Beck 3X).

Approval (2026-12-12): "cả hai đều là tôi, duyệt plan, nhớ ghi thêm document về quy mô và giai đoạn vào document cho những người sử dụng hiểu luôn" → `dqdq` and `Quan Dang` are one person (`.mailmap`, T5); a user guide to scale and stage in `docs/usage.md`, linked from README (T4, T5).

**Problem.** The workflow branches only on the size of the *request* and the risk of each *task*. It does not know how costly a failure of the project is, how many people work on it, or how settled the code is. So a personal script pays for the same planning team as a product that handles money, and an experiment must plan rollout/rollback like stable software.

**Behavior.**
- A project declares `Profile: criticality=<C|D|E|L> stage=<explore|mvp|production|maintenance> [team=<n>]` once.
- Two independent axes:
  - **Scale** (small | medium | large) = the higher of the criticality level and the team level. It drives **risk and coordination** knobs.
  - **Stage** drives **design-investment** knobs.
- PROTOCOL §2a holds the only rules. It adjusts the existing `project`/`feature` profiles; it never replaces them.
- An **unapproved Profile** (inferred, or a project-init / code-map draft before its gate) applies only cells stricter than today. Relaxing cells apply only when the user stated the value in the request or approved it at a gate.
- Per knob the stricter value wins.
- Solo work (team = 1) changes nothing on the team axis; when git shows a second person, the team axis raises the scale on its own.
- Never relaxed at any level: approval gate; requirements-critic; the security-reviewer trigger and its blocker → Round 2; a `verify` per task; Execute risk → review (Core Domain / high risk keeps independent review, as CLAUDE.md §6 requires).

**Acceptance criteria.**
- AC1 PROTOCOL has `## 2a. Scale and stage` between §2 and §3 with: the Profile line format, the criticality and team bands and the scale rule (`higher of criticality and team`), stage definitions, the signal-source table, the approval rule (`unapproved Profile`), lookup + inference (`never yields` `C` or `explore`; team from git), combination (`stricter value wins`), the stage matrix, the scale matrix, `maintenance = production`, the `Never relaxed` list, the stage-change rule (`hardening`) and the sources (Cockburn, Kent Beck 3X). §2 says both profiles are adjusted by §2a.
- AC2 feature-workflow points to `PROTOCOL §2a` at:
  - §2 Explore: read the Profile; count git authors; inferred → `A<n>` impact large; the code-map rule;
  - §5 NFR depth;
  - §6 team, one line under the table (the table stays the only team matrix in SKILL.md);
  - `## Risk → review`: the large additions.

  No other matrix copy in SKILL.md. The `implementation-plan.md` template gets a header line `Profile: <criticality>/<stage>/team=<n> (declared|inferred)` after `Steps:`, written once at planning with the Profile actually applied. The commit-message trailer list gains the same value, copied from that header line.
- AC3 project-init writes `Profile: criticality=… stage=…` under the `plan.md` title plus an `A<n>` assumption (criticality from the prompt's users/stakes/constraints), and its review steps follow `PROTOCOL §2a` (an unapproved draft applies only stricter cells).
- AC4 code-map writes the Profile line in the `docs/architecture.md` header, marked as an assumption the user confirms at its review gate.
- AC5 `CLAUDE.md` §6 (both profile lines) and `docs/usage.md` say the planning team is adjusted by the Profile (`PROTOCOL §2a`); README lists the new test. `docs/usage.md` has a Vietnamese user guide `## Quy mô và giai đoạn (Profile)` that a reader can follow without opening PROTOCOL; README's docs table mentions it.
- AC6 `tests/scale-stage-policy.sh` guards AC1–AC5; `tests/planning-policy.sh` and `tests/model-policy.sh` still pass.
- AC8 `.mailmap` maps the owner's two git identities to one name; `git log --since=90.days --format=%aN | sort -u` prints one human author in this repo.
- AC7 Parsers unaffected: `tests/docs-check.sh`, `tests/active-plan.sh`, `tests/stack-change-detect.sh` pass.

**Non-goals.**
- A detection script; ADRs; the small-task path (CLAUDE.md §1); agents' default models.
- Grouping by Profile in dashboard/cost-report/task-stats: the trailer only records it, and grouping is a follow-up.
- The paid benchmark (suggested at Finish).
- Changing the phase gate or the prototype trigger (D4). The Profile line in the `implementation-plan.md` header serves only the trailer; Execute applies no rule from it.
- A `deprecated` stage (not chosen).

## Existing System Context
Verified by reading the files (this repo has no code map: no `docs/architecture.md`, no `plan.md`):
- `skills/planning-team/PROTOCOL.md`:
  - §2 Profiles: `project` = architect Opus + test-strategist + requirements-critic always; `feature` = Explore + requirements-critic always.
  - §5–6 rounds; §8 assumptions.
- `skills/feature-workflow/SKILL.md`:
  - §2 Explore; §3 Prototype trigger (UI, or ≥ 2 UX readings); §5 NFR list.
  - §6 the only team matrix (`| Stage | Always | On trigger | Never |`, asserted once by `tests/planning-policy.sh`).
  - `## Risk → review` (:234–238); `### Phase gate` (:178).
  - Commit-message trailers (Stage 2 Git roles).
  - Template header: `Plan: … · Status:` line 2, `Steps:` line 3.
- `skills/project-init/SKILL.md`: §3 "appropriate to the scale" is the only scale mention.
- `skills/code-map/SKILL.md` writes `docs/architecture.md` after a user review gate.
- Parsers:
  - `bin/docs-check.sh`: Status line 2, Steps lines 1–10, roadmap in `plan.md`.
  - `hooks/active-plan.sh`: first `Status:`.
  - `hooks/stack-change-detect.sh`: `Status:` in the first 20 lines.
  - None reads `plan.md`'s header, and none reads an implementation-plan line after `Steps:` other than `Steps:` itself. Trailer parsers (`lib/report.jq`, `bin/task-stats.sh`) capture named keys only (Session, Task, Attempts, Fixes), so an extra `Profile:` trailer is ignored.
- String tests: only `tests/planning-policy.sh` and `tests/model-policy.sh` grep the docs; none greps the wording this plan changes. README.md:61 lists the policy tests.
- `bin/task-stats.sh` uses S/M/L for task size, so scale uses the words small/medium/large.
- `~/.claude/CLAUDE.md` and `~/.claude/skills/*` are symlinks into this repo, so changes go live in every repo once on the checked-out branch.

## Domain and Boundaries
- PROTOCOL §2a owns the rules (single source). feature-workflow, project-init and code-map only point to it at their use points. CLAUDE.md and usage.md describe it in one line each.
- The Profile line belongs to the project (`plan.md`, else `docs/architecture.md`). Planning writes the applied Profile (declared or inferred) once into the `implementation-plan.md` header; Execute copies it into the trailer and applies no rule from it. Task `risk`/`review` are fixed at planning.

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| PROTOCOL §2 | 2 fixed profiles | + §2a adjusting them | Core of every plan; vague wording could relax review everywhere |
| feature-workflow | Ignores scale/stage | Reads Profile, counts git authors, 4 pointers, 1 trailer | Planning + trailer; rest of Execute unchanged |
| project-init / code-map | No Profile | Writes it as an assumption | One more line to confirm at the gate |
| CLAUDE.md / usage.md / README | — | One line each | CLAUDE.md is global |
| Parsers/hooks | — | No change | Guarded by existing tests |

## Proposed Design
Flow: `[User] --declares/approves--> [plan.md | docs/architecture.md: Profile] --read in Explore + git authors--> [Main] --PROTOCOL §2a--> [team, rounds, NFR, task risk] --fixed in plan--> [Execute: trailer only]`.

**Profile line:** `Profile: criticality=<C|D|E|L> stage=<explore|mvp|production|maintenance> [team=<n>]` directly under the title. "stage" is the *project* stage, not the workflow's Stage 1/2 or the §6 rows (D5).

**Criticality (Cockburn: what a failure costs):**
- C (comfort): only inconvenience.
- D (discretionary money): small money loss, or data that can be recovered.
- E (essential money): real money loss, data that cannot be recovered, or legal exposure.
- L (life): safety or health.

**Team:** human authors in the last 90 days.

**Scale rule:** scale is the `higher of criticality and team`.
| Scale | Criticality | Team |
|---|---|---|
| small | C | 1 |
| medium | D | 2–6 |
| large | E or L | > 6, or ≥ 2 teams |

**Stage (Kent Beck 3X: how settled the code is; deliberately says nothing about damage):**
- explore: speculative; the code may be thrown away.
- mvp: expanding; structure still changes often.
- production: extracting; stable and in regular use.
- maintenance = production: same column, only the intent differs.

**Signal sources:**
| Signal | Source | Can raise to | Inferred? |
|---|---|---|---|
| Criticality | the user's words: request, project-init prompt (§1 already asks users, stakeholders, constraints), or a gate answer | any level | no: the repo cannot show what a failure costs |
| Team size | git: distinct human author names (`%aN`, which applies `.mailmap`) with commits in the last 90 days, excluding bots and `Co-Authored-By` lines | medium, large | yes |
| Stage production | repo: deploy job in CI, release tags, production deploy config | production | yes |
| Repo traits (Docker, DB, CODEOWNERS, lines of code) | — | — | not used: they show the code's shape, not damage or people |

So `C` and `explore` come only from the user's words: project-init, code-map or feature-workflow propose them, and they take effect only after the user approves them at the gate.

**Approval rule:** an `unapproved Profile` applies only cells stricter than today. Approved = the user stated the value in the request or approved it at a gate (project-init / code-map / feature approval). A declared `team=` never overrides a higher git count: the git count wins, and the difference is recorded as `A<n>`.

**Lookup + inference:**
- Order: `plan.md` → `docs/architecture.md` → infer.
- Inferred values: criticality = `D`; stage = `production` with deploy/release evidence, else `mvp`; team = the git count.
- Inference `never yields` `C` or `explore`.
- An inferred Profile is unapproved, so inferred D/mvp with team 1 behave exactly as today. It is recorded as `A<n>` impact large, listing the signals found.

**Combination:** per knob the `stricter value wins`. Examples: explore + large → architect-reviewer always; explore + small with the architect trigger hit → on trigger (Sonnet), because "on trigger" is stricter than "not spawned".

**Stage matrix — design investment** (— = as today):
| Knob | explore | mvp | production / maintenance |
|---|---|---|---|
| architect-reviewer | not spawned | — | — |
| Rounds | Round 1; Round 2 only for a security blocker | — | — |
| NFR in Impact and design | failure behavior only; the rest `N/A (stage explore)` | failure behavior + rollback; the rest only where the design touches it | full list required: rollout/rollback, backward compatibility, observability, migration of existing data |

**Scale matrix — risk and coordination:**
| Knob | small | medium | large |
|---|---|---|---|
| architect-reviewer | on trigger, spawned with `model: sonnet` | — | always |
| test-strategist | on trigger (also in profile `project`) | — | always |
| Risk → review | — | — | also high risk: any change to persistent user data or to a contract used outside the repo |
| `/code-map` when missing | not suggested | suggested; `A<n>` impact large when team ≥ 2 (new people need the map) | `A<n>` impact large; the gate asks to run `/code-map` first |

**Never relaxed:** see Behavior.

**Stage change:** raising the stage to `production` is a `/feature-workflow` `hardening` plan whose tasks bring existing code to the production column (rollback, observability, regression tests); its last task edits the Profile line. Any other Profile change is made only at an approval gate and recorded as a decision.

**Commit trailer:** at planning, Main writes the Profile it applied into the `implementation-plan.md` header, after `Steps:`. Example: `Profile: D/mvp/team=1 (inferred)`; team is the git count when it is higher than the declared value. Every Execute task commit copies that value as a trailer. Undeclared repos also produce data, marked `(inferred)`. This starts the data for comparing cost by Profile, before and after a second person joins.

**Sources** (from web search, 2026-12-11; full texts not read):
- Cockburn Scale: criticality C/D/E/L × team size (https://en.wikipedia.com/wiki/Cockburn_Scale).
- Kent Beck 3X: Explore/Expand/Extract (https://newsletter.kentbeck.com/p/canon-3x-exploreexpandextract).
- Related but not adopted: Backstage `spec.lifecycle` experimental/production/deprecated; ISO/IEC/IEEE 15288 / 24748-1 stages concept → retirement.

## Architecture Review
Round 1 (first draft), architect-reviewer: agree-with-changes. All accepted:
- Explore must not make Core Domain/migrations `self`, because CLAUDE.md §6 requires independent review → no Execute risk relaxation.
- project-init must not relax before approval → approval rule.
- The two matrices need a combination rule → `stricter value wins`.
- "requirements-critic only" dropped the Explore agent → explore now drops only architect-reviewer.
- "Stage" is overloaded → D5.
- Prototype and phase-gate rows → D4 (user decided A).
- Template line numbers were wrong → no template change.
- The small `model: sonnet` override is asserted by T5.

After the gate feedback, the axes were reworked (criticality/team vs stage) and the overlap between "production = data must not be lost" and criticality was removed. requirements-critic re-checked the amended plan: agree-with-changes. All accepted:
- The trailer recorded `none` for inferred Profiles → the applied Profile is written into the implementation-plan header.
- The README check was not in any verify → added to T5.
- The explore + small combination was unclear → example added.
- The `scale=` check was scoped to skills/ and CLAUDE.md.

## Data Store
None identified (one Markdown header line, one commit trailer).

## Resource budget
D1–D7: no new resources (docs + one bash test; `git log` is already available).
D8 tokens (rule b, `bin/task-stats.sh`, low data): 2 high-risk tasks × $4.29–13.26 + 3 low-risk × $1.97–6.71 ≈ **$14–47** p25–p75 (n = 8 and 7, low data).

## Test Strategy
test-strategist Round 1 (accepted): tests are grep-based doc-policy scripts (repo convention); there is no runner, each script runs as `./tests/<name>.sh`.
| AC | Test | Task |
|---|---|---|
| AC1 | `has` the exact strings in PROTOCOL; §2a heading after `## 2.` and before `## 3.`; `| Knob |` exactly twice in PROTOCOL; §2a names `model: sonnet`, `Cockburn`, `3X`, `.mailmap`; no `scale=` key anywhere in skills/ | T1 verify, T5 |
| AC2 | ≥ 4 `PROTOCOL §2a` in SKILL; `| Knob |` absent from SKILL; team matrix header exactly once; template header and trailer strings present | T2, T5 |
| AC3–AC4 | `Profile: criticality=` + `PROTOCOL §2a` in project-init; `Profile: criticality=` in code-map | T3, T5 |
| AC5 | `PROTOCOL §2a` in CLAUDE.md; prototype exception intact (planning-policy); `Profile: criticality=` in usage.md | T4, T5 |
| AC5 (README) | `scale-stage-policy.sh` in README.md | T5 |
| AC5 (user guide) | `## Quy mô và giai đoạn (Profile)` in usage.md; README mentions it | T4, T5 |
| AC8 | one distinct `%aN` in this repo (T5 verify only, not in the test script: it would fail when a real second person joins) | T5 |
| AC6–AC7 | full gate below | T5 |

Phase gate (full suite, literal calls): `./tests/scale-stage-policy.sh && ./tests/planning-policy.sh && ./tests/model-policy.sh && ./tests/docs-check.sh && ./tests/active-plan.sh && ./tests/stack-change-detect.sh`. Before Phase 3, run it without the first call.

Accepted gap: the tests prove the rules are written, not that agents follow them. Behavior is measurable only by the paid benchmark (A6).

## Key Design Decisions

**D1 — Where the Profile is declared** (Decision: user picked A)
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. `plan.md` header, else `docs/architecture.md`, else infer | Same files as map-first lookup | User approves it; reuses the lookup order | Two files to look in | Low | Stale line after the project grows |
| B. Infer every run | Repo signals | Nothing to declare | Repo cannot show damage | Medium | High |
| C. Project `CLAUDE.md` line | Always in context | Zero read cost | Not the user's choice | Low | Medium |
- **Recommendation:** A (decided).

**D2 — Where the rules live**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. PROTOCOL §2a, skills point to it | One source | No drift; SKILL keeps one team matrix | Pointers at each use point | Low | Low |
| B. Columns in SKILL §6 matrix | Inline | One place for features | project-init needs a copy | Medium | Drift |
- **Recommendation:** A.
- **Beats B because:** two skills need the rules, and PROTOCOL is already the shared file.
- **Would flip if:** only feature-workflow used the rules.

**D3 — Inferred values**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. D / mvp-or-production / git team, unapproved | Only stricter cells apply | No repo gets weaker or costlier than today without evidence | Undeclared repos never get the cheap path | Low | Low |
| B. E / production | Strictest | Safest | Every undeclared repo pays more planning | Low | Cost up everywhere |
- **Recommendation:** A.
- **Beats B because:** the approval rule already prevents relaxing without approval, so B only adds cost.
- **Would flip if:** you want every undeclared repo treated as critical.

**D4 — Phase-gate and prototype rows** (Decision: user picked A, drop both, 2026-12-11). The later trailer decision brings back one header line in `implementation-plan.md` (the applied Profile), used only for the trailer.

**D5 — Key name for the stage**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. `stage=` + §2a says "project stage" | Your word | Matches your request | "Stage" also names Stage 1/2 and the §6 rows | Low | Some confusion |
| B. `lifecycle=` | New word | Unambiguous | Not your term | Low | Low |
- **Recommendation:** A.
- **Beats B because:** it is your term, and every pointer says `PROTOCOL §2a`, which removes the ambiguity.
- **Would flip if:** an agent confuses the two during a real plan.

**D6 — Relaxations for explore and small**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. As in the matrices (approved only) | explore drops architect and Round 2; small runs architect on Sonnet and test-strategist on trigger | Real savings on spikes/personal tools | Design flaws found later | Low | Low: approval needed, security never relaxed |
| B. No relaxations | Profile only adds checks | Zero risk | Misses half the goal | Low | Cost stays |
- **Recommendation:** A.
- **Beats B because:** cheaper small or early work was part of the reason for the change, and only an approved Profile relaxes.
- **Would flip if:** you mostly run critical repos.

**D7 — What scale measures** (Decision: user agreed, 2026-12-11)
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Repo traits (deploy, DB, owners) | Inferred | No declaration | Measures code shape, not damage or people | Low | Misclassifies (e.g. a personal Docker+DB tool vs a 1-file payment script) |
| B. Criticality only | Declared | Measures damage | Needs a workflow change when someone joins; no before/after data | Low now | Forgotten at the moment it matters |
| C. Criticality + optional `team`, team inferred from git | Higher of the two | Solo: same as B; a second author raises it automatically; trailer gives before/after data | One more field and one inference rule | Low | Two emails count as two people (fix: `.mailmap`) |
- **Recommendation:** C (decided).

## Prototype
Prototype: skipped (no user-visible UI; docs and a test only).

## Assumptions to confirm
- A1: CLAUDE.md, docs/usage.md and README edits beyond the skills: needed so the global policy and docs do not contradict PROTOCOL · basis: CLAUDE.md:69,79 fix the profiles; README:61 lists tests · if wrong: drop T4's doc lines · impact small
- A2: Workflow/architecture change: the planning gates of every future plan change with the Profile · basis: request · if wrong: n/a · impact large
- A3: Scale is the derived words small/medium/large (never S/M/L, which task-stats uses for task size); the declared keys are `criticality`, `stage`, `team` · basis: task-stats output · if wrong: rename · impact small
- A4: Inferred `production` (deploy evidence) and git team ≥ 2 raise planning cost in repos that show them · basis: stricter-only rule · if wrong: declare the Profile · impact large
- A5: No learning task (`owner: human`); all tasks `owner: implementer` · basis: lessons show you decline them · if wrong: pick T1 at the gate · impact small
- A6: Paid benchmark not in the plan; suggested at Finish · basis: cost-monitoring how-to · if wrong: add a human task · impact small
- A7: This repo has no Profile → inferred D/mvp/team=1, unapproved. Git shows two names (`dqdq`, `Quan Dang`); the user confirmed both are them (2026-12-12), so T5 adds `.mailmap`. Until T5, commits use team=1 on that confirmation, so its plans behave as today and its commits get `Profile: D/mvp/team=1 (inferred)` until you declare one · basis: no plan.md/architecture.md, no deploy · if wrong: declare it (e.g. `criticality=D stage=production`) · impact medium
- A8: The bands (team 1 / 2–6 / > 6; C / D / E–L) adapt Cockburn's model; secondary sources give different team cut-offs · basis: web search · if wrong: edit the bands at the gate · impact small
- A9: Stage names kept `explore|mvp|production|maintenance`, no `deprecated` · basis: you agreed to the 3X split without adding one · if wrong: add `deprecated` · impact small
- A10: The trailer copies the applied Profile from the `implementation-plan.md` header (written once at planning, marked declared/inferred), so undeclared repos produce data too · basis: requirements-critic re-check · if wrong: read `plan.md` at commit time and record `none` for undeclared repos · impact small
- A11: Counting git authors excludes bots and `Co-Authored-By` lines and honors `.mailmap`; one person with two unmapped names counts as two · basis: git behavior · if wrong: add a `.mailmap` · impact small

## Unresolved disagreements
None.

## Open Questions / Risks
- Wording risk: a vague §2a line could be read as relaxing security or Execute review; the `Never relaxed` list and T5 guard this.
- Agents might apply the Profile inconsistently; only the benchmark can measure that.

## Facts, Assumptions, Recommendations, Decisions
- Facts: Existing System Context.
- Decisions (user):
  - option A from the analysis; stricter inference; never relax the four items; stage change = hardening plan;
  - D4-A (drop phase-gate and prototype rows);
  - a `Profile:` commit trailer;
  - D7-C (criticality + optional git-inferred team; stage separated per 3X), 2026-12-11;
  - plan approved with D2-A, D3-A, D5-A, D6-A, the matrices and the bands; `.mailmap` and the user guide added, 2026-12-12.
- Recommendations: none open.
- Assumptions: A1–A11.

## Approval
Status: Approved · scope: AC1–AC8 · Date: 2026-12-12 · reviews: Round 1 (critic, architect, test-strategist) + critic re-check after gate feedback · approval record: user replied "duyệt plan" in chat, 2026-12-12, adding the user guide and confirming one git owner
