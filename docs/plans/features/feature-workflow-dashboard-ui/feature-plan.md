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
