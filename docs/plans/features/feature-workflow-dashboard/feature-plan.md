# Workflow dashboard + versioned pricing — Feature Plan

## What This Feature Does

**Original request (verbatim, across the chat):**
1. "tôi muốn làm 1 cái dashboard cho workflow này, thì những thông tin nào hợp lý để làm dashbaord, lấy thông tin từ log hay từ nơi nào khác, dashbaord thì nên ở repo riêng hay là ở ngay trong repo này luôn"
2. "bảng giá log-subagen hiện giờ đang lấy input /token là từ đàu, hard-code hay cập nhật theo thị trường"
3. "vậy thì có thể cho việc log-agent này linh hoạt theo trang giá chính thức để tiện cho việc làm dashbaord được không"
4. "vậy đề xuất A sẽ luôn lieenjt ục láy gí lục hcyaj hay là chỉ lấy từ lúc đầu 1 lân fhtooi"
5. "ok làm A với lập lịch cron cho chạy hằng tuần và ahnwgf tuần ở đây là tần suất như nào, và gộp chung với feature dashbaord luôn đi"

Answers given in chat and carried here:
- (1) Data comes from existing files, no new logging: transcripts (`~/.claude/projects`), git commit trailers, `~/.claude/logs/{workflow-version.log, bench.tsv, exec/*.err, agents.log}`. Dashboard lives in this repo.
- (2) Prices are hard-coded in `lib/pricing.jq`.
- (3) Option A, which the user accepted: prices move to a data file with effective dates. `bin/update-prices.sh` fetches the official page, shows a diff, and appends rows; old rows are kept.
- (4) Prices are fetched **only when the check runs**, never on each hook or report, and not just once. Hooks, reports and the dashboard read only the local file.
- (5) "Weekly" means one check per 7 days. The user asked for cron. Mechanism: see D1, which is the main item for the user to decide (A1).

**Problem.** Prices are hard-coded per model family (`lib/pricing.jq:6-10`). A price change re-prices all history. Family matching also misprices older versions: the page lists Opus 5 cache read at $0.50/MTok versus Opus 5.5 at $0.20/MTok, yet today both are priced at $0.20. Cost and quality data sits in five places with no single view.

**Actor.** The workflow owner (single user, local machine).

**Non-goals.** Serving beyond 127.0.0.1 (no LAN or phone access), a separate repo, Haiku's >100K-prompt tier, fast mode, rewriting past `agents.log` `$` values, and a date in `tasks.tsv` `runs` (A5).

**Acceptance criteria.**
- AC1: `lib/prices.json` is an array of `{model, since, input, cw5m, cw1h, cache_read, output}`, unique per (model, since). `lib/pricing.jq` holds no price numbers.
- AC2: `price_at(model; ts)`:
  - Strip a trailing `-YYYYMMDD`.
  - Pick the exact model's row with the greatest `since` ≤ `ts[0:10]`, inclusive (fractional seconds are fine). Before the first row, use the earliest row. Row order in the file does not matter.
  - If the model is unknown, use the `family:opus|sonnet|haiku` row, matched as a substring of the ID.
  - Otherwise return `null`, as today.
  - `<synthetic>` costs 0. `ts == null` uses the newest row.
- AC3: `msg_cost($ts)` / `msg_out_cost($ts)` use the row's own `cw5m`/`cw1h`, with no ×1.25/×2. `run_summary` passes each line's `.timestamp`.
- AC4: `bin/update-prices.sh`:
  - URL: default is the official `.md` page; override with `PRICES_URL`/`--url`.
  - `--check` (default) writes the diff of exact-ID rows against the newest row per model to stdout. Exit 0 means no change, 10 means changes (a changed price or a new model), 1 means a fetch or parse failure (message on stderr).
  - Models in the file but not on the page, and `family:*` rows, never count as a change.
  - `--apply [--since YYYY-MM-DD]` (default: today):
    - Appends only changed or new rows and never edits or deletes existing rows.
    - Rejects a `since` ≤ that model's newest `since`.
    - Running it a second time appends nothing.
    - Writes a temp file, validates it (AC5 rules plus the AC1 shape), then `mv`, so `prices.json` is never half-written or invalid.
    - Empties `~/.claude/logs/price-diff.txt`.
