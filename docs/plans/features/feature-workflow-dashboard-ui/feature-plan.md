# Workflow Dashboard UI — Feature Plan

## What This Feature Does
**Original request (verbatim):** "sư dụng skill ui-ux promax để khiến dashboard trông đẹp hơn được không và có thể navigate các thành phân fnhuw một trang web bình thuowmgf vậy đấy, sao lại dồn hết toàn bộ trong 1 trang thô thế này"

- **Problem (stated):** the dashboard from `feature-workflow-dashboard` puts every panel of every project on one long, unstyled page.
- **Wanted (stated):**
  - it looks better, using the `ui-ux-pro-max` skill;
  - you move between its parts like on a normal website.
- **Interpretation (A1, A2):**
  - "parts" means the panels (Cost, Convergence, Outcomes, Tasks, Health, Prices) plus an Overview.
  - "Like a normal website" means:
    - a sidebar menu, with one view shown at a time;
    - each view, and the project you picked, has its own URL (`#cost`, `#cost&p=…`), so Back, Forward, reload and bookmarks work.
  - Rejected reading: separate HTML files per view (D1-B). They would break the one-file output, the server whitelist and the live swap. What you get instead is still **one HTML file**, but it behaves like a site with pages.
- **Actor:** the developer running `bin/dashboard.sh` (static file) or `bin/dashboard.sh --serve` (live page).
- **In scope:**
  - page structure, navigation and styling in `lib/dashboard.jq`;
  - the HTML checks in `tests/dashboard.sh`.
- **Out of scope:**
  - any new metric, formula or data source;
  - `cost-report.sh`, `bin/dashboard.sh` and the server;
  - new panels or charts.

### Acceptance criteria
- **UI1 Navigation:**
  - A sidebar `<nav>` holds links `#overview #cost #convergence #outcomes #tasks #health #prices`.
  - Every panel carries `data-view="<name>"`.
  - The CSS rule `body[data-view=X] .panel:not([data-view=X])` hides the other views.
  - The page is emitted with `<body data-view=overview>`, so the default view holds even before or without JS.
  - JS `go()` runs on load and on `onhashchange`:
    - it reads the hash `#<view>[&p=<encoded project dir>]`;
    - an empty or unknown view falls back to `overview`;
    - it sets `body.dataset.view` and `aria-current="page"` on the active link;
    - it sets `#sel` from `p`, using `encodeURIComponent`/`decodeURIComponent`; a `p` that matches no option falls back to All.
  - Changing `#sel` rewrites the hash (keeping the view). Back, Forward and reload therefore restore both the view and the project.
- **UI2 Overview:**
  - KPI cards, drawn from the existing Summary numbers with no new formula:
    - `Total $<n>`, which is the sum of the Summary `$` column (the literal `Total $` stays, because `tests/dashboard-serve.sh` greps it);
    - total runs;
    - total sessions;
    - total unknown-price runs.
  - The Summary table follows the cards.
- **UI3 Project filter:** `<select id=sel>` sits inside `<nav>` and keeps filtering `section[data-project]`.
- **UI4 Visual design:** from `ui-ux-pro-max` `--design-system` (density 8, variance 3, motion 2):
  - Style: Minimalism & Swiss.
  - Dark tokens, written uppercase exactly as listed: bg `#0F172A`, card `#1B2336`, muted `#272F42`, muted-fg `#94A3B8`, border `#475569`, fg `#F8FAFC`, accent `#22C55E`, destructive `#EF4444`.
  - Light tokens of the same roles under `prefers-color-scheme:light` and for print.
  - Fonts: `"IBM Plex Sans", system-ui, sans-serif` for text, and `"JetBrains Mono", ui-monospace, monospace` for headings and numbers. No web-font download.
  - Dense spacing (8–32px), cards with a 1px border, and `transition` of 150–250ms, disabled under `prefers-reduced-motion`.
  - Numbers use `tabular-nums` and are right-aligned. The `.bar` cells stay.
