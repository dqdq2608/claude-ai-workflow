# Review convergence — Feature Plan

## What This Feature Does
**Problem (verified fact):** in Execute, `reviewer` rejects the same task 4–5 times. After the 2nd rejection Main must ask the user, so the user is pulled in repeatedly and each retry costs an implementer + reviewer run.

**Diagnosis (answered in chat, recorded here):** neither side alone. Evidence:
- *Implementer defects are real:* lessons `fix-examples-not-class` (fixed the named examples, not the bug class), `gate-false-pass-silent-failure` (5 rejections, swallowed errors → `ok`), `fail-open-empty-secret`, `redirect-by-regex`.
- *The loop does not converge:* each re-review is a fresh full audit (reviewer gets no prior findings), check 3 is unbounded, the ~10-findings cap reveals issues in batches, the retry packet carries only the last round, the reviewer lacks the plan constraints the implementer got, and Checkpoint C only asks "retry?". `feature-pr-autonomy-docs-sync` T1 reached attempt 4 and passed only once review was bounded to the previous findings with new minors moved to follow-ups.
- The full scenario list (32 items, groups A–F) was given in chat; this plan fixes A1, C13, B9 and F31, the items the user picked.

**Actors:** Main (the Execute session; the child in parent+child mode), `implementer`, `reviewer` / `security-reviewer`, triage agents (`requirements-critic`, optionally `test-strategist` / `architect-reviewer`), the user.

**Expected behavior (user decisions in chat):**
- **A1 — bounded re-review.** A re-review checks prior findings, regressions and acceptance. A new finding counts only if it is a blocker; otherwise it is `follow-up`.
- **C13 — cumulative findings.** The retry packet carries every finding from every round with its status.
- **B9 — same context.** The reviewer gets the implementer packet's constraints, plan decisions and applicable Known pitfalls (never the implementer's notes).
- **Option 3 — triage instead of asking.** After the 2nd rejection Main runs the planning-team triage. Labels: `packet | out-of-acceptance | plan-change | real-defect`. Auto-handle everything except `plan-change`, which goes to the user with a prepared proposal.
- **Cap A — fixed.** Max 3 attempts and 1 triage per task. Early stop: an a3 rejection repeating a class the triage packet addressed is presented as a `plan-change` proposal.

**Recommendations added by Main / reviewers (not user decisions; confirm at the gate):**
- Finding IDs `F<n>` and a reviewer `prior:` line (needed for C13 and A1).
- Blocker definition and safety rules (R-safe below).
- Triage persistence and the plan-change yes/no path (needed for Resume and termination).
- No triage for `review: self` or `owner: human` tasks (A2).

**Acceptance criteria:**
- **AC1 `agents/reviewer.md`:**
  - Input adds: constraints, plan decisions, Known pitfalls, and `prior findings` (`F<n>` + text + status, IDs assigned by Main).
  - Defines blocker = an acceptance criterion not met, verify fails, data loss, a security issue, or wrong behavior on a path the task changed.
  - Re-review rule (when prior findings are given): check each prior finding, regressions, and acceptance. A new non-blocker finding is tagged `follow-up` and does not block `verified`.
  - Return adds one `prior:` line (`F<n> resolved|open`, each). It does not count toward the ~10 findings cap. New findings carry no ID.
  - A blocker can never be tagged `follow-up`.
- **AC2 `skills/planning-team/PROTOCOL.md` gains `## 11. Execute triage` (append only; §1–§10 unchanged):**
  - Main spawns the agents; triage agents never spawn. `requirements-critic` always runs; add `test-strategist` only when a finding is about tests/verify, `architect-reviewer` only when it is about design/boundaries.
  - Inputs, pasted by Main: verbatim request, the task's acceptance/constraints/decisions, all findings with `path:line` and the relevant diff hunks.
  - The 4 labels, defined, and the return format.
  - Rules:
    - triage never changes a severity;
    - a blocker, a security `critical`/`high`, or a `major` about correctness or data loss can never be `out-of-acceptance`;
    - when agents disagree, the most restrictive label wins (`plan-change` > `real-defect` > `packet` > `out-of-acceptance`), and `out-of-acceptance` needs every triage agent to agree;
    - triage proposes, never approves.
