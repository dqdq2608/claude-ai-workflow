# Prototype stage, stage × trigger team matrix, cheaper planning — Feature Plan

## What This Feature Does

**Problem.** `/feature-workflow` goes straight from discovery to an MVP plan; there is no prototype step. When the user needs to see a UI first, Main builds it ad hoc on Opus while editing the plan — the most expensive pattern in the project (cost-review 2026-12-01). The planning team is chosen by vague triggers ("security-reviewer when relevant"), so security constraints arrive late and force mid-Execute re-plans.

**Actors.** User; Main (Opus, plans); subagents (new `prototyper`, implementer, reviewers).

**Original request (verbatim, chat 2026-12-01).**
> "đề xuất 1 thì hiện tại liên quan đến 1 vấn đề tôi muốn cái thiện đó chính là workflow hiện tại chỉ đang chạy để ráng cho ra 1 bản MVP mà skip qua bước prototype, và đối với từng giai đoạn thì có cần thiết cho cả team gioongs như là security-reviewer vào hay là không"
> "kết hợp hướng A này với các đè xuất cải htienej ở trên đi"

> "kết hợp cách sửa này với plan ở trên luôn đi rồi tôi sẽ duyệt 1 lần luôn" (after: "mỗi lần clear session xong sau đó tiếp tục thì tôi phải chọn plan để thực thi")

"Hướng A" = optional Prototype stage inside `/feature-workflow` planning. "Các đề xuất ở trên" = cost-review recommendations 1 (Main rewrites plan/prototype on Opus), 2 (security timing / mid-Execute re-plan), 3 (implementer reads, UI task size), plus the process fix (overlapping milestone report ranges).

**Scope:** AC1–AC8 below. **Non-goals:** prototype in `/project-init` (follow-up); the same latent first-20-lines match in `hooks/stack-change-detect.sh:85` (follow-up); auto-picking among several genuinely active plans (follow-up); reviewer models; the Execute risk → review rule (unchanged); recomputing old cost reports; `--since auto` (D6).

### Acceptance criteria
- **AC1 Prototype stage.** `skills/feature-workflow/SKILL.md` Stage 1 gets step `Prototype (optional)` between Explore and Impact and design:
  - trigger: user-visible UI/visual output, or a requirement with ≥ 2 readings that lead to different UX; otherwise the plan says `Prototype: skipped (<reason>)`;
  - Main spawns `prototyper` (new agent, sonnet, no Bash) with a packet (goal, screens/states, sample data, constraints). It writes one self-contained `docs/plans/features/feature-<slug>/prototype.html` (no network, no deps) and returns ≤ 10 lines;
  - the user reviews it: an allowed mid-planning question; ≤ 3 feedback rounds; each round's feedback goes batched in one `SendMessage` to the same prototyper (fallback: a fresh prototyper with the file path + the batched feedback); Main never edits the prototype; no reviewer runs on it;
  - after agreement, acceptance criteria cite it (`matches prototype.html: <section>`) and Execute packets list it as a file to read. Still disagreeing after round 3 → remaining differences go to `Assumptions to confirm` (impact large) and the approval gate.
- **AC2 Planning writes.** While prototype rounds are open, Main may write `feature-plan.md` once with only *What This Feature Does* and *Existing System Context* (so a `/clear` loses nothing); design, tasks and `implementation-plan.md` start after the prototype is agreed. Feedback at the approval gate: one edit pass per round (D5).
- **AC3 Team matrix, one copy.** SKILL Stage 1 §5 holds the only matrix:

  | Stage | Always | On trigger | Never |
  |---|---|---|---|
  | Prototype | user feedback | — | any reviewer |
  | Planning | Explore (haiku), requirements-critic | architect-reviewer (boundaries, dependency direction, data ownership, new abstraction, reliability/perf); test-strategist (rules, persistence, API, integration, async, regression); **security-reviewer** (serves HTTP/opens a port, runs commands built from untrusted input, takes untrusted input at a trust boundary, handles secrets/auth, exposes data such as logs/transcripts) | — |
  | Execute | unchanged: see `## Risk → review` | | |
  | Amendment (Checkpoint C plan change) | requirements-critic on the amended task | security-reviewer if the amended task meets the planning security trigger | the full planning team |

  - Every accepted security-reviewer planning finding of severity ≥ medium appears in a task's `acceptance` (cite `S<n>`) or in `Unresolved disagreements`.
  - Amendment rule lives once in Checkpoint C: the critic (and security on trigger) runs on the *proposed* change *before* the user is asked, so the user approves a critiqued change once.
  - PROTOCOL §2 `feature`: "security-reviewer when relevant" → "security-reviewer per the calling skill's triggers".