- **UI5 Accessibility and layout:**
  - `:focus-visible` ring on links, buttons and the select.
  - `cursor:pointer` on clickable elements.
  - `@media(max-width:768px)`: the sidebar becomes a top bar that wraps.
  - Tables sit in a wrapper with `overflow-x:auto`, so the page itself never scrolls horizontally.
  - Text contrast ≥ 4.5:1 in both themes is checked manually in T2.
- **UI6 Kept:**
  - One self-contained file: no `http` `href`/`src`, and exactly one `<script>` in static mode.
  - Every user string is escaped.
  - `Xem trước báo cáo` and `Xuất PDF` work.
  - Print and preview:
    - The rule `.panel{display:block!important}` and the hidden `nav` appear in both copies of the print rules (`@media print` and `body.pv`).
    - So every panel of the selected projects prints, whatever the view.
  - Static output is deterministic.
  - Live mode: `<nav>`, `#sel` and the body view are outside `#lb`, so refreshing `#lb` keeps the view, the project, the scroll position and preview mode.

## Existing System Context (verified by reading)
- `lib/dashboard.jq` (111 lines) builds the page as one jq string:
  - `css`, `js` and `livejs` are defs;
  - `section` renders panels P1–P5 per project;
  - `prices_panel` is P6;
  - Summary is at the top.
  - `prt` is emitted twice, via `gsub("@@"; …)`, for `@media print` and `body.pv`.
- `bin/dashboard.sh` `render()` → `jq -f lib/dashboard.jq`. In `--serve` it rewrites `index.html` every 5s.
  - `livejs` fetches it and swaps `#lb` innerHTML.
  - `#sel`, `#st` and `#age` are already outside `#lb`.
  - `livejs` reads `s` (the `#sel` element) and calls `s.onchange()` after the swap. The new `onchange` must stay safe to call then: it only rewrites the hash when the value changed.
- `lib/dashboard-server.py` serves `/`, `/index.html` and `/version.json` only. It is untouched.
- `tests/dashboard.sh` greps:
  - titles `P1 Cost` … `P6 Prices` (the loop at line 67);
  - `<option value="">All</option>`;
  - exactly one `<script` (line 77);
  - no external refs (line 78);
  - the buttons, `@media print`, and the escapes.
- `tests/dashboard-serve.sh` greps `Total $` and checks that static mode does not poll. It prints SKIP and exits 0 when loopback bind is refused.
- There is no code map (`docs/architecture.md` and `plan.md` are absent).
- Known pitfalls: write `verify` as literal `./tests/<name>.sh` calls.
- No PR exists for `feat/workflow-dashboard` (`gh pr list` → `[]`). The branch is in sync with origin.
- Evidence gap: there is no JS test runner. JS behavior is covered by T2.

## Domain and Boundaries
- Presentation only. `lib/dashboard.jq` owns HTML, CSS and JS.
- Data ownership is unchanged.
- Invariant: every `$` still comes from report tokens × prices. The KPIs are sums of numbers already in Summary.

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| Layout | one column, all panels | sidebar + one view | low |
| Panel titles | `P1 Cost`… | `Cost`… + `data-view` | test strings change in the same task; `no 'P1 Cost'` guards a half-rename |
| URL | `?k=` only | `?k=…#view&p=…` | the hash never reaches the server; the token is untouched |
| Print/preview | all panels | all panels, nav hidden | regression risk → rule-text grep ×2 + T2 |
| Live swap | `#lb` swap, `s.onchange()` | same; `onchange` is idempotent | low; T2 |

## Proposed Design
- **Flow:**
  1. [User] clicks a link or changes `#sel`.
  2. The hash changes.
  3. `go()` sets `body[data-view]`, `aria-current` and `#sel`, then filters `section[data-project]`.
  4. CSS hides the other views.
- No server or async step is involved, so there is no sequence diagram.
- **Markup:**
  - `<body data-view=overview><div class=app><nav class=side noprint>` holds the title, the 7 links, `#sel`, the live badge and the two buttons.
  - `<main>` holds `#lb`.
  - `panel($view; $title; $body)` emits `<div class=panel data-view=…><h3>…</h3><div class=tw>…</div></div>`.
  - Overview = KPI cards + Summary (`data-view=overview`).
  - Project sections keep their `<h2>` in every view, and only their panels are filtered. A section whose panels are all hidden stays as a header. This is accepted (no new logic).
