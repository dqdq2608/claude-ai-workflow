# Workflow dashboard + versioned pricing — Implementation Plan
Plan: ./feature-plan.md · Status: Approved

## Phase 1
### T1 — Price data file + update script
- owner: implementer · status: verified
- depends_on: []
- files: [bin/update-prices.sh, lib/prices.json, tests/update-prices.sh]
- risk: high (feeds every $ number; parses an external page) → review: reviewer
- model: sonnet (opus on attempt 2 and 3)
- acceptance:
  - AC1 shape check.
  - AC4 and AC5, using the Parser rules in feature-plan.
  - `lib/prices.json` seeded from the real page with `since: 2026-11-03`, plus `family:opus|sonnet|haiku` rows (current 5.5 prices).
  - `--apply` follows AC4: atomic temp → validate → `mv`, empties `~/.claude/logs/price-diff.txt`, rejects a `since` ≤ the newest, appends nothing on a second run.
  - Tests use only `PRICES_URL=file://…` fixtures: a trimmed copy of the real table plus broken variants. No network.
  - All AC4/AC5 cases in feature-plan "Test Strategy".
- verify: `./tests/update-prices.sh`
- attempts: 2/3
- findings:
  - F1 [major] bin/update-prices.sh:69 — price-diff.txt truncated before since check/validation/mv, so a failed --apply hides the pending change and resets the 7-day window · class: side-effect-before-commit · status: resolved
  - F2 [minor] bin/update-prices.sh:73 — mktemp 0600 carried over by mv; prices.json loses read access · class: file-mode-after-mv · status: resolved
  - F3 [minor] tests/update-prices.sh:67 — missing-file case does not assert file still absent · class: weak-assertion · status: resolved
  - F4 [minor] bin/update-prices.sh:18 — --since digit glob accepts 2026-13-45 · class: input-validation · status: resolved
  - F5 [minor] bin/update-prices.sh:73,83 — clear_pending return code ignored (logs dir unwritable → exit 0, stale diff) · class: ignored-rc · status: follow-up
- evidence: `./tests/update-prices.sh` → all passed (61 ok); reviewer (opus) verified a2

## Phase 2
### T2 — Time-versioned lookup in pricing.jq + golden reports
- owner: implementer · status: verified
- depends_on: [T1]
- files: [lib/pricing.jq, lib/report.jq, bin/task-stats.sh, tests/cost-report.sh, tests/task-stats.sh, tests/golden/cost-report-s1.md, tests/golden/cost-report-since.md, tests/golden/cost-report-verdict.md]
- risk: high (all cost numbers) → review: reviewer
- model: sonnet (opus on attempt 2 and 3)
- acceptance:
  - AC1, AC2, AC3.
  - `price_at(model; ts)` in `pricing.jq`. `msg_cost($ts)` and `msg_out_cost($ts)` get the outer line's `.timestamp` from `run_summary`.
  - `task-stats.sh` uses `price_at(m; null)` and has no inline multipliers.
  - Tests never read the real `lib/prices.json`: they copy `lib/` into a temp dir with a fixture `prices.json` (pattern at `tests/task-stats.sh:37`).
  - `msg()` takes a model arg (default `claude-sonnet-5-5`), and one `claude-sonnet-4` family case stays. Only model-name literals in assertions change; no numbers change. The `<synthetic>` `sed` at `tests/cost-report.sh:77` keeps working on the new default model.
  - `report.jq` footer names `lib/prices.json`.
  - All AC2/AC3 cases in "Test Strategy".
  - Last step: write the 3 golden markdown files from the current `report.jq`.
- verify: `./tests/cost-report.sh && ./tests/task-stats.sh`
- attempts: 1/3
- findings: —
- evidence: `./tests/cost-report.sh && ./tests/task-stats.sh` → PASS 57 assertions, all passed; benchmark.sh passed; reviewer (opus) verified a1, no findings. Goldens via `GOLDEN=1 ./tests/cost-report.sh`.