- AC5: Any of these exits 1 and leaves the file untouched:
  - fewer than 10 parsed rows;
  - a missing current `claude-opus-5-5`, `claude-sonnet-5-5` or `claude-haiku-5-5`;
  - a non-positive or non-numeric price;
  - an empty body or HTML instead of markdown;
  - no header containing `5m cache writes`;
  - a row with a missing column.
- AC6: The weekly check follows D1 (recommended: SessionStart staleness check).
  - When `~/.claude/logs/price-diff.txt` is missing or older than 7 days, `hooks/active-plan.sh` starts `update-prices.sh --check` **detached**. The hook never waits for it. The check rewrites the file: empty for no change, the diff for exit 10, the error text for exit 1.
  - When that file is non-empty, the hook prints exactly one line: changes found, or the check failed, plus the `--apply` command.
  - Otherwise the hook output is unchanged.
- AC7: `bin/cost-report.sh` markdown matches golden files captured at the end of T2 from the post-T2 `report.jq` (T2 changes only the footer pricing path; nothing else in the markdown changes after capture, T4 diffs against them). `--json` prints `{project, runs, sessions, outcomes, verdict, task_commits, unknown_price_runs}` from the same computation.
- AC8: `bin/dashboard.sh [project_dir...] [--since T] > dashboard.html`:
  - Default projects: unique cwds in `workflow-version.log`, excluding `~/.claude/logs/bench/` and directories that no longer exist.
  - Output is one self-contained HTML file: no external script, style or link.
  - It has a cross-project summary plus one `<section data-project>` per project, and a `<select>` (All / each project) toggles the sections.
  - Panels:
    - (P1) cost: by plan, agent and model; main vs subagent share; weekly trend.
    - (P2) convergence: first-pass accuracy (FPA), attempts histogram, reviewer verdict counts.
    - (P3) outcomes by workflow version, plus the `bench.tsv` trend.
    - (P4) per-task duration, files and lines; top 10 runs.
    - (P5) health: non-empty `exec/*.err`, plans `In Progress`, `(no transcript)` rows, runs with unknown price.
  - Every logged or transcript string is HTML-escaped, including inside attributes.
  - Output is deterministic under `DASH_NOW`.
- AC9: All `$` values are computed from tokens at report time. Nothing reads the `agents.log` `$` column.
- AC10 (P6, price table): one row per model with input / cw5m / cw1h / cache_read / output in $/1M tokens.
  - Each non-input price also shows its multiplier versus input (e.g. `$5 (1.25×)`).
  - Rows show `since`, and each model's price history comes from all of its rows.
  - The cost panels show an effective $/1M tokens (total $ ÷ total tokens) per agent and per model.
- AC11 (report export): a "Xem trước báo cáo" button switches the page to a print layout:
  - The layout shows one page per section, no `<select>` or buttons, a header with project, date range and generated time, and A4 page breaks between panels.
  - "Xuất PDF" calls `window.print()`; the browser's print preview and "Save as PDF" do the rest.
  - An `@media print` stylesheet gives the same layout when printing directly.
  - Each project section links its existing `docs/*cost-report*.md` files.
- AC12 (live web page, like a local tool dashboard): `bin/dashboard.sh --serve [--port N]` (default 8765) starts a local web server and prints `http://127.0.0.1:<port>/?k=<token>`.
  - Server: `lib/dashboard-server.py`, a python3 stdlib `SimpleHTTPRequestHandler` subclass of about 30 lines.
    - Binds `127.0.0.1` only.
    - Serves only `~/.claude/logs/dashboard-live/` (`index.html`, `version.json`). Directory listing is off.
    - Rejects with 403 any request whose `Host` is not `127.0.0.1:<port>` or `localhost:<port>` (DNS rebinding), and any request without the random per-run token `k` (other local users).
  - Loop: each tick re-summarizes only changed transcripts (AC13) and rewrites `index.html` + `version.json` atomically (temp + `mv`).
  - Ticks never overlap: the loop sleeps the interval only after a run finishes. The interval defaults to 5 s, and `DASH_INTERVAL` exists for tests.
  - Page: every 5 s it fetches `version.json?k=…`. On change, it fetches `index.html?k=…` and swaps the `<section>` contents in place, with **no page reload**, keeping the selected project, scroll position and preview mode.
  - The page shows the **data age** ("dữ liệu lúc HH:MM:SS") and a "live" or "offline" indicator. When the server stops, the page keeps the last data.
  - The live dir is 0700 and its files 0600 (umask 077).
  - A port in use, or missing python3, gives a clear error and exit 1. The static mode still works.
  - `trap 'kill 0' EXIT INT TERM HUP` stops the server, the loop and any running jq when you press Ctrl+C or close the terminal.
  - Without `--serve`, output is the static file with no polling code.