- **AC3 `agents/requirements-critic.md`:** ≤ 2 added lines saying: when the packet says `triage`, follow the packet's return format.
- **AC4 `skills/feature-workflow/SKILL.md`** (net growth ≤ ~30 lines):
  - Step 2 reviewer packet = B9 fields + prior findings. A re-review always gets the prior findings, including a Resume re-review.
  - Step 3, on a rejection:
    - Main assigns `F<n>` IDs and appends the findings to the plan, keeping the cumulative record. Security-reviewer findings use `S<n>`.
    - The retry packet carries all findings with status, plus the class and "audit similar branches" instruction.
    - After the 2nd rejection (`review: reviewer…` only; not `self`, not `owner: human`), Main triages, then ONE Edit writes the labels into the statuses plus `triage: done`.
    - Label handling as in the Proposed Design. a3 runs on `model: opus`.
    - An a3 rejection goes to Checkpoint C; a repeated class is presented as a `plan-change` proposal.
    - `plan-change` → Checkpoint C with an Options-format proposal. On yes, Main edits the plan and runs a3. On no, the user labels each such finding `follow-up` or `real-defect`, then a3. The counter is never reset, so there is no a4.
  - Step 5: the `verified` Edit also appends that round's `follow-up` findings.
  - Resume: `attempts: 2/3` without `triage: done` → triage first. A reviewer spawned with `attempts > 0` gets the prior findings.
  - Checkpoint C: "rejected twice" → "rejected a 3rd time, or triage returns `plan-change`".
  - Models: attempt 2 opus for Core Domain/high-risk stays; attempt 3 is opus for every task.
  - Task lifecycle: `max 3 attempts, 1 triage`.
  - Template: `attempts: 0/3`, `model: sonnet (opus on attempt 2 of a high-risk task and on attempt 3)`, `findings:` line.
  - Finish step 9 lists every `follow-up` / `out-of-acceptance` finding.
  - Security re-review stays a full review.
- **AC5 docs:** `docs/rules.md` (lifecycle line 4, template lines 26/29, one triage sentence), `docs/usage.md:84` implementer row + one triage sentence, `README.md:21` implementer comment.

**In scope:** the files above.

**Out of scope:**
- First-review scope: unchanged (A3).
- PR follow-up `≤ 2 attempts`: unchanged.
- `agents/security-reviewer.md`: unchanged (full re-review).
- Cost-report parsing: unchanged (`T<n> triage: …` groups under T<n>).

**Original request (verbatim):**
1. "giờ nguwoif dùng workflow của tôi đang có vấn đề là reviewer từ chối implementer 4-5 lần liên tục, như vậy thì kể từ lần từ chối thứ 2 trở đi muốn implement lại thì phải hỏi người dung. Vậy vấn đề là do implementer đang thực hiện sai hay là reviewer đang mong chờ 1 kết quả nhiều hơn như vậy, nếu không phải do vấn đề trên thì hãy liệt kê nhiều nhất có thể về các kịch bản có thể gây ra vấn đề này với workflow ở trên"
2. "A1, C13, B9 thì ok nhưng mà F31 thì thay vì hỏi người udngf thì cho nó nói chuyện với team plan luôn được không"
3. "otpion 3 ok, nhưng mà giới hạn vòng lặp bao nhiêu là đủ, sẽ tùy biến hay có 1 số cố định"
4. "ok, lập plan đi"

## Existing System Context
- No `docs/architecture.md` or `plan.md` exists (verified). The code map below covers the affected area.
- `~/.claude/skills/*` and `~/.claude/agents` are symlinks into this repo (verified).
- Tests are shell scripts in `tests/`. No test reads the touched prose files (test-strategist, verified by grep). Previous SKILL tasks used grep-chain `verify`.
- `tests/link-skills.sh` runs offline with a throwaway HOME (verified).

