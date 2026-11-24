# Workflow Dashboard UI — Implementation Plan
Plan: ./feature-plan.md · Status: Approved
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

### T2 — Browser check of the new UI (static and --serve)
- owner: human · status: pending
- depends_on: [T1]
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
- verify: unverified (manual, browser) — evidence = your sign-off on the checklist; does not block T1's commit
- attempts: 0/3
- findings: —
- evidence: —

## Phase gate log
- Phase 1: `./tests/dashboard.sh && ./tests/dashboard-serve.sh` → pass (74 + 62 checks)