- AC13 (cache): the summary cache lives in `bin/cost-report.sh` (`summ()`), enabled by `DASH_CACHE=<dir>`. The key is transcript path + size + mtime + the `--since`/`--until` values + mtime of `lib/prices.json` and `lib/pricing.jq`. Without `DASH_CACHE`, behavior is unchanged.

## Existing System Context (verified by reading or running)
- `lib/pricing.jq`:
  - `price` uses a family regex.
  - `msg_cost` works on `.message` and does not see the timestamp, which sits on the outer line (`:58`).
  - Also defines `msg_out_cost` and `run_summary($main)`.
- Callers:
  - `hooks/log-subagent.sh:31` (errors go to `2>/dev/null`, so a broken price file would log `$?` silently).
  - `bin/cost-report.sh:26-28` (`set -e`).
  - `bin/task-stats.sh:51-55` duplicates the cost formula inline with ×1.25 only.
- `lib/report.jq:31-104` computes everything into variables (`$runs`, `$sessions`, `$outc`, `$verdict`) before the markdown array.
- Footer `report.jq:137` and `skills/cost-review/SKILL.md:14` name `lib/pricing.jq` as the price source.
- Tests are plain `./tests/<name>.sh` scripts with a temp `HOME` and `ok`/`eq`/`no` helpers. There is no CI.
  - `tests/cost-report.sh` builds messages with model `claude-sonnet-4` hard-coded in `msg()`, asserts the literal `| claude-sonnet-4 |` (`:74`) and uses `sed` on it (`:77`).
  - `tests/task-stats.sh:37` copies `lib/pricing.jq` into a temp `lib/`.
- Pricing page:
  - `https://platform.claude.com/docs/en/about-claude/pricing.md` serves `text/markdown` (fetched 2026-11-24, 40 KB).
  - Table header: `| Model | Base input tokens | 5m cache writes | 1h cache writes | Cache hits and refreshes | Output tokens |`. It has 69 `| Claude …` rows.
  - Rows include `<sup>n</sup>` and parentheticals. Haiku 5.5 has two tier rows.
- Transcripts contain only the models `claude-opus-5-5`, `claude-sonnet-5-5`, `claude-haiku-5-5` and `<synthetic>`, with no dated IDs (grep of `~/.claude/projects`).
- `workflow-version.log` has 25 unique cwds: 24 under `~/.claude/logs/bench/*/repo`, and 3 no longer exist (architect-reviewer check).
- jq 1.7: `import "prices" as $p;` inside an included module works, and the data is `$p::p[0]`.
- **`systemctl` and `crontab` are both blocked** by the lean-ctx shell allowlist (verified). Claude cannot install a timer or a cron line.
- `~/.claude/logs/tasks.tsv` does not exist on this machine yet.

**Evidence gaps.** The meaning of the `bench.tsv` columns comes only from `bin/benchmark.sh` and is not checked yet; T6 reads it first.

## Domain and Boundaries
| Element | Path | Owns | Tests |
|---|---|---|---|
| Price data | `lib/prices.json` | rows; append-only via `--apply`, user commits | `tests/update-prices.sh` |
| Price updater | `bin/update-prices.sh` | fetch, parse, diff, atomic append | `tests/update-prices.sh` |
| Pricing logic | `lib/pricing.jq` | lookup + token math; only reader of `prices.json` | `tests/cost-report.sh`, `tests/task-stats.sh` |
| Report compute+render | `lib/report.jq` (`$fmt` md\|json) | one computation, two outputs | `tests/cost-report.sh` + `tests/golden/` |
| Report CLI | `bin/cost-report.sh` | runs collection, `--json` | `tests/cost-report.sh` |
| Weekly check trigger | `hooks/active-plan.sh` | staleness check, one nag line | `tests/active-plan.sh` |
| Dashboard | `bin/dashboard.sh`, `lib/dashboard.jq` | project list, HTML render | `tests/dashboard.sh` |

