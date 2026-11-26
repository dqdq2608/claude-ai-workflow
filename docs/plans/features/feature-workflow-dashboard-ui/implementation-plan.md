# Workflow Dashboard UI — Implementation Plan
Plan: ./feature-plan.md · Status: Done (2026-11-26; T1, T3, T2 verified)
Steps: —

## Phase 1
### T1 — Sidebar navigation, Overview KPIs and the ui-ux-pro-max design in the dashboard page
- owner: implementer · status: verified
- depends_on: []
- files: [lib/dashboard.jq, tests/dashboard.sh]
- risk: low (presentation only; escaping and the one-file contract are guarded by existing tests) → review: self
- model: sonnet (opus on attempt 3)
- acceptance:
  - UI1–UI6 of feature-plan.md.
  - `tests/dashboard.sh` adds every T1 row of the feature-plan "Test Strategy" table, including:
    - the exact KPI totals;
    - `eq` panel count = `data-view` count;
    - print rule count = 2;
    - `<nav` before `id=sel` before `id=lb`;
    - `no 'P1 Cost'`.
  - All existing checks are kept, with the renamed titles.
  - `tests/dashboard-serve.sh` passes unchanged. The evidence says whether it ran or printed SKIP.
- verify: `./tests/dashboard.sh && ./tests/dashboard-serve.sh`
- attempts: 1/3
- findings: —
- evidence: `./tests/dashboard.sh && ./tests/dashboard-serve.sh` → dashboard: 74 checks passed; dashboard-serve: 62 checks passed (ran, no SKIP). Self-reviewed diff; only the 2 write-set files changed.