- **AC4 Implementer.** `agents/implementer.md`: locate with `grep -n`, read only the needed range (Read `offset`/`limit`); never read a whole file over ~150 lines; one Edit per region; whole-file Write only for new files. SKILL Stage 1 §6: a UI task covers one view/component; page + list + panel work is split.
- **AC5 Overlap warning.** `bin/cost-report.sh --since T`: for each `<project>/docs/*-cost-report-*.md` except `project-cost-report-*` that has a `Generated` line, end = its `_Range:` until if not `-`, else its `Generated`; if end > T (normalized UTC) print `cost-report: warning: --since <T> overlaps <file> (ends <end>)` to stderr. Files without a `Generated` line (e.g. the empty stdout target being written) are skipped. Stdout, goldens and exit code unchanged. `docs/feature-review-convergence-cost-report-2026-11-23.md` gets a manual note: its range overlaps `feature-pr-autonomy-docs-sync`; correct since = `2026-11-19T04:04:59Z`.
- **AC6 Docs.** `docs/usage.md` §B lists the Prototype step and the matrix; its "Phân bổ model" table and `README.md` agents list get a `prototyper` row.
- **AC7 Test.** `tests/planning-policy.sh` greps AC1–AC4 rule text, plus negative greps that the superseded wording is gone (`security-reviewer when relevant`, "The user prompts once", "Do not ask the user during Stage 1 (except", the "no mid-planning questions" policy lines without the prototype exception). Existing tests pass.
- **AC8 Active-plan detection.** `hooks/active-plan.sh` treats a plan as active only when its *first* `Status:` line (the header) is `Approved` or `In Progress`. A plan whose header is `Done`/`Draft` but whose body mentions `Status: Approved` is not reported. On the current repo the hook prints no `Active plan(s)` line (only Done/Draft plans exist), so `tiếp tục` after `/clear` no longer asks which plan.

## Existing System Context
Verified (read this session):
- `skills/feature-workflow/SKILL.md` (262 lines; `~/.claude/skills/feature-workflow` → repo). Line 16 "Do not ask the user during Stage 1 (except the PROTOCOL's single no-deliverable question)"; Stage 1 §5 reviewer triggers (lines 47–49); `## Risk → review` (lines 215–218); Checkpoint C; Finish writes the cost report by stdout redirect.
- `skills/planning-team/PROTOCOL.md` (98 lines): §1 "The user prompts once", §2 profiles, §3 "No mid-planning questions", §5 "one rewrite of a plan file costs less than many small Edits", §6 SendMessage fallback, §11 triage.
- `CLAUDE.md` (repo) = `~/.claude/CLAUDE.md` (symlink, verified): lines 69 and 79 "no mid-planning questions", line 88 "Planning does not stop to ask".
- `~/.claude/agents` → repo `agents/` (directory symlink, verified): a new agent file is live without linking.
- `agents/implementer.md`: sonnet; no read-range rule. `README.md` lines 18–24 agents list with models; `docs/usage.md` §B (line 35+) and "Phân bổ model" (line 78).
- `bin/cost-report.sh` (73 lines): `--since/--until` normalized with `date -u` (line 14); `_Range:` footer (line 73). `tests/cost-report.sh`: fixture copy of bin/ in `$tmp/wf`, goldens in `tests/golden/`.
- `tests/model-policy.sh` greps SKILL.md, implementer.md, README.md, docs/rules.md (must keep "implementer always runs on sonnet" and the reviewer opus line).
- Milestone reports (read this session via grep): pr-autonomy `Generated 2026-11-19T04:04:59Z`; review-convergence `_Range: since 2026-11-18T14:31Z`, total $35.0349; pr-autonomy total $20.5866.
- `hooks/active-plan.sh:24` greps `Status: *(Approved|In Progress)` anywhere in each `*implementation-plan.md`; two Done plans match through body text (`feature-planning-team/implementation-plan.md:33`, `feature-cost-resource-management/implementation-plan.md:51,190`), so every SessionStart reports 2 active plans and says "ask which one if several". `tests/active-plan.sh` builds fixtures with `Status: Approved` (line 25). `bin/docs-check.sh:20` reads the header from line 2; `hooks/stack-change-detect.sh:85` uses `head -n 20`.
- No `docs/architecture.md` / `plan.md` code map → suggest `/code-map`.
- Known pitfall: verify = literal `./tests/<name>.sh` calls or plain grep chains.