- **JS:** extends the existing `js` def, so there is still one `<script>` in static mode.
- **Print:** `prt` adds `.panel{display:block!important}` and `nav{display:none}`.

## Architecture Review
Not performed:
- no module boundary, dependency direction or data ownership changes;
- a single presentation file.

## Data Store
None identified.

## Resource budget
- D1–D7: no new resources (no deps, web fonts or CDN).
- D8 tokens: cannot estimate (< 10 tasks per class).

## Test Strategy (test-strategist, integrated)
| Criterion | Test | Task |
|---|---|---|
| UI1 links, `<nav`, `data-view` on every panel | `ok` ×7 for `href="#…"` and `<nav`; `eq` count of `class=panel` = count of panel `data-view=` | T1 |
| UI1 hide rule, default view, handler, aria-current | `ok 'body[data-view='`, `ok '<body data-view=overview>'`, `ok 'onhashchange'`, `ok 'aria-current'`, `ok 'encodeURIComponent'`, `ok 'decodeURIComponent'` | T1 |
| UI1 behavior: switch, fallback, Back/Forward/reload with project | manual | T2 |
| UI2 KPI values | `ok` exact `Total $<n>` (sum over the fixture projects, computed with jq as `eff-A` is), plus the runs/sessions/unknown totals | T1 |
| UI3 `#sel` in nav | `ok '<select id=sel>'`; `<nav` comes before `id=sel`, and `id=sel` comes before `id=lb` (grep `-b` offsets) | T1 |
| UI4 tokens, fonts, motion, numbers | `ok` for `#0F172A`, `#22C55E`, `#EF4444`, `IBM Plex Sans`, `JetBrains Mono`, `prefers-color-scheme:light`, `prefers-reduced-motion`, `transition`, `tabular-nums`, `class=bar`; `no 'fonts.googleapis'` | T1 |
| UI5 markup | `ok ':focus-visible'`, `ok 'cursor:pointer'`, `ok '@media(max-width:768px)'`, `ok 'overflow-x:auto'` | T1 |
| UI5 contrast, 375px, themes | manual (Firefox accessibility inspector / devtools) | T2 |
| UI6 print rule in both copies | `eq` count of `.panel{display:block!important}` = 2 | T1 |
| UI6 kept | the existing scripts=1, external-ref, escape, button, deterministic and `--since` checks; renamed-title loop + `no 'P1 Cost'` | T1 |
| UI6 live keeps view/project/scroll/preview | `tests/dashboard-serve.sh` regression (T1 evidence states ran or SKIP) + manual | T1, T2 |

## Key Design Decisions

### D1 — How navigation works
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Hash views in one file | sidebar links `#cost`; CSS hides other views | keeps the one-file output, offline use, server whitelist and live swap; Back works | still one file underneath | small | low |
| B. One HTML file per view | `cost.html`… | real separate files | breaks the one-file contract; server whitelist, live swap and tests all change | large | medium |
| C. Tabs without URL | JS tabs | simplest | no Back/bookmark (ux guideline: deep linking) | small | low |
- **Recommendation:** A.
- **Beats the runner-up because:** it gives page-like navigation with Back/Forward/reload, without touching the server or the one-file contract. The contract is verified in `dashboard-server.py:20` and `tests/dashboard.sh:77-78`.
- **Would flip if:** you want separate files per view (→ B).

### D2 — What a view is
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. View = panel type; project = filter in the URL | sidebar: Overview, Cost…; `#sel` → `&p=` | compare projects in one topic; one project = one bookmarkable page | with "All" and ≥ 3 projects, a view stacks 3+ copies of that panel (long again) | small | low |
| B. View = project | sidebar lists projects | one project per page | a project page holds all 6 panels again (the original complaint) | small | medium |
- **Recommendation:** A.
- **Beats the runner-up because:** B keeps all panels of a project crammed on one page. A's long-page case only happens with "All" plus many projects, and picking a project fixes it in one click.
- **Would flip if:** you mostly read one project at a time and want projects as the top menu (→ B).

