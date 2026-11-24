# Workflow dashboard + versioned pricing — What to learn

## Key decisions
- Prices live in `lib/prices.json` (append-only rows with `since`), not in jq code · history stays auditable and old runs keep their price · alternative rejected: edit `pricing.jq` in place.
- Static HTML first, `--serve` second · the static file works anywhere; live mode is an opt-in layer (python3 stdlib, 127.0.0.1, token + Host check) · alternative rejected: a persistent daemon / external framework.
- Weekly price check detached from SessionStart · the hook never blocks · alternative rejected: cron/systemd.
- One `report.jq`, two formats (`--arg fmt md|json`) · the dashboard reuses the same numbers as the markdown · goldens pin the markdown.

## Concepts used
- Time-versioned lookup · `lib/pricing.jq` `price_at` · picks the row with greatest `since` ≤ message date; family fallback for unknown IDs.
- Atomic write (temp → validate → `mv`) · `bin/update-prices.sh`, `bin/dashboard.sh` render/tick.
- Content-keyed cache · `bin/cost-report.sh` `summ()` under `DASH_CACHE` (path+size+mtime+prices mtime).
- Secret handling · `bin/dashboard.sh` passes `DASH_TOKEN` by env, not argv; `lib/dashboard-server.py` redacts `k=` in logs.
- `set -e` is ignored inside an `if f` condition · `bin/dashboard.sh` `render` returns each step's status.

## What review caught
- T1 F1: `--apply` emptied `price-diff.txt` before validating, so a failed apply hid a pending price change.
- T6 S1: the live-page token was in the server's argv, readable by any local user via `/proc`.
- T6 F1: a failed render still published an empty page because `set -e` is off inside `if render`.

## Read next
1. `lib/prices.json`, `lib/pricing.jq` (`price_at`)
2. `bin/update-prices.sh`
3. `bin/cost-report.sh` (`summ`, `--json`)
4. `lib/dashboard.jq`, `bin/dashboard.sh`
5. `lib/dashboard-server.py`