Evidence (cost-review 2026-12-01): session `0f9f49a2` ($10.24; 67 Edits + 9 Writes on plans, prototype rewritten twice, 8 publishes, context to ~358k); `153a1daf` (T3 amended twice, security constraint found after planning, 5 child resumes; dashboard-ui FPA 0%); T4a a1 (`cat -n` of 4 whole files, context 30k→172k).

## Domain and Boundaries
Workflow text (skills, agents, protocol, global policy) and one tool (`cost-report.sh`). New role `prototyper`: owned by `/feature-workflow` Stage 1, never used in Execute. Single source of truth for team triggers: SKILL §5 (PROTOCOL defers to it, as it already does for architect/test).

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Global policy + PROTOCOL §1/§3 + SKILL l.16 | user asked nothing mid-planning (1 exception) | + prototype review as 2nd exception | invariant change (A4, large) |
| SKILL Stage 1 | no prototype; Main may prototype ad hoc | optional step, sonnet | extra cost if trigger fires wrongly |
| Team triggers | "when relevant" | one matrix in SKILL §5 | security runs less on plain bin/ work, more on servers/logs |
| Checkpoint C | user approves raw plan change | critic first, then user | +1 cheap subagent per amendment |
| implementer | free reading | ranged reads | may report `blocked` more often |
| cost-report.sh | silent overlap | stderr warning | dashboard may surface the warning in logs (checked at phase gate) |
| active-plan.sh | any `Status:` line in the file | first `Status:` line only | a plan without a header Status is no longer reported (all plans use the template header) |

## Proposed Design
Stage 1: Clarify → Explore → **[trigger?] prototyper → prototype.html → user ≤ 3 rounds (SendMessage / fresh fallback); Main writes only context sections** → Assumptions → Design → Reviews (matrix) → Tasks (security S<n> → acceptance; UI split; packets cite prototype) → write plan → approval (one edit pass per round).
Execute, Checkpoint C plan change: Main drafts the change → requirements-critic (+ security on trigger) → integrate → ask the user once → edit plan → resume.

`agents/prototyper.md`: `model: sonnet`; tools Read, Write, Edit, Glob, Grep (no Bash, no Agent); writes only the path in its packet; one self-contained HTML, inline sample data, no network/deps; return ≤ 10 lines (path, screens covered, open questions); a feedback message → apply all items, same return.

## Architecture Review
architect-reviewer, Round 1: `agree-with-changes`, 12 findings, all accepted: (1) global policy lines → in T3 files, superseded wording rewritten; (2) one matrix in SKILL, PROTOCOL defers, Execute row points to Risk section; (3) amendment rule in Checkpoint C, critic before asking; (4) security trigger narrowed to "commands built from untrusted input"; (5) skip files without `Generated` (stdout target); (6) README/usage model tables + old report in write-sets; (7) prototyper without Bash; (8) SendMessage fallback; (9) A6 dropped (verified symlink); (10) round-3 disagreement → assumptions; (11) context sections written early (AC2); (12) `/code-map` suggested. Alternative `--since auto` → D6. No Round 2 (no `disagree`, no blocker).

## Data Store
None identified.