| Element | Path | Entry / note | Tests |
|---|---|---|---|
| Per-task loop, Resume, Checkpoint C, Models, lifecycle, template | `skills/feature-workflow/SKILL.md` | `### Per-task loop` ~:149–156, `### Resume`, `### Checkpoint C` ~:163, Models ~:141, lifecycle ~:210, template ~:228 | none (grep verify) |
| Reviewer contract | `agents/reviewer.md` | Input / Check / Return | none |
| Triage protocol | `skills/planning-team/PROTOCOL.md` | §1–§10 planning; new §11 | none |
| Critic | `agents/requirements-critic.md` | Read/Grep/Glob only | none |
| Security reviewer (unchanged) | `agents/security-reviewer.md` | severities critical/high/medium/low | none |
| User docs | `docs/rules.md`, `docs/usage.md`, `README.md` | Vietnamese | none |
| Attempt parsing (unchanged) | `lib/report.jq:19`, `:106` | `a<k>` in desc; groups by `T<n>` | `tests/cost-report.sh` |

## Domain and Boundaries
- Main owns the loop and the plan record. It is the single writer, assigns the IDs, and writes the labels.
- The reviewer owns the verdict and the severity.
- Triage agents own only labels and proposals. They never approve, edit or spawn.
- The user owns every change to scope, acceptance, verify, write-set or design.

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Re-review | full re-audit each round | prior + regressions + acceptance; new non-blocker → follow-up | a real `major` may be deferred → persisted and listed at Finish |
| Retry packet | last findings | cumulative `F<n>` with status | ~1 line per finding |
| Reviewer input | ID, acceptance, verify, files | + constraints, decisions, pitfalls, prior | fewer demands against plan decisions |
| After 2nd reject | ask user | triage → a3 or Checkpoint C with proposal | +1 run (critic), up to 3 |
| Cap | 2, then user (in practice 4–5) | 3 + 1 triage, no a4 | bounded |
| Resume | status/attempts only | + `triage: done`, prior findings | crash-safe triage cap |

## Proposed Design
```mermaid
sequenceDiagram
  participant M as Main
  participant I as implementer
  participant R as reviewer
  participant T as triage (critic [+test/arch])
  participant U as user
  M->>I: a1 packet
  I-->>M: completed
  M->>R: review (B9 context)
  R-->>M: rejected → Main records F1..Fn
  M->>I: a2 packet (all F*, classes)
  I-->>M: completed
  M->>R: re-review (prior F*)
  R-->>M: rejected → Main records new F*
  M->>T: triage (request, acceptance, F* + path:line + hunks)
  T-->>M: label per F*
  M->>M: ONE Edit: labels + triage: done
  alt any plan-change
    M->>U: Checkpoint C + Options proposal
    U-->>M: yes (plan edited) / no (user labels follow-up|real-defect)
  end
  M->>I: a3 on opus (packet text, real defects)
  I-->>M: completed
  M->>R: re-review (prior F*, follow-ups marked)
  alt verified
    M->>M: ONE Edit: status, evidence, follow-ups; commit
  else rejected
    M->>U: Checkpoint C (repeated class → plan-change proposal)
  end
```
**Finding record (plan, Main writes):** `F<n> [sev] <path:line> — <problem> · class: <class> · status: open|resolved|follow-up|<label>`. The task also gets a `triage: done` line.
**Triage return:** `F<n> → packet|out-of-acceptance|plan-change|real-defect — <reason>`. Add the packet text for `packet`, and the proposed change for `plan-change` (acceptance/verify/write-set/design). Max ~15 lines.
**Label handling:**

| Label | What Main does |
|---|---|
| `packet` | adds the text to the a3 packet |
| `real-defect` | keeps it in the a3 packet with its class |
| `out-of-acceptance` | sets status `follow-up` and tells the a3 reviewer |
| `plan-change` | Checkpoint C (`/cost-estimate` only if resources change) |