### T3 — Weekly staleness check + SessionStart line
- owner: implementer · status: verified
- depends_on: [T1]
- files: [hooks/active-plan.sh, tests/active-plan.sh]
- risk: high (runs on every session start) → review: reviewer
- model: sonnet (opus on attempt 2 and 3)
- acceptance:
  - AC6 with D1 option 1. Detached with `setsid … &` and `timeout 60`. The hook never blocks.
  - `PRICE_CHECK_SYNC=1` runs it in the foreground, for tests only.
  - The check rewrites `price-diff.txt` through a temp file + `mv`.
  - Portable to macOS: no `setsid` or `timeout`, which are not on stock macOS. Detach with `nohup … &` and bound the fetch with `curl -m 30`.
  - The detached job uses `</dev/null >/dev/null 2>&1` so it never holds the hook's stdout. A test asserts the hook returns in < 2 s while a slow fixture check runs.
  - One check per window: `touch price-diff.txt` (or a `mkdir` lock) before spawning, so concurrent sessions (headless, bench) start at most one fetch.
  - Skip the check when the SessionStart source is `compact` (as the PR check at `hooks/active-plan.sh:30`). After an error (exit 1), retry after 1 day instead of 7.
  - A failed fetch is non-fatal: the hook still exits 0 with its normal output. Tests set a fixture `PRICES_URL` and never hit the real URL.
  - All AC6 cases in "Test Strategy".
  - If the user picks cron or systemd at approval, this task is re-planned before Execute.
- verify: `./tests/active-plan.sh`
- attempts: 1/3
- findings:
  - F1 [minor] hooks/active-plan.sh:35-36 — check+touch not atomic; near-simultaneous hooks may each fetch (AC allows touch) · class: race · status: follow-up
  - F2 [minor] hooks/active-plan.sh:36 — unwritable logs dir: mkdir/touch stderr noise, throttle ineffective · class: unwritable-home · status: follow-up
  - F3 [minor] tests/active-plan.sh:49 — `touch -d '8 days ago'` GNU-only · class: portability · status: follow-up
  - F4 [minor] tests/active-plan.sh:78-82 — slow stub outlives test ~4s · class: test-hygiene · status: follow-up
  - F5 [minor] tests/active-plan.sh:16-22 — stub update-prices.sh instead of fixture PRICES_URL; real script path not end-to-end · class: test-scope · status: follow-up
- evidence: `./tests/active-plan.sh` → all passed; reviewer (opus) verified a1

## Phase 3
### T4 — JSON output for cost-report
- owner: implementer · status: verified
- depends_on: [T2]
- files: [lib/report.jq, bin/cost-report.sh, tests/cost-report.sh]
- risk: high (the report every workflow comparison uses) → review: reviewer
- model: sonnet (opus on attempt 2 and 3)
- acceptance:
  - AC7.
  - `cost-report.sh --json` passes `--arg fmt json` to the same `report.jq`. Markdown output passes `diff` against `tests/golden/*`.
  - JSON has keys `{project, runs, sessions, outcomes, verdict, task_commits, unknown_price_runs}`. Its total $ equals the markdown total, and `unknown_price_runs > 0` for a `claude-foo` fixture.
- verify: `./tests/cost-report.sh`
- attempts: 1/3
- findings:
  - F1 [minor] lib/report.jq:77 — `task_commits: [$tc[] | {wf, c}]` rebuilds `$tc` · class: redundant-code · status: follow-up
  - F2 [minor] tests/cost-report.sh:190 — json vs md total compared as string, float-sum fragile · class: weak-assertion · status: follow-up
- evidence: `./tests/cost-report.sh` → PASS 66 assertions (goldens diffed, unmodified); task-stats, benchmark passed; reviewer (opus) verified a1