## Resource budget
D1–D7: no new resources (Markdown + bash). D8 tokens: estimate from the 2026-12-01 project-report averages (not rule-b per-class history): 7 tasks × ~1.3 implementer runs × $0.35 + 2 reviewer runs × $0.27 + Main ≈ $3 → **≈ $7 (±50%)**. Ongoing: a prototype round = one sonnet subagent run (estimate $0.3–1.5 per feature), replacing Main-on-Opus prototyping (~$5 observed in `0f9f49a2`).

## Test Strategy
test-strategist, Round 1 (all accepted):
| AC | Level | Test |
|---|---|---|
| AC1 | policy grep | SKILL has `Prototype (optional)` between Explore and "Impact and design" (line order), `Prototype: skipped (`, `SendMessage`, `matches prototype.html`; prototyper.md has `model: sonnet`, `prototype.html`, no `Bash`/`Agent` in `tools:` |
| AC2 | policy grep | SKILL has the context-sections-only rule; PROTOCOL §5 keeps "one rewrite" |
| AC3 | policy grep | matrix header + 4 rows in SKILL; `S<n>` rule; amendment text in Checkpoint C; `security-reviewer when relevant` absent from PROTOCOL and SKILL |
| AC4 | policy grep | implementer.md has `grep -n`, `offset`, `150 lines`; SKILL §6 "one view/component" |
| AC5 | fixture integration (tests/cost-report.sh) | overlap → exact stderr line; since = end → silent; since > end → silent; no `--since` → silent; `project-cost-report-*` ignored; `_Range` until preferred over Generated; `until -` → Generated; file without `Generated` skipped; no `docs/` → no error; non-UTC `--since` normalized; stdout has no "warning"; goldens unchanged |
| AC6 | grep | usage.md has Prototype + matrix + prototyper row; README has prototyper; old report has the note |
| AC7 | self | `./tests/planning-policy.sh` passes; negative greps for superseded wording |
| AC8 | fixture (tests/active-plan.sh) | header `Status: Done` + body `Status: Approved` → no `Active plan(s)`; header `Status: Approved` → reported; header `In Progress` → reported; existing cases pass |

Not testable by grep: that the trigger fires correctly, that Main/implementer obey the rules. Measured instead at the next `/cost-review`: plan Edit+Write count in a planning session (baseline 76 in `0f9f49a2`; target ≤ 25), main $ per planning session, implementer cache read per call.

## Key Design Decisions

**D1 — Who builds the prototype**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. New `agents/prototyper.md` (sonnet) | role file, model + tools pinned | model fixed by frontmatter; least privilege; grep-testable | one more agent file + doc rows | ~25 lines | low |
| B. `general-purpose` + `model: sonnet` per spawn | rules in each packet | no new file | relies on Main remembering `model` | 0 files | Opus by mistake |
| C. `implementer` | reuse | exists | contract is "one task of an approved plan" | 0 | contract drift |
- **Recommendation:** A. **Beats B because** the saving depends on Sonnet every time; frontmatter enforces it (fact: `0f9f49a2` ran on Opus). **Would flip if** you want no new agent roles.

**D2 — Where the prototype lives**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. `docs/plans/features/feature-<slug>/prototype.html`, committed with the plan | next to the plan | the headless child can read it (agent-office T4a did) | one HTML per UI feature in repo | none | low |
| B. scratchpad | throwaway | nothing committed | lost on `/clear`; child cannot read it | none | Execute without reference |
- **Recommendation:** A. **Beats B because** Execute runs in a new session. **Would flip if** prototypes exceed ~200 KB.

**D3 — Prototype review vs "no mid-planning questions"**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. 2nd allowed touchpoint, ≤ 3 rounds, only on trigger; rewrite all 5 policy lines | UX agreed before the plan | removes the plan-edit loop | planning no longer one-shot; global policy changes | small | user stalls planning |
| B. Show the prototype only at the approval gate | keep one-shot | no policy change | plan written before UX agreed → `0f9f49a2` loop | none | re-plans |
- **Recommendation:** A. **Beats B because** B reproduces the observed cost (plan edited 67× while the prototype changed). **Would flip if** prototypes rarely change after round 1.

