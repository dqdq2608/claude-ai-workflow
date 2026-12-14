# Dashboard floors and remote access — Implementation Plan
Plan: ./feature-plan.md · Status: Approved
Prototype: ./prototype.html (left column, states, texts; the scene there is a placeholder)
Branch: feat/dashboard-floors-remote (stacked on feat/scale-stage-profile)
Steps: none (no roadmap)
Profile: D/mvp/team=1 (inferred)

All tasks run one after another: they share `bin/dashboard.sh`, `lib/dashboard.jq` and the two test files.
Text that existing tests pin and tasks must keep: `tests/dashboard.sh:91` (no-WebGL catch), `:93` (`S.apply()`, `LMAX=6`, `STAY=600000`), `:116` (`'Đã xong ('`), `:122` (`function msgLines` up to `\n return a}`), `:117` (no `innerHTML`, `setInterval`, `fetch(` in the static page), `:135` (no `99999`).

## Phase 1 — data and server

### T1 — Limits per project and the "stalled" status
- owner: implementer · status: pending
- depends_on: []
- files: [bin/dashboard.sh, lib/dashboard.jq, tests/dashboard.sh, tests/dashboard-serve.sh]
- risk: high (untrusted file and directory names in shell) → review: reviewer
- model: sonnet
- acceptance:
  - `build_office` keeps the 24 newest subagents and the 24 newest session transcripts (24 h window) of **each** project.
  - Office data has `more: {<project>: n}` = subagents in the window beyond the 24; projects with 0 may be absent. The fallback JSON stays valid. `office_data` gives every floor a numeric `more` (default 0).
  - S1: a project path or file name never appears in an arithmetic context, an array subscript inside `(( ))`/`$(( ))`, or code. Count NUL-delimited records in a plain integer; pass path and count to jq with `--arg`/`--argjson`.
  - File names stay NUL-delimited with the mtime check and the tab/newline skip; an unreadable directory gives rc 0 and a page (`office-no-inject` and `office-unreadable*` pass unchanged).
  - `office_data`: not finished and `mt` 119 → `working`, 120 → `waiting`, 1799 → `waiting`, 1800 → `stalled`; finished → `done` at any age. Managers unchanged.
  - New tests:
    - `tests/dashboard.sh`, with the `lj()` helper and hand-written `mt` values (no real mtimes near the limits): the cases above.
    - `tests/dashboard-serve.sh`, one static run with `DASH_OFFICE_OUT` and two project dirs: A has 26 subagents, B has 3 that are older than all of A's → A 24 with `more` 2, B 3.
    - A project directory named `x$(touch CANARY)` with subagents leaves no canary file.
- verify: `./tests/dashboard.sh && ./tests/dashboard-serve.sh`
- attempts: 0/3
- findings: F1 [minor] bin/dashboard.sh:114-128 — `--argjson ix` can exceed the argv limit at ~60+ active projects and silently drop managers · class: argv size · status: follow-up
- evidence: verified; `./tests/dashboard.sh && ./tests/dashboard-serve.sh` → 125 + 184 checks passed (reviewer)

### T2 — `--allow-host` for `--serve`
- owner: implementer · status: pending
- depends_on: [T1]
- files: [bin/dashboard.sh, lib/dashboard-server.py, tests/dashboard-serve.sh]
- risk: high (Host check, exposes logs) → review: reviewer+security
- model: sonnet
- acceptance:
  - `--allow-host NAME[:PORT]`, repeatable. NAME: letters, digits, dots, hyphens, starts and ends with a letter or digit; PORT 1–65535; the whole value must match. Otherwise: message on stderr, exit 2, no server.
  - The server accepts a Host equal to `127.0.0.1:<port>`, `localhost:<port>` or a given value, ignoring case. No suffix or wildcard match, no `X-Forwarded-Host`. A missing Host gives 403 without a traceback. The token is still required for every request.
  - S2: a request with a `Tailscale-Funnel-Request` header gets 403 even with the right Host and token.
  - Without the option every existing check passes unchanged. The server listens on 127.0.0.1 only, with and without it.
  - stdout line 1 is unchanged; then one line `https://<value as typed>/?k=<token>` per given value. The token is not in argv or in the access log, also with the option.
  - Control characters in a request line are escaped in the access log.
  - The usage comment in `bin/dashboard.sh` names the option and says `tailscale serve`, never `funnel`.
  - New tests, on a second server with `--allow-host box.tail0.ts.net` (`start` passes extra arguments on):
    - 200: that Host + token; the same in upper case.
    - 403: no token; wrong token; `evil.box.tail0.ts.net`; `box.tail0.ts.net.evil.com`; `box.tail0.ts.net:1`; no Host; the funnel header; that Host on a server without the option.
    - exit 2: empty, `*.ts.net`, `a@b`, `a/b`, `a?b`, `https://a`, a space, a newline, `a:0`, `a:99999`, a missing value.
    - repeated with the option: `loopback-only`, `token-not-in-argv`, `log-redacted`.