Invariant: `since` is unique per model, and rows are never mutated. Renderers are read-only over logs, transcripts and git.

## Impact Analysis
| Area | Current | Proposed | Impact/Risk |
|---|---|---|---|
| `lib/pricing.jq` | hard-coded family prices | `price_at` over `prices.json`, `msg_cost($ts)` | all $ numbers; guarded by fixture tests on a fixture `prices.json` |
| `lib/prices.json` | — | seeded from today's page, `since: 2026-11-03` | exact-ID seeds price older models at their own rates |
| `bin/task-stats.sh` | inline formula | `price_at(m; null)` | tasks.tsv $ = newest price (A5) |
| `hooks/log-subagent.sh` | — | unchanged code | exact-ID price at hook time |
| `lib/report.jq` | compute + markdown | + `$fmt == "json"` branch | markdown unchanged by construction; golden diff guards it |
| `hooks/active-plan.sh` | plan + PR lines | + detached weekly check, + 1 line | runs every session start → reviewer |
| tests | — | 2 new scripts, golden files, model parameterized in `msg()` | some literal model names in assertions change (A4) |
| docs | `docs/cost.md:72`, `skills/cost-review/SKILL.md:14` | point to `prices.json` / dashboard | — |

## Proposed Design

```mermaid
sequenceDiagram
  participant H as active-plan.sh (SessionStart)
  participant U as update-prices.sh
  participant P as pricing page (.md)
  participant J as lib/prices.json
  participant F as ~/.claude/logs/price-diff.txt
  H->>F: mtime > 7 days or missing?
  H-)U: yes → setsid --check (detached, timeout 60)
  U->>P: curl -fsS -m 30
  P-->>U: markdown table
  U->>J: newest row per model
  U->>F: "" | diff | error text
  H->>F: non-empty → print 1 line
  Note over U,J: user runs --apply [--since D]: temp → validate → mv, empties F, then commits
```

```mermaid
sequenceDiagram
  participant D as dashboard.sh
  participant C as cost-report.sh --json
  participant R as report.jq + pricing.jq
  participant L as ~/.claude/logs
  participant X as dashboard.jq
  D->>L: project list (workflow-version.log minus bench/missing), bench.tsv, exec/*.err, agents.log rows
  loop each project
    D->>C: <dir> --json [--since]
    C->>R: runs.jsonl, git trailers, stamps
    R-->>C: metrics object
    C-->>D: JSON
  end
  D->>X: projects + bench + health (+ DASH_NOW)
  X-->>D: HTML (stdout)
```

**Parser.**
- Use the first table whose header contains `5m cache writes`, and only its `| Claude ` rows.
- Name: drop `(…)` and `<sup>…</sup>`, trim, lowercase, spaces → `-`, `.` → `-`. Example: `claude-opus-4-1`.
- When a name has duplicate rows (tiers), keep the first one.
- Price: the number after `$`. A row with a missing column, or a price that is not `^[0-9.]+$` after stripping, fails the parse.

**Dashboard HTML.**
- jq tables with inline CSS bar cells. A zero total gives no bar, never a divide-by-zero.
- About 10 lines of inline JS for the `<select>`.
- Light and dark themes via `prefers-color-scheme`.
- No charts library.

**Failure behavior.**
- A failed check writes its error text to `price-diff.txt`, so the hook shows it.
- A project without transcripts is listed in health and does not fail the run.
- A broken `prices.json` cannot occur through `--apply` (validated first). A hand edit is caught by the AC1 shape check in `tests/update-prices.sh`, which the user can run.

## Architecture Review
architect-reviewer, Round 1: `agree-with-changes`, no architecture blockers. Accepted:
- F1: tests use a fixture `prices.json`.
- F2: atomic, validated `--apply`.
- F3: `--apply` clears the nag.
- F4: exclude bench and missing dirs.
- F5: `$fmt` switch instead of a `metrics.jq` extraction.
- F6: `msg_cost($ts)`.
- F7: superseded by D1 option 3, which has no service unit.
- F8: staleness-check option corrected and now recommended.
- F9: element map added and diagram fixed.
- F10: T6 review → reviewer, and the "all" section replaced by a summary plus select-all.
- F11: footer and SKILL.md references in the write-sets.
- F12: closed (no dated IDs; older `claude-3-x` IDs fall back to family, a known limit).
- F13: no change.