## Phase 4
### T5 — Static HTML dashboard
- owner: implementer · status: verified
- depends_on: [T4]
- files: [bin/dashboard.sh, lib/dashboard.jq, tests/dashboard.sh, docs/cost.md, skills/cost-review/SKILL.md]
- risk: high (escapes untrusted log/transcript text into HTML) → review: reviewer
- model: sonnet (opus on attempt 2 and 3)
- acceptance:
  - AC8 and AC9.
  - Read `bin/benchmark.sh` for the `bench.tsv` columns first.
  - All AC8/AC9 cases in "Test Strategy".
  - `docs/cost.md` documents `prices.json`, `update-prices.sh` (`--check`/`--apply`, the weekly check) and `dashboard.sh`. It replaces the "sửa ở lib/pricing.jq" sentence at `:72`.
  - `skills/cost-review/SKILL.md:14` points to `lib/prices.json`.
  - AC10 (P6 price table, multipliers, effective $/1M) and AC11 (preview mode, `window.print()`, `@media print`, links to existing reports).
  - Tests: P6 values and multipliers for a fixture `prices.json` (e.g. `$5 (1.25×)`); effective $/1M = total $ ÷ tokens; the preview button and `@media print` block are present; report links are listed.
- verify: `./tests/dashboard.sh`
- attempts: 1/3
- findings:
  - F1 [minor] bin/dashboard.sh:35 — report href is a bare relative path; a project dir named `javascript:…` would form a script URL · class: url-scheme · status: follow-up
  - F2 [minor] bin/dashboard.sh:35 — report links relative to $PWD of the run, broken if HTML written elsewhere · class: link-base · status: follow-up
  - F3 [minor] lib/dashboard.jq:77 — print layout shows all projects regardless of select; first project shares the summary page · class: print-layout · status: follow-up
  - F4 [minor] lib/dashboard.jq:70 — global exec/*.err repeated in every project's P5 · class: duplication · status: follow-up
  - Disclosed deviations accepted by reviewer: "cost by plan" = per-session cost (no plan data in report JSON); print = one page per project section.
- evidence: `./tests/dashboard.sh` → 42 checks passed; `./tests/cost-report.sh` → 66 assertions; reviewer (opus) verified a1

## Phase 5
### T6 — Live local web server (`--serve`)
- owner: implementer · status: verified
- depends_on: [T5]
- files: [bin/dashboard.sh, lib/dashboard.jq, lib/dashboard-server.py, bin/cost-report.sh, tests/cost-report.sh, tests/dashboard-serve.sh, docs/cost.md]
- risk: high (long-running process, serves private transcript data over HTTP, cache correctness of every $) → review: reviewer+security
- model: sonnet (opus on attempt 2 and 3)
- acceptance:
  - AC12, AC13, D5 (user decision: local server).
  - The cache lives in `cost-report.sh` `summ()` under `DASH_CACHE`, so the dashboard does not copy the transcript walk. Its key follows AC13.
  - The cache writes a stats file (`$DASH_CACHE/stats`: hits and misses of the last tick) that tests read.
  - `lib/dashboard-server.py` is stdlib only (≈30 lines):
    - The `Host` allow-list is `127.0.0.1:<port>` and `localhost:<port>`.
    - The token is compared with `hmac.compare_digest`.
    - `list_directory` returns 404.
    - Access logging goes to stderr only.
  - The token comes from `head -c 16 /dev/urandom | od -An -tx1 | tr -d ' \n'` (no python needed for it).
  - The in-page JS is ≤ ~40 lines: version poll, in-place swap that keeps select/scroll/preview, data-age plus live/offline indicator. It is emitted only under `--serve`.
  - `docs/cost.md` gains a `--serve` section covering the URL with the token, how to stop the server, and freeing the port after `kill -9`.
- verify: `./tests/dashboard-serve.sh && ./tests/cost-report.sh`
  - Setup: `tests/dashboard-serve.sh` uses a fixture HOME and `DASH_INTERVAL=1`. It picks a free port inside the test (python3 binds `:0` and reads the port back) and retries once on "in use". It makes ONE timeout-bounded wait (`timeout 20 …`) for `version.json`.
  - Serving and security:
    - With the token, `/` and `/version.json` return 200.
    - No token → 403. Bad `Host` header (`curl -H 'Host: evil.com'`) → 403.
    - `/../`, `%2e%2e/`, a directory path and a cache path → 403 or 404.
    - `ss -ltn` shows the listener on 127.0.0.1, not 0.0.0.0.
  - Updates:
    - Appending a transcript line changes `version` within 10 s.
    - Cache stats: unchanged → 0 misses; one appended file → 1 miss; a deleted transcript → the loop keeps running.
    - Changing the fixture `prices.json` changes the cost.
    - No `.tmp` file is left behind.
  - Files: the live dir is 0700 and its files 0600. Static output (without `--serve`) has no polling code.
  - Startup errors: a port in use → exit 1 and no loop started. A `PATH` without python3 → exit 1, and the static mode still works.
  - Cleanup: SIGINT, SIGTERM and SIGHUP each leave no child process (`kill -0` fails on the recorded PIDs and the process group, and the port is free). The test's own `trap` cleans up on a failed assertion.
  - If the sandbox refuses a loopback bind, the test prints SKIP with the reason; it does not fail.
  - `tests/cost-report.sh`: output with `DASH_CACHE` set is identical to without, both cold and warm.
  - Manual (unverified, recorded in evidence): in your browser, the open page updates in place with no reload and keeps the selected project, scroll position and preview mode.
- attempts: 2/3
- findings:
  - S1 [high] bin/dashboard.sh:79 — token passed to server in argv, readable via ps//proc by other local users · class: secret-in-argv · status: resolved (DASH_TOKEN env, popped)
  - S2 [low] bin/dashboard.sh:76-80 — port TOCTOU; server start not checked before printing URL · class: unchecked-start · status: resolved (readiness check)
  - S3 [low] lib/dashboard-server.py:8 — no Referrer-Policy/nosniff headers · class: missing-hardening-header · status: resolved
  - F1 [major] bin/dashboard.sh:58-62,49-52 — render failure branch unreachable (`if render` disables set -e, rm -rf returns 0) · class: errexit-in-condition · status: resolved
  - F2 [minor] bin/dashboard.sh:27-52 — tmp dir not cleaned on failure/kill · class: tmp-leak · status: resolved
  - F3 [minor] bin/cost-report.sh:35-42 — DASH_CACHE never pruned · class: cache-growth · status: resolved
  - F4 [minor] lib/dashboard.jq:91 — upd throws when #lb missing · class: js-null-guard · status: resolved
  - F5 [minor] bin/dashboard.sh:58-74 — two concurrent --serve instances share dashboard-live/cache (prune/tmp races); a flock would refuse the 2nd · class: concurrent-instances · status: follow-up
  - F6 [minor] bin/cost-report.sh:41 — `.tmp.*` left in DASH_CACHE if killed mid-write; prune skips dotfiles · class: cache-growth · status: follow-up
  - F7 [low] bin/dashboard.sh:68-85 — readiness probe accepts any 404 / sends token to whatever answers; `kill 0` kills caller's process group if not session leader · class: probe-hardening · status: follow-up
- evidence: `./tests/dashboard-serve.sh && ./tests/cost-report.sh` → 62 checks passed, PASS 69 assertions; `./tests/dashboard.sh` → 42 checks; reviewer + security-reviewer (opus) verified a2. MANUAL (unverified): browser live-swap (no reload; keeps select, scroll, preview; live/offline + data-age) never run in a browser.

## Phase gate log
- Phase 1 gate: `./tests/update-prices.sh` → all passed (61 ok)
- Phase 2 gate: `./tests/update-prices.sh && ./tests/cost-report.sh && ./tests/task-stats.sh && ./tests/active-plan.sh` → all passed
- Phase 3 gate: same as phase 2 → all passed
- Phase 4 gate: phase 2 gate `&& ./tests/dashboard.sh` → all passed
- Phase 5 gate: phase 4 gate `&& ./tests/dashboard-serve.sh` → all passed