- verify: `./tests/dashboard-serve.sh && ./tests/dashboard.sh`
- attempts: 0/3
- findings: F2 [minor] bin/dashboard.sh:16 — a port with leading zeros is accepted but can never match (fails closed) · class: input validation · status: follow-up; S1 [low] lib/dashboard-server.py:16 — log redaction misses a percent-encoded `k` key (pre-existing, token holder only) · class: log redaction · status: follow-up
- evidence: verified; `./tests/dashboard-serve.sh && ./tests/dashboard.sh` → 232 + 125 checks passed (reviewer, security-reviewer)

## Phase 2 — page

### T3 — List: active floors, counts, session filter
- owner: implementer · status: pending
- depends_on: [T1]
- files: [lib/dashboard.jq, tests/dashboard.sh, tests/dashboard-serve.sh]
- risk: low → review: self
- model: sonnet
- read first: `prototype.html` (floors, sess, groups), `lib/dashboard.jq` `js`
- result: verified (self) — `./tests/dashboard.sh && ./tests/dashboard-serve.sh` → 126 + 232 checks passed; no real-browser check
- acceptance:
  - Matches `prototype.html`: floor buttons, toggle, session chips, session tag on rows, summary text, limit note, empty state. Room names, `who()`, `$` and time on rows stay as in `lib/dashboard.jq` today.
  - `office()` parses `#od`, keeps all floors with active ones (`people.length > 0`) first, otherwise in the original order, then calls `show()`. `show()` sets `D.floors` to the visible floors and updates scene, list and panel. Toggle, floor and chip clicks call `show()`.
  - The shown floor is remembered by name, also when it was chosen by default. If it is no longer visible, the first visible floor is chosen.
  - Counts: floor button "n làm" and "n chờ" with dots; room header "a làm · b chờ · c xong", plus " · d dừng" when d > 0; the header may wrap. Stalled people are in none of a, b, c.
  - Stalled people are in the collapsed group: "Đã xong (c) · dừng dở (d)", or "Dừng dở (d)" when c = 0.
  - Chips only with ≥ 2 sessions on the floor: "Tất cả (n phiên)", then one per session, sessions with working or waiting people first; a tall chip area scrolls. Chip and tag carry the 8-character id; a session's colour is set when first seen and does not change on a live update. The filter resets when the floor changes or the session is gone.
  - `more` > 0 → "Hiện 24 nhân viên mới nhất của tầng này (còn n người cũ hơn)".
  - Legend has "dừng dở". Toggle, floors and chips have `aria-pressed`.
  - New test in `tests/dashboard.sh`: the office JS from `scripts()` runs in node with a small DOM stub (THREE missing, `setTimeout` a no-op, `firstChild` a getter), skipped with a NOTE naming AC1–AC4, AC6, AC8 when node is missing. Fixture: 2 active floors, 1 idle, 2 sessions, 1 stalled. It checks:
    - default floors, toggle both ways with the same floor labels, exact count strings, chips and filter, no chips with one session, limit note, empty state, broken `#od` text without a crash;
    - a second `office()` with changed data keeps toggle, floor, filter and session colour, also when an earlier floor is added; a vanished session resets the filter.
- verify: `./tests/dashboard.sh && ./tests/dashboard-serve.sh`
- attempts: 0/3
- findings: —
- evidence: —