## Data Store
New `lib/prices.json`, tracked in git, append-only. New runtime file `~/.claude/logs/price-diff.txt`. `tasks.tsv` format unchanged. No migration.

## Resource budget
Static parts (T1–T5): no new resources. curl and jq are already used; one ~40 KB GET per 7 days; dashboard HTML expected < 1 MB.

### Change impact — live mode (T6), added after the user's request "log theo realtime, đừng tải lại trang"
1. **What changes:** static HTML only → `bin/dashboard.sh --serve`. It runs a python3 stdlib server (127.0.0.1, Host check + token), a bash regenerate loop, and a per-transcript summary cache in `~/.claude/logs/dashboard-cache/`. It is a long-running local process while you watch.
2. **Why:** the user wants a realtime local web page with no reload, served from a URL (user decision, D5).
3. **Δ cost per type:**

| type | estimate | budget | free − reserve | basis |
|---|---|---|---|---|
| D1 disk | cache < 5 MB (≈1 KB summary × 298 transcripts) + HTML < 1 MB | 50 MB | 43G − 13.9G = 29G | measured: 298 jsonl, `df` |
| D2 peak disk | same as D1 (atomic temp + mv doubles 1 file) | 50 MB | 29G | D1 |
| D3 allow | yes | — | — | D1/D2 ≪ 29G |
| D4 RAM | http.server ~20–30 MB (assumption); jq per transcript ≈ 10× file size, largest unknown → `cannot estimate` exactly, bounded by the largest jsonl | 500 MB | 8.7 GB available | `free -m` |
| D5 VRAM | n/a | — | — | — |
| D6 download | 0 (python3 3.12 already installed here) | — | — | `command -v python3` |
| D7 money | $0 | — | — | local only |
| D8 tokens | `cannot estimate` (rule b: < 10 tasks per class); one more high-risk task than before | — | — | no tasks.tsv |
| CPU per refresh | cold full scan ≈ 28 s (162 MB × 10.6 s / 61 MB); warm tick re-summarizes only transcripts whose size or mtime changed, ≈ 1 s for one active session | — | — | measured 10.6 s for the 61 MB project |

4. **Cost of keeping as is:** no realtime. You re-run `bin/dashboard.sh` and reload by hand, which the user rejected.
5. **Rollback:** remove the `--serve` code path and the cache dir. The static mode is untouched (T6 adds files and a flag only). Cost ≈ 1 small commit.

**Gate 2 band:** new service (a local process) → compare with keep-as-is, done above. Δ disk/RAM < 1% of free, money $0, no GPU → no ADR.
**New dependency:** python3, stdlib only (A14). It is installed on this machine and missing on stock macOS since 12.3.

## Test Strategy
test-strategist, Round 1. All 3 blockers and the majors are accepted into the task acceptance:

| AC | Test (file / fixture / assertion) | Task |
|---|---|---|
| AC1 | `tests/update-prices.sh`: real `lib/prices.json` passes the shape check (keys, positive numbers, unique (model, since)); `pricing.jq` has no price literals outside comments | T1/T2 |
| AC2 | `tests/cost-report.sh` on a fixture `prices.json` with 2 rows for one model: before (D2−1s), exactly at D2, after, fractional seconds, before the first row → earliest; rows deliberately out of order; dated ID = undated; `claude-sonnet-4` → family row; `claude-foo` → null ("unknown price" shown); `ts` null → newest | T2 |
| AC3 | one message with 1M 5m tokens and 1M 1h tokens on a row where `cw5m ≠ 1.25×input` and `cw1h ≠ 2×input` → exact $; `task-stats.sh` has no `1.25`; tasks.tsv $ = newest row (A5 documented by one assertion) | T2 |
| AC4 | `tests/update-prices.sh` with `PRICES_URL=file://…` and temp copies:<br>• no-op → 0, empty diff<br>• changed price → 10<br>• new model → 10<br>• model absent from page → 0<br>• `family:*` untouched<br>• missing file → 1, file unchanged (sha)<br>• `--apply --since D` appends, old rows byte-equal, second `--apply` appends nothing<br>• `since` ≤ newest rejected<br>• default since = today<br>• `price-diff.txt` emptied<br>• default URL is the official one (grep, never fetched) | T1 |
| AC5 | each of 9 rows / missing current ID / `$0` / `$1,000` / empty body / HTML body / no header / missing column → exit 1, file unchanged; Haiku tier: first row kept; names with `<sup>` and `(retired…)` normalize; trimmed real-page fixture with today's seed → exit 0 | T1 |
| AC6 | `tests/active-plan.sh`:<br>• empty or missing diff file → no extra line<br>• non-empty → exactly one line<br>• error text → the failure line<br>• stale file triggers the check: test sets `PRICE_CHECK_SYNC=1` and `PRICES_URL` to a fixture so the run is synchronous and offline, then asserts the file was rewritten<br>• fresh file → no check<br>• existing plan/PR line assertions keep their exact line counts | T3 |
| AC7 | `tests/golden/cost-report-{s1,since,verdict}.md` captured at the end of T2 (pre-refactor); T5 `diff`s against them; `--json` key set + total $ equals the markdown total + `unknown_price_runs` > 0 for a `claude-foo` fixture | T2/T5 |
| AC8 | `tests/dashboard.sh`: 2-project fixture HOME (transcripts, subagents, trailers, bench.tsv, non-empty `.err`, `In Progress` plan, a bench cwd, a missing cwd):<br>• one section per real project only<br>• select options<br>• 5 panel headings and health items<br>• `<script>alert(1)</script>`, `&`, `"`, `'` in a description, plan name, `.err` text and a project dir that contains a quote → escaped, including attributes<br>• no `(href\|src)=…http`<br>• `--since` filters<br>• empty-log project → exit 0<br>• `DASH_NOW` makes output identical across two runs | T6 |
| AC9 | `agents.log` holds a poisoned `$99999` for a run → absent from HTML; token-computed value present | T6 |

## Key Design Decisions

**D1 — How "weekly" is triggered** (the user said cron; both `crontab` and `systemctl` are blocked for Claude, verified)
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| SessionStart staleness check | hook starts `--check` detached when `price-diff.txt` is > 7 days old | no install step; catches up automatically; no human task; no startup delay (detached) | runs only on days you open Claude Code, so a week with no sessions has no check; not literally cron | small | low |
| crontab line | `0 9 * * 1 …/update-prices.sh --check > …/price-diff.txt` | exactly what the user said; runs even without sessions | you must install it yourself (`crontab` blocked for Claude); a Monday 09:00 with the machine off is skipped | tiny + human step | medium (silent gaps) |
| systemd user timer | `OnCalendar=Mon 09:00`, `Persistent=true`, `SuccessExitStatus=10`, `After=network-online.target` | catches up after power-off | 2 unit files + you enable it yourself (`systemctl` blocked); exit-code and network handling | small + human step | low |
- **Recommendation:** SessionStart staleness check.
- **Beats the runner-up (crontab) because:** both meet "once per 7 days", but cron needs a manual install (blocked for Claude, fact) and silently skips the run when the machine is off at Monday 09:00 (fact). The check only matters to sessions anyway: prices are read when Claude runs.
- **Would flip if:** you want the check to run on a fixed day even when you do not use Claude, which favors crontab (or systemd if the machine is often off at that hour). The task then becomes "write the line/unit + you install it".

**D2 — Check writes or only reports**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| report-only | the check writes `price-diff.txt`; you run `--apply` and commit | `lib/` never changes unattended; workflow-version stamps stay `clean` | one manual step per price change | small | low |
| auto-apply | the check runs `--apply` | zero manual steps | an uncommitted `prices.json` marks later sessions `+dirty` (fact: dirty flag in `workflow-version.log`); a bad parse lands unreviewed | small | medium |
- **Recommendation:** report-only.
- **Beats the runner-up because:** auto-writing a tracked file corrupts the workflow-version metric the dashboard shows.
- **Would flip if:** prices move to an untracked path such as `~/.claude/prices.json`.