### T3 — Logs view (Amendment 1)
- owner: implementer · status: verified (a4, re-plan C′)
- re-plan C′ (Checkpoint C, "chọn C′ đi"): a4 is allowed once under this changed acceptance (opus, reviewer+security); a4 rejection → Checkpoint C again. Build on the uncommitted a3 diff. Scope: (i) never render Bash `command` — Bash shows its `description`, else just `Bash`; (ii) `redact` keeps the a3 S4 fix, replaces `\s{0,8}` with atomic `(?>\s*)` (F5, S5); (iii) every log string = `tostring | .[:2200] | redact | .[:200] | esc` (S9; also resolves F1); (iv) fix the F6 comment. Tests: check 3's `LOGCMD` marker and check 7's secrets move from `command` into a `description` / assistant text, plus a fixture asserting a Bash `command` marker never appears; a column-aligned `password:<20 spaces>V` fixture (F5); keep S4/S5 fixtures. S7/S8 → follow-up (no longer reachable through commands; assistant text only).
- depends_on: [T1]
- files: [bin/dashboard.sh, lib/dashboard.jq, tests/dashboard.sh, tests/dashboard-serve.sh, docs/cost.md]
- risk: high (untrusted log text rendered into HTML; secrets in log excerpts) → review: reviewer+security
- model: sonnet (opus on attempt 2 and 3)
- acceptance: L1–L9 of feature-plan.md Amendment 1.
  `tests/dashboard.sh` (static): `eq nav-links` includes `logs`, count 7→8; `"logs"` in the CSS hide rules; print rule `.panel[data-view=logs]{display:none!important}` present; the `--serve` hint line present; with an exec log + agents.log fixture holding marker `STATICLOGMARK`, it is absent from the static html; existing `no ac9 99999`, `eq scripts 1`, `no web-font` still pass.
  `tests/dashboard-serve.sh` (live; `export DASH_NOW=2026-02-01T00:00:00Z` before the first `start`, absolute `touch -d` times; checks 2–11 create their fixtures only after the `recovers`/`no-tmp` block, then `wait_for 10` on a fixture marker):
  1. Right after `start`, before any exec/agents fixture: `(no logs)` count 2.
  2. 11 exec jsonl with distinct mtimes and ids differing in the first 8 chars, plus `<uuid>-2.jsonl`: the newest 10 basenames shown, the oldest absent; all state fixtures among the newest 10. A symlink `zz.jsonl` → a marker file: marker absent. One file's UTC mtime string (`todate`) shown exactly.
  3. One session holding: init cwd after 3 hook events; Bash tool_use command `LOGCMD<script>alert(1)</script>`; `file_path`, `description`, `skill` and `pattern` inputs; `task_started`/`task_progress`/`task_notification` lines; result with `HANDOFF: checkpoint`. Each shown; script only as `&lt;script&gt;`. cwd and a description containing `"'><img src=x onerror=alert(1)>` → no raw `<img`; a tool input that is a JSON object → render succeeds.
  4. Markers in a `thinking` block, a `tool_result` and a `task_started.prompt` never appear.
  5. 45 text events `EV01..EV45`: `EV45` shown before `EV44` (`grep -bo` offsets), `EV05` absent; a 300-char text event's tail marker absent; a secret straddling char 200 → no partial secret prefix (redact before cap).
  6. States: no result + mtime `2026-01-31T23:55:01Z` (299 s) → `running`, `23:54:59Z` (301 s) → `idle`; mtime after `DASH_NOW` (negative age) → `running`; `is_error:true` → `error`; success → `done`.
  7. Redaction: command `GH_TOKEN=ghp_abc123 curl -H "Authorization: Bearer xyz789"` → `***` shown; `ghp_abc123`, `xyz789` absent; a line with an `sk-ant-` token, an `AKIA` + 16 uppercase-alnum token and `k=deadbeef01` → all three absent (build secret-shaped fixtures by string concatenation at run time, e.g. `"AK""IA"…`, so gitleaks in `git-guard.sh` does not block the test file's commit); U+202E and a control char (e.g. `\u001b`) stripped.
  8. A half-written last line, an empty file and one 5 MB single-line file (`head -c 5000000 /dev/zero | tr '\0' x`): render succeeds within the normal `wait_for 10`, that session shows ≤ 40 events.
  9. agents.log with 35 lines `AGLINE01..35`: `AGLINE35` shown, `AGLINE05` absent.
  10. Logs panel `class=panel data-view=logs` is not inside a `data-project` section.
  11. After the `recovers`/`no-tmp` block: export `v=$(ver)`, append a `LOGMARK` event → `wait_for` it in `$live/index.html`, and the version changes.
  Evidence: both scripts' check counts (no SKIP) and one `time` of a render over the real `~/.claude/logs/exec`.
- verify: `./tests/dashboard.sh && ./tests/dashboard-serve.sh`
- attempts: 3/3 — a3 (S4+S5, user option A) REJECTED by reviewer (security-reviewer: verified with 2 medium) → Checkpoint C 2026-11-26; a3 diff left uncommitted in the worktree. a4 (re-plan C′, opus, built on a3) → reviewer verified + security-reviewer verified
- findings (a1 and a2 verdicts were verified; findings outside acceptance are follow-ups):
  - F5 [major] lib/dashboard.jq:40 — a3 bounds `\s{0,8}[=:]?\s{0,8}` regress vs HEAD: > 8 whitespace after the separator leaks the value while `\S+` masks only the `:` (looks redacted): `password:            hunter2` → `password***            hunter2`; aligned YAML/.env/kubectl output · class: incomplete-redaction (regression) · status: open; fix: unbounded atomic `(?>\s*)` (tested by reviewer: linear on token+3000 spaces / +20000 newlines) + column-aligned fixture → resolved (a4)
  - S7 [medium] lib/dashboard.jq:40 — container values: `\S+` masks only `[`/`{`: `{"tokens": [ "V" ]}`, `{"api_keys": ["V1", "V2"]}` (V2), `{"token": {"value": "V"}}` · class: incomplete-redaction · status: follow-up (C′: commands no longer rendered; assistant text only)
  - S8 [medium] lib/dashboard.jq:40 — non-Bearer auth schemes leak the credential: `Authorization: Basic dXNl…`, `AUTHORIZATION=Basic V`, `Proxy-Authorization: Basic V` · class: incomplete-redaction (supersedes the Basic part of S6) · status: follow-up (C′)
  - S9 [low] lib/dashboard.jq:37-41 — jq 1.7 `gsub` is quadratic in match count; `.cwd`, `.res.h`, agents.log lines reach `lg` uncapped (64 KB DEL×65000 = 7.9 s per tick); fix: `tostring | .[:2200] | redact | .[:200] | esc` · class: availability · status: resolved (a4: linear `strip` + 2200 cut; 64 KB DEL 118 ms)
  - F6 [minor] lib/dashboard.jq:39 — comment "every backtracking quantifier is bounded" is false · status: resolved (a4)
  - F9 [minor] lib/dashboard.jq:44 — `.[:2200]` before redact: a quoted value masked to `***` can pull a cut fixed-length token into view: `password:"<2180 a>" AKIAABCDEFGHIJKLMNOP` → `password:*** AKIAABCD` (partial AWS key id only; crafted input) · class: cap/redact ordering · status: follow-up
  - S10 [low] lib/dashboard.jq:42 — arrow separators leak: `:password => "V"`, `password -> V`, `password is V` · class: incomplete-redaction · status: follow-up
  - S11 [low] lib/dashboard.jq:42 — key suffix > 64 name chars leaks the value (`secret_` + 70×x + ` = V`) · class: incomplete-redaction · status: follow-up
  - F7 [minor] tests/dashboard-serve.sh:136 — events-file S5 fixture (password + 1980 newlines) does not fail on HEAD; only the agents.log fixture proves S5 · status: follow-up
  - F8 [minor] tests/dashboard-serve.sh:163 — flaky: 1/3 runs failed `live-version` / "sed: can't read …/index.html.tmp" (tmp/rename race in existing bin/dashboard.sh render, not this diff) · status: follow-up
  - S1 [medium] lib/dashboard.jq:38 — redact misses a quoted key followed by a space, e.g. `{"api_key": "VAL"}` / `{"password": "x"}` leak the value (`{"token":"VAL"}` is masked) · class: incomplete-redaction · status: resolved (a2, user decision 2026-11-26)
  - F1 [minor] bin/dashboard.sh:46 — `.t[:2000]` pre-cap runs before redact; ~1984 stripped control chars then `AKIA…` shows a partial key id · class: redact-before-cap · status: resolved (a4: strip before the cut; pre-cap removed)
  - F2 [minor] lib/dashboard.jq:37 — strip class lacks C1 controls and U+200E/200F/061C · status: follow-up
  - F3 [minor] tests/dashboard.sh:98 — `logs-print` should be `eq … 2` · status: follow-up
  - S2 [low] lib/dashboard.jq:39 — not masked: `github_pat_…`, `user:pass@host`, `password is X` · status: follow-up
  - S3 [info] bin/dashboard.sh:42 — `find -printf '%p\n'` splits on a newline in a filename (needs write access to exec/) · status: follow-up
  - F4 [minor] lib/dashboard.jq:39 — a quoted value with an escaped quote leaks its tail: `"password": "ab\"cd ef"` → `***cd ef"` (not a regression) · class: incomplete-redaction · status: follow-up
  - S4 [medium] lib/dashboard.jq:39 — a quoted key with more name chars after the keyword leaks: `{"aws_secret_access_key": "VAL"}`, `{"secretKey": "VAL"}`, `{"password_hash": "VAL"}`; fix: `(…)[\w-]*` before the optional quote · class: incomplete-redaction · status: resolved (a3 fix, kept in a4)
  - S5 [low] lib/dashboard.jq:39 — ReDoS: keyword + ~2000 whitespace chars → Oniguruma retry-limit error fails the whole render (also in a1); fix: possessive/bounded `\s` · class: availability · status: resolved (a4: atomic `(?>\s*)`)
  - S6 [low] lib/dashboard.jq:39 — partial leaks: Unicode quotes, double-escaped JSON, `Authorization: Basic VAL` · class: incomplete-redaction · status: follow-up
- evidence: `./tests/dashboard.sh && ./tests/dashboard-serve.sh` → dashboard: 78 checks passed; dashboard-serve: 122 checks passed (ran, no SKIP). Render time over the real exec dir NOT measured (shell allowlist blocks running the script); proxy (tail -c 256K + jq event extraction over the 10 largest real logs) = 0.19 s. docs/cost.md reworded by Main. a2 (S1 fix): same verify → dashboard: 78; dashboard-serve: 129 checks passed (no SKIP); reviewer + security-reviewer verified. a4 (C′): same verify → dashboard: 78; dashboard-serve: 155 checks passed (no SKIP, no F8 flake; implementer, reviewer and security-reviewer runs); Bash `command` never rendered (CMDNEVERMARK fixtures); mutation run of the new tests against HEAD code → 22 FAIL.

### T2 — Browser check of the new UI (static and --serve)
- owner: human · status: verified
- depends_on: [T1, T3]
- files: []
- risk: low → review: self
- acceptance: one browser (Firefox is enough). Checklist:
  1. Each sidebar link shows only its view, and the URL hash changes.
  2. Back and Forward move between views.
  3. A `#bogus` hash opens Overview.
  4. Picking a project filters the sections and puts `&p=` in the URL. Reload keeps both the view and the project. Check this also with a project dir that contains `&`, `#`, `%` or a space. An unknown or stale `p=` shows All, not an empty page.
  5. Dark and light themes are readable: no contrast warning on text in the Firefox accessibility inspector.
  6. At 375px there is no horizontal page scroll, and the sidebar is a top bar.
  7. "Xem trước báo cáo" shows all panels without the nav.
  8. In `--serve`, wait for one refresh: the view, the project, the scroll position and preview mode are kept.
  9. In `--serve`, Logs view: the newest child sessions are listed with state; while a child runs (or after `echo`-ing a line into a log), new events show within ~5 s without reload, and the scroll position stays. The static file shows only the `--serve` hint.
  10. Logs panels do not appear in "Xem trước báo cáo" or the PDF.
- verify: unverified (manual, browser) — evidence = your sign-off on the checklist; does not block T1's commit
- attempts: 1/3
- findings: —
- evidence: user sign-off 2026-11-26 ("xong rồi"), manual browser check, all 10 checklist items

## Phase gate log
- Phase 1: `./tests/dashboard.sh && ./tests/dashboard-serve.sh` → pass (74 + 62 checks)
- Phase 1 after T3: same command → pass (78 + 122 checks)
- Phase 1 after T3 a2: same command → pass (78 + 129 checks)
- Phase 1 after T3 a4 (C′): same command → pass (78 + 155 checks)