**R-safe:**
- A blocker can never be tagged `follow-up`.
- Triage never changes a severity.
- A blocker, a security `critical`/`high`, or a correctness/data-loss `major` can never be `out-of-acceptance`.
- The most restrictive label wins, and `out-of-acceptance` needs unanimity.

## Architecture Review
`architect-reviewer` returned agree-with-changes. All 11 findings were accepted and integrated:
- persist follow-ups at `verified`;
- persist triage with `triage: done`, plus the Resume rule;
- define the plan-change yes/no path with no a4;
- add the missing README, template and step-3 text to the write-set and verify;
- security-reviewer stays a full review with `S<n>` IDs;
- Main owns the IDs, and `prior:` sits outside the findings cap;
- add the severity/label rules;
- define blocker;
- paste diff hunks for triage;
- write out the `self`/`human` exclusions;
- add the code map table.

Its alternative "A1+C13+B9 only, defer triage" was not adopted because the user decided Option 3. Its advice "critic alone by default" was adopted.

## Data Store
None identified.

## Resource budget
- D1–D7: no new resources.
- D8 tokens: cannot estimate (rule b: < ~10 comparable tasks). Basis: triage runs only for tasks rejected twice, with 1 critic run and ≤ 3 runs total. Recent reviewer opus runs cost $0.29–0.59 each (`docs/feature-pr-autonomy-docs-sync-cost-report-2026-11-19.md`).

## Test Strategy
`test-strategist` ran.
- **Level:** static grep and diff per AC, as literal commands.
- **Phase gate:** `./tests/link-skills.sh` (offline). The draft gate `./tests/docs-check.sh` was vacuous and is dropped.
- **Mapping:** AC1→T1, AC2→T2, AC3→T1, AC4→T3, AC5→T4. The grep lists are in implementation-plan `verify`. Greps prove presence only; for T1 and T3 the independent reviewer checks the semantics.
- **Cross-file consistency (T4 verify):**
  - the 4 labels appear in both PROTOCOL.md and SKILL.md;
  - `follow-up` appears in both reviewer.md and SKILL.md;
  - `0/3` appears in both SKILL.md and rules.md.
- **Behavior check (manual, after merge, ~$1–2, read-only, not in the suite):**
  - (a) replay the T1 history from feature-pr-autonomy with the new reviewer.md: does it emit `prior:` lines and tag new non-blockers `follow-up`?
  - (b) triage dry-run on 4 hand-labelled findings, one per label, plus a security-high finding that must not become `out-of-acceptance`.
  - (c) check that the triage output is not in plan-review format.
- **Unverifiable until real runs:** convergence, a3 pass rate, early stop. These show up in the next feature's cost report (attempt distribution, rejections per task).

## Key Design Decisions
**KD1 — loop cap** (user accepted Option A in chat).

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A fixed 3 + 1 triage + early stop | a1, a2, triage, a3 opus, then user | predictable; matches `fix-examples-not-class` (a3 passed) | an a4 that would pass is cut | low | low |
| B by risk | high-risk 4, others 2 | spends more effort where stakes are high | loops more exactly where the user should decide | low | medium |
| C while findings shrink, ceiling 5 | progress-driven | uses converging cases | reviewer non-determinism makes the signal noisy | medium | medium |
- **Recommendation:** A.
- **Beats the runner-up because:** C's signal is the reviewer variance this feature fights.
- **Would flip if:** cost reports show that user-approved a4 runs usually pass → raise the cap to 4.
- Status: **Decision** (user).

**KD2 — where triage lives.**

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| PROTOCOL §11 + existing agents, Main pastes format | reuse the critic (+test/arch); 1–2 lines in the critic | no new agent; one source for the format; matches "team plan" | the critic's plan-review prompt may leak into triage | 1 section + 1 line | low |
| New `triage` agent | dedicated prompt | clean prompt | new file, overlaps the critic | new agent | low |
- **Recommendation:** PROTOCOL §11.
- **Beats the runner-up because:** the user asked for the planning team, and the format stays in one place.
- **Would flip if:** dry-run (c) shows triage output drifting into plan-review format.
- Status: Recommendation.

