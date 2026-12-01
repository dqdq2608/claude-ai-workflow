# Agent Office — What to learn

## Key decisions — decision · why · alternative rejected
- **Vendor three.js r149 and inline it once** · the page stays a single offline file behind the serve token, and `SHA256SUMS` proves it is unmodified · a CDN `<script src>` (external ref, breaks offline/static use).
- **Only the `#od` JSON block lives inside `#lb`** · the live swap replaces data, not the DOM, so the renderer, list scroll and selection survive · re-rendering HTML on each poll (recreates WebGL, loses state).
- **Redact in jq at render, keep raw data upstream** · one place (`lgt`) decides what text is shown · redacting in bash collection (duplicated, easy to miss a path).
- **Static file carries no report/log text** (`fin` null, `ev` []) · a static HTML gets shared; logs only in `--serve` · showing redacted logs statically (redaction is pattern-based).
- **`.gitleaks.toml` exempts only `lib/vendor/`** (user option B) · minified shader uniforms trip `password-assignment` · per-fingerprint `.gitleaksignore` (narrower, rejected by the user).
- **Implementer always on Sonnet** (T1) · retries get better packets, not a stronger model; reviewers keep Opus for high risk.

## Concepts used — concept · where in code · 1-line explanation
- NUL-delimited find parsing · `bin/dashboard.sh:95` · `-printf …\0` + `read -d ''` makes file names with newlines harmless.
- Validate before arithmetic · `bin/dashboard.sh:71` · bash `$(( ))` evaluates array subscripts, so an untrusted string there is code execution.
- Process substitution instead of a pipeline · `bin/dashboard.sh:95,101` · a failing `find` cannot trip `set -e`/`pipefail`.
- Safe JSON-in-HTML · `lib/dashboard.jq` (`tojson | gsub("<"; "\\u003c")`) · no `</script>`/`<!--` breakout from the data block.
- Redaction helpers · `lib/dashboard.jq:14-16` · `lgtn`/`lgt`/`lgto`: strip, cap, redact, cap again.
- Usage once per message id · `lib/dashboard.jq:18` · Claude Code writes one line per content block with the same `mid`.
- Parse-only swap · `lib/dashboard.jq:350` · DOMParser runs no scripts; only `#od`'s text is copied.
- WebGL fallback · `lib/dashboard.jq:126` · renderer creation inside try/catch; the list and panel work without it.
- Lounge cap / stay · `lib/dashboard.jq:121,163` · `STAY=600000`, `LMAX=6`, earliest finisher leaves.
- Messages at both ends · `lib/dashboard.jq:285` · pure `msgLines` helper, unit-tested with node.

## What review caught — finding · why it mattered
- T3 F1: collection pipeline under `set -e` → an unreadable dir gave an empty page. Availability of the whole dashboard.
- T3 S1: newline-split `find` output → a crafted file name could run commands on every render.
- T3 F2: SendMessage `summary // message[0:80]` → leaked message bodies the spec forbids.
- T4a F1: an old "stacked < 860 px" line in the plan contradicted O9 → the plan, not the code, was the root cause.
- T4a S1: descriptions/types unredacted → a token in a description would land in a shared HTML file.
- T4b F1: "log lines at both ends" missing → Main's packet had dropped that acceptance item.
- T2: the acceptance grep `REVISION="149"` didn't match the minified build (`const e="149"`) → verify acceptance checks against the real artifact.

## Read next — in reading order
1. `bin/dashboard.sh:56-140` — `build_office`: bounded, failure-tolerant collection.
2. `lib/dashboard.jq:14-40` — redaction helpers and the `#od` data shape.
3. `lib/dashboard.jq:270-350` — `roomOf`, `msgLines`, `renderPanel`, `office`, `upd`.
4. `lib/dashboard.jq:121-170` — scene constants, rooms, lounge routing.
5. `tests/dashboard.sh` — how the page is tested without a browser (`node --check`, extracted helpers).