**D3 — Shared computation for report and dashboard**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| `$fmt` switch in `report.jq` | `cost-report.sh --json` passes `--arg fmt json`; the same variables emit JSON | one compute path; markdown unchanged by construction | `report.jq` grows ~15 lines | small | low |
| extract `lib/metrics.jq` | move compute to a module, two renderers | cleaner separation | larger refactor, byte-identical risk | medium | medium |
| dashboard re-implements | its own jq | no change to report | formulas drift (already happened in `task-stats.sh:53-55`) | medium | high |
- **Recommendation:** `$fmt` switch.
- **Beats the runner-up because:** same single source of numbers at a fraction of the change (architect-reviewer F5, verified at `report.jq:31-104`).
- **Would flip if:** a third renderer appears.

**D4 — Charts**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| tables + CSS bar cells | jq emits HTML | no deps, offline, greppable tests | no line charts | small | low |
| Chart.js from CDN | embed JSON + script | real charts | network on view, external script, logic in JS with no JS test runner | medium | medium |
- **Recommendation:** tables + CSS bars.
- **Beats the runner-up because:** no new deps, and testable with the repo's bash tests.
- **Would flip if:** you want time-series line charts.

**D5 — Live updates without reload** (user: "log theo realtime đi, đừng tải lại trang")
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| `file://` page + rewritten `data.js` (architect-reviewer F6) | the loop rewrites `data.js`; the page reloads that script tag every 5 s and swaps sections | no server, no port, no python3; data protected by file permissions; works on every OS | relies on browsers letting a `file://` page load a `file://` script (A14) | medium | low |
| python3 `http.server` + Host/token handler | a local server; the page polls `version.json` | standard HTTP | new dependency; loopback is open to every local user; DNS rebinding needs a Host check plus a token (architect-reviewer F1) | medium–large | medium |
| static + manual reload | — | no loop | rejected by the user | 0 | — |
- **Main's recommendation was** `file://` + `data.js`, because it needs no dependency and no network exposure.
- **Decision (user, in chat):** python3 server with the Host check + token handler: "cứ làm server local để có được trang web thôi, giống lean-ctx vậy đó". Reason: you want a real local web page URL.
- **What it costs:** python3 becomes a dependency, and the security handler and its tests are added (architect-reviewer F1 and F5, test-strategist R3 points 4–10, all in T6).
- Delay: the 5 s poll plus one tick. Re-summarizing the active main session (the largest, ever-changing file) takes about 5 s per 30 MB (basis: 10.6 s / 61 MB, measured), so the data can be about 5–10 s old. The page shows the data age.

**D6 — PDF export**
| Option | How it works | Pros | Cons | Cost/effort | Risk |
|---|---|---|---|---|---|
| print layout + `window.print()` | an in-page preview mode, then the browser's "Save as PDF" | no dependency; the browser's own print preview; works on every OS | the user picks "Save as PDF" in the dialog | small | low |
| headless Chromium / wkhtmltopdf | `dashboard.sh --pdf out.pdf` | one command, scriptable | not installed here (verified); ~150–300 MB download | medium | medium |
- **Recommendation:** print layout + `window.print()`.
- **Beats the runner-up because:** it needs no new dependency and gives a true preview. No PDF tool is installed here (fact).
- **Would flip if:** you want PDFs generated automatically (e.g. at Finish) without opening a browser.