### D3 — Fonts
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Font stack only | Plex/JetBrains first, system fallback | no download, stays offline | system font where Plex is not installed | none | low |
| B. Embed base64 fonts | `@font-face` data URIs | exact look | +~150 KB per page, rewritten every 5s live | small | low |
| C. Google Fonts | `<link>` | exact, tiny | breaks the no-external-ref test; network on view | none | medium |
- **Recommendation:** A.
- **Beats the runner-up because:** it keeps the one-file, no-network contract and a small live page.
- **Would flip if:** the exact typeface matters to you (→ B).

### D4 — Automated test for the JS
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. grep the markup + manual T2 | grep checks the rules, the handler and the default `<body data-view=overview>` | no new requirement | `go()` logic untested by machine | none | low |
| B. node stub test | extract the `<script>`, stub `document`/`location`, assert the fallback | tests the fallback logic | new `node` requirement (SKIP if absent), ~30 lines of test harness for ~10 lines of JS | small | low |
- **Recommendation:** A.
- **Beats the runner-up because:** the JS is ~10 lines and is checked in T2 anyway. B adds a runtime requirement to the repo for a small gain.
- **Would flip if:** the JS grows (e.g. more routing) or T2 finds a JS bug.

## Assumptions to confirm
- A1: "các thành phần" = the dashboard panels + an Overview · basis: the page's only "parts" · if wrong: the views change, not the mechanism · impact small
- A2: "như một trang web bình thường" = sidebar + one view at a time + URL per view/project, still **one HTML file** (D1-A); separate files per view were rejected · basis: the smallest change keeping the one-file/server contract · if wrong: you will see "still one file, not real pages", and D1-B needs server, test and live-mode changes · **impact large**
- A3: the project goes in the hash (`&p=`), so reload and bookmarks keep it · basis: the ux deep-linking guideline + requirements-critic · if wrong: drop it (fewer JS lines) · impact small
- A4: no web fonts or GSAP, although the skill suggests them · basis: the self-contained AC + `tests/dashboard.sh:78` · if wrong: D3-B · impact small
- A5: the theme follows the OS (`prefers-color-scheme`), not "dark by default" as the skill says · basis: the existing behavior; print needs light · if wrong: force dark on screen · impact small
- A6: the skill's "Pattern: FAQ/Documentation Landing" result is off-topic and ignored; Style, Colors, Typography, dials and checklist are used · basis: the skill says to verify fit · impact small
- A7: the work goes on the same branch `feat/workflow-dashboard` (no PR yet, verified), so there is one PR for both · if wrong: a new branch from it · impact small
- A8: **No JS test runner** → JS behavior, contrast and layout are checked by you in a browser (T2, `owner: human`, the only human task; no learning task proposed) · basis: the repo has no JS tooling (D4) · if wrong: D4-B · impact small
- A9: KPI cards are only re-presented Summary sums (no new metric), so no FPA or $/1M card · basis: requirements-critic (scope) · if wrong: add cards · impact small

## Unresolved disagreements
None. In Round 2, test-strategist conceded D4 (node stub → D4-A). The remaining risk: `go()` and the `&p=` parsing have no automated test (A8), so T2 step 4 covers special characters and a stale `p`.

## Open Questions / Risks
- With "All" and many projects, a view is still long (D2 con). Picking a project solves it.
- Print hiding regression: guarded by the ×2 rule-text check + T2.

## Facts, Assumptions, Recommendations, Decisions
- **Facts:** "Existing System Context"; the skill output (run 2026-11-24); no PR exists.
- **Assumptions:** A1–A9.
- **Recommendations:** D1-A, D2-A, D3-A, D4-A.
- **Decisions (user):**
  - use `ui-ux-pro-max` (2026-11-24);
  - install it (done by you).