### T4 — Scene, feed, panel and phone layout
- owner: implementer · status: pending
- depends_on: [T3]
- files: [lib/dashboard.jq, tests/dashboard.sh]
- risk: low → review: self
- model: sonnet
- read first: `lib/dashboard.jq` `scene`, `renderPanel`, `css`
- result: verified (self) — `./tests/dashboard.sh` → 132 checks passed; 3D scene and phone layout not checked in a real browser
- acceptance:
  - Two pure functions outside `makeOffice`: `parked(st)` (done or stalled) and `dimmed(p)` (a filter is set and `p.sess` differs). Every `st === 'done'` / `!== 'done'` test in the scene (`dashboard.jq:190, 193, 199, 200, 203, 204, 246`) is reviewed: movement uses `parked`, the "✓ $ · time" label stays for done only.
  - Filter on: avatars and labels of other sessions on the floor are dimmed; filter off restores them. Clicking a dimmed avatar clears the filter and selects that person.
  - Stalled in the scene: grey beacon (`STC.stalled`); a person who stalls while the page is open leaves the desk without the celebration, then follows the lounge rules of finished people. Someone already stalled when the page opens is not drawn (silent ≥ 30 min, the lounge keeps 10 min); the panel shows "đã rời toà nhà". A person who left is not added again on the next update unless active again, then they return to a desk.
  - Stalled in the panel: status "dừng dở", the time of the last activity, no running clock.
  - Feed: with a filter only messages of that session are listed. Envelopes are chosen from all messages, not from the filtered list.
  - `@media(max-width:720px)`: areas `'list' 'stage' 'panel'`; floors and chips each in one line with `overflow-x:auto`; buttons, rows and summaries `min-height:44px`; no horizontal page scroll. There, selecting a person scrolls to the panel and "← Danh sách" goes back; on wider screens that button is hidden.
  - New tests (same stub, with a fake `S` that records calls): first load plays 0 envelopes; a filter change plays 0; a later message of another session while filtered plays 1; filter off plays 0 more; panel text of a stalled person; `parked` and `dimmed` values. Greps for `STC` `stalled` and, inside the 720 px block, the area order, `min-height:44px` and `overflow-x:auto`.
  - Existing greps that change (`tests/dashboard.sh:93` `mode=`, `:134` the 720 px rule) are updated, not removed.
- verify: `./tests/dashboard.sh`
- attempts: 0/3
- findings: —
- evidence: —

## Phase 3 — docs

### T5 — User guide
- owner: implementer · status: pending
- depends_on: [T2, T4]
- files: [docs/dashboard.md, docs/cost.md]
- risk: low → review: self
- model: sonnet
- result: verified (self) — the five-grep `verify` passed
- acceptance:
  - `docs/dashboard.md` (Vietnamese): active floors and the toggle, the counts, "dừng dở", session filter, limit note.
  - A section on viewing from a laptop or iPhone:
    1. no setup: `ssh -L 8765:127.0.0.1:8765 <user>@<host>`, or local port forwarding in Termius;
    2. directly: `bin/dashboard.sh --serve --allow-host <machine>.<tailnet>.ts.net` and, in a second terminal, `tailscale serve 8765` (ends with Ctrl+C). Variants: `--bg` with its off command beside it, and `--http=80` (then open the URL with `http://`).
  - It says: run both in `tmux` so they survive a closed SSH session; the token changes on each start; HTTPS must be enabled once and puts the machine name in a public certificate log; HTTP is protected only while Tailscale is connected; a `--bg` proxy left on exposes whatever uses the port next; never use `tailscale funnel` (the server refuses it). Remote viewing is for `--serve`; the static file has to be copied.
  - A refresh takes the render time plus 5 s (measured 17 s for 10 projects), not 5 s flat; naming one project makes it faster.
  - The 403 row names `--allow-host`. The manual checklist has lines for dimming, the iPhone layout and Tailscale. One line says the screenshots show the previous version.
  - `docs/cost.md`: the two dashboard paragraphs match the new behaviour.
- verify: `grep -qF -- '--allow-host' docs/dashboard.md && grep -qF 'tailscale serve 8765' docs/dashboard.md && grep -i 'funnel' docs/dashboard.md | grep -qiE 'không|never' && grep -qF 'dừng dở' docs/dashboard.md && grep -qF -- '--allow-host' docs/cost.md`
- attempts: 0/3
- findings: —
- evidence: —

## Phase gate log
Gate for each phase: `./tests/dashboard.sh`, `./tests/dashboard-serve.sh`, `./tests/model-policy.sh`.
- Phase 1: all three passed (125 + 232 checks, model policy OK)
- Phase 2: all three passed (132 + 232 checks, model policy OK)
- Phase 3: docs only; same three passed (132 + 232 checks, model policy OK)
