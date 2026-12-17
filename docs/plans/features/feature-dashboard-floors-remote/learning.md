# Dashboard floors and remote access — What to learn

## Key decisions — decision · why · alternative rejected
- Cap 24 subagents and sessions **per project** (`bin/dashboard.sh` `build_office`) · one busy project cannot hide the others · a global cap of 24.
- `tailscale serve` plus an exact Host allow-list (`--allow-host`) · the server stays on 127.0.0.1 and the token stays required · listening on the network, or suffix/wildcard Host matching.
- Refuse `Tailscale-Funnel-Request` (`lib/dashboard-server.py`) · Funnel would publish the logs to the internet · relying on the docs warning alone.
- `D.floors` holds only visible floors, `ALL` keeps every floor (`lib/dashboard.jq` `show()`) · the existing scene and list code keep working by index · filtering inside each renderer.

## Concepts used — concept · where · explanation
- NUL-delimited counting in shell · `bin/dashboard.sh` `build_office` · untrusted paths never reach arithmetic, which bash would evaluate as code.
- DNS rebinding defence · `lib/dashboard-server.py` `do_GET` · the Host header must be a name you chose.
- DOM stub test in node · `tests/dashboard.sh` (`ui.js`) · UI logic is tested without a browser.
- Transparency in three.js · `lib/dashboard.jq` `shade()` · flipping `transparent` needs `needsUpdate`.

## What review caught — finding · why it mattered
No task was rejected and there was no human task. Follow-ups only:
- F1: `--argjson ix` can exceed the argument limit at about 60 active projects, silently dropping managers.
- F2: `--allow-host a:00080` is accepted but can never match (fails closed).
- S1: log redaction misses a percent-encoded `k` key.

## Read next
1. `lib/dashboard-server.py`
2. `bin/dashboard.sh` — `build_office`
3. `lib/dashboard.jq` — `office_data`, `show()`, `shade()`