## Approval
Status: Approved · 2026-11-24 · user: "làm theo hướng A đi" (D1-A; plan as presented, A1–A9 accepted) · scope: UI1–UI6, T1–T2 · reviews: requirements-critic (agree-with-changes, integrated), test-strategist (disagree → round 2 concede; integrated); architect-reviewer not run (presentation only) · awaiting explicit approval.

---

# Amendment 1 — Logs view (Approved 2026-11-24)

**Request (verbatim, 2026-11-24, after T1 was verified):** "chưa thấy màn hình để xem log realtime" → (Main offered: tail the child log, or a Logs view) → "Thêm view logs vào dashboard".

## What it does
- An 8th sidebar view `#logs` shows what headless child sessions and subagents are doing, newest first.
- **Only in `--serve`** (security review S1): it refreshes with the existing live swap (every `DASH_INTERVAL`, default 5 s), so a running child's new events appear within ~5 s without a reload. The static `dashboard.html` (a shareable report, docs/cost.md) contains no log text, only the line "Logs: chạy `bin/dashboard.sh --serve` để xem".
- Non-goals: interactive session transcripts (`~/.claude/projects`), full tool outputs, search/filter in logs, a streaming endpoint, a CSP meta (follow-up).

### Acceptance (L1–L9)
- L1: sidebar has a `Logs` link (`#logs`); the view works like the other 7 (hash, Back/Forward, unknown hash → Overview).
- L2: in `--serve`, the Logs view lists the newest 10 `~/.claude/logs/exec/*.jsonl` regular files by mtime (`find -maxdepth 1 -type f -name '*.jsonl' -printf '%T@\t%p\n' | sort -rn | head -n 10`; no `ls -t`, no symlinks). Per session: id = file basename without `.jsonl` (so `<uuid>` and `<uuid>-2` differ), cwd (from a `system/init` event anywhere in the first 64 KB), last-modified time (UTC, `todate`), state = `done` / `error` (from the `result` event: `subtype`, `is_error`, plus its `HANDOFF:` line) or, with no result, `running` (age = `$now|fromdateiso8601` − `stat -c %Y` mtime < 300 s, a negative age included) / `idle` (no events for ≥ 300 s).
- L3: per session, the last 40 events, newest first, one line each: assistant text; tool_use = tool name + one key input, first present of `description` / `file_path` / `skill` / `pattern` (any JSON type → `tostring`); a Bash `command` is **never** rendered (C′, 2026-11-26: Bash shows its `description`, else only `Bash`); `system/task_started` / `task_progress` / `task_notification` = subagent type + description/status; `result`. Never rendered: `thinking`, `user`/`tool_result` content, `prompt` fields.
- L4: a panel "Subagents (agents.log)" shows the last 30 lines of `~/.claude/logs/agents.log`.
- L5: every log-derived string (event lines, agents.log lines, cwd, id, HANDOFF line) = `tostring | redact | .[:200] | esc`, in that order; values appear only as element text, never inside an attribute (`href`/`src`/`style`/`on*`/`data-*`); a cwd is never a link.
- L6: byte bounds: events from `tail -c 262144` of each file, cwd from `head -c 65536`, agents from `tail -c 65536 | tail -n 30`; a malformed or half-written line is skipped (`fromjson?`) and never fails the render; missing `exec/` or `agents.log` → "(no logs)".
- L7: the Logs panels are hidden in print/PDF and "Xem trước báo cáo" (`.panel[data-view=logs]{display:none!important}` in `prt`); they are global (not filtered by the project selector, not inside a `data-project` section), like Prices.
- L8: `redact` replaces the value after `(?i)(token|secret|passw(or)?d|api[_-]?key|authorization|bearer)\s*[=:]?\s*` and whole matches of `sk-ant-\S+`, `gh[pousr]_\w+`, `AKIA[0-9A-Z]{16}`, `k=[0-9a-f]+` with `***`, and strips control and bidi chars (`\u0000-\u0008\u000b-\u001f\u007f‪-‮⁦-⁩`).
- L9: in `--serve`, a line appended to a child log shows up in `index.html` on the next tick (version changes). T3 evidence quotes the check counts (no SKIP) and one render time over the real `~/.claude/logs/exec`.