**KD3 — which new findings count on a re-review.**

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| only blockers (defined) | else `follow-up`, persisted | proven on T1 a4; converges | a new real `major` is deferred | low | medium (mitigated: persisted + listed at Finish) |
| only in lines changed since last review | needs a diff baseline | precise | tasks stay uncommitted until verified, so there is no baseline | medium | medium |
- **Recommendation:** only blockers.
- **Beats the runner-up because:** no baseline mechanism exists.
- **Would flip if:** follow-up lists turn out to contain real bugs that later ship.
- Status: Recommendation.

**KD4 — early stop.** `no credible alternative`. With cap 3 it does not change *when* Main stops; it changes *what* the user gets: a repeated class becomes a `plan-change` proposal instead of a bare question. Main judges "same class" by comparing the classes in the a3 findings with those in the triage packet.

**KD5 — triage for `review: self`.**

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| No triage for self | Main fixes itself; after a3, ask | cheap; triage of Main's own verdict would not be independent | self tasks get no diagnosis | none | low (low-risk tasks) |
| Triage for self too | same loop | uniform | pays agents to second-guess Main's own review | +1–3 runs | low |
- **Recommendation:** no triage for self.
- **Beats the runner-up because:** the triage would not be independent of the reviewer.
- **Would flip if:** self tasks start hitting a3.
- Status: Recommendation.

## Assumptions to confirm
- A1: No `owner: human` learning task · repo precedent (feature-pr-autonomy T3) and lesson `plan-human-task-declined` · if wrong, T2 (PROTOCOL §11, small) becomes the human task · impact small
- A2: Triage only for `review: reviewer…` tasks (KD5) · reviewer recommendation · if wrong, step 3 also covers self · impact small
- A3: The first review stays unbounded; only re-reviews are bounded · the user approved A1 as "re-review" · if wrong, check 3 of reviewer.md also changes and first-review behavior shifts · impact **large**
- A4: PR follow-up keeps `≤ 2 attempts` · out of the request · if wrong, one more SKILL line · impact small
- A5: Edits go live through symlinks once the branch is checked out; a running child keeps the text it loaded · symlinks verified · impact small
- A6: Parent step 0 creates `feat/review-convergence` from the current branch `fix/cost-review-learnly` (3 untracked cost reports, left untouched) · if wrong, branch from main · impact small
- A7: Additions not picked by the user: `F<n>` IDs, `prior:` line, blocker definition, R-safe rules, triage persistence, plan-change yes/no path · needed for C13/A1/Resume/termination · if rejected, A1 and C13 are untestable and a crash can repeat triage · impact **large**
- A8: Security re-review stays a full review (security-reviewer.md unchanged) · simplest and safest · if wrong, security re-reviews stay unbounded within the cap (still stops at a3) · impact small
- A9: Behavior is validated only by the manual check and the next cost report, not by the suite · prose and LLM behavior · impact small

## Unresolved disagreements
None. All Round 1 verdicts were `agree-with-changes` with no blocker, so no Round 2 was needed.

## Open Questions / Risks
- R1: Bounded re-review defers a real `major` → persisted as `follow-up` and listed at Finish.
- R2: Triage mislabels a defect → R-safe rules; the a3 reviewer still blocks on blockers.
- R3: SKILL.md growth → net ≤ ~30 lines, checked with `git diff --numstat`.

## Facts, Assumptions, Recommendations, Decisions
- **Facts:** Existing System Context, code map, evidence lines.
- **Decisions (user, chat):** A1, C13, B9, Option 3 triage, KD1 cap A.
- **Recommendations:** KD2, KD3, KD5, the A7 additions.
- **Assumptions:** A1–A9.

## Approval
Approved · scope: AC1–AC5, assumptions A1–A9 as written · date: 2026-11-23 · record: user "tôi duyệt plan convergence trước" (log-report plan dropped by the user)