## Assumptions to confirm
- A13: "Tỉ số nhân" means each price's multiplier versus the input price (1.25×, 2×, 0.05×, 5×), plus an effective $/1M per agent and model · basis: chat interpretation · if wrong: P6 shows another ratio · impact small
- A14: **New dependency: python3** (stdlib only, no pip), used for `--serve` only. The static dashboard and everything else stay bash+jq. It is installed here (3.12); stock macOS ≥ 12.3 lacks it · basis: user decision D5 · if wrong: n/a · **impact large (new runtime)**
- A15: Security: the server binds 127.0.0.1, checks `Host`, requires the per-run token, serves only the live dir with no listing, and the files are 0600. The token is printed only to your terminal · basis: architect-reviewer F1 (loopback is open to all local users; DNS rebinding) · if wrong: other users or websites could read transcript text · **impact large**
- A17: `--serve` is a long-running local process you start and stop yourself. It is never started by a hook · impact small
- A18: `kill -9` of the script can leave python holding the port. The next start exits 1 with "port in use" and the docs say how to free it · impact small
- A16: The 5 s poll and 5 s regenerate interval are fixed defaults (no flags beyond `--port`) · impact small
- A1: Weekly trigger = SessionStart staleness check, not cron (D1) · basis: `crontab`/`systemctl` blocked for Claude, cron skips when the machine is off · if wrong: T3 writes a crontab line (or systemd units) and a human install task is added · **impact large (deviates from the user's explicit "cron")**
- A2: The check is report-only (D2) · basis: keep stamps clean · if wrong: the check calls `--apply` · impact small
- A3: The dashboard panel list P1–P5 was chosen by Main, not the user · basis: chat answer to request 1 · if wrong: drop or trim panels in T6 · impact medium
- A4: Test fixtures: `msg()` takes a model argument, the default becomes `claude-sonnet-5-5` (same $10/MTok out), one `claude-sonnet-4` case stays for the family fallback; assertions containing the model literal change text, not numbers · basis: exact-ID pricing prices Sonnet 4 at $15 · if wrong: add a `claude-sonnet-4` row to the fixture prices instead · impact small
- A5: `tasks.tsv` $ stays at the newest price (its `runs` field has no date) · basis: changing the TSV format is outside the request · if wrong: add a date to `runs` with compat parsing · impact small
- A6: Seed rows use `since: 2026-11-03` and each model's own page price · basis: no older price data; exact IDs already fix the family misprice · if wrong: history is off only where a model's price changed before 2026-11-03 (none known: the Sonnet 5 introductory price became standard, per the page footnote) · impact small
- A7: Work beyond the literal request: `cost-report.sh --json`, the nag line in the SessionStart hook, `task-stats.sh` switched to the shared helper, golden test files, doc and SKILL.md path updates · basis: the dashboard and report must agree; a report-only check must be seen; the duplicate formula would drift · if wrong: drop the nag line (read `price-diff.txt` yourself) · impact small
- A8: Architecture: `pricing.jq` gains a data dependency on `prices.json`; `report.jq` gets a JSON output mode · basis: AC1, D3 · impact large (every cost number flows through it)
- A9: No `owner: human` learning task · basis: lesson `plan-human-task-declined`; D1 option 1 also removes the install task · if wrong: T2 is a good learning task · impact small
- A10: The Haiku >100K tier, fast mode and older `claude-3-x` ID word order (family fallback) stay unhandled · basis: non-goals; none appear in the transcripts · impact small
- A11: The `.md` page URL and table layout stay stable · basis: fetched once · if wrong: the check fails loudly (nag line shows the error); the parser needs an update · impact small
- A12: No runnable check for the detached background path in a real session start beyond the sync test mode · basis: the hook runs in Claude Code's process · if wrong: none · impact small

Round 2 (blockers only): requirements-critic concede (condition: A1/D1 first in the chat reply); test-strategist keep with 2 nits (fixed: AC7 task number, `sed` fixture); architect-reviewer concede F1–F4, plus 2 required hook conditions now in T3 (detached I/O redirect + timing test; one check per window across concurrent sessions) and 2 minor (skip on `compact`, 1-day retry after an error).

## Unresolved disagreements
None. All three reviewers' points are accepted. Requirements-critic's cron point is turned into D1/A1 for you to decide.

## Open Questions / Risks
- D1/A1: keep the cron wording or accept the staleness check?
- Parser breaks on page changes → loud failure via AC5 and the nag line.
- The hook runs on every session start → detached, timeout-bounded, reviewer-reviewed (T3).

## Facts, Assumptions, Recommendations, Decisions
- **Facts:** Existing System Context.
- **Assumptions:** A1–A12.
- **Recommendations:** D1–D4.
- **Decisions (user, in chat):** option A (versioned prices + update script), a weekly check, merged with the dashboard feature, dashboard in this repo, realtime updates with no page reload ("log theo realtime đi, đừng tải lại trang"), PDF export with preview, a local web server for the live page ("cứ làm server local để có được trang web thôi, giống lean-ctx vậy đó").

## Approval
Status: Approved · Scope: this file + implementation-plan.md (T1–T6, D1 staleness check, D5 local server) · Date: 2026-11-24 · Approval record: user "ok duyệt" in chat