**D4 — Amendment check**: no credible alternative to "requirements-critic on the proposed change, security only on trigger": the full team costs ~5× more, and an unconditional security run repeats the cost-regression architect flagged for "runs commands"; the T3 failure was a missing criterion, which the critic checks.

**D5 — Limiting plan rewrites (request item 1)**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Keep PROTOCOL §5 (one rewrite per review round) + AC2 (no design/task writes during prototype rounds; one edit pass per gate round) | targets the cause seen in `0f9f49a2` (plan edited while prototype changed) | no conflict with §5; fewest rules | allows a full rewrite once per round | none | low |
| B. After the first draft, Main edits plans with Edit only, never Write | hard cap on rewrites | simple to state | contradicts §5 (one rewrite < many Edits, measured basis of §5); many small Edits grow context | small | more Edits, more cost |
- **Recommendation:** A. **Beats B because** the observed cost was 67 Edits, not the 9 Writes; B pushes toward more Edits. **Would flip if** the next cost-review still shows > 25 plan writes per planning session.

**D6 — Preventing overlapping milestone ranges**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. stderr warning on `--since` | detects, does not change output | no contract change; goldens intact | Main can ignore it | ~15 lines | low |
| B. `--since auto` computes since from the newest report | removes the manual step | prevents the error | new flag; Finish/cost-review text change | ~25 lines + docs | contract change |
- **Recommendation:** A. **Beats B because** it is the smaller change and the overlap happened once. **Would flip if** another overlapping report appears after the warning ships.

## Assumptions to confirm
- A1: Prototype trigger = user-visible UI/visual output or ≥ 2 UX readings; CLI-output features do not count · basis: agent-office/dashboard-ui churn · if wrong, adjust trigger text · impact small
- A2: ≤ 3 feedback rounds · basis: no data · if wrong, change the number · impact small
- A3: D5-A (keep PROTOCOL §5) instead of a hard no-rewrite rule; this narrows request item 1 · if wrong, D5-B · **impact large**
- A4: Prototype review becomes a 2nd allowed mid-planning user touchpoint; the global policy `CLAUDE.md` (= `~/.claude/CLAUDE.md`, all projects) lines 69/79/88, PROTOCOL §1/§3 and SKILL line 16 are rewritten · basis: D3 · if wrong, D3-B · **impact large**
- A5: `/project-init` gets no prototype step now · impact small
- A6: Thresholds ~150 lines (ranged read) and "one view/component" (UI task) · basis: T4a read 4 files whole, 3 UI parts in one task · if wrong, tune numbers · impact small
- A7: Work beyond the literal request: AC6 docs, AC7 test, README row · basis: repo convention · impact small
- A8: AC1–AC4 are proven by grep of rule text, behavior only by the next cost-review metric · impact small
- A9: No `owner: human` learning task (lesson `plan-human-task-declined`); all tasks `owner: implementer` · if wrong, T5 is the candidate · impact small
- A10: `SendMessage` is available to Main in chat sessions (used in planning before); fallback defined · impact small

- A11: AC8 (hook fix) was added by the user after the Round 1 reviews; it was not reviewed by the planning team (2 files, low risk, has a fixture test) · if wrong, review it in Execute · impact small

## Unresolved disagreements
None. (Architect leaned slightly to `--since auto`; recorded as D6, not disputed.)

## Open Questions / Risks
- Trigger too broad → prototype cost on features that do not need it (the `Prototype: skipped (<reason>)` line is checked by requirements-critic).
- Global policy change affects every project, not only this repo.
- Grep tests can pass while text elsewhere contradicts it → negative greps for superseded phrases.

## Facts, Assumptions, Recommendations, Decisions
- Facts: Existing System Context and evidence above.
- Assumptions: A1–A10.
- Recommendations: D1-A, D2-A, D3-A, D4, D5-A, D6-A.
- Decisions (user): direction "combine Option A (prototype stage) with the cost-review improvement proposals". Details (D1–D6, A3, A4) await approval.

## Approval
Status: Approved · Scope: AC1–AC8 incl. A3 (D5-A) and A4 (global policy change) · Date: 2026-12-01 · Approval record: user replied "duyệt" in chat, 2026-12-01