## Existing system context (verified by reading)
- `bin/dashboard.sh` `render()` already reads `$logs/exec/*.err` (first 300 bytes → Health) and copies `bench.tsv`/`tasks.tsv`; passes them to `lib/dashboard.jq` via `--slurpfile`/`--rawfile`.
- `lib/dashboard.jq`: `views` drives sidebar links + CSS hide rules + `go()`; `panel($view; …)`; `prt` print rules; `#lb` holds everything the live swap replaces.
- `lib/dashboard-server.py` whitelists `/`, `/index.html`, `/version.json` only — unchanged by this amendment.
- Child stream-json lines (inspected `exec/f1c3b015….jsonl`, 134 lines): types `assistant` (content: `thinking`/`text`/`tool_use`), `user` (`tool_result`), `system` (`init`, `task_started` with `prompt`, `task_progress` with `description`, `task_notification`, hooks…), `result` (`subtype`, `is_error`, `total_cost_usd`, `num_turns`, `result`). No per-event timestamp → file mtime only.
- `agents.log`: one text line per finished subagent (`hooks/log-subagent.sh`).
- 30 exec logs, 15 MB total; largest file 1.8 MB.

## Design
Only when `$serve` is set, `render()` builds `$tmp/logs.json` = `[{s, mt, cwd, res, ev:[…]}]` for the newest 10 jsonl: `head -c 65536 | jq -Rc 'fromjson? // empty | select(.subtype=="init") | .cwd'` for cwd, `tail -c 262144 | jq -Rc 'fromjson? // empty | <event → {k, t}>'` keeping the last 40 mapped events and the `result` event; `tail -c 65536 agents.log | tail -n 30` → `--rawfile agents`. Static mode passes empty values. `dashboard.jq` adds `"logs"` to `views`, a `redact` def and a `logs_panel` (global, after `prices_panel`; static → the `--serve` hint line) + the print-hide rule in `prt`. No server, whitelist or JS change: the live swap already replaces `#lb`. `bin/dashboard.sh` header and `docs/cost.md` are reworded: agents.log is shown only in the `--serve` Logs view and never used for `$`; logs never appear in the static file.

### Key design decisions
**DL1 — delivery**

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Render in the page, refreshed by the live swap | logs panel inside `#lb`, rebuilt every tick (`--serve` only) | no server/JS change | ~5 s latency; whole page re-renders on each new event | small | low |
| B. Streaming endpoint (SSE) in `dashboard-server.py` | new `/logs` route tails files | sub-second updates | widens the whitelist + token surface, new JS, new test harness | medium | medium |

- **Recommendation:** A. **Beats B because:** the server whitelist and token check stay untouched (security surface unchanged), and 5 s is the cadence the dashboard already uses. **Would flip if:** you need sub-second updates or the page becomes too slow to re-render every 5 s.

**DL2 — packaging**

| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| A. Amend this plan: T3 before T2 | T2 checklist gets the Logs items | one browser pass, one Finish, one PR | re-opens an approved plan | small | low |
| B. Separate feature plan after this Finish | new plan dir | clean history | second browser pass, second Finish/PR | medium | low |

- **Recommendation:** A. **Beats B because:** T2 (your manual check) has not run yet, so you check the browser once. **Would flip if:** you want the sidebar UI merged before the Logs view. If the amendment is rejected, T2 runs as-is. T1 is already committed; approval covers only T3 and T2 items 9–10.

**DL3 — what logs**: no credible alternative inside this scope: exec child logs + `agents.log` are the files a "realtime" view can show for headless runs; interactive transcripts are larger and more sensitive → follow-up if wanted.

## Resource budget
No new resources (D1–D7): no deps, no service; per `--serve` tick +~21 `jq`/`tail`/`head` calls over ≤ 10 files, each read ≤ 256 KB (≤ ~2.6 MB/tick). D8 tokens: cannot estimate (< 10 tasks per class).

