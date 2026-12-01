# Workflow Dashboard UI — What to learn

## Key decisions — decision · why · alternative rejected
- Hash-routed views in one HTML file (D1-A) · keeps the self-contained file, offline use, the server whitelist and the live `#lb` swap, and Back/Forward/reload still work · one HTML file per view (D1-B), which would break the one-file contract.
- View = panel type, project = `&p=` filter in the URL (D2-A) · you compare projects within one topic, and one project is one bookmarkable URL · view = project (D2-B), which crams all 6 panels onto one page again.
- Logs only in `--serve`, refreshed by the existing live swap (DL1-A) · no new server route or JS, and the shareable static file never holds log text · SSE endpoint (DL1-B), which widens the token/whitelist surface.
- C′: show less instead of redacting more · three rounds of regex fixes each found a new secret shape; never rendering Bash `command` removes the biggest source · option A, another regex-only attempt.

## Concepts used — concept · where in code (path:line) · 1-line explanation
- CSS-only view switching · `lib/dashboard.jq:119` · `body[data-view=X] .panel:not([data-view=X])` hides the other views; `<body data-view=overview>` is the default before JS runs.
- One `views` list drives nav, CSS and JS · `lib/dashboard.jq:16`, `:125` · adding a view (logs) was a single list entry.
- Hash state + idempotent onchange · `lib/dashboard.jq:125-135` · `go()` renders the hash; `#sel` writes the hash only when it changes, so the live swap's `s.onchange()` call is harmless.
- Print rules emitted twice · `lib/dashboard.jq:101` · one `prt` string, `gsub("@@"…)` puts it under `@media print` and under `body.pv`; `.panel[data-view=logs]` (0,2,0) beats `.panel` (0,1,0).
- Untrusted-text pipeline · `lib/dashboard.jq:44` · `tostring | strip | .[:2200] | redact | .[:200] | esc`: strip first (linear), cut before the regex (jq `gsub` is quadratic), redact before the shown cap, escape last.
- Atomic regex groups · `lib/dashboard.jq:42` · `(?>\s*)` gives an unbounded gap without backtracking, so there is no Oniguruma retry-limit failure and no leak of aligned `key:      value`.
- Field allow-list at the source · `bin/dashboard.sh:32` (`evjq`) · only description/file_path/skill/pattern reach the page; `command`, `prompt`, thinking and tool_result are never selected.

## What review caught — finding · why it mattered
- S1 (a1 security): `{"api_key": "V"}` leaked · quoted JSON keys are the most common secret shape in logs.
- S4/S5 (a2 security): keys that only contain a keyword leaked, and keyword + 2000 spaces failed the whole render · a leak, plus a log line that could blank the live page.
- F5 (a3 reviewer, rejection): bounding the whitespace to `{0,8}` fixed S5 but leaked aligned values while still printing `***` · a fix for one finding caused a regression that looked like redaction worked.
- S7/S8/S9 (a3 security): bracket values, `Basic` auth, 7.9 s renders on uncapped lines · this showed the regex-only approach would not converge, which led to C′.
- T2 (your browser check): signed off on all 10 items · JS routing, contrast, the 375px layout and live refresh have no automated test.

## Read next
1. `lib/dashboard.jq:16-17` — `views` and `panel`
2. `lib/dashboard.jq:125-135` — `go()` and the hash/select sync
3. `bin/dashboard.sh:32-48` — `evjq` and `build_logs` (bounded reads, `--serve` only)
4. `lib/dashboard.jq:38-60` — `strip`, `redact`, `lg`, `logs_panel`
5. `tests/dashboard-serve.sh` — the Logs fixtures (XSS, secrets, states, size bounds)