## Risks
- Log excerpts (Bash commands, file paths, assistant text) are shown in `--serve` (files in `dashboard-live/`, mode 700; page token-gated). A secret in an unusual form may slip past `redact`. Mitigation: no static output, no tool_result/thinking/prompt, `redact` (L8), 200-char cap, hidden in print/PDF.
- Untrusted text in HTML (prompt-injected content) → `esc` on every string, text-only placement (L5); fixture tests with `<script>` and attribute breakout. The live swap copies `#lb` markup, so it is only as safe as `esc` (no new sink).

## Assumptions to confirm
- A10: "log realtime" = headless child logs in `~/.claude/logs/exec/` + `agents.log`, ~5 s refresh in `--serve` counts as realtime · basis: the question came right after the child run; those are the only logs of headless runs · if wrong (you meant interactive session transcripts, or sub-second): another data source / DL1-B · **impact large**
- A11: work outside the original dashboard-ui request (this amendment); the agents.log panel (L4) is an extra beyond "the child's log" · basis: your new request · if wrong: drop T3 / L4 · **impact large**
- A12: Logs panels are global, not filtered by the project selector · basis: same as Prices; child cwd not always known · if wrong: filter by `cwd` (+~5 lines JS) · impact small
- A13: Logs only in `--serve`; the static file gets a hint line · basis: security review S1 (static file is shareable, default umask) · if wrong: static would need mode 600 + the same redaction · **impact large**
- A14: `running` = no `result` and mtime < 300 s, else `idle` · basis: no timestamps in stream-json · if wrong: a child inside a > 5 min tool call shows `idle`; a killed one shows `running` up to 5 min · impact medium

## Architecture / security / test reviews (Round 1)
- requirements-critic: agree-with-changes — integrated: running window 300 s + `idle` (#1), secrets (#2 → S1/L8), live-only (#3), extra test checks (#4), cost/turns dropped and L4 marked extra (#5), byte bounds + render time in evidence (#6), scroll kept in T2 item 9 (#7), A10 asked first (#8), approval scope (#9), reviewers listed (#10).
- test-strategist: agree-with-changes — integrated: `nav-links` 7→8; deterministic mtimes vs `DASH_NOW` with 299/301 s boundaries; distinct ids; 40-cap/order/200-cap checks; "(no logs)" before fixtures exist; serve check after the `recovers`/`no-tmp` block with exported `v`; evidence quotes counts. Blocker #1 (`no ac9 99999` vs agents.log) is moot: static output has no logs; the serve fixture uses its own agents.log.
- security-reviewer: rejected (planning) — integrated: S1 high live-only; redact (L8); byte bounds (L6); string order + text-only placement (L5); attribute-breakout and non-string fixtures; control/bidi strip; header + docs/cost.md wording (docs/cost.md added to T3 files); basename ids + `find -type f`; init searched in the first 64 KB. Not taken: CSP meta → follow-up (defense in depth, not needed for L1–L9).
- architect-reviewer: not run — no server, whitelist, data-ownership or dependency change.
- Round 2: security-reviewer → verified (CSP follow-up conceded). test-strategist → keep with additions, all integrated: fixed `DASH_NOW` + absolute mtimes (blocker: serve ticks used real time), negative age = `running`, symlink/`todate`/`skill`/`pattern`/extra-secret/control-char/redact-before-cap checks, fixtures after the `recovers` block. Optional "one source missing" variant skipped.
- Unresolved disagreements: none.
- Re-plan 2026-11-26 (Checkpoint C after T3 a3 rejection; the class "regex misses a new secret shape" repeated in S1, S4, S7, S8, F5): user chose **C′** (options A: a4 more regex / B: revert a3 / C′: show less) — "chọn C′ đi". L3 no longer renders Bash `command`; `redact` stays as a second layer with `(?>\s*)` (fixes F5 and S5) and a 2200-char cut before `redact` on every log string (S9). S7/S8/S6/F4 become moot for commands; for assistant text they stay follow-ups.

## Approval
Status: Approved (Amendment 1) · 2026-11-24 · user: "ok, duyệt Amendment 1" (DL1-A, DL2-A, A10–A14 accepted) · scope: T3 + T2 items 9–10 · T1 already committed
